import Foundation
import XCTest
@testable import HalleyMacCore

// Istruzioni reali Halley Cloud (2026-12-15) per un PDF e per un .p7m gia'
// firmato, anonimizzate: host, ente, nrec e nomi file sono sintetici; arg2
// (riga di comando Windows con valori sensibili) e' sostituito. Nessuna rete.
final class CAdESHalleyCloudInstructionsTests: XCTestCase {
    func testCAdESCloudInstructions() throws {
        let host = "comuneprova.halleyas.com"
        let invocation = "halley://\(host)/HPlugin_2?verzip=5.5.12.0&vhp2=1.0.1.2&nomezip=client.zip&prot=https&tipofunz=all_exec&fileistr=https://\(host)/halley//ht1/amb/HP2C000003.tmp&ap=AP22"
        func instructions(_ file: String, _ stem: String) -> String {
            "nrec=3442&funz=firma&arg1=https://\(host)/halley//ht1/amb/\(file)" +
            "&arg2=firma_digitale.exe 4 \"bit4ipki.dll\" \"0\" \"C:\\h\\tmp\\\(file)\" \"12345678\" \"c:\\h\\tmp\" \"\" \"\" \"c:\\h\\tmp\\outfirma.txt\"&arg3=4.4.1.0&arg4=1.0.50&arg5=/ht1/amb/\(stem).&arg6=&arg7=0&arg8=0" +
            "&arg9=https://\(host)/halley//u/ghx/FIRMANEW/zip32.zip&argx=https://\(host)/halley//u/ghx/FIRMANEW/zip64.zip" +
            "\nnrec=3443&funz=fdele&arg1=c:\\h\\log_script.txt&arg2=0&arg3=0&arg4=0&arg5=0"
        }
        let pdfText = instructions("FTPC000002.pdf", "FTPC000002")
        let p7mText = instructions("FTPC000001.p7m", "FTPC000001")

        // Parser: stesso comando funz=firma, tipo dedotto da arg1.
        let pdf = try HalleyLocalSignatureInput.parse(pdfText, host: host)
        let p7m = try HalleyLocalSignatureInput.parse(p7mText, host: host)
        XCTAssert(pdf.kind == .pdf && p7m.kind == .signedEnvelope)
        XCTAssert(pdf.recordID == "3442" && p7m.recordID == "3442")
        XCTAssert(pdf.halleyPIN == "12345678" && p7m.halleyPIN == "12345678", "PIN digitato in Halley (fittizio)")

        // Nome firmato: PDF -> .pdf.p7m; cofirma -> nome invariato.
        let pdfName = HalleyCAdESSignedFilename.fromSourceURL(pdf.sourceURL)!
        let p7mName = HalleyCAdESSignedFilename.fromSourceURL(p7m.sourceURL)!
        XCTAssert(pdfName == "FTPC000002.pdf.p7m" && p7mName == "FTPC000001.p7m")

        // arg5 termina con "." (nome base): destinazione = nome base + estensione.
        let pdfReturn = try HalleyCAdESReturnContext.resolve(instructions: pdfText, invocation: invocation, signedFilename: pdfName)
        XCTAssert(pdfReturn.destination == "/ht1/amb/FTPC000002.pdf.p7m")
        let p7mReturn = try HalleyCAdESReturnContext.resolve(instructions: p7mText, invocation: invocation, signedFilename: p7mName)
        XCTAssert(p7mReturn.destination == "/ht1/amb/FTPC000001.p7m")
        XCTAssert(p7mReturn.destination != "/ht1/amb/FTPC000001.", "Mai caricare sul nome base senza estensione")
        XCTAssert(p7mReturn.filename == "FTPC000001.p7m" && p7mReturn.serverUsed == "AP22")
        XCTAssert(p7mReturn.recordID == "3442" && p7mReturn.host == host)

        // Il file firmato deve corrispondere al nome base indicato da Halley.
        func rejects(_ text: String, _ name: String) {
            do {
                _ = try HalleyCAdESReturnContext.resolve(instructions: text, invocation: invocation, signedFilename: name)
                fatalError("Destinazione non verificabile accettata")
            } catch is HalleyCAdESReturnContext.Failure {
            } catch { fatalError("Errore inatteso") }
        }
        rejects(p7mText, "ALTRO.p7m")
        rejects(p7mText, "FTPC0000011.p7m")
        rejects(p7mText.replacingOccurrences(of: "arg5=/ht1/amb/FTPC000001.", with: "arg5=/ht1/amb/."), "FTPC000001.p7m")
        rejects(p7mText.replacingOccurrences(of: "arg5=/ht1/amb/", with: "arg5=/ht1/altro/"), "FTPC000001.p7m")
        print("PASS: istruzioni Halley Cloud PDF e .p7m, cofirma con nome invariato e arg5 nome base; nessuna rete")
    }
}
