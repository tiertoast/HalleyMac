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

// Tipo di documento richiesto da Halley con funz=firma.
// - pdf: nuova busta CAdES attached (x.pdf -> x.pdf.p7m).
// - signedEnvelope: .p7m gia' firmato; Signum aggiunge una firma parallela
//   (cofirma) nella stessa busta e il nome resta invariato (x.p7m -> x.p7m).
enum HalleySignatureSourceKind: Equatable {
    case pdf, signedEnvelope

    static func of(_ name: String) -> Self? {
        let lower = name.lowercased()
        if lower.hasSuffix(".pdf") { return .pdf }
        if lower.hasSuffix(".p7m") { return .signedEnvelope }
        return nil
    }
}

// Naming dinamico: usa il basename dell'URL gia' validato da Halley.
// Non costruire nomi DOCB o altri identificativi tecnici: li fornisce il server.
enum HalleyCAdESSignedFilename {
    // La copia del .p7m originale vive in questa sottocartella, cosi' il file
    // cofirmato puo' avere lo stesso nome senza sovrascrivere l'ingresso.
    static let originalFolder = "Originale"

    static func fromPDFURL(_ pdfURL: URL) -> String? {
        guard HalleySignatureSourceKind.of(pdfURL.lastPathComponent) == .pdf else { return nil }
        return fromSourceURL(pdfURL)
    }

    static func fromSourceURL(_ sourceURL: URL) -> String? {
        let sourceName = sourceURL.lastPathComponent
        guard let kind = HalleySignatureSourceKind.of(sourceName),
              sourceName.utf8.count <= 250, sourceName.utf8.count > 4,
              !sourceName.hasPrefix("."), !sourceName.contains(".."),
              !sourceName.contains("/"), !sourceName.contains("\\"),
              !sourceName.contains("\""), !sourceName.contains(":"),
              sourceName.utf8.allSatisfy({ (0x20...0x7e).contains($0) }) else {
            return nil
        }
        return kind == .pdf ? sourceName + ".p7m" : sourceName
    }

    // Percorso locale del documento d'ingresso, dato il file firmato.
    static func originalURL(forSigned signed: URL) -> URL? {
        let name = signed.lastPathComponent
        let folder = signed.deletingLastPathComponent()
        let lower = name.lowercased()
        if lower.hasSuffix(".pdf.p7m") {
            let pdf = signed.deletingPathExtension()
            if FileManager.default.fileExists(atPath: pdf.path) { return pdf }
        }
        guard lower.hasSuffix(".p7m") else { return nil }
        let envelope = folder.appendingPathComponent(originalFolder, isDirectory: true)
            .appendingPathComponent(name)
        return FileManager.default.fileExists(atPath: envelope.path) ? envelope : nil
    }
}

struct HalleyLocalSignatureInput: CustomStringConvertible, CustomDebugStringConvertible {
    // Nessun campo in chiaro se la struttura finisce in un log o in un dump.
    var description: String { "HalleyLocalSignatureInput(\(kind), pin: \(halleyPIN == nil ? "assente" : "<oscurato>"))" }
    var debugDescription: String { description }
    // Necessario per correlare una futura firma al record Halley originale.
    // Non inserire recordID in log, alert o nomi file.
    let recordID: String
    let sourceURL: URL
    let kind: HalleySignatureSourceKind
    // PIN digitato dall'utente in Halley dopo «Firma», riportato da Halley in
    // arg2 (riga di comando di firma_digitale.exe su Windows). nil se assente o
    // non riconoscibile: in quel caso il PIN si inserisce in HalleyMac.
    // Mai in log, alert, nomi file o descrizioni.
    let halleyPIN: String?
    var pdfURL: URL { sourceURL } // compatibilita' con il percorso PDF esistente

    static func parse(_ raw: String, host: String) throws -> Self {
        let fields = try scan(raw, host: host)
        let url = try safeSourceURL(fields.source, host: host)
        guard let kind = HalleySignatureSourceKind.of(url.lastPathComponent) else {
            throw HalleyLocalSignatureError.unsafePDF
        }
        return Self(recordID: fields.record, sourceURL: url, kind: kind,
                    halleyPIN: fields.command.flatMap { pinFromWindowsCommand($0, sourceName: url.lastPathComponent) })
    }

    // Campi critici del comando funz=firma: nrec, arg1 (decodificato) e arg2 grezzo.
    // Comune alla firma singola e a quella di più file.
    static func scan(_ raw: String, host: String) throws -> (record: String, source: String, command: String?) {
        guard acceptsTenant(host) else { throw HalleyLocalSignatureError.invalidHost }
        guard !raw.isEmpty, raw.utf8.count <= 32 * 1024 else {
            throw HalleyLocalSignatureError.oversized
        }
        let fields = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: "&", omittingEmptySubsequences: false)

        var record: String?
        var seenFirma = false
        var source: String?
        var command: String?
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
            } else if key == "arg2" && seenFirma && command == nil {
                command = rawValue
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
        return (record, source, command)
    }

    private static func acceptsTenant(_ host: String) -> Bool {
        let parts = host.lowercased().split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[1] == "halleyas", parts[2] == "com" else { return false }
        return String(parts[0]).range(
            of: "^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$",
            options: .regularExpression) != nil
    }

    // arg2 osservato su Halley Cloud (2026-12-15):
    //   firma_digitale.exe 4 "bit4ipki.dll" "0" "C:\h\tmp\<file>" "<PIN>" "c:\h\tmp" "" "" "c:\h\tmp\outfirma.txt"
    // Il PIN e' accettato solo se la riga ha esattamente questa forma e il file
    // indicato e' proprio quello di arg1: cosi' non si scambia un altro campo per il PIN.
    static func pinFromWindowsCommand(_ command: String, sourceName: String) -> String? {
        guard command.utf8.count <= 4096 else { return nil }
        var tokens: [String] = [], current = "", quoted = false, started = false
        for character in command {
            if character == "\"" { quoted.toggle(); started = true }
            else if character == " " && !quoted {
                if started { tokens.append(current) }
                current = ""; started = false
            } else { current.append(character); started = true }
        }
        guard !quoted else { return nil }
        if started { tokens.append(current) }
        guard tokens.count == 10, tokens[0].lowercased() == "firma_digitale.exe",
              let file = tokens[4].split(separator: "\\").last,
              file.lowercased() == sourceName.lowercased() else { return nil }
        let pin = tokens[5]
        guard (4...16).contains(pin.utf8.count),
              pin.utf8.allSatisfy({ (0x21...0x7e).contains($0) && $0 != 0x25 && $0 != 0x22 }) else { return nil }
        return pin
    }

    // PDF da firmare oppure .p7m gia' firmato da cofirmare: nessun altro tipo.
    static func safeSourceURL(_ raw: String, host: String) throws -> URL {
        guard let c = URLComponents(string: raw),
              c.scheme?.lowercased() == "https",
              c.host?.lowercased() == host.lowercased(),
              c.port == nil, c.user == nil, c.password == nil,
              c.query == nil, c.fragment == nil,
              c.path.hasPrefix("/halley/"), HalleySignatureSourceKind.of(c.path) != nil,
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
