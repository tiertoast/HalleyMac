import Foundation

// Parsing e costruzione dei messaggi Halley, senza dipendenze di rete.
enum HalleyParseError: LocalizedError {
    case malformedURI, invalidScheme, untrustedHost, unsupportedCommand
    case missingParameter(String), duplicateParameter(String), invalidInstruction(String), invalidRecordID

    var errorDescription: String? {
        switch self {
        case .malformedURI: return "URL Halley non valido."
        case .invalidScheme: return "L'indirizzo non usa il protocollo halley://."
        case .untrustedHost: return "Host non autorizzato."
        case .unsupportedCommand: return "Comando Halley non supportato da HalleyMac."
        case .missingParameter(let key): return "Parametro mancante: \(key)."
        case .duplicateParameter(let key): return "Parametro ripetuto: \(key)."
        case .invalidInstruction(let reason): return "Istruzioni non valide: \(reason)."
        case .invalidRecordID: return "Numero di operazione nrec non valido."
        }
    }
}

struct HalleyInvocation {
    let host: String
    let instructionsURL: URL

    static func parse(_ raw: String) throws -> HalleyInvocation {
        guard let c = URLComponents(string: raw), let scheme = c.scheme else {
            throw HalleyParseError.malformedURI
        }
        guard scheme.lowercased() == "halley" else { throw HalleyParseError.invalidScheme }
        guard let host = c.host?.lowercased(), HalleyHostPolicy.accepts(host), c.port == nil,
              c.path == "/HPlugin_2", c.user == nil, c.password == nil else {
            throw HalleyParseError.untrustedHost
        }
        let params = try uniqueQueryItems(c.queryItems ?? [])
        // Word continua a utilizzare `esegui`; la firma integrata Halley
        // invoca lo stesso plugin con `all_exec` (osservato nell'HAR Windows).
        // Ogni altro comando resta vietato.
        guard let operation = params["tipofunz"],
              operation == "esegui" || operation == "all_exec" else {
            throw HalleyParseError.unsupportedCommand
        }
        guard let textURL = params["fileistr"] else { throw HalleyParseError.missingParameter("fileistr") }
        let u = try validatedRemoteURL(textURL, host: host, suffix: ".tmp")
        return HalleyInvocation(host: host, instructionsURL: u)
    }
}

struct HalleyInstruction {
    let host: String
    let recordID: String
    let documentURL: URL
    let destinationPath: String

    static func parse(_ text: String, host: String) throws -> HalleyInstruction {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count < 8192,
              let c = URLComponents(string: "https://placeholder.invalid/?" + trimmed) else {
            throw HalleyParseError.invalidInstruction("formato sconosciuto")
        }
        let params = try uniqueQueryItems(c.queryItems ?? [])
        guard params["funz"] == "blobu" else { throw HalleyParseError.unsupportedCommand }
        guard let nrec = params["nrec"] else { throw HalleyParseError.missingParameter("nrec") }
        guard !nrec.isEmpty, nrec.utf8.count <= 16,
              nrec.utf8.allSatisfy({ $0 >= 48 && $0 <= 57 }) else {
            throw HalleyParseError.invalidRecordID
        }
        guard let source = params["arg1"] else { throw HalleyParseError.missingParameter("arg1") }
        guard let dest = params["arg2"] else { throw HalleyParseError.missingParameter("arg2") }
        let url = try validatedRemoteURL(source, host: host, suffix: ".rtf")
        // Il tenant di archiviazione si ricava dal percorso del documento,
        // non dal nome del Comune e non da una configurazione hardcoded.
        let segments = url.path.split(separator: "/").map(String.init)
        guard segments.count >= 4, segments[0] == "halley",
              segments[1] == "ht1",
              segments[2].range(of: "^[A-Za-z0-9_-]{1,32}$",
                                options: .regularExpression) != nil,
              dest.hasPrefix("/ht1/\(segments[2])/"),
              dest.lowercased().hasSuffix(".rtf"),
              !dest.contains(".."), !dest.contains("\\"), !dest.contains("?"), !dest.contains("#") else {
            throw HalleyParseError.invalidInstruction("destinazione non ammessa")
        }
        return HalleyInstruction(host: host, recordID: nrec, documentURL: url, destinationPath: dest)
    }
}

private func uniqueQueryItems(_ items: [URLQueryItem]) throws -> [String: String] {
    var d: [String: String] = [:]
    for item in items {
        if d[item.name] != nil { throw HalleyParseError.duplicateParameter(item.name) }
        d[item.name] = item.value ?? ""
    }
    return d
}

enum HalleyHostPolicy {
    static func accepts(_ host: String) -> Bool {
        let parts = host.lowercased().split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[1] == "halleyas", parts[2] == "com" else { return false }
        return String(parts[0]).range(
            of: "^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$",
            options: .regularExpression
        ) != nil
    }
}

private func validatedRemoteURL(_ raw: String, host: String, suffix: String) throws -> URL {
    guard let c = URLComponents(string: raw), c.scheme?.lowercased() == "https",
          HalleyHostPolicy.accepts(host), c.host?.lowercased() == host,
          c.port == nil, c.user == nil,
          c.password == nil, c.query == nil, c.fragment == nil,
          c.path.lowercased().hasSuffix(suffix), c.path.hasPrefix("/halley/") || c.path.hasPrefix("/halley//"),
          !c.path.contains(".."), !c.path.contains("\\"),
          let url = c.url else { throw HalleyParseError.untrustedHost }
    return url
}

// Prima comunicazione osservata nel plugin Windows (Fase A).
// Non contiene cookie né credenziali; la form e' generata solo da nrec validato.
struct HalleyStartMessage {
    let recordID: String
    static let versionMarker = "versione corretta"
    static let endpointPath = "/HH0:HHSHBROW.HBL"

    // Il confine multipart e' volutamente generato dall'app a ogni richiesta.
    func body(boundary: String) -> Data {
        let parts = [
            ("nrec", recordID),
            ("ver_plugin", Self.versionMarker)
        ]
        var buffer = ""
        for (name, value) in parts {
            buffer += "--\(boundary)\r\n"
            buffer += "Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n"
            buffer += "\(value)\r\n"
        }
        buffer += "--\(boundary)--\r\n"
        return Data(buffer.utf8)
    }

    static func acknowledges(_ response: Data) -> Bool {
        guard let text = String(data: response, encoding: .utf8) else { return false }
        return text.trimmingCharacters(in: .whitespacesAndNewlines) == "OK"
    }

    /// La POST di avvio, uguale per Word e firma. nil se l'host non è un ente
    /// Halley accettato o se nrec non è un numero: in quel caso non parte nulla.
    func request(host: String, boundary: String) -> URLRequest? {
        guard HalleyHostPolicy.accepts(host), !recordID.isEmpty, recordID.utf8.count <= 16,
              recordID.utf8.allSatisfy({ $0 >= 48 && $0 <= 57 }),
              let endpoint = URL(string: "https://" + host + Self.endpointPath) else { return nil }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        request.httpBody = body(boundary: boundary)
        return request
    }
}


// Fase B: upload osservato nel plugin Windows originale.
// Stesso endpoint dell'avvio, con multipart: nrec + file (application/rtf).
// Il nome nel campo filename è un nome locale tecnico; non è arg2.
struct HalleyUploadMessage {
    let recordID: String
    static let maximumDocumentSize = 25 * 1024 * 1024
    static let fieldName = "file"
    static let contentType = "application/rtf"

    func body(boundary: String, filename: String, contents: Data) throws -> Data {
        guard !recordID.isEmpty, recordID.utf8.count <= 16,
              recordID.utf8.allSatisfy({ $0 >= 48 && $0 <= 57 }) else {
            throw HalleyParseError.invalidRecordID
        }
        guard filename.range(of: "^[A-Za-z0-9_-]{1,60}\\.[Rr][Tt][Ff]$", options: .regularExpression) != nil else {
            throw HalleyParseError.invalidInstruction("nome del file non valido")
        }
        guard !contents.isEmpty, contents.count <= Self.maximumDocumentSize,
              contents.prefix(64).range(of: Data("{\\rtf".utf8)) != nil else {
            throw HalleyParseError.invalidInstruction("file RTF non valido o troppo grande")
        }
        // Parti separate per semplificare il type-check Swift.
        let headerParts: [String] = [
            "--\(boundary)\r\n",
            "Content-Disposition: form-data; name=\"nrec\"\r\n\r\n",
            "\(recordID)\r\n",
            "--\(boundary)\r\n",
            "Content-Disposition: form-data; name=\"file\"; filename=\"\(filename)\"\r\n",
            "Content-Type: application/rtf\r\n\r\n"
        ]
        var body = Data()
        for part in headerParts {
            body.append(contentsOf: part.utf8)
        }
        body.append(contents) // Allegato binario: nessuna conversione UTF-8 dell'RTF.
        body.append(contentsOf: "\r\n--\(boundary)--\r\n".utf8)
        return body
    }
}

// Un errore di conversione (-1700) o timeout (-1712) puo essere
// temporaneo durante il salvataggio o la chiusura di piu documenti Word.
// Il controller non deve MAI interpretarlo come CLOSED.
// Dopo alcuni tentativi falliti propone il recupero manuale.
enum WordMonitorRetryPolicy {
    static let maximumTransientRetries = 4

    static func shouldRetry(code: Int, consecutiveFailures: Int) -> Bool {
        guard code == -1700 || code == -1712 else { return false }
        return consecutiveFailures > 0 && consecutiveFailures <= maximumTransientRetries
    }
}

// Stato puro del rilevamento di chiusura, testabile senza Word/macOS.
enum WordDocumentState { case open, closed }

struct DocumentCloseTracker {
    private(set) var observedOpen = false
    private var lastClosedSnapshot: Data?
    private var stableClosedPolls = 0

    mutating func observeOpen() {
        observedOpen = true
        stableClosedPolls = 0
        lastClosedSnapshot = nil
    }

    // Ritorna true dopo due osservazioni successive della chiusura con byte identici.
    // Valido anche se i byte sono uguali al documento originale scaricato.
    // Non può diventare true se l'apertura del documento specifico non è mai stata vista.
    mutating func observeClosedFile(contents: Data) -> Bool {
        guard observedOpen else { return false }
        if let last = lastClosedSnapshot, last == contents {
            stableClosedPolls += 1
        } else {
            lastClosedSnapshot = contents
            stableClosedPolls = 1
        }
        return stableClosedPolls >= 2
    }
}
