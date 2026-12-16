import Foundation

// Descrive la STRUTTURA di un file di istruzioni di firma rifiutato, per capire
// formati nuovi (per esempio la firma di più file) senza conservarne il contenuto.
// Dei valori restano solo misure e conteggi: lunghezza, cifre, separatori,
// estensioni, numero di URL. Mai testo, PIN, indirizzi, nomi di file o numeri
// di record. Nomi di chiave, funzioni ed estensioni compaiono per intero SOLO
// se sono in una lista chiusa di nomi noti di Halley; ogni altro nome diventa
// una misura (per esempio «<chiave non nota, 5 car.>»), perché potrebbe
// contenere un cognome, un numero di protocollo o un token.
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
                let name = isKnownKey(key) ? key : "<chiave non nota, \(key.count) car.>"
                if key == "funz" {
                    lines.append("  \(index + 1). funz = " + knownFunction(value))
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
        for row in raw.split(whereSeparator: { $0.isNewline }) {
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
            if let eq = line.firstIndex(of: "="), isKnownKey(String(line[..<eq])) {
                let value = String(line[line.index(after: eq)...])
                lines.append("  \(index + 1). \(line[..<eq]) = " + shape(value.removingPercentEncoding ?? value, host: host))
            } else {
                lines.append("  \(index + 1). " + shape(line, host: host))
            }
        }
        if rows.count > 200 { lines.append("  … altre \(rows.count - 200) righe") }
        return lines.joined(separator: "\n") + "\n"
    }

    // Confronti sì/no fra arg5 (destinazione) e l'elenco, più arg7/arg8 se sono
    // una sola cifra. Servono a capire dove Halley vuole i file firmati.
    static func describeRelations(instructions: String, list: Data) -> String {
        var fields: [String: String] = [:]
        for row in instructions.split(whereSeparator: { $0.isNewline }) {
            let parts = row.split(separator: "&", omittingEmptySubsequences: false)
            guard parts.contains(where: { $0 == "funz=firma" }) else { continue }
            for part in parts {
                guard let eq = part.firstIndex(of: "=") else { continue }
                let key = String(part[..<eq]), value = String(part[part.index(after: eq)...])
                fields[key] = value.removingPercentEncoding ?? value
            }
            break
        }
        let text = String(data: list, encoding: .utf8) ?? String(data: list, encoding: .windowsCP1252) ?? ""
        let paths = text.split(whereSeparator: { $0.isNewline })
            .compactMap { URLComponents(string: String($0))?.path }
        let names = paths.map { ($0 as NSString).lastPathComponent }
        // "/halley//ht1/ente/X.pdf" -> "/ht1/ente/"
        func serverDir(_ path: String) -> String {
            var p = path
            if p.hasPrefix("/halley/") { p = String(p.dropFirst("/halley".count)) }
            while p.hasPrefix("//") { p.removeFirst() }
            return String(p[...(p.lastIndex(of: "/") ?? p.startIndex)])
        }
        let arg5 = fields["arg5"] ?? ""
        let arg5Name = (arg5 as NSString).lastPathComponent
        let arg5Dir = arg5.lastIndex(of: "/").map { String(arg5[...$0]) } ?? ""
        func yes(_ b: Bool) -> String { b ? "sì" : "no" }
        func digit(_ key: String) -> String {
            let v = fields[key] ?? ""
            return v.range(of: "^[0-9]$", options: .regularExpression) != nil ? v : "<\(v.count) car.>"
        }
        // Quinto elemento della riga di comando: il file da firmare.
        let tokens = commandTokens(fields["arg2"] ?? "")
        let arg2Tmp = tokens.count > 4 ? (tokens[4].split(separator: "\\").last.map(String.init) ?? "") : ""
        let arg1Name = URLComponents(string: fields["arg1"] ?? "").map { ($0.path as NSString).lastPathComponent } ?? ""
        var lines = ["", "confronti:"]
        lines.append("  arg7 = \(digit("arg7")), arg8 = \(digit("arg8"))")
        lines.append("  arg5 termina con «.»: \(yes(arg5.hasSuffix(".")))")
        lines.append("  arg5 inizia con /ht1/: \(yes(arg5.hasPrefix("/ht1/")))")
        for (i, name) in names.enumerated() {
            lines.append("  nome arg5 = nome documento \(i + 1): \(yes(arg5Name == name)) · = documento \(i + 1)+.p7m: \(yes(arg5Name == name + ".p7m"))")
            lines.append("  cartella arg5 = cartella documento \(i + 1) sul server: \(yes(arg5Dir == serverDir(paths[i])))")
        }
        lines.append("  nome arg5 = nome dell'elenco .tmp: \(yes(!arg1Name.isEmpty && arg5Name == arg1Name))")
        lines.append("  nome base arg5 = nome base elenco .tmp: \(yes(!arg1Name.isEmpty && (arg5Name as NSString).deletingPathExtension == (arg1Name as NSString).deletingPathExtension))")
        lines.append("  file in arg2 = elenco di arg1: \(yes(!arg1Name.isEmpty && arg2Tmp.lowercased() == arg1Name.lowercased()))")
        lines.append("  nomi dei documenti tutti diversi: \(yes(Set(names).count == names.count))")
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
            if knownExtensions.contains(ext) { out += ", file .\(ext)" }
            if c.path.hasPrefix("/halley/") { out += ", sotto /halley/" }
            if let items = c.queryItems, !items.isEmpty {
                out += ", query: " + items.map { isKnownKey($0.name) ? $0.name : "<chiave>" }.joined(separator: ",")
            }
            if c.fragment != nil { out += ", con frammento" }
            return out
        }
    }

    private static func extensionCounts(_ value: String) -> String {
        let lower = value.lowercased()
        return knownExtensions.compactMap { ext -> String? in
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

    private static func commandTokenCount(_ command: String) -> Int { commandTokens(command).count }

    private static func commandTokens(_ command: String) -> [String] {
        var tokens: [String] = [], current = "", quoted = false, started = false
        for character in command {
            if character == "\"" { quoted.toggle(); started = true }
            else if character == " " && !quoted {
                if started { tokens.append(current) }
                current = ""; started = false
            } else { current.append(character); started = true }
        }
        if started { tokens.append(current) }
        return tokens
    }

    // Liste chiuse: chiavi, funzioni ed estensioni viste nelle istruzioni Halley
    // (Word, firma singola e di più file). Un nome nuovo compare come misura.
    static let knownKeys: Set<String> = ["nrec", "funz", "argx", "fileistr", "prot", "ap", "vhp2",
                                         "tipofunz", "nomezip", "ver_plugin"]
    static let knownFunctions: Set<String> = ["firma", "fdele", "blobu", "esegui", "all_exec",
                                              "lanciaexe", "shell", "PIN"]
    static let knownExtensions = ["pdf", "p7m", "zip", "tmp", "txt", "xml", "rtf", "doc", "docx",
                                  "html", "htm", "p7s", "tsd", "hbl"]

    static func isKnownKey(_ key: String) -> Bool {
        knownKeys.contains(key) || key.range(of: "^arg[0-9]{1,2}$", options: .regularExpression) != nil
    }

    static func knownFunction(_ value: String) -> String {
        knownFunctions.contains(value) ? value : "<funzione non nota, \(value.count) car.>"
    }

    // Nomi di funzione e codici: solo lettere/cifre brevi, altrimenti una misura.
    private static func safeToken(_ value: String, limit: Int) -> String {
        value.range(of: "^[A-Za-z][A-Za-z0-9_]{0,\(limit - 1)}$", options: .regularExpression) != nil
            ? value : "<valore non standard, \(value.count) car.>"
    }
}
