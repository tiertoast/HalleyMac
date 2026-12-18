import Foundation
import Darwin
import SignumCore

// This adapter is pinned to Signum 09316e0. Only public Swift declarations are
// used; SigningJob/IsolatedPKCS11Client are app-internal APIs, not a stable SDK.
// No raw worker JSON, vendor calls, fallback provider, or automatic retry here.
// 4: nessun certificato idoneo trovato prima dell'offerta (nessun PIN inviato,
// nessuna firma): HalleyMac propone di collegare il token e riprovare.
public enum BridgeExit: Int32 { case success = 0, failed = 1, cancelled = 2, uncertain = 3, noCertificates = 4 }

public enum BridgeFailure: Error, LocalizedError {
    case invocation, input, output, noCertificates, invalidPIN, cancelled
    public var errorDescription: String? {
        switch self {
        case .invocation: return "Argomenti del processo non validi."
        case .input: return "Serve un PDF locale regolare fino a 16 MiB, oppure una busta .p7m attached valida fino a 20 MiB."
        case .output: return "Destinazione o risultato CAdES non validi. Nessun reinvio automatico."
        case .noCertificates: return "Nessun certificato idoneo disponibile tramite il provider OpenSC."
        case .invalidPIN: return "Il PIN deve contenere 1–64 byte UTF-8 senza NUL, CR o LF. Nessuna autenticazione inviata."
        case .cancelled: return "Operazione annullata."
        }
    }
}

// cades: PDF -> nuova busta attached (x.pdf -> x.pdf.p7m, stessa cartella).
// coSign: .p7m gia' firmato -> stessa busta con una firma parallela in piu'.
//   L'ingresso sta in <cartella>/Originale/x.p7m, l'uscita in <cartella>/x.p7m.
public enum BridgeMode: Sendable, Equatable {
    case cades, coSign
    public static let originalFolder = "Originale"
    public var signingFormat: SigningFormat { self == .cades ? .cades : .cadesCoSign }
}

public struct BridgeRequest: Sendable {
    public static let maximumPDFBytes = 16 * 1024 * 1024
    public static let maximumP7MBytes = 20 * 1024 * 1024
    // Margine prudenziale per SignerInfo, attributi firmati e certificato aggiunti.
    public static let coSignatureOverheadBytes = 96 * 1024
    public let source: URL, output: URL
    public let mode: BridgeMode

    /// `requireSource: false` controlla solo modalità e percorsi: serve alla sessione,
    /// che cerca i certificati mentre HalleyMac scarica ancora il documento. Il
    /// controllo completo (file regolare, dimensione, uscita nuova) si ripete dopo.
    public init(arguments: [String], requireSource: Bool = true) throws {
        guard arguments.count == 3 else { throw BridgeFailure.invocation }
        switch arguments[0] {
        case "--sign-cades": mode = .cades
        case "--sign-cades-cosign": mode = .coSign
        default: throw BridgeFailure.invocation
        }
        guard arguments[1].hasPrefix("/"), arguments[2].hasPrefix("/"),
              !arguments[1].utf8.contains(0), !arguments[2].utf8.contains(0) else { throw BridgeFailure.input }
        source = URL(fileURLWithPath: arguments[1]).standardizedFileURL
        output = URL(fileURLWithPath: arguments[2]).standardizedFileURL
        let limit: Int
        switch mode {
        case .cades:
            guard source != output, source.pathExtension.lowercased() == "pdf",
                  source.deletingLastPathComponent() == output.deletingLastPathComponent(),
                  output.lastPathComponent == source.lastPathComponent + ".p7m" else { throw BridgeFailure.output }
            limit = Self.maximumPDFBytes
        case .coSign:
            guard source != output, source.pathExtension.lowercased() == "p7m",
                  output.lastPathComponent == source.lastPathComponent,
                  source.deletingLastPathComponent() == output.deletingLastPathComponent()
                    .appendingPathComponent(BridgeMode.originalFolder, isDirectory: true).standardizedFileURL
                    else { throw BridgeFailure.output }
            limit = Self.maximumP7MBytes - Self.coSignatureOverheadBytes
        }
        guard requireSource else { return }
        var info = stat()
        guard lstat(source.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
              info.st_size > 0, info.st_size <= limit else { throw BridgeFailure.input }
        try requireNewOutput()
    }
    public func requireNewOutput() throws {
        var info = stat()
        guard lstat(output.path, &info) != 0, errno == ENOENT else { throw BridgeFailure.output }
    }
    public func capture(isCancelled: @escaping () -> Bool = { false }) throws -> DocumentSnapshot {
        let snapshot = try DocumentSnapshot.capture(source: source, format: mode.signingFormat, isCancelled: isCancelled)
        let accepted: Bool
        switch mode {
        case .cades:
            accepted = snapshot.identity.byteCount <= Self.maximumPDFBytes &&
                snapshot.approvedBytes.starts(with: Data("%PDF-".utf8))
        case .coSign:
            // Struttura DER limitata di Signum: SignedData attached, contenuto
            // presente, 1-32 firme. La verifica crittografica completa delle
            // firme esistenti avviene in Signum prima della richiesta del PIN.
            accepted = snapshot.identity.byteCount <= Self.maximumP7MBytes - Self.coSignatureOverheadBytes &&
                ((try? Self.existingSignatures(in: snapshot.approvedBytes)) ?? 0) > 0
        }
        guard accepted else { snapshot.close(); throw BridgeFailure.input }
        return snapshot
    }

    /// Numero di firme e controfirme gia' presenti nella busta (solo struttura).
    public static func existingSignatures(in envelope: Data) throws -> Int {
        try CAdESAdvanced.targets(in: envelope).count
    }
}

// Pin the directory before consent and detect changes before/after publication.
// Signum also pins its parent fd for exclusive transactional publication.
public final class BridgeDestination: @unchecked Sendable {
    private let path: String, descriptor: Int32
    private let device: dev_t, inode: ino_t
    public init(_ request: BridgeRequest) throws {
        path = Self.nativePath(request.output.deletingLastPathComponent().path)
        descriptor = Darwin.open(path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC)
        guard descriptor >= 0 else { throw BridgeFailure.output }
        var info = stat()
        guard fstat(descriptor, &info) == 0 else { Darwin.close(descriptor); throw BridgeFailure.output }
        device = info.st_dev; inode = info.st_ino
    }
    deinit { Darwin.close(descriptor) }
    // Foundation may present /private/var as /var. Permit only macOS's fixed,
    // root-owned system aliases; arbitrary ancestor symlinks stay forbidden.
    private static func nativePath(_ path: String) -> String {
        for alias in ["var", "tmp", "etc"] where path.hasPrefix("/" + alias + "/") {
            var info = stat(), bytes = [CChar](repeating: 0, count: 128)
            let root = "/" + alias, n = readlink(root, &bytes, bytes.count)
            if lstat(root, &info) == 0, info.st_uid == 0, info.st_mode & S_IFMT == S_IFLNK, n > 0, n < bytes.count {
                let target = String(decoding: bytes.prefix(n).map { UInt8(bitPattern: $0) }, as: UTF8.self)
                if target == "private/" + alias || target == "/private/" + alias { return "/private" + path }
            }
        }
        return path
    }
    public func requireCurrent() throws {
        var info = stat()
        guard lstat(path, &info) == 0, info.st_mode & S_IFMT == S_IFDIR,
              info.st_dev == device, info.st_ino == inode else { throw BridgeFailure.output }
    }
}

public enum BridgeEngine {
    public static let provider = "/Library/OpenSC/lib/opensc-pkcs11.so"
    public static let providerDefinition = MiddlewareDefinition(id: "opensc", name: "OpenSC", manufacturer: "OpenSC Project", candidatePaths: [provider])
    public static let signingTimeout: TimeInterval = 120
    public static let discoveryTimeout: TimeInterval = 30
    public static func requirePIN(_ pin: String) throws {
        guard (1...64).contains(pin.utf8.count), !pin.utf8.contains(where: { [0, 10, 13].contains($0) }) else {
            throw BridgeFailure.invalidPIN
        }
    }
    public static func discover(using client: IsolatedPKCS11Client,
                                isCancelled: () -> Bool = { false }) throws -> [DeviceCertificateRoute] {
        let registry = [providerDefinition]
        let devices = MiddlewareDiscovery(client: client).discover(registry: registry, timeout: discoveryTimeout, isCancelled: isCancelled)
        if isCancelled() { throw SupervisedProcess.Failure.cancelled }
        let routes = DeviceCertificate.collect(devices).flatMap(\.routes).filter { $0.assessment.permitsSigning }
        guard !routes.isEmpty else { throw BridgeFailure.noCertificates }
        return routes
    }
    public static func prepare(request: BridgeRequest, snapshot: DocumentSnapshot,
                               route: DeviceCertificateRoute, client: IsolatedPKCS11Client,
                               isCancelled: () -> Bool = { false }) throws -> SigningJob {
        try request.requireNewOutput()
        try route.requireCurrentCredential(client: client, isCancelled: isCancelled)
        return try SigningJob(snapshot: snapshot, format: request.mode.signingFormat,
            providerPath: route.providerPath, slot: route.token.slot,
            certificate: route.certificate, certificateDER: route.der, destination: request.output,
            providerContext: route.signingContext(discoveryID: UUID()), includeSigningTime: true)
    }

    /// Motore nativo di verifica Signum, accanto al bridge in Contents/Helpers.
    /// Necessario per la cofirma: verifica le firme esistenti e il risultato.
    public static func verificationHelper(nextTo executable: URL) -> URL {
        executable.standardizedFileURL.deletingLastPathComponent().appendingPathComponent("signum-pades-local")
    }
    public static func perform(job: SigningJob, client: IsolatedPKCS11Client, pin: String,
                               operation: SigningOperation, destination: BridgeDestination,
                               timeout: TimeInterval = signingTimeout) throws {
        defer { job.snapshot.close() }
        try requirePIN(pin)
        guard job.format == .cades, job.includeSigningTime,
              job.snapshot.identity.byteCount <= BridgeRequest.maximumPDFBytes,
              job.snapshot.approvedBytes.starts(with: Data("%PDF-".utf8)) else { throw BridgeFailure.input }
        // Proven bound BEFORE private operation/publication: the engine accepts
        // RSA signatures <=1024 bytes. This largest envelope must fit Halley.
        let budget = try CAdES.Prepared(document: job.snapshot.approvedBytes, certificateDER: job.certificateDER)
        guard try budget.finish(signature: Data(repeating: 0, count: 1024)).count <= BridgeRequest.maximumP7MBytes else {
            throw BridgeFailure.output
        }
        let approved = try job.verifiedBytes()
        try destination.requireCurrent()
        try job.signCAdES(using: client, pin: pin, operation: operation, timeout: timeout)
        do {
            try destination.requireCurrent()
            try verifyOutput(job.destination, expectedDocument: approved)
        } catch {
            // The job may already have published a verified file. Preserve it.
            throw SignumError.outputUncertain("Output pubblicato ma controllo finale non concluso. Conservare il file e non ripetere automaticamente.")
        }
    }
    public static func verifyOutput(_ url: URL, expectedDocument: Data) throws {
        let data = try readPublished(url)
        try CAdESVerifier.verifyAttached(data: data, expectedDocument: expectedDocument)
    }

    /// Cofirma: le stesse garanzie della firma PDF, applicate a una busta esistente.
    /// Signum verifica tutte le firme precedenti PRIMA del PIN e la busta prodotta
    /// dopo la firma; qui si ricontrolla il file pubblicato in modo indipendente.
    public static func performCoSign(job: SigningJob, client: IsolatedPKCS11Client, pin: String,
                                     operation: SigningOperation, destination: BridgeDestination,
                                     verificationHelper: URL, timeout: TimeInterval = signingTimeout) throws {
        defer { job.snapshot.close() }
        try requirePIN(pin)
        guard job.format == .cadesCoSign, job.includeSigningTime,
              FileManager.default.isExecutableFile(atPath: verificationHelper.path) else { throw BridgeFailure.input }
        let approved = try job.verifiedBytes()
        guard approved.count + job.certificateDER.count + 16 * 1024 <= BridgeRequest.maximumP7MBytes,
              try BridgeRequest.existingSignatures(in: approved) > 0 else { throw BridgeFailure.input }
        try destination.requireCurrent()
        try job.signAdvancedCAdES(using: client, pin: pin, operation: operation, timeout: timeout,
                                  helper: verificationHelper)
        do {
            try destination.requireCurrent()
            try verifyCoSignedOutput(job.destination, original: approved,
                                     signerDER: job.certificateDER, helper: verificationHelper)
        } catch {
            throw SignumError.outputUncertain("Output pubblicato ma controllo finale non concluso. Conservare il file e non ripetere automaticamente.")
        }
    }

    public static func verifyCoSignedOutput(_ url: URL, original: Data, signerDER: Data, helper: URL) throws {
        let data = try readPublished(url)
        let before = try CAdESAdvanced.targets(in: original).map(\.signatureKey)
        let after = try CAdESAdvanced.targets(in: data).map(\.signatureKey)
        // Nessuna firma rimossa o alterata, esattamente una in piu'.
        guard after.count == before.count + 1, Set(before).isSubset(of: Set(after)) else {
            throw BridgeFailure.output
        }
        // Contenuto firmato identico all'originale (stessa busta, nessun annidamento).
        guard try CAdESVerifier.verify(data: data).originalDocument ==
                CAdESVerifier.verify(data: original).originalDocument else { throw BridgeFailure.output }
        let report = try SignumVerificationService.verify(data: data, name: "cofirma.p7m", helper: helper)
        guard report.integrity == .verified,
              report.signatures.allSatisfy({ $0.integrity == .verified }),
              report.signatures.contains(where: { $0.signerDER == signerDER }) else { throw BridgeFailure.output }
    }

    static func readPublished(_ url: URL) throws -> Data {
        let fd = Darwin.open(url.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0 else { throw BridgeFailure.output }
        defer { Darwin.close(fd) }
        var before = stat()
        guard fstat(fd, &before) == 0, before.st_mode & S_IFMT == S_IFREG,
              before.st_size > 0, before.st_size <= BridgeRequest.maximumP7MBytes else { throw BridgeFailure.output }
        var data = Data(), chunk = [UInt8](repeating: 0, count: 65536)
        while true {
            let count = Darwin.read(fd, &chunk, min(chunk.count, BridgeRequest.maximumP7MBytes - data.count + 1))
            if count < 0 && errno == EINTR { continue }
            guard count >= 0, count <= BridgeRequest.maximumP7MBytes - data.count else { throw BridgeFailure.output }
            if count == 0 { break }; data.append(contentsOf: chunk.prefix(count))
        }
        var after = stat(), named = stat()
        guard fstat(fd, &after) == 0, lstat(url.path, &named) == 0,
              before.st_dev == after.st_dev, before.st_ino == after.st_ino,
              before.st_dev == named.st_dev, before.st_ino == named.st_ino,
              before.st_size == after.st_size, data.count == before.st_size,
              before.st_mtimespec.tv_sec == after.st_mtimespec.tv_sec,
              before.st_mtimespec.tv_nsec == after.st_mtimespec.tv_nsec,
              before.st_ctimespec.tv_sec == after.st_ctimespec.tv_sec,
              before.st_ctimespec.tv_nsec == after.st_ctimespec.tv_nsec else { throw BridgeFailure.output }
        return data
    }
    public static func exitStatus(for error: Error, operation: SigningOperation) -> BridgeExit {
        if case SignumError.outputUncertain = error { return .uncertain }
        if operation.state == .outcomeUncertain { return .uncertain }
        if case BridgeFailure.cancelled = error { return .cancelled }
        if (error as? SupervisedProcess.Failure) == .cancelled { return .cancelled }
        if case BridgeFailure.noCertificates = error { return .noCertificates }
        return .failed
    }
}
