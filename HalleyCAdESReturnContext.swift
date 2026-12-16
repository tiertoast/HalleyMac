import Foundation

// Restituzione singola CAdES. I due rami di arg8 seguono il codice Windows
// 0x0040AC71-0x0040ACA9 e 0x0040B3E4-0x0040B59B.
// Il ramo contenente "0" si abilita soltanto se i nomi sono rappresentabili
// senza ambiguità; non abilita di per sé un invio reale.
// Valori conservati in memoria; mai loggare il contesto.
struct HalleyCAdESReturnContext {
    let host: String
    let recordID: String
    let destination: String
    let filename: String
    let serverUsed: String?

    enum Failure: LocalizedError {
        case invalidSigningInstructions, missingDestination, unsupportedMode, unsafeDestination, unsupportedInvocation
        var errorDescription: String? {
            switch self {
            case .invalidSigningInstructions: return "Invio bloccato: formato dei campi essenziali della firma non valido."
            case .missingDestination: return "Invio bloccato: manca arg5 o arg8 nelle istruzioni firma."
            case .unsupportedMode: return "Invio bloccato: nomi della firma non rappresentabili con sicurezza in questa modalità."
            case .unsafeDestination: return "Invio bloccato: destinazione arg5 non verificabile nel tenant del PDF."
            case .unsupportedInvocation: return "Invio bloccato: contesto HTTPS o parametro ap non supportato."
            }
        }
    }

    // Il confronto Windows è bytewise/strcmp: limitiamo la nuova modalità ad
    // ASCII stampabile per evitare falsi confronti UTF-8 <-> codepage Windows.
    private static func safeComparableName(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.count <= 255 &&
        value.utf8.allSatisfy({ (0x20...0x7E).contains($0) }) &&
        !value.contains("/") && !value.contains("\\") &&
        !value.contains("\"") && !value.contains("..")
    }

    // Il parser della firma locale tollera campi opachi (arg2, arg9, argx) che
    // non appartengono al protocollo di ritorno. Il parser batch Windows piu'
    // restrittivo non deve bloccare una firma Signum gia' riuscita.
    // Estrarre soltanto i campi critici, una volta sola e prima dell'eventuale fdele.
    // listItem: firma di più file. arg1 è allora l'elenco .tmp e il documento
    // è la voce dell'elenco, già validata da HalleyLocalSignatureBatchInput.
    private static func essentialFields(_ raw: String, host: String, listItem: URL? = nil)
        throws -> (recordID: String, pdfURL: URL, arg5: String, arg8: String) {
        guard HalleyHostPolicy.accepts(host), !raw.isEmpty, raw.utf8.count <= 32 * 1024 else {
            throw Failure.invalidSigningInstructions
        }
        let fields = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: "&", omittingEmptySubsequences: false)
        var recordID: String?
        var source: String?
        var arg5: String?
        var arg8: String?
        var sawFirma = false
        for field in fields {
            guard let equal = field.firstIndex(of: "=") else { continue }
            let key = String(field[..<equal])
            let encoded = String(field[field.index(after: equal)...])
            if key == "funz" {
                guard let value = encoded.removingPercentEncoding else {
                    throw Failure.invalidSigningInstructions
                }
                if !sawFirma {
                    guard value == "firma", recordID != nil else {
                        throw Failure.invalidSigningInstructions
                    }
                    sawFirma = true
                } else {
                    // L'eventuale fdele appartiene al prossimo comando;
                    // non deve sovrascrivere arg5 e arg8 della firma.
                    guard value == "fdele" else { throw Failure.invalidSigningInstructions }
                    break
                }
                continue
            }
            guard key == "nrec" || (sawFirma && ["arg1", "arg5", "arg8"].contains(key)) else {
                continue  // valori opachi ignorati, mai stampati o eseguiti
            }
            guard let value = encoded.removingPercentEncoding,
                  value.utf8.count <= 8192,
                  !value.unicodeScalars.contains(where: {
                      $0.value < 0x20 || (0x7F...0x9F).contains($0.value)
                  }) else { throw Failure.invalidSigningInstructions }
            switch key {
            case "nrec":
                guard !sawFirma, recordID == nil else { throw Failure.invalidSigningInstructions }
                recordID = value
            case "arg1":
                guard source == nil else { throw Failure.invalidSigningInstructions }
                source = value
            case "arg5":
                guard arg5 == nil else { throw Failure.invalidSigningInstructions }
                arg5 = value
            case "arg8":
                guard arg8 == nil else { throw Failure.invalidSigningInstructions }
                arg8 = value
            default: break
            }
        }
        guard sawFirma, let recordID, (1...16).contains(recordID.utf8.count),
              recordID.utf8.allSatisfy({ (48...57).contains($0) }),
              let source, let component = URLComponents(string: source),
              component.scheme?.lowercased() == "https",
              component.host?.lowercased() == host.lowercased(), component.port == nil,
              component.user == nil, component.password == nil,
              component.query == nil, component.fragment == nil,
              component.path.hasPrefix("/halley/"),
              listItem == nil ? HalleySignatureSourceKind.of(component.path) != nil
                              : component.path.lowercased().hasSuffix(".tmp"),
              !component.path.contains(".."), !component.path.contains("\\"),
              !["%2e", "%2f", "%5c", "%25"].contains(where: {
                  component.percentEncodedPath.lowercased().contains($0)
              }),
              let argumentURL = component.url else { throw Failure.invalidSigningInstructions }
        let pdfURL: URL
        if let listItem {
            guard let item = URLComponents(url: listItem, resolvingAgainstBaseURL: false),
                  item.scheme?.lowercased() == "https", item.host?.lowercased() == host.lowercased(),
                  item.port == nil, item.query == nil, item.fragment == nil,
                  item.path.hasPrefix("/halley/"), !item.path.contains(".."),
                  HalleySignatureSourceKind.of(item.path) != nil else { throw Failure.invalidSigningInstructions }
            pdfURL = listItem
        } else {
            pdfURL = argumentURL
        }
        guard let arg5, !arg5.isEmpty, let arg8, !arg8.isEmpty else {
            throw Failure.missingDestination
        }
        return (recordID, pdfURL, arg5, arg8)
    }

    // Diagnostica SOLO strutturale: non contiene host, tenant, nrec, nomi o percorsi.
    // Da usare esclusivamente nella build che interrompe il flusso PRIMA del PIN.
    static func diagnosticCode(instructions: String, invocation: String) -> String {
        do {
            let origin = try HalleyInvocation.parse(invocation)
            let fields = try essentialFields(instructions, host: origin.host)
            let source = fields.pdfURL.path.split(separator: "/")
            guard source.count >= 4, source[0] == "halley", source[1] == "ht1" else {
                return "PDF_SHAPE_UNSUPPORTED"
            }

            let dest = fields.arg5
            let components = dest.split(separator: "/", omittingEmptySubsequences: true)
            let shape: String
            if dest.lowercased().hasPrefix("https://") { shape = "URL" }
            else if dest.hasPrefix("/halley/") { shape = "HALLEY" }
            else if dest.hasPrefix("/ht1/") { shape = "HT1" }
            else if dest.hasPrefix("/") { shape = "ABS_OTHER" }
            else if dest.contains("\\") { shape = "WIN_OR_REL" }
            else { shape = "REL_OTHER" }

            // Raggruppamenti fissi: non mostra il valore di alcun componente.
            let depth: String = components.count >= 5 ? "5PLUS" : String(components.count)
            let hasHT1 = components.contains("ht1")
            let hasEnvironment = components.contains(source[2])
            let ht1WithEnvironment = components.indices.contains { index in
                components[index] == "ht1" && index + 1 < components.count &&
                components[index + 1] == source[2]
            }
            let last = components.last.map(String.init) ?? ""
            let lowerLast = last.lowercased()
            let fileType: String
            if lowerLast.hasSuffix(".pdf.p7m") { fileType = "PDF_P7M" }
            else if lowerLast.hasSuffix(".p7m") { fileType = "P7M" }
            else if lowerLast.hasSuffix(".pdf") { fileType = "PDF" }
            else if lowerLast.hasSuffix(".rtf") { fileType = "RTF" }
            else if !last.contains(".") { fileType = "NO_EXT" }
            else { fileType = "OTHER_EXT" }
            let sourceBasenameMatch = last == fields.pdfURL.lastPathComponent
            let formValid = HalleySigningMultipartWriter.validDestination(dest)

            // Niente nomi, componenti, lunghezze esatte dei valori o hash reversibili.
            return [
                "ARG5=\(shape) VALID=\(formValid ? 1 : 0) DEPTH=\(depth)",
                "HT1=\(hasHT1 ? 1 : 0) ENV=\(hasEnvironment ? 1 : 0) HT1ENV=\(ht1WithEnvironment ? 1 : 0)",
                "EXT=\(fileType) NAME_EQ_PDF=\(sourceBasenameMatch ? 1 : 0) DIR=\(dest.hasSuffix("/") ? 1 : 0)",
                "PERCENT=\(dest.contains("%") ? 1 : 0) DOUBLE=\(dest.contains("//") ? 1 : 0) BACKSLASH=\(dest.contains("\\") ? 1 : 0)",
                "ARG8ZERO=\(fields.arg8.contains("0") ? 1 : 0)"
            ].joined(separator: "\n")
        } catch {
            return "PARSING_FAIL"
        }
    }

    // Diagnostica locale senza nomi o percorsi: confronta il nome creato da
    // Signum con il PDF sorgente e la destinazione effettiva del multipart.
    // Non firma, non accede al Portachiavi e non effettua richieste HTTP.
    static func destinationAuditCode(instructions: String, invocation: String,
                                     signedFilename: String) -> String {
        let shape = diagnosticCode(instructions: instructions, invocation: invocation)
        do {
            let origin = try HalleyInvocation.parse(invocation)
            let fields = try essentialFields(instructions, host: origin.host)
            let resolved = try resolve(instructions: instructions, invocation: invocation,
                                       signedFilename: signedFilename)
            let inputPDFP7MName = fields.pdfURL.lastPathComponent + ".p7m"
            let arg5Name = fields.arg5.split(separator: "/").last.map(String.init) ?? ""
            let targetName = resolved.destination.split(separator: "/").last.map(String.init) ?? ""
            func bit(_ value: Bool) -> String { value ? "1" : "0" }
            return shape + "\n" + [
                "NOME_SIGNUM_EQ_PDF_SORGENTE_P7M=\(bit(signedFilename == inputPDFP7MName))",
                "NOME_ARG5_EQ_NOME_SIGNUM=\(bit(arg5Name == signedFilename))",
                "NOME_ARG5_EQ_PDF_SORGENTE_P7M=\(bit(arg5Name == inputPDFP7MName))",
                "DESTINAZIONE_MODIFICATA=\(bit(resolved.destination != fields.arg5))",
                "NOME_DESTINAZIONE_EQ_PDF_SORGENTE_P7M=\(bit(targetName == inputPDFP7MName))"
            ].joined(separator: "\n")
        } catch {
            return shape + "\nMAPPING=NON_RISOLVIBILE"
        }
    }

    // Firma di più file: quale controllo di resolve rifiuta un documento.
    // Solo codici e sì/no, mai valori, nomi, host o percorsi.
    static func batchRejectionCode(instructions: String, invocation: String,
                                   signedFilename: String, listItem: URL) -> String {
        func bit(_ value: Bool) -> String { value ? "1" : "0" }
        guard let origin = try? HalleyInvocation.parse(invocation) else { return "INVOCAZIONE" }
        let fields: (recordID: String, pdfURL: URL, arg5: String, arg8: String)
        do { fields = try essentialFields(instructions, host: origin.host, listItem: listItem) }
        catch Failure.missingDestination { return "MANCA_ARG5_O_ARG8" }
        catch {
            let plain = (try? essentialFields(instructions, host: origin.host)) != nil
            return "CAMPI LISTITEM_OK=\(bit(HalleySignatureSourceKind.of(listItem.path) != nil)) SINGOLO_OK=\(bit(plain))"
        }
        let arg5 = fields.arg5
        let source = fields.pdfURL.path.split(separator: "/")
        let env = source.count >= 3 ? String(source[2]) : ""
        let slash = arg5.lastIndex(of: "/")
        let arg5Dir = slash.map { String(arg5[...$0]) } ?? ""
        let docDir = serverFolder(of: fields.pdfURL)
        var parts = [
            "NOME_OK=\(bit(HalleySigningMultipartWriter.validFilename(signedFilename)))",
            "PDF_SEGMENTI=\(source.count) PDF_HALLEY_HT1=\(bit(source.count >= 2 && source[0] == "halley" && source[1] == "ht1"))",
            "ARG5_FIDATO=\(bit(trustedServerPath(arg5, environment: env)))",
            "ARG5_VALIDO=\(bit(HalleySigningMultipartWriter.validDestination(arg5)))",
            "ARG5_PUNTO=\(bit(arg5.hasSuffix("."))) ARG5_BARRA=\(bit(arg5.hasSuffix("/"))) ARG8_ZERO=\(bit(fields.arg8.contains("0")))",
            "DEST_FIDATA=\(bit(trustedServerPath(arg5Dir + signedFilename, environment: env)))",
            "CARTELLA_UGUALE=\(bit(arg5Dir == docDir)) SENZA_MAIUSC=\(bit(arg5Dir.lowercased() == docDir.lowercased()))",
            "CARTELLE_SEGMENTI=\(arg5Dir.split(separator: "/").count)/\(docDir.split(separator: "/").count)"
        ]
        do {
            _ = try resolve(instructions: instructions, invocation: invocation,
                            signedFilename: signedFilename, listItem: listItem)
            parts.append("ESITO=OK")
        } catch let failure as Failure {
            parts.append("ESITO=\(failure)")
        } catch { parts.append("ESITO=ALTRO") }
        return parts.joined(separator: " ")
    }

    /// "/halley//ht1/ente/X.pdf" -> "/ht1/ente/"
    static func serverFolder(of url: URL) -> String {
        var path = url.path
        if path.hasPrefix("/halley/") { path = String(path.dropFirst("/halley".count)) }
        while path.hasPrefix("//") { path.removeFirst() }
        guard let slash = path.lastIndex(of: "/") else { return "" }
        return String(path[...slash])
    }

    // Il plugin Windows usa arg5 come percorso remoto fornito dal gestionale.
    // Non presupporre il prefisso /ht1/: il percorso della destinazione può
    // avere una radice diversa dal percorso HTTPS del PDF.
    // Vincolare comunque alla stessa componente ambiente, senza traversal.
    private static func trustedServerPath(_ path: String, environment: String) -> Bool {
        guard environment.range(of: "^[A-Za-z0-9_-]{1,32}$", options: .regularExpression) != nil,
              HalleySigningMultipartWriter.validDestination(path),
              !path.contains("%"), !path.contains("?"), !path.contains("#"),
              !path.contains(":") else { return false }
        let components = path.split(separator: "/", omittingEmptySubsequences: true)
        guard components.count >= 3, components.last.map(String.init) != environment else { return false }
        // Env compare una sola volta, come segmento intero di directory.
        return components.dropLast().filter({ String($0) == environment }).count == 1
    }

    static func resolve(instructions: String, invocation: String, signedFilename: String,
                        listItem: URL? = nil) throws -> Self {
        let origin = try HalleyInvocation.parse(invocation)
        let fields = try essentialFields(instructions, host: origin.host, listItem: listItem)
        let arg5 = fields.arg5
        let arg8 = fields.arg8
        guard HalleySigningMultipartWriter.validFilename(signedFilename),
              let slash = arg5.lastIndex(of: "/") else { throw Failure.unsafeDestination }
        let source = fields.pdfURL.path.split(separator: "/")
        guard source.count >= 4, source[0] == "halley", source[1] == "ht1",
              trustedServerPath(arg5, environment: String(source[2])) else {
            throw Failure.unsafeDestination
        }

        let destination: String
        if listItem != nil {
            // Più file: arg5 nomina un solo file (osservato sia "<nome>.pdf" sia
            // "<nome>." il 2026-12-16), ma la sua cartella coincide con quella di
            // ogni documento sul server. Ogni .p7m torna in quella cartella col
            // proprio nome, come nel ramo ordinario Windows; altrimenti nessun invio.
            guard !arg5.hasSuffix("/"), String(arg5[...slash]) == serverFolder(of: fields.pdfURL) else {
                throw Failure.unsafeDestination
            }
            destination = String(arg5[...slash]) + signedFilename
        } else if arg5.hasSuffix(".") {
            // Forma osservata su Halley Cloud per PDF e .p7m (2026-12-15):
            // arg5 = "/ht1/<ente>/FTPCnnnnnn." e il client aggiunge l'estensione
            // del file firmato. Il nome firmato deve iniziare proprio con quel
            // nome base, altrimenti la destinazione non e' verificabile.
            let stem = String(arg5[arg5.index(after: slash)...])
            guard stem.count > 1, signedFilename.hasPrefix(stem),
                  signedFilename.count > stem.count else { throw Failure.unsafeDestination }
            destination = String(arg5[...slash]) + signedFilename
        } else if arg8.contains("0") {
            // Windows: local_f88 è il basename+estensione di arg1 (URL d'ingresso),
            // local_650 è il basename+estensione del percorso prodotto dal firmatore
            // (prima colonna di OUTFIRMA.TXT). Qui l'artefatto è il file Signum.
            let expectedName = fields.pdfURL.lastPathComponent
            guard safeComparableName(expectedName),
                  safeComparableName(signedFilename) else { throw Failure.unsupportedMode }
            // DAT_006BF496 e' la stringa vuota nel binario originale, non
            // "generic" (etichetta automatica di Ghidra). Il caso di nome
            // originale vuoto non e' rappresentabile qui: viene rifiutato.
            guard !arg5.hasSuffix("/") else { throw Failure.unsupportedMode }
            if expectedName == signedFilename {
                destination = arg5
            } else {
                destination = String(arg5[...slash]) + signedFilename
            }
        } else {
            // Ramo ordinario precedente, invariato.
            guard !arg5.hasSuffix("/") else { throw Failure.unsafeDestination }
            destination = String(arg5[...slash]) + signedFilename
        }
        guard trustedServerPath(destination, environment: String(source[2])) else {
            throw Failure.unsafeDestination
        }
        let items = URLComponents(string: invocation)?.queryItems ?? []
        if let prot = items.first(where: { $0.name == "prot" })?.value,
           prot.lowercased() != "https" { throw Failure.unsupportedInvocation }
        let ap = items.first(where: { $0.name == "ap" })?.value
        if let ap {
            guard !ap.isEmpty, ap.utf8.count <= 256,
                  ap.utf8.allSatisfy({ (48...57).contains($0) || (65...90).contains($0) ||
                      (97...122).contains($0) || [45, 95, 46].contains($0) }) else {
                throw Failure.unsupportedInvocation
            }
        }
        return Self(host: origin.host, recordID: fields.recordID, destination: destination,
                    filename: signedFilename, serverUsed: ap)
    }
}
