import Foundation

// SOLO test locale CAdES: analizza i tre campi strettamente necessari
// e ignora gli argomenti opachi. Non interpreta fdele e NON invia POST.
// Non include PIN, valori, URL o contenuti in descrizioni diagnostiche.
enum HalleyLocalSignatureError: Error {
    case invalidHost, oversized, missingRecord, invalidRecord, invalidCommand
    case missingPDF, duplicateCritical, unsafePDF

    var code: String {
        switch self {
        case .invalidHost: return "HOST"
        case .oversized: return "SIZE"
        case .missingRecord: return "NREC_MISSING"
        case .invalidRecord: return "NREC_INVALID"
        case .invalidCommand: return "COMMAND"
        case .missingPDF: return "PDF_MISSING"
        case .duplicateCritical: return "DUPLICATE"
        case .unsafePDF: return "PDF_URL"
        }
    }
}

// Naming dinamico: usa il basename dell'URL PDF gia' validato da Halley.
// Non costruire nomi DOCB o altri identificativi tecnici: li fornisce il server.
enum HalleyCAdESSignedFilename {
    static func fromPDFURL(_ pdfURL: URL) -> String? {
        let sourceName = pdfURL.lastPathComponent
        guard sourceName.lowercased().hasSuffix(".pdf"),
              sourceName.utf8.count <= 250, sourceName.utf8.count > 4,
              !sourceName.hasPrefix("."), !sourceName.contains(".."),
              !sourceName.contains("/"), !sourceName.contains("\\"),
              !sourceName.contains("\""), !sourceName.contains(":"),
              sourceName.utf8.allSatisfy({ (0x20...0x7e).contains($0) }) else {
            return nil
        }
        return sourceName + ".p7m"
    }
}

struct HalleyLocalSignatureInput {
    // Necessario per correlare una futura firma al record Halley originale.
    // Non inserire recordID in log, alert o nomi file.
    let recordID: String
    let pdfURL: URL

    static func parse(_ raw: String, host: String) throws -> Self {
        guard acceptsTenant(host) else { throw HalleyLocalSignatureError.invalidHost }
        guard !raw.isEmpty, raw.utf8.count <= 32 * 1024 else {
            throw HalleyLocalSignatureError.oversized
        }
        let fields = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: "&", omittingEmptySubsequences: false)

        var record: String?
        var seenFirma = false
        var source: String?
        for field in fields {
            guard let separator = field.firstIndex(of: "=") else { continue }
            let key = String(field[..<separator])
            let rawValue = String(field[field.index(after: separator)...])
            // Solo i campi necessari sono decodificati. Tutti gli altri,
            // anche se contengono simboli speciali, non sono mai utilizzati.
            if key == "nrec" {
                guard !seenFirma, record == nil,
                      let value = rawValue.removingPercentEncoding else {
                    throw HalleyLocalSignatureError.duplicateCritical
                }
                record = value
            } else if key == "funz" {
                guard let value = rawValue.removingPercentEncoding else {
                    throw HalleyLocalSignatureError.invalidCommand
                }
                if !seenFirma {
                    guard value == "firma" else { throw HalleyLocalSignatureError.invalidCommand }
                    seenFirma = true
                } else {
                    // Seconda istruzione opzionale: non viene mai eseguita.
                    guard value == "fdele" else { throw HalleyLocalSignatureError.invalidCommand }
                    break
                }
            } else if key == "arg1" && seenFirma {
                guard source == nil else { throw HalleyLocalSignatureError.duplicateCritical }
                source = rawValue.removingPercentEncoding
                guard source != nil else { throw HalleyLocalSignatureError.unsafePDF }
            }
        }
        guard let record else { throw HalleyLocalSignatureError.missingRecord }
        guard (1...16).contains(record.utf8.count),
              record.utf8.allSatisfy({ (48...57).contains($0) }) else {
            throw HalleyLocalSignatureError.invalidRecord
        }
        guard seenFirma else { throw HalleyLocalSignatureError.invalidCommand }
        guard let source, !source.isEmpty else { throw HalleyLocalSignatureError.missingPDF }
        return Self(recordID: record, pdfURL: try safePDFURL(source, host: host))
    }

    private static func acceptsTenant(_ host: String) -> Bool {
        let parts = host.lowercased().split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[1] == "halleyas", parts[2] == "com" else { return false }
        return String(parts[0]).range(
            of: "^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$",
            options: .regularExpression) != nil
    }

    private static func safePDFURL(_ raw: String, host: String) throws -> URL {
        guard let c = URLComponents(string: raw),
              c.scheme?.lowercased() == "https",
              c.host?.lowercased() == host.lowercased(),
              c.port == nil, c.user == nil, c.password == nil,
              c.query == nil, c.fragment == nil,
              c.path.hasPrefix("/halley/"), c.path.lowercased().hasSuffix(".pdf"),
              !c.path.contains(".."), !c.path.contains("\\"),
              !c.percentEncodedPath.lowercased().contains("%2e"),
              !c.percentEncodedPath.lowercased().contains("%2f"),
              !c.percentEncodedPath.lowercased().contains("%5c"),
              !c.percentEncodedPath.lowercased().contains("%25"),
              !c.path.unicodeScalars.contains(where: { $0.value < 0x20 || $0.value == 0x7f }),
              let url = c.url else { throw HalleyLocalSignatureError.unsafePDF }
        return url
    }
}
