import XCTest
import Foundation
import Darwin
import SignumCore
@testable import HalleySignumBridgeCore

// Only ephemeral software keys and Signum's compiled synthetic provider.
// Tests never call BridgeEngine.discover(), so installed middleware is unused.
private final class Fixture {
    let root: URL
    let source: URL
    let output: URL
    let certificate: Data
    let signum: URL
    init() throws {
        root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent("halley-bridge-test-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        source = root.appendingPathComponent("Documento originale à.pdf")
        output = root.appendingPathComponent("Documento originale à.pdf.p7m")
        signum = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SIGNUM_SOURCE_DIR"]!)
        try Data("%PDF-1.4\nSynthetic Halley migration fixture\n%%EOF\n".utf8).write(to: source)
        let config = """
        [req]
        distinguished_name=dn
        x509_extensions=ext
        prompt=no
        [dn]
        CN=Halley Synthetic Offline Signer
        [ext]
        basicConstraints=critical,CA:FALSE
        keyUsage=critical,digitalSignature,nonRepudiation
        extendedKeyUsage=1.3.6.1.5.5.7.3.36
        """
        try Data(config.utf8).write(to: root.appendingPathComponent("cert.cnf"))
        try Self.run("/usr/bin/openssl", ["req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", "key.pem", "-out", "cert.pem", "-days", "2", "-config", "cert.cnf"], cwd: root)
        try Self.run("/usr/bin/openssl", ["x509", "-in", "cert.pem", "-outform", "DER", "-out", "cert.der"], cwd: root)
        try Self.run("/usr/bin/openssl", ["rsa", "-in", "key.pem", "-outform", "DER", "-out", "key.der"], cwd: root)
        certificate = try Data(contentsOf: root.appendingPathComponent("cert.der"))
    }
    deinit { try? FileManager.default.removeItem(at: root) }
    static func run(_ executable: String, _ arguments: [String], cwd: URL) throws {
        let p = Process(); p.executableURL = URL(fileURLWithPath: executable); p.arguments = arguments
        p.currentDirectoryURL = cwd; p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        try p.run(); p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw BridgeFailure.output }
    }
    func module(_ name: String = "mock", flags: [String] = []) throws -> URL {
        let header = root.appendingPathComponent(name + ".h")
        let key = try Data(contentsOf: root.appendingPathComponent("key.der"))
        let text = "#define SIGNUM_MOCK_BOOTSTRAP_CERTIFICATE 1\n#define SIGNUM_MOCK_SOFTWARE_KEY 1\nstatic const unsigned char bootstrap_certificate[]={" + certificate.map(String.init).joined(separator: ",") + "};\nstatic const unsigned char bootstrap_private_key[]={" + key.map(String.init).joined(separator: ",") + "};\n"
        try Data(text.utf8).write(to: header)
        let out = root.appendingPathComponent(name + ".dylib")
        // Universale: il worker di test può essere arm64 o x86_64 (Rosetta).
        try Self.run("/usr/bin/cc", ["-dynamiclib", "-arch", "arm64", "-arch", "x86_64", "-pthread", "-I", signum.appendingPathComponent("Sources/CPKCS11").path,
            "-include", header.path, "-DSIGNUM_MOCK_AUDIT_PATH=" + String(reflecting: root.appendingPathComponent("operations").path),
            signum.appendingPathComponent("Tools/PKCS11Tests/mock_provider.c").path,
            "-framework", "Security", "-framework", "CoreFoundation", "-o", out.path] + flags, cwd: root)
        return out
    }
    func request() throws -> BridgeRequest { try BridgeRequest(arguments: ["--sign-cades", source.path, output.path]) }
    func job(client: IsolatedPKCS11Client, provider: URL, der: Data? = nil) throws -> SigningJob {
        if der == nil {
            let providers = MiddlewareDiscovery(client: client).discover(registry: [], manualPaths: [provider.path])
            let route = try XCTUnwrap(DeviceCertificate.collect(providers).first?.routes.first)
            let request = try self.request()
            return try BridgeEngine.prepare(request: request, snapshot: request.capture(), route: route, client: client)
        }
        let found = try XCTUnwrap(client.certificates(provider: provider.path, slot: 7).first)
        let snapshot = try request().capture()
        return try SigningJob(snapshot: snapshot, providerPath: provider.path, slot: 7,
            certificate: found.certificate, certificateDER: der ?? found.der, destination: output, includeSigningTime: true)
    }
    var operations: [String] { ((try? String(contentsOf: root.appendingPathComponent("operations"))) ?? "").split(separator: "\n").map(String.init) }
}

final class BridgeTests: XCTestCase {
    private var client: IsolatedPKCS11Client {
        IsolatedPKCS11Client(executable: URL(fileURLWithPath: ProcessInfo.processInfo.environment["SIGNUM_TEST_WORKER"]!))
    }
    func testOpenSCIsTheOnlyProductionProvider() {
        XCTAssertEqual(BridgeEngine.provider, "/Library/OpenSC/lib/opensc-pkcs11.so")
        XCTAssertEqual(BridgeEngine.providerDefinition.id, "opensc")
        XCTAssertEqual(BridgeEngine.providerDefinition.candidatePaths, [BridgeEngine.provider])
    }
    func testInvocationFilenameAndLimits() throws {
        let f = try Fixture()
        XCTAssertEqual(try f.request().output.lastPathComponent, "Documento originale à.pdf.p7m")
        for args in [[], ["--sign-cades", "relative.pdf", f.output.path], ["--sign-cades", f.source.path, f.root.appendingPathComponent("renamed.p7m").path], ["--sign-cades", f.source.path, "/private/tmp/elsewhere.pdf.p7m"]] {
            XCTAssertThrowsError(try BridgeRequest(arguments: args))
        }
        let file = try FileHandle(forWritingTo: f.source); try file.truncate(atOffset: UInt64(BridgeRequest.maximumPDFBytes + 1)); try file.close()
        XCTAssertThrowsError(try f.request())
    }
    func testExistingAndDanglingSymlinkOutputRefused() throws {
        let f = try Fixture()
        try Data("existing".utf8).write(to: f.output)
        XCTAssertThrowsError(try f.request())
        try FileManager.default.removeItem(at: f.output)
        XCTAssertEqual(symlink("missing", f.output.path), 0)
        XCTAssertThrowsError(try f.request())
    }
    func testSnapshotRejectsNonPDFAndPreservesApprovedBytes() throws {
        let f = try Fixture(), request = try f.request(), snapshot = try request.capture()
        defer { snapshot.close() }
        let approved = try snapshot.verifiedBytes()
        try Data("%PDF-1.4 changed original".utf8).write(to: f.source)
        XCTAssertEqual(try snapshot.verifiedBytes(), approved)
        try Data("not PDF".utf8).write(to: f.source)
        XCTAssertThrowsError(try f.request().capture())
    }
    func testPINExactBytesAndRejection() throws {
        for pin in [" synthetic spaces ", "é漢字", String(repeating: "X", count: 64)] { XCTAssertNoThrow(try BridgeEngine.requirePIN(pin)) }
        for pin in ["", "a\0b", "a\nb", "a\rb", String(repeating: "X", count: 65)] { XCTAssertThrowsError(try BridgeEngine.requirePIN(pin)) }
    }
    func testAttachedCMSWithSigningTimeAndIndependentVerification() throws {
        let f = try Fixture(), module = try f.module(), c = client, request = try f.request(), job = try f.job(client: c, provider: module)
        let operation = SigningOperation()
        try BridgeEngine.perform(job: job, client: c, pin: "SYNTHETIC-OFFLINE", operation: operation, destination: try BridgeDestination(request))
        XCTAssertEqual(operation.state, .completed)
        let original = try Data(contentsOf: f.source), signed = try Data(contentsOf: f.output)
        XCTAssertLessThanOrEqual(signed.count, BridgeRequest.maximumP7MBytes)
        XCTAssertEqual(try CAdESVerifier.verify(data: signed).originalDocument, original)
        try Fixture.run("/usr/bin/openssl", ["cms", "-cmsout", "-print", "-inform", "DER", "-in", f.output.path, "-out", "cms.txt"], cwd: f.root)
        let description = try String(contentsOf: f.root.appendingPathComponent("cms.txt"))
        XCTAssertTrue(description.contains("signingTime"), "OpenSSL must display declared time")
        // LibreSSL may print this newer attribute as its numeric OID.
        XCTAssertTrue(description.contains("signingCertificateV2") || description.contains("1.2.840.113549.1.9.16.2.47"), "ESS signingCertificateV2 must be present")
        XCTAssertEqual(f.operations.filter { $0 == "8" }.count, 1, "Exactly one USER login, no retry")
        let pid = try String(contentsOf: f.root.appendingPathComponent("operations.pid")).trimmingCharacters(in: .whitespacesAndNewlines)
        XCTAssertNotEqual(pid, String(getpid()), "Provider ran only in the child")
        XCTAssertEqual(f.operations.filter { $0 == "0" }.count, f.operations.filter { $0 == "1" }.count, "Checked finalization")
        try Data("wrong document".utf8).write(to: f.source)
        XCTAssertThrowsError(try BridgeEngine.verifyOutput(f.output, expectedDocument: Data("wrong document".utf8)))
    }
    func testChangedDERIsRejectedBeforeLogin() throws {
        let f = try Fixture(), module = try f.module(), c = client
        var altered = f.certificate; altered[altered.count - 1] ^= 1
        let job = try f.job(client: c, provider: module, der: altered)
        defer { job.snapshot.close() }
        XCTAssertThrowsError(try BridgeEngine.perform(job: job, client: c, pin: "SYNTHETIC", operation: SigningOperation(), destination: try BridgeDestination(f.request())))
        XCTAssertFalse(f.operations.contains("8")); XCTAssertFalse(FileManager.default.fileExists(atPath: f.output.path))
    }
    func testAlreadyAuthenticatedRefusedWithoutRetry() throws {
        let f = try Fixture(), module = try f.module(flags: ["-DSIGNUM_MOCK_PREAUTHENTICATED=1"]), c = client
        let job = try f.job(client: c, provider: module), operation = SigningOperation()
        XCTAssertThrowsError(try BridgeEngine.perform(job: job, client: c, pin: "SYNTHETIC", operation: operation, destination: try BridgeDestination(f.request()))) { error in
            XCTAssertEqual(BridgeEngine.exitStatus(for: error, operation: operation), .uncertain)
        }
        XCTAssertFalse(f.operations.contains("8")); XCTAssertFalse(FileManager.default.fileExists(atPath: f.output.path))
    }
    func testPrivateTimeoutIsUncertainNoRetryOrPublication() throws {
        let f = try Fixture(), module = try f.module(flags: ["-DSIGNUM_MOCK_WORKER_PHASE=16", "-DSIGNUM_MOCK_WORKER_EFFECT=2"]), c = client
        let job = try f.job(client: c, provider: module), operation = SigningOperation()
        let start = ProcessInfo.processInfo.systemUptime
        XCTAssertThrowsError(try BridgeEngine.perform(job: job, client: c, pin: "SYNTHETIC", operation: operation, destination: try BridgeDestination(f.request()), timeout: 0.3)) { error in
            XCTAssertEqual(BridgeEngine.exitStatus(for: error, operation: operation), .uncertain)
        }
        XCTAssertLessThan(ProcessInfo.processInfo.systemUptime - start, 5)
        XCTAssertEqual(f.operations.filter { $0 == "8" }.count, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: f.output.path))
    }
    func testCancellationBeforePrivateRequest() throws {
        let f = try Fixture(), module = try f.module(), c = client
        let job = try f.job(client: c, provider: module), operation = SigningOperation()
        operation.requestCancellation()
        XCTAssertThrowsError(try BridgeEngine.perform(job: job, client: c, pin: "SYNTHETIC", operation: operation, destination: try BridgeDestination(f.request()))) { error in
            XCTAssertEqual(BridgeEngine.exitStatus(for: error, operation: operation), .cancelled)
        }
        XCTAssertFalse(f.operations.contains("8")); XCTAssertFalse(FileManager.default.fileExists(atPath: f.output.path))
    }
    func testOversizedAndSymlinkResultsRejected() throws {
        let f = try Fixture()
        FileManager.default.createFile(atPath: f.output.path, contents: Data())
        let file = try FileHandle(forWritingTo: f.output); try file.truncate(atOffset: UInt64(BridgeRequest.maximumP7MBytes + 1)); try file.close()
        XCTAssertThrowsError(try BridgeEngine.verifyOutput(f.output, expectedDocument: Data()))
        try FileManager.default.removeItem(at: f.output)
        XCTAssertEqual(symlink(f.source.path, f.output.path), 0)
        XCTAssertThrowsError(try BridgeEngine.verifyOutput(f.output, expectedDocument: Data()))
    }
    func testLocalCertificatePolicy() throws {
        let f = try Fixture()
        XCTAssertTrue(CertificateEligibility.evaluate(certificateDER: f.certificate).permitsSigning)
        XCTAssertFalse(CertificateEligibility.evaluate(certificateDER: Data()).permitsSigning)
        XCTAssertFalse(CertificateEligibility.evaluate(certificateDER: f.certificate, at: Date.distantFuture).permitsSigning)
    }
    // MARK: cofirma (.p7m gia' firmato)

    private var verificationHelper: URL? {
        ProcessInfo.processInfo.environment["SIGNUM_TEST_VERIFIER"].map { URL(fileURLWithPath: $0) }
    }
    /// Busta firmata dal token sintetico A, messa nel layout di cofirma del token B.
    private func coSignFixture() throws -> (first: Fixture, second: Fixture, source: URL, output: URL) {
        let first = try Fixture(), module = try first.module(), c = client
        try BridgeEngine.perform(job: try first.job(client: c, provider: module), client: c, pin: "SYNTHETIC-A",
                                 operation: SigningOperation(), destination: try BridgeDestination(first.request()))
        let second = try Fixture()
        let originals = second.root.appendingPathComponent("Originale", isDirectory: true)
        try FileManager.default.createDirectory(at: originals, withIntermediateDirectories: false)
        let source = originals.appendingPathComponent("FTPC000001.p7m")
        try FileManager.default.copyItem(at: first.output, to: source)
        return (first, second, source, second.root.appendingPathComponent("FTPC000001.p7m"))
    }
    func testCoSignInvocationLayout() throws {
        let f = try coSignFixture()
        let request = try BridgeRequest(arguments: ["--sign-cades-cosign", f.source.path, f.output.path])
        XCTAssertEqual(request.mode, .coSign)
        let snapshot = try request.capture(); defer { snapshot.close() }
        XCTAssertEqual(try BridgeRequest.existingSignatures(in: snapshot.approvedBytes), 1)
        let pdfAsEnvelope = f.second.root.appendingPathComponent("Originale/finto.p7m")
        try Data("%PDF-1.4 non firmato".utf8).write(to: pdfAsEnvelope)
        for args in [
            ["--sign-cades-cosign", f.source.path, f.second.root.appendingPathComponent("Originale/FTPC000001.p7m").path],
            ["--sign-cades-cosign", f.source.path, f.second.root.appendingPathComponent("ALTRO.p7m").path],
            ["--sign-cades-cosign", f.source.path, f.second.root.appendingPathComponent("FTPC000001.p7m.p7m").path],
            ["--sign-cades-cosign", f.second.source.path, f.second.root.appendingPathComponent("Documento originale à.pdf").path],
            ["--sign-cades", f.source.path, f.output.path],
        ] { XCTAssertThrowsError(try BridgeRequest(arguments: args), args.joined(separator: " ")) }
        let fake = try BridgeRequest(arguments: ["--sign-cades-cosign", pdfAsEnvelope.path,
                                                 f.second.root.appendingPathComponent("finto.p7m").path])
        XCTAssertThrowsError(try fake.capture(), "Un PDF rinominato .p7m non e' una busta firmata")
    }
    func testCoSignAddsOneParallelSignatureAndKeepsExisting() throws {
        guard let helper = verificationHelper else { throw XCTSkip("SIGNUM_TEST_VERIFIER non impostato") }
        let f = try coSignFixture(), module = try f.second.module("mockB"), c = client
        let original = try Data(contentsOf: f.source)
        let request = try BridgeRequest(arguments: ["--sign-cades-cosign", f.source.path, f.output.path])
        let providers = MiddlewareDiscovery(client: c).discover(registry: [], manualPaths: [module.path])
        let route = try XCTUnwrap(DeviceCertificate.collect(providers).first?.routes.first)
        let job = try BridgeEngine.prepare(request: request, snapshot: request.capture(), route: route, client: c)
        XCTAssertEqual(job.format, .cadesCoSign)
        let operation = SigningOperation()
        try BridgeEngine.performCoSign(job: job, client: c, pin: "SYNTHETIC-B", operation: operation,
                                       destination: try BridgeDestination(request), verificationHelper: helper)
        XCTAssertEqual(operation.state, .completed)
        let signed = try Data(contentsOf: f.output)
        XCTAssertEqual(try Data(contentsOf: f.source), original, "L'originale non viene toccato")
        XCTAssertEqual(try BridgeRequest.existingSignatures(in: signed), 2)
        XCTAssertEqual(try CAdESVerifier.verify(data: signed).originalDocument, try Data(contentsOf: f.first.source))
        XCTAssertEqual(try CAdESVerifier.verify(data: signed).verifiedLayerCount, 1, "Firma parallela, non busta annidata")
        XCTAssertNoThrow(try BridgeEngine.verifyCoSignedOutput(f.output, original: original,
                                                              signerDER: f.second.certificate, helper: helper))
        // Il firmatario atteso deve comparire: un altro certificato e' rifiutato.
        XCTAssertThrowsError(try BridgeEngine.verifyCoSignedOutput(f.output, original: original,
                                                                  signerDER: Data([0x30, 0x00]), helper: helper))
        // Il confronto con una busta diversa (nessuna firma in piu') e' rifiutato.
        XCTAssertThrowsError(try BridgeEngine.verifyCoSignedOutput(f.output, original: signed,
                                                                  signerDER: f.second.certificate, helper: helper))
        XCTAssertEqual(f.second.operations.filter { $0 == "8" }.count, 1, "Un solo login USER, nessun retry")
    }
    func testCoSignWithoutVerificationEngineFailsBeforeLogin() throws {
        let f = try coSignFixture(), module = try f.second.module("mockB"), c = client
        let request = try BridgeRequest(arguments: ["--sign-cades-cosign", f.source.path, f.output.path])
        let providers = MiddlewareDiscovery(client: c).discover(registry: [], manualPaths: [module.path])
        let route = try XCTUnwrap(DeviceCertificate.collect(providers).first?.routes.first)
        let job = try BridgeEngine.prepare(request: request, snapshot: request.capture(), route: route, client: c)
        XCTAssertThrowsError(try BridgeEngine.performCoSign(job: job, client: c, pin: "SYNTHETIC", operation: SigningOperation(),
            destination: try BridgeDestination(request), verificationHelper: f.second.root.appendingPathComponent("assente")))
        XCTAssertFalse(f.second.operations.contains("8"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: f.output.path))
    }
    func testExitClassification() {
        let op = SigningOperation()
        XCTAssertEqual(BridgeEngine.exitStatus(for: BridgeFailure.cancelled, operation: op), .cancelled)
        XCTAssertEqual(BridgeEngine.exitStatus(for: BridgeFailure.input, operation: op), .failed)
        XCTAssertEqual(BridgeEngine.exitStatus(for: BridgeFailure.noCertificates, operation: op), .noCertificates)
        XCTAssertEqual(BridgeEngine.exitStatus(for: SignumError.outputUncertain("synthetic"), operation: op), .uncertain)
    }

    /// Sessione: prima del documento si controllano solo modalità e percorsi; il
    /// controllo completo resta identico e si ripete dopo la riga «pronto».
    func testSessionArgumentsBeforeTheDocumentExists() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("halley-bridge-early-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("Documento.pdf"), output = root.appendingPathComponent("Documento.pdf.p7m")
        let args = ["--sign-cades", source.path, output.path]
        XCTAssertNoThrow(try BridgeRequest(arguments: args, requireSource: false))
        XCTAssertThrowsError(try BridgeRequest(arguments: args), "Documento non ancora scritto")
        for bad in [["--sign-cades", source.path, root.appendingPathComponent("Altro.pdf.p7m").path],
                    ["--sign-cades", "relativo.pdf", "relativo.pdf.p7m"],
                    ["--sign-pades", source.path, output.path]] {
            XCTAssertThrowsError(try BridgeRequest(arguments: bad, requireSource: false), bad.joined(separator: " "))
        }
        try Data("%PDF-1.7 sintetico".utf8).write(to: source)
        XCTAssertNoThrow(try BridgeRequest(arguments: args))
    }

    func testReadyLine() throws {
        func read(_ text: Data) -> Bool {
            let pipe = Pipe()
            pipe.fileHandleForWriting.write(text); try? pipe.fileHandleForWriting.close()
            return (try? BridgeSessionReady.read(from: pipe.fileHandleForReading)) != nil
        }
        XCTAssertTrue(read(BridgeSessionReady.line))
        XCTAssertFalse(read(Data()), "Fine dell'ingresso senza «pronto»")
        XCTAssertFalse(read(Data(#"{"version":1,"ready":false}"#.utf8) + [10]))
        XCTAssertFalse(read(Data(#"{"version":2,"ready":true}"#.utf8) + [10]))
        XCTAssertFalse(read(Data(#"{"version":1,"index":0,"pin":"1234"}"#.utf8) + [10]), "Una selezione non vale come «pronto»")
        XCTAssertFalse(read(Data(repeating: 0x20, count: 100) + [10]))
    }
}
