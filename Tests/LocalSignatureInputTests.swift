import Foundation

@main struct LocalSignatureInputTests {
    static func main() throws {
        let host = "comuneprova.halleyas.com"
        let pdf = "https://\(host)/halley//ht1/abc/INPUT.PDF"
        let message = "nrec=1234&funz=firma&arg1=\(pdf)&arg2=TESTO%INUSUALE=CON%TOKENS\r\necc&arg9=https://another.invalid/unused.zip&argx=ignored&funz=fdele&arg1=C:%5Ctemp%5Coutfirma.txt"
        let local = try HalleyLocalSignatureInput.parse(message, host: host)
        assert(local.recordID == "1234")
        assert(local.pdfURL.host == host)
        assert(local.pdfURL.pathExtension.lowercased() == "pdf")
        let encoded = message.replacingOccurrences(of: pdf, with: pdf.addingPercentEncoding(withAllowedCharacters: .alphanumerics)!)
        let parsedEncoded = try HalleyLocalSignatureInput.parse(encoded, host: host)
        assert(parsedEncoded.pdfURL == local.pdfURL)
        assert(parsedEncoded.recordID == local.recordID)

        func rejects(_ label: String, _ text: String, host checkHost: String = host) {
            do {
                _ = try HalleyLocalSignatureInput.parse(text, host: checkHost)
                fatalError("Accettato caso non valido: \(label)")
            } catch is HalleyLocalSignatureError {
                // Errore strutturato atteso; non stampare i parametri originali.
            } catch {
                fatalError("Tipo errore inatteso per \(label)")
            }
        }
        rejects("host esterno", message, host: "bad.example")
        rejects("https esterno", message.replacingOccurrences(of: pdf, with: "https://bad.example/halley/ht1/abc/INPUT.PDF"))
        rejects("http non sicuro", message.replacingOccurrences(of: "https://\(host)", with: "http://\(host)"))
        rejects("traversal", message.replacingOccurrences(of: "INPUT.PDF", with: "../INPUT.PDF"))
        rejects("traversal encoded", message.replacingOccurrences(of: "INPUT.PDF", with: "%2e%2e/INPUT.PDF"))
        rejects("parametri query", message.replacingOccurrences(of: "INPUT.PDF", with: "INPUT.PDF?secret=1"))
        rejects("nrec duplicato", message.replacingOccurrences(of: "&funz=firma", with: "&nrec=999&funz=firma"))
        rejects("comando errato", message.replacingOccurrences(of: "funz=firma", with: "funz=blobu"))
        rejects("arg1 duplicato", message.replacingOccurrences(of: "&arg2=", with: "&arg1=\(pdf)&arg2="))
        rejects("nrec errato", message.replacingOccurrences(of: "nrec=1234", with: "nrec=12x4"))
        rejects("pdf assente", message.replacingOccurrences(of: "&arg1=\(pdf)", with: ""))
        print("OK: parser locale Halley CAdES: istruzioni opache, PDF HTTPS e casi ostili.")
    }
}
