import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// HalleyMac 0.7.x — contratto CAdES sperimentale, SENZA operazioni di rete.
// Non include un signer, non usa il PIN, non cancella file e non invia documenti.
// I campi opachi del .tmp possono contenere segreti: non serializzarli né loggarli.

enum HalleySignatureError: LocalizedError, Equatable {
    case invalidHost
    case malformedInstructions
    case unexpectedCommand
    case invalidRecordID
    case missingArgument
    case unsafeRemoteURL
    case invalidUpload
    case invalidTransition

    var errorDescription: String? {
        switch self {
        case .invalidHost: return "Host Halley non autorizzato."
        case .malformedInstructions: return "Istruzioni di firma non valide."
        case .unexpectedCommand: return "Funzione del plugin non riconosciuta."
        case .invalidRecordID: return "Identificativo operazione non valido."
        case .missingArgument: return "Parametro obbligatorio della firma mancante."
        case .unsafeRemoteURL: return "Indirizzo documento non autorizzato."
        case .invalidUpload: return "Documento di firma o destinazione non valida."
        case .invalidTransition: return "Transizione di stato della firma non consentita."
        }
    }
}

// Swift può trattare CRLF come un singolo carattere percepito; per il protocollo
// HTTP validare SEMPRE gli Unicode scalar, non i Character o String.contains.
// Rifiuta controlli C0, DEL e C1 anche nei parametri opachi del .tmp.
private func hasForbiddenControlScalars(_ value: String) -> Bool {
    value.unicodeScalars.contains { scalar in
        let codePoint = scalar.value
        return codePoint < 0x20 || (0x7F...0x9F).contains(codePoint)
    }
}

// Niente conformità CustomStringConvertible automatica che mostri parametri opachi.
struct HalleySignatureCommand: CustomStringConvertible, CustomDebugStringConvertible {
    let function: String
    private let arguments: [String: String]

    init(function: String, arguments: [String: String]) {
        self.function = function
        self.arguments = arguments
    }

    func argument(_ name: String) -> String? { arguments[name] }
    var argumentNames: [String] { arguments.keys.sorted() }
    var description: String { "HalleySignatureCommand(\(function), valori omessi)" }
    var debugDescription: String { description }
}

struct HalleySignatureInstructionBatch: CustomStringConvertible, CustomDebugStringConvertible {
    let host: String
    let recordID: String
    let pdfURL: URL
    let commands: [HalleySignatureCommand]

    var signatureCommand: HalleySignatureCommand { commands[0] }
    var cleanupCommand: HalleySignatureCommand? { commands.count == 2 ? commands[1] : nil }
    var description: String { "HalleySignatureInstructionBatch(firma, eventuale fdele, dati riservati omessi)" }
    var debugDescription: String { description }

    static func parse(_ raw: String, host: String,
                      validateUnusedAuxiliaryURLs: Bool = true) throws -> Self {
        guard hostAllowed(host) else { throw HalleySignatureError.invalidHost }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.utf8.count <= 32 * 1024,
              !hasForbiddenControlScalars(text),
              let components = URLComponents(string: "https://placeholder.invalid/?" + text),
              let items = components.queryItems, !items.isEmpty else {
            throw HalleySignatureError.malformedInstructions
        }

        var record: String?
        var groups: [(name: String, params: [String: String])] = []
        for item in items {
            let key = item.name
            guard key.range(of: "^[A-Za-z][A-Za-z0-9]{0,12}$", options: .regularExpression) != nil,
                  let value = item.value, value.utf8.count <= 8192,
                  !hasForbiddenControlScalars(value) else {
                throw HalleySignatureError.malformedInstructions
            }
            if key == "nrec" {
                guard record == nil, groups.isEmpty else { throw HalleySignatureError.malformedInstructions }
                record = value
            } else if key == "funz" {
                guard groups.count < 2 else { throw HalleySignatureError.unexpectedCommand }
                groups.append((value, [:]))
            } else {
                guard !groups.isEmpty,
                      key == "argx" || (key.hasPrefix("arg") &&
                          (1...9).contains(Int(key.dropFirst(3)) ?? -1) &&
                          String(Int(key.dropFirst(3)) ?? -1) == String(key.dropFirst(3))),
                      groups[groups.count - 1].params[key] == nil else {
                    throw HalleySignatureError.malformedInstructions
                }
                groups[groups.count - 1].params[key] = value
            }
        }
        guard let record, (1...16).contains(record.utf8.count),
              record.utf8.allSatisfy({ $0 >= 48 && $0 <= 57 }) else {
            throw HalleySignatureError.invalidRecordID
        }
        guard groups.count >= 1, groups[0].name == "firma",
              groups.count == 1 || groups[1].name == "fdele" else {
            throw HalleySignatureError.unexpectedCommand
        }
        guard let source = groups[0].params["arg1"] else { throw HalleySignatureError.missingArgument }
        let pdf = try checkedURL(source, expectedHost: host, requiredExtension: "pdf")
        // Firma locale: arg9 e argx sono dati opachi, non scaricati o eseguiti.
        // L'eventuale flusso online continua a convalidare anche questi URL.
        if validateUnusedAuxiliaryURLs {
            if let zip = groups[0].params["arg9"], !zip.isEmpty {
                _ = try checkedURL(zip, expectedHost: host, requiredExtension: "zip")
            }
            if let aux = groups[0].params["argx"], !aux.isEmpty {
                _ = try checkedURL(aux, expectedHost: host, requiredExtension: nil)
            }
        }
        // Un'istruzione fdele è SOLO dati: nessuna cancellazione automatica.
        if groups.count == 2 && groups[1].params["arg1"] == nil {
            throw HalleySignatureError.missingArgument
        }
        return Self(host: host.lowercased(), recordID: record, pdfURL: pdf,
                    commands: groups.map { HalleySignatureCommand(function: $0.name, arguments: $0.params) })
    }

    private static func hostAllowed(_ host: String) -> Bool {
        let parts = host.lowercased().split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[1] == "halleyas", parts[2] == "com" else { return false }
        return String(parts[0]).range(of: "^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$",
                                     options: .regularExpression) != nil
    }

    private static func checkedURL(_ raw: String, expectedHost: String,
                                   requiredExtension: String?) throws -> URL {
        guard let c = URLComponents(string: raw), c.scheme?.lowercased() == "https",
              c.host?.lowercased() == expectedHost.lowercased(), c.port == nil,
              c.user == nil, c.password == nil, c.fragment == nil,
              c.path.hasPrefix("/halley/"), !c.path.contains(".."), !c.path.contains("\\"),
              (requiredExtension == nil || c.path.lowercased().hasSuffix("." + requiredExtension!)),
              (requiredExtension == nil || c.query == nil),
              let url = c.url else { throw HalleySignatureError.unsafeRemoteURL }
        return url
    }
}

// Adattatore per i test precedenti: unico serializzatore condiviso col trasporto.
struct HalleyCAdESUploadDraft {
    let recordID: String
    let index: Int
    let destination: String
    let filename: String
    let signedDocument: Data

    static let maximumSignedSize = 20 * 1024 * 1024

    func multipartBody(boundary: String) throws -> Data {
        guard index == 1, signedDocument.first == 0x30,
              signedDocument.count <= Self.maximumSignedSize else {
            throw HalleySignatureError.invalidUpload
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false,
                                                attributes: [.posixPermissions: 0o700])
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("signed.p7m")
        try signedDocument.write(to: file)
        do {
            let body = try HalleySigningMultipartWriter.prepare(recordID: recordID,
                attachments: [HalleySigningAttachment(localURL: file, filename: filename,
                                                       destinationPath: destination)],
                sessionDirectory: folder, boundary: boundary)
            return try Data(contentsOf: body.fileURL)
        } catch { throw HalleySignatureError.invalidUpload }
    }
}

extension HalleyCAdESUploadDraft {
    // Più file nello stesso corpo multipart: nrec, destinazione-1…n, file-1…n.
    static func batchBody(recordID: String, items: [(data: Data, filename: String, destination: String)],
                          boundary: String) throws -> Data {
        guard !items.isEmpty, items.count <= HalleyLocalSignatureBatchInput.maximumDocuments,
              items.allSatisfy({ $0.data.first == 0x30 && $0.data.count <= maximumSignedSize }),
              Set(items.map { $0.filename.lowercased() }).count == items.count else {
            throw HalleySignatureError.invalidUpload
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false,
                                                attributes: [.posixPermissions: 0o700])
        defer { try? FileManager.default.removeItem(at: folder) }
        var attachments: [HalleySigningAttachment] = []
        for (index, item) in items.enumerated() {
            let file = folder.appendingPathComponent("signed-\(index + 1).p7m")
            try item.data.write(to: file)
            attachments.append(HalleySigningAttachment(localURL: file, filename: item.filename,
                                                       destinationPath: item.destination))
        }
        do {
            let body = try HalleySigningMultipartWriter.prepare(recordID: recordID, attachments: attachments,
                                                                sessionDirectory: folder, boundary: boundary)
            return try Data(contentsOf: body.fileURL)
        } catch { throw HalleySignatureError.invalidUpload }
    }
}

// Non scambiare il solo HTTP 200 con l'accettazione della firma da Halley Web.
enum HalleySignatureDeliveryState: Equatable {
    case prepared
    case signing
    case signedLocally
    case uploadAttempted
    case httpAcceptedUnverified
    case confirmedByPortal
    case uncertain
}

struct HalleySignatureDeliveryTracker {
    private(set) var state: HalleySignatureDeliveryState = .prepared

    mutating func startSigning() throws {
        guard state == .prepared else { throw HalleySignatureError.invalidTransition }
        state = .signing
    }
    mutating func signed() throws {
        guard state == .signing else { throw HalleySignatureError.invalidTransition }
        state = .signedLocally
    }
    mutating func attemptUpload() throws {
        guard state == .signedLocally else { throw HalleySignatureError.invalidTransition }
        state = .uploadAttempted
    }
    mutating func observeHTTP(status: Int) throws {
        guard state == .uploadAttempted else { throw HalleySignatureError.invalidTransition }
        state = status == 200 ? .httpAcceptedUnverified : .uncertain
    }
    mutating func observePortalVerification(success: Bool) throws {
        guard state == .httpAcceptedUnverified else { throw HalleySignatureError.invalidTransition }
        state = success ? .confirmedByPortal : .uncertain
    }
    mutating func transportFailure() throws {
        guard state == .uploadAttempted else { throw HalleySignatureError.invalidTransition }
        state = .uncertain // Non tentare automaticamente una seconda POST.
    }
}
