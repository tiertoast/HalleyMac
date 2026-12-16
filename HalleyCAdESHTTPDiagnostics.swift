import Foundation
import Darwin

/// Osservazione, mai ricevuta applicativa. Non conserva URL, contesto o testo libero.
struct HalleyCAdESHTTPDiagnostics: Encodable {
    let schema = 1
    let implementation = "cades-http-v1-20261016"
    let timestamp: String
    let durationMilliseconds: Int
    let status: Int?
    let headers: [String: String]
    let receivedBytes: Int
    let bufferedBytes: Int
    let responseComplete: Bool
    let responseLimitExceeded: Bool
    let redirectStatus: Int?
    let errorCategory: String?
    let urlErrorCode: Int?
    let outcome: String
    let outcomeSaved: Bool
    let bodyInspectedBytes: Int
    let bodyInspectionTruncated: Bool
    let bodySummary: String

    static let inspectionLimit = 4096
    static var directory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/HalleyMac/CAdES-HTTP", isDirectory: true)
    }

    init(response: HTTPURLResponse?, body: Data, duration: TimeInterval,
         error: Error?, limitExceeded: Bool, redirectStatus: Int?, observedBytes: Int? = nil,
         outcome: HalleySigningUploadOutcome, outcomeSaved: Bool) {
        timestamp = ISO8601DateFormatter().string(from: Date())
        durationMilliseconds = duration.isFinite ? Int(min(max(duration, 0), 86400) * 1000) : 0
        status = response.map { $0.statusCode }
        var safeHeaders: [String: String] = [:]
        if let response {
            if let raw = response.value(forHTTPHeaderField: "Content-Type") {
                let parts = raw.lowercased().split(separator: ";").map {
                    $0.trimmingCharacters(in: .whitespaces)
                }
                let allowed = ["text/html", "text/plain", "application/json", "application/xml",
                               "text/xml", "application/xhtml+xml", "application/octet-stream"]
                safeHeaders["content-type"] = allowed.contains(parts.first ?? "") ? parts[0] : "other"
                let charset = parts.dropFirst().first { $0.hasPrefix("charset=") }?
                    .dropFirst(8).trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                if let charset {
                    safeHeaders["charset"] = ["utf-8", "us-ascii", "iso-8859-1", "windows-1252"].contains(charset)
                        ? charset : "other"
                }
            }
            if let raw = response.value(forHTTPHeaderField: "Content-Length"),
               !raw.isEmpty, raw.utf8.count <= 19, raw.utf8.allSatisfy({ (48...57).contains($0) }),
               let length = UInt64(raw) { safeHeaders["content-length"] = String(length) }
            if let encoding = response.value(forHTTPHeaderField: "Content-Encoding")?.lowercased() {
                safeHeaders["content-encoding"] = ["gzip", "br", "deflate", "identity"].contains(encoding)
                    ? encoding : "other"
            }
            // Il valore Location può contenere token, host o dati personali.
            safeHeaders["location-present"] = response.value(forHTTPHeaderField: "Location") == nil ? "false" : "true"
        }
        headers = safeHeaders
        receivedBytes = observedBytes ?? body.count
        bufferedBytes = body.count
        responseComplete = error == nil && !limitExceeded
        responseLimitExceeded = limitExceeded
        self.redirectStatus = redirectStatus
        if let error {
            let ns = error as NSError
            errorCategory = ns.domain == NSURLErrorDomain ? "url-loading" : "other"
            urlErrorCode = ns.domain == NSURLErrorDomain ? ns.code : nil
        } else {
            errorCategory = nil; urlErrorCode = nil
        }
        switch outcome {
        case .transportSucceeded: self.outcome = "httpAcceptedUnverified"
        case .rejectedByServer: self.outcome = "httpRejectedByApplication"
        case .confirmedByHalley: self.outcome = "confirmedOk"
        case .uncertain(let reason):
            switch reason {
            case .transport: self.outcome = "uncertain.transport"
            case .unexpectedEndpoint: self.outcome = "uncertain.endpoint"
            case .unexpectedStatus: self.outcome = "uncertain.status"
            case .invalidResponse: self.outcome = "uncertain.response"
            }
        }
        self.outcomeSaved = outcomeSaved
        bodyInspectedBytes = min(body.count, Self.inspectionLimit)
        bodyInspectionTruncated = body.count > Self.inspectionLimit || limitExceeded
        bodySummary = body.isEmpty && (error != nil || limitExceeded) ? "[unavailable]" : Self.summarize(body)
    }

    private static func summarize(_ body: Data) -> String {
        guard !body.isEmpty else { return "[empty]" }
        // A differenza di una blacklist, nessun testo arbitrario viene emesso.
        // Solo parole COMPLETE da una lista chiusa; numeri, markup, URL, nomi,
        // email, certificati e dati binari sono sostituiti. Nessun hash del body.
        let allowed: Set<String> = ["ok", "error", "errore", "success", "successo", "failure",
            "failed", "invalid", "true", "false", "null", "accepted", "rejected", "rifiutato",
            "unauthorized", "forbidden", "denied", "timeout"]
        let text = String(decoding: body.prefix(inspectionLimit), as: UTF8.self)
        let tokens = text.components(separatedBy: .whitespacesAndNewlines.union(
            CharacterSet(charactersIn: "<>\"'{}[],:;=()/\\")))
        var result: [String] = []
        for token in tokens where !token.isEmpty {
            let lower = token.lowercased()
            let safe = allowed.contains(lower) ? lower : "[redacted]"
            if safe != "[redacted]" || result.last != safe { result.append(safe) }
            if result.count >= 64 { result.append("[summary-limit]"); break }
        }
        return result.isEmpty ? "[redacted]" : result.joined(separator: " ")
    }

    /// Un file JSON privato per risposta, senza append a percorsi prevedibili.
    /// Il chiamante può osservare il fallimento senza alterare l'esito di invio.
    @discardableResult
    func persist(in folder: URL = HalleyCAdESHTTPDiagnostics.directory) -> Bool {
        do {
            let fm = FileManager.default
            try fm.createDirectory(at: folder, withIntermediateDirectories: true,
                                   attributes: [.posixPermissions: 0o700])
            let info = try folder.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            guard info.isDirectory == true, info.isSymbolicLink != true,
                  folder.standardizedFileURL.path == folder.resolvingSymlinksInPath().standardizedFileURL.path else { return false }
            try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
            let data = try JSONEncoder().encode(self)
            let url = folder.appendingPathComponent("response-\(UUID().uuidString).json")
            let fd = open(url.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, S_IRUSR | S_IWUSR)
            guard fd >= 0 else { return false }
            let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
            defer { try? handle.close() }
            try handle.write(contentsOf: data)
            return true
        } catch { return false }
    }
}
