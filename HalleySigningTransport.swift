import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// Multipart condiviso tra simulatore e restituzione sperimentale.
// HTTP 200 non equivale alla verifica dell’acquisizione.
enum HalleySigningTransportError: Error, Equatable {
    case invalidRecordID
    case invalidBoundary
    case invalidDestination
    case invalidFilename
    case invalidAttachment
    case attachmentOutsideSession
    case invalidCount
    case attachmentTooLarge
    case payloadTooLarge
    case cannotCreateBody
}

struct HalleySigningAttachment {
    let localURL: URL
    let filename: String
    let destinationPath: String
}

struct HalleySigningPreparedBody {
    let fileURL: URL
    let boundary: String
    let contentLength: Int64

    var contentType: String { "multipart/form-data; boundary=\(boundary)" }
    static let endpointPath = "/HH0:HHSHBROW.HBL"
}

// Scritto su file in streaming, senza caricare i .p7m interamente in RAM.
// Il coordinator deve fornire SOLO artefatti già verificati in una directory
// privata e immutabile per tutta la preparazione e il successivo upload.
enum HalleySigningMultipartWriter {
    static let maximumAttachments = 10 // limite prudenziale di HalleyMac, NON del protocollo
    static let maximumAttachmentSize: Int64 = 64 * 1024 * 1024
    static let maximumTotalAttachmentSize: Int64 = 128 * 1024 * 1024

    static func prepare(recordID: String,
                        attachments: [HalleySigningAttachment],
                        sessionDirectory: URL,
                        boundary: String = "HalleyMac-\(UUID().uuidString.replacingOccurrences(of: "-", with: ""))") throws -> HalleySigningPreparedBody {
        guard !recordID.isEmpty, recordID.utf8.count <= 16,
              recordID.utf8.allSatisfy({ (48...57).contains($0) }) else {
            throw HalleySigningTransportError.invalidRecordID
        }
        guard boundary.range(of: "^[A-Za-z0-9_-]{8,70}$", options: .regularExpression) != nil else {
            throw HalleySigningTransportError.invalidBoundary
        }
        guard !attachments.isEmpty, attachments.count <= maximumAttachments else {
            throw HalleySigningTransportError.invalidCount
        }
        let fm = FileManager.default
        let sessionRoot = sessionDirectory.resolvingSymlinksInPath().standardizedFileURL
        var directoryFlag: ObjCBool = false
        guard sessionDirectory.isFileURL, fm.fileExists(atPath: sessionRoot.path, isDirectory: &directoryFlag),
              directoryFlag.boolValue else {
            throw HalleySigningTransportError.attachmentOutsideSession
        }

        var seenPaths = Set<String>()
        var totalBytes: Int64 = 0
        for a in attachments {
            guard a.localURL.isFileURL else { throw HalleySigningTransportError.invalidAttachment }
            guard validFilename(a.filename) else { throw HalleySigningTransportError.invalidFilename }
            guard validDestination(a.destinationPath) else { throw HalleySigningTransportError.invalidDestination }

            let local = a.localURL.standardizedFileURL
            let resolved = local.resolvingSymlinksInPath().standardizedFileURL
            guard resolved.path.hasPrefix(sessionRoot.path + "/"),
                  // Non accettiamo symlink neppure se puntano all'interno della sessione.
                  (try? local.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true,
                  seenPaths.insert(resolved.path).inserted else {
                throw HalleySigningTransportError.attachmentOutsideSession
            }
            let values = try resolved.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard values.isRegularFile == true, let size = values.fileSize, size > 0 else {
                throw HalleySigningTransportError.invalidAttachment
            }
            let length = Int64(size)
            guard length <= maximumAttachmentSize else { throw HalleySigningTransportError.attachmentTooLarge }
            let (sum, overflow) = totalBytes.addingReportingOverflow(length)
            guard !overflow, sum <= maximumTotalAttachmentSize else {
                throw HalleySigningTransportError.payloadTooLarge
            }
            totalBytes = sum
        }

        let bodyURL = sessionRoot.appendingPathComponent("FirmaMultipart-\(UUID().uuidString).body")
        // Nome imprevedibile e file locale con permessi ristretti. Prima dell'uso
        // in produzione occorre consolidare l'apertura atomica anti-symlink e
        // verificare nuovamente digest/dimensione degli artefatti.
        guard !fm.fileExists(atPath: bodyURL.path),
              fm.createFile(atPath: bodyURL.path, contents: nil,
                            attributes: [.posixPermissions: NSNumber(value: 0o600)]) else {
            throw HalleySigningTransportError.cannotCreateBody
        }
        var completed = false
        defer { if !completed { try? fm.removeItem(at: bodyURL) } }
        let output = try FileHandle(forWritingTo: bodyURL)
        defer { try? output.close() }

        func writeText(_ text: String) throws { try output.write(contentsOf: Data(text.utf8)) }
        func writeField(_ name: String, _ value: String) throws {
            try writeText("--\(boundary)\r\n")
            try writeText("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n")
            try writeText("\(value)\r\n")
        }
        try writeField("nrec", recordID)
        // I parametri testuali precedono sempre gli allegati (Chilkat/Windows).
        for (index, a) in attachments.enumerated() {
            try writeField("destinazione-\(index + 1)", a.destinationPath)
        }
        for (index, a) in attachments.enumerated() {
            try writeText("--\(boundary)\r\n")
            try writeText("Content-Disposition: form-data; name=\"file-\(index + 1)\"; filename=\"\(a.filename)\"\r\n")
            try writeText("Content-Type: application/x-pkcs7-mime\r\n\r\n")
            let input = try FileHandle(forReadingFrom: a.localURL)
            defer { try? input.close() }
            while let chunk = try input.read(upToCount: 64 * 1024), !chunk.isEmpty {
                try output.write(contentsOf: chunk)
            }
            try writeText("\r\n")
        }
        try writeText("--\(boundary)--\r\n")
        try output.synchronize()
        let size = try bodyURL.resourceValues(forKeys: [.fileSizeKey]).fileSize
        guard let size, size > 0 else { throw HalleySigningTransportError.cannotCreateBody }
        completed = true
        return HalleySigningPreparedBody(fileURL: bodyURL, boundary: boundary,
                                         contentLength: Int64(size))
    }

    static func validFilename(_ text: String) -> Bool {
        guard text.lowercased().hasSuffix(".p7m"), text.utf8.count <= 255,
              !text.isEmpty, text != ".", text != ".." else { return false }
        return !text.unicodeScalars.contains {
            $0.value < 0x20 || (0x7f...0x9f).contains($0.value) || $0 == "\"" || $0 == "\\" || $0 == "/"
        }
    }

    static func validDestination(_ text: String) -> Bool {
        guard text.hasPrefix("/"), text.utf8.count <= 2048,
              !text.contains("\\"), !text.contains("//") else { return false }
        let segments = text.split(separator: "/")
        guard !segments.isEmpty, !segments.contains("."), !segments.contains("..") else { return false }
        return !text.unicodeScalars.contains { $0.value < 0x20 || (0x7f...0x9f).contains($0.value) }
    }
}

enum HalleySigningUploadFailure: Equatable {
    case transport
    case unexpectedEndpoint
    case unexpectedStatus
    case invalidResponse
}

enum HalleySigningUploadOutcome: Equatable {
    // Il POST ha ottenuto HTTP 200, NON è una ricevuta di acquisizione Halley.
    case transportSucceeded
    // HTTP 200 dall'endpoint previsto, ma il body dichiara esplicitamente un
    // errore applicativo (es. {"success":false}). Non è un successo e non
    // autorizza un nuovo invio automatico: il server ha comunque risposto.
    case rejectedByServer
    // HTTP 200 dall'endpoint previsto con il body esatto «ok» (la risposta che
    // Halley Cloud dà quando acquisisce i file): ricevuta positiva.
    case confirmedByHalley
    case uncertain(HalleySigningUploadFailure)
}

enum HalleySigningUploadOutcomePolicy {
    static let maximumResponseBytes = 64 * 1024 // misura da applicare anche DURANTE la ricezione

    static func evaluate(response: HTTPURLResponse?, body: Data?, error: Error?,
                         expectedHost: String) -> HalleySigningUploadOutcome {
        guard error == nil else { return .uncertain(.transport) }
        guard let response, let url = response.url,
              url.scheme?.lowercased() == "https", url.port == nil,
              url.user == nil, url.password == nil,
              url.host?.lowercased() == expectedHost.lowercased(),
              url.path == HalleySigningPreparedBody.endpointPath,
              url.query == nil, url.fragment == nil else {
            return .uncertain(.unexpectedEndpoint)
        }
        guard response.statusCode == 200 else { return .uncertain(.unexpectedStatus) }
        guard let body, body.count <= maximumResponseBytes else {
            return .uncertain(.invalidResponse)
        }
        if reportsApplicationError(body) { return .rejectedByServer }
        return confirmsReceipt(body) ? .confirmedByHalley : .transportSucceeded
    }

    // Solo «ok» minuscolo, seguito al più da a capo o spazi ASCII: la risposta osservata
    // di Halley è di 4 byte, «ok» più CRLF. Niente spazi Unicode, niente testo prima.
    // «OK» maiuscolo è la risposta generica dello stesso endpoint alla richiesta di
    // avvio: non prova che il file sia stato acquisito. Tutto il resto resta non verificato.
    static func confirmsReceipt(_ body: Data) -> Bool {
        let bytes = [UInt8](body)
        guard (2...8).contains(bytes.count), bytes[0] == 0x6F, bytes[1] == 0x6B else { return false }
        return bytes.dropFirst(2).allSatisfy { [0x0D, 0x0A, 0x20, 0x09].contains($0) }
    }

    // Riconosce SOLO errori dichiarati in modo esplicito; il formato della
    // ricevuta positiva Halley non è noto, quindi l'assenza di errori resta
    // "HTTP accettato, acquisizione non verificata".
    static func reportsApplicationError(_ body: Data) -> Bool {
        if let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] {
            func isFalse(_ value: Any?) -> Bool {
                if let flag = value as? Bool { return !flag }
                if let text = value as? String { return ["false", "ko", "0"].contains(text.lowercased()) }
                return false
            }
            func isPresent(_ value: Any?) -> Bool {
                guard let value, !(value is NSNull) else { return false }
                if let flag = value as? Bool { return flag }
                if let text = value as? String { return !text.trimmingCharacters(in: .whitespaces).isEmpty }
                return true
            }
            let keys = Dictionary(object.map { ($0.key.lowercased(), $0.value) },
                                  uniquingKeysWith: { first, _ in first })
            return isFalse(keys["success"]) || isFalse(keys["esito"]) ||
                isPresent(keys["error"]) || isPresent(keys["errore"])
        }
        let text = String(decoding: body.prefix(256), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return ["error", "errore", "ko"].contains { prefix in
            guard text.hasPrefix(prefix) else { return false }
            let rest = text.dropFirst(prefix.count)
            return rest.isEmpty || !(rest.first!.isLetter)
        }
    }
}
