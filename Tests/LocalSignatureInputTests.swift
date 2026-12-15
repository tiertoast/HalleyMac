import Foundation
import XCTest
@testable import HalleyMacCore

final class LocalSignatureInputTests: XCTestCase {
    func testLocalSignatureInput() throws {
        let host = "comuneprova.halleyas.com"
        let pdf = "https://\(host)/halley//ht1/abc/INPUT.PDF"
        let message = "nrec=1234&funz=firma&arg1=\(pdf)&arg2=TESTO%INUSUALE=CON%TOKENS\r\necc&arg9=https://another.invalid/unused.zip&argx=ignored&funz=fdele&arg1=C:%5Ctemp%5Coutfirma.txt"
        let local = try HalleyLocalSignatureInput.parse(message, host: host)
        XCTAssert(local.recordID == "1234")
        XCTAssert(local.pdfURL.host == host)
        XCTAssert(local.pdfURL.pathExtension.lowercased() == "pdf")
        let encoded = message.replacingOccurrences(of: pdf, with: pdf.addingPercentEncoding(withAllowedCharacters: .alphanumerics)!)
        let parsedEncoded = try HalleyLocalSignatureInput.parse(encoded, host: host)
        XCTAssert(parsedEncoded.pdfURL == local.pdfURL)
        XCTAssert(parsedEncoded.recordID == local.recordID)

        XCTAssert(local.kind == .pdf)
        // .p7m gia' firmato (Halley Cloud, 2026-12-15): stesso comando funz=firma.
        let envelope = try HalleyLocalSignatureInput.parse(
            message.replacingOccurrences(of: "INPUT.PDF", with: "FTPC000001.p7m"), host: host)
        XCTAssert(envelope.kind == .signedEnvelope)
        XCTAssert(envelope.sourceURL.lastPathComponent == "FTPC000001.p7m")

        XCTAssert(local.halleyPIN == nil, "arg2 senza riga firma_digitale.exe: nessun PIN")
        // PIN digitato in Halley e riportato in arg2 (valori fittizi).
        func command(_ file: String, _ pin: String, extra: String = "") -> String {
            "firma_digitale.exe 4 \"bit4ipki.dll\" \"0\" \"C:\\h\\tmp\\\(file)\" \"\(pin)\" \"c:\\h\\tmp\" \"\" \"\"\(extra) \"c:\\h\\tmp\\outfirma.txt\""
        }
        func pin(_ arg2: String) -> String? {
            try! HalleyLocalSignatureInput.parse("nrec=1&funz=firma&arg1=\(pdf)&arg2=\(arg2)&arg3=4.4.1.0\nnrec=2&funz=fdele&arg1=c:\\h\\log.txt&arg2=0",
                                               host: host).halleyPIN
        }
        XCTAssert(pin(command("INPUT.PDF", "16012002")) == "16012002")
        XCTAssert(pin(command("input.pdf", "12345678")) == "12345678")
        XCTAssert(pin(command("ALTRO.PDF", "16012002")) == nil, "File diverso da arg1: PIN ignorato")
        XCTAssert(pin(command("INPUT.PDF", "")) == nil)
        XCTAssert(pin(command("INPUT.PDF", "123")) == nil)
        XCTAssert(pin(command("INPUT.PDF", "12 34")) == nil)
        XCTAssert(pin(command("INPUT.PDF", "16012002", extra: " \"in più\"")) == nil, "Forma inattesa: PIN ignorato")
        XCTAssert(pin("altro.exe 4 \"a\" \"0\" \"C:\\h\\INPUT.PDF\" \"16012002\" \"c\" \"\" \"\" \"o\"") == nil)
        XCTAssert(pin("0") == nil)
        let withPIN = try HalleyLocalSignatureInput.parse("nrec=1&funz=firma&arg1=\(pdf)&arg2=\(command("INPUT.PDF", "16012002"))", host: host)
        XCTAssert(!String(describing: withPIN).contains("16012002") && !String(reflecting: withPIN).contains("16012002"),
               "Il PIN non compare nella descrizione")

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
        rejects("p7s non supportato", message.replacingOccurrences(of: "INPUT.PDF", with: "INPUT.p7s"))
        rejects("docx non supportato", message.replacingOccurrences(of: "INPUT.PDF", with: "INPUT.docx"))
        print("OK: parser locale Halley CAdES: istruzioni opache, PDF HTTPS e casi ostili.")
    }
}
