import Foundation

// Descrive la STRUTTURA di un file di istruzioni di firma rifiutato, per capire
// formati nuovi (per esempio la firma di più file) senza conservarne il contenuto.
// Dei valori restano solo misure e conteggi: lunghezza, cifre, separatori,
// estensioni, numero di URL e nomi dei parametri di query. Mai testo, PIN,
// indirizzi, nomi di file o numeri di record. Gli unici valori riportati per
// intero sono quelli di `funz` (nomi di funzione, non dati).
enum HalleyInstructionShape {
    static let folderName = "Istruzioni-firma"
    static let keptFiles = 20

    static func describe(_ raw: String, host: String, code: String, date: Date = Date()) -> String {
        let rows = raw.replacingOccurrences(of: "\r\n", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        var lines = [
            "Struttura delle istruzioni di firma (senza PIN, indirizzi, nomi di file o numeri)",
            "data: " + ISO8601DateFormatter().string(from: date),
            "esito: " + safeToken(code, limit: 24),
            "lunghezza totale: \(raw.utf8.count) byte, righe: \(rows.count)"
        ]
        for (rowIndex, row) in rows.enumerated() {
            let fields = row.split(separator: "&", omittingEmptySubsequences: false)
            lines.append("")
            lines.append("riga \(rowIndex + 1): \(row.isEmpty ? 0 : fields.count) campi")
            guard !row.isEmpty else { continue }
            for (index, field) in fields.enumerated() {
                guard let separator = field.firstIndex(of: "=") else {
                    lines.append("  \(index + 1). <campo senza «=»> " + shape(String(field), host: host))
                    continue
                }
                let key = String(field[..<separator])
                let rawValue = String(field[field.index(after: separator)...])
                let value = rawValue.removingPercentEncoding ?? rawValue
                let name = isSafeKey(key) ? key : "<chiave non standard, \(key.utf8.count) car.>"
                if key == "funz" {
                    lines.append("  \(index + 1). funz = " + safeToken(value, limit: 16))
                } else {
                    lines.append("  \(index + 1). \(name) = " + shape(value, host: host))
                }
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    // Con più file Halley indica in arg1 un .tmp sul portale invece del PDF
    // (osservato 2026-12-16, protocollo, due PDF). Restituisce quell'URL solo
    // se ha la stessa forma sicura dei documenti: https, host del portale,
    // sotto /halley/, nessuna query, nessun percorso relativo.
    static func listURL(in raw: String, host: String) -> URL? {
        for row in raw.split(whereSeparator: { $0 == "\n" || $0 == "\r" }) {
            let fields = row.split(separator: "&", omittingEmptySubsequences: false)
            guard fields.contains(where: { $0 == "funz=firma" }),
                  let arg1 = fields.first(where: { $0.hasPrefix("arg1=") }) else { continue }
            let value = String(arg1.dropFirst(5))
            guard let decoded = value.removingPercentEncoding,
                  let c = URLComponents(string: decoded),
                  c.scheme?.lowercased() == "https", c.host?.lowercased() == host.lowercased(),
                  c.port == nil, c.user == nil, c.password == nil, c.query == nil, c.fragment == nil,
                  c.path.hasPrefix("/halley/"), c.path.lowercased().hasSuffix(".tmp"),
                  !c.path.contains(".."), !c.path.contains("\\"),
                  !c.percentEncodedPath.contains("%") else { return nil }
            return c.url
        }
        return nil
    }

    // Struttura del file elenco: una riga per riga, solo misure e nomi di chiave.
    static func describeList(_ data: Data, host: String) -> String {
        let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1252) ?? ""
        let rows = text.replacingOccurrences(of: "\r\n", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false)
        var lines = ["", "file elenco in arg1 (.tmp): \(data.count) byte, righe: \(rows.count)" +
                     (text.isEmpty && !data.isEmpty ? ", non è testo" : "")]
        for (index, row) in rows.prefix(200).enumerated() {
            let line = String(row)
            if let eq = line.firstIndex(of: "="), isSafeKey(String(line[..<eq])) {
                let value = String(line[line.index(after: eq)...])
                lines.append("  \(index + 1). \(line[..<eq]) = " + shape(value.removingPercentEncoding ?? value, host: host))
            } else {
                lines.append("  \(index + 1). " + shape(line, host: host))
            }
        }
        if rows.count > 200 { lines.append("  … altre \(rows.count - 200) righe") }
        return lines.joined(separator: "\n") + "\n"
    }

    // Salva la descrizione nella cartella dei registri, leggibile solo dall'utente.
    // Conserva le ultime `keptFiles` descrizioni.
    @discardableResult
    static func save(_ text: String, logsFolder: URL? = nil, date: Date = Date()) -> URL? {
        let fm = FileManager.default
        let base = logsFolder ?? fm.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/HalleyMac", isDirectory: true)
        let folder = base.appendingPathComponent(folderName, isDirectory: true)
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true,
                                   attributes: [.posixPermissions: 0o700])
            let stamp = DateFormatter()
            stamp.locale = Locale(identifier: "en_US_POSIX")
            stamp.dateFormat = "yyyyMMdd-HHmmss-SSS"
            let file = folder.appendingPathComponent("struttura-\(stamp.string(from: date)).txt")
            guard fm.createFile(atPath: file.path, contents: Data(text.utf8),
                                attributes: [.posixPermissions: 0o600]) else { return nil }
            let old = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            let mine = old.filter { $0.lastPathComponent.hasPrefix("struttura-") }
                .sorted { $0.lastPathComponent > $1.lastPathComponent }
            for extra in mine.dropFirst(keptFiles) { try? fm.removeItem(at: extra) }
            return file
        } catch {
            return nil
        }
    }

    static func shape(_ value: String, host: String) -> String {
        if value.isEmpty { return "vuoto" }
        var parts: [String] = []
        let length = value.count
        if value.allSatisfy({ $0.isASCII && $0.isNumber }) {
            return "numero di \(length) cifre"
        }
        parts.append("testo di \(length) car.")
        let urls = urlShapes(value, host: host)
        if !urls.isEmpty { parts.append("URL: " + urls.joined(separator: "; ")) }
        let extensions = extensionCounts(value)
        if !extensions.isEmpty { parts.append("estensioni: " + extensions) }
        let separators = separatorCounts(value)
        if !separators.isEmpty { parts.append("separatori: " + separators) }
        if value.lowercased().hasPrefix("firma_digitale.exe") {
            parts.append("riga di comando firma_digitale.exe, \(commandTokenCount(value)) elementi")
        }
        return parts.joined(separator: " · ")
    }

    private static func urlShapes(_ value: String, host: String) -> [String] {
        let pattern = "https?://[^\\s\"'|;,<>]+"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
        let ns = value as NSString
        return regex.matches(in: value, range: NSRange(location: 0, length: ns.length)).prefix(50).map { match in
            let text = ns.substring(with: match.range)
            guard let c = URLComponents(string: text) else { return "non analizzabile" }
            let hostKind = c.host?.lowercased() == host.lowercased() ? "host del portale" : "altro host"
            let segments = c.path.split(separator: "/").count
            let ext = (c.path as NSString).pathExtension.lowercased()
            var out = "\(c.scheme ?? "?"), \(hostKind), \(segments) segmenti"
            if isSafeExtension(ext) { out += ", file .\(ext)" }
            if c.path.hasPrefix("/halley/") { out += ", sotto /halley/" }
            if let items = c.queryItems, !items.isEmpty {
                out += ", query: " + items.map { isSafeKey($0.name) ? $0.name : "<chiave>" }.joined(separator: ",")
            }
            if c.fragment != nil { out += ", con frammento" }
            return out
        }
    }

    private static func extensionCounts(_ value: String) -> String {
        let known = ["pdf", "p7m", "zip", "tmp", "txt", "xml", "rtf", "doc", "docx", "html", "p7s", "tsd"]
        let lower = value.lowercased()
        return known.compactMap { ext -> String? in
            let n = lower.components(separatedBy: "." + ext).count - 1
            return n > 0 ? ".\(ext)×\(n)" : nil
        }.joined(separator: " ")
    }

    private static func separatorCounts(_ value: String) -> String {
        let names: [(Character, String)] = [(";", "«;»"), ("|", "«|»"), (",", "«,»"), (" ", "spazio"),
                                            ("\n", "a capo"), ("\t", "tab"), ("*", "«*»"), ("#", "«#»"),
                                            ("§", "«§»"), ("~", "«~»"), ("^", "«^»"), ("\"", "virgolette")]
        return names.compactMap { (char, name) -> String? in
            let n = value.filter { $0 == char }.count
            return n > 0 ? "\(name)×\(n)" : nil
        }.joined(separator: " ")
    }

    private static func commandTokenCount(_ command: String) -> Int {
        var count = 0, quoted = false, started = false
        for character in command {
            if character == "\"" { quoted.toggle(); started = true }
            else if character == " " && !quoted { if started { count += 1 }; started = false }
            else { started = true }
        }
        return count + (started ? 1 : 0)
    }

    private static func isSafeKey(_ key: String) -> Bool {
        key.range(of: "^[A-Za-z][A-Za-z0-9_]{0,15}$", options: .regularExpression) != nil
    }

    private static func isSafeExtension(_ ext: String) -> Bool {
        ext.range(of: "^[a-z0-9]{1,5}$", options: .regularExpression) != nil
    }

    // Nomi di funzione e codici: solo lettere/cifre brevi, altrimenti una misura.
    private static func safeToken(_ value: String, limit: Int) -> String {
        value.range(of: "^[A-Za-z][A-Za-z0-9_]{0,\(limit - 1)}$", options: .regularExpression) != nil
            ? value : "<valore non standard, \(value.count) car.>"
    }
}
