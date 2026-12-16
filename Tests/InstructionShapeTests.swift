import Foundation
import XCTest
@testable import HalleyMacCore

// La descrizione della struttura non deve mai contenere valori: PIN, host,
// nomi di file, percorsi o numeri di record. Dati sintetici, nessuna rete.
final class InstructionShapeTests: XCTestCase {
    let host = "comuneprova.halleyas.com"

    func firma(_ nrec: String, _ file: String) -> String {
        "nrec=\(nrec)&funz=firma&arg1=https://\(host)/halley//ht1/amb/\(file)" +
        "&arg2=firma_digitale.exe 4 \"bit4ipki.dll\" \"0\" \"C:\\h\\tmp\\\(file)\" \"P1n%Segr3t0\" \"c:\\h\\tmp\" \"\" \"\" \"c:\\h\\tmp\\outfirma.txt\"" +
        "&arg5=/ht1/amb/STEMSEGRETO.&arg9=https://\(host)/halley//u/ghx/FIRMANEW/zip32.zip"
    }

    func testNoValuesLeak() {
        let text = firma("98765", "DOCSEGRETO1.pdf") + "\r\n" + firma("98766", "DOCSEGRETO2.pdf") +
            "\nnrec=98767&funz=fdele&arg1=c:\\h\\log_script.txt"
        let out = HalleyInstructionShape.describe(text, host: host, code: "PDF_URL")
        for secret in ["P1n", "Segr3t0", "comuneprova", "DOCSEGRETO", "STEMSEGRETO", "98765", "98766", "98767",
                       "ht1", "amb", "ghx", "FIRMANEW", "bit4ipki", "outfirma", "log_script"] {
            XCTAssertFalse(out.contains(secret), "trapela: \(secret)")
        }
        // Ma la struttura si legge: tre righe, due firme e un fdele, URL del portale con .pdf.
        XCTAssert(out.contains("righe: 3"))
        XCTAssertEqual(out.components(separatedBy: "funz = firma").count - 1, 2)
        XCTAssert(out.contains("funz = fdele"))
        XCTAssert(out.contains("host del portale") && out.contains("file .pdf"))
        XCTAssert(out.contains("riga di comando firma_digitale.exe, 10 elementi"))
        XCTAssert(out.contains("numero di 5 cifre"))
        XCTAssert(out.contains("esito: PDF_URL"))
    }

    func testListInOneFieldIsVisible() {
        let list = "https://\(host)/halley/a/X1.pdf;https://\(host)/halley/a/X2.pdf"
        let out = HalleyInstructionShape.describe("nrec=1&funz=firma&arg1=\(list)", host: host, code: "PDF_URL")
        XCTAssert(out.contains(".pdf×2") && out.contains("«;»×1"))
        XCTAssertEqual(out.components(separatedBy: "host del portale").count - 1, 2)
        XCTAssertFalse(out.contains("X1") || out.contains("X2"))
    }

    func testUnusualKeysAndFunctionsAreMeasuredNotCopied() {
        let out = HalleyInstructionShape.describe("nrec=1&funz=PIN 1234&chiave segreta=x", host: host, code: "COMMAND")
        XCTAssertFalse(out.contains("1234") || out.contains("segreta"))
    }

    /// Marcatori riservati in ogni posizione: chiave, funzione, nome di query,
    /// estensione del percorso, riga dell'elenco, campo senza «=», istruzioni rotte.
    func testReservedMarkersNeverLeakFromAnyPosition() {
        let m = "Rossi"
        let samples = [
            "nrec=1&funz=firma&\(m)=x",
            "nrec=1&funz=\(m)&arg1=x",
            "nrec=1&funz=firma&arg1=https://\(host)/halley/a/b.pdf?\(m)=1",
            "nrec=1&funz=firma&arg1=https://\(host)/halley/a/b.\(m)",
            "nrec=1&funz=firma&arg1=https://\(host)/halley/a/b.123456",
            "\(m)&nrec=1",
            "=\(m)&&funz=&arg99=\(m)%ZZ",
            "nrec=1&funz=firma&arg_\(m)=x&\(m)Key=y",
        ]
        for sample in samples {
            let out = HalleyInstructionShape.describe(sample, host: host, code: "X")
            XCTAssertFalse(out.contains(m), "trapela da: \(sample)\n\(out)")
            XCTAssertFalse(out.contains("123456"), "estensione numerica copiata: \(sample)")
        }
        let list = Data("\(m)=https://\(host)/halley/a/x.pdf\narg1=\(m)\nhttps://\(host)/halley/a/\(m).pdf?\(m)=2".utf8)
        let out = HalleyInstructionShape.describeList(list, host: host)
        XCTAssertFalse(out.contains(m), out)
        // I nomi noti restano leggibili.
        let known = HalleyInstructionShape.describe("nrec=1&funz=firma&arg1=x&arg12=y&fileistr=z&tipofunz=w", host: host, code: "X")
        for name in ["nrec =", "funz = firma", "arg1 =", "arg12 =", "fileistr =", "tipofunz ="] {
            XCTAssert(known.contains(name), name)
        }
        XCTAssert(HalleyInstructionShape.describe("nrec=1&funz=nuova", host: host, code: "X").contains("<funzione non nota, 5 car.>"))
    }

    func testSaveKeepsLastFilesPrivate() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        var last: URL?
        for i in 0..<(HalleyInstructionShape.keptFiles + 3) {
            last = HalleyInstructionShape.save("x\(i)", logsFolder: folder, date: Date(timeIntervalSince1970: Double(1_800_000_000 + i)))
        }
        let dir = folder.appendingPathComponent(HalleyInstructionShape.folderName)
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        XCTAssertEqual(files.count, HalleyInstructionShape.keptFiles)
        let perms = try FileManager.default.attributesOfItem(atPath: last!.path)[.posixPermissions] as? Int
        XCTAssertEqual(perms, 0o600)
    }

    func testListURLOnlyForSafePortalTmp() {
        let ok = "nrec=1&funz=firma&arg1=https://\(host)/halley//ht1/amb/HP2X0001.tmp&arg2=x"
        XCTAssertEqual(HalleyInstructionShape.listURL(in: ok, host: host)?.lastPathComponent, "HP2X0001.tmp")
        for bad in ["https://altro.halleyas.com/halley/a/X.tmp", "http://\(host)/halley/a/X.tmp",
                    "https://\(host)/altro/X.tmp", "https://\(host)/halley/a/X.tmp?x=1",
                    "https://\(host)/halley/../X.tmp", "https://\(host)/halley/a/X.pdf",
                    "https://\(host)/halley/a/%2e%2e/X.tmp"] {
            XCTAssertNil(HalleyInstructionShape.listURL(in: "nrec=1&funz=firma&arg1=\(bad)", host: host), bad)
        }
    }

    func testListDescriptionHasNoValues() {
        let list = "https://\(host)/halley//ht1/amb/SEGRETO1.pdf\r\nfile2=C:\\h\\tmp\\SEGRETO2.pdf\r\n"
        let out = HalleyInstructionShape.describeList(Data(list.utf8), host: host)
        XCTAssertFalse(out.contains("SEGRETO") || out.contains("comuneprova") || out.contains("ht1"))
        // «file2» non è una chiave nota di Halley: la riga viene solo misurata.
        XCTAssert(out.contains("righe: 3") && !out.contains("file2") && out.contains("file .pdf"))
    }

    func testRelationsAreYesNoOnly() {
        let ins = "nrec=1&funz=firma&arg1=https://\(host)/halley//ht1/amb/HP2SEGRETO.tmp" +
            "&arg2=firma_digitale.exe 4 \"b.dll\" \"0\" \"C:\\h\\tmp\\HP2SEGRETO.tmp\" \"PINSEGRETO\" \"c:\\h\\tmp\" \"\" \"\" \"c:\\h\\tmp\\outfirma.txt\"" +
            "&arg5=/ht1/amb/DOCSEGRETO1.pdf&arg7=1&arg8=0"
        let list = "https://\(host)/halley//ht1/amb/DOCSEGRETO1.pdf\r\nhttps://\(host)/halley//ht1/amb/DOCSEGRETO2.pdf\r\n"
        let out = HalleyInstructionShape.describeRelations(instructions: ins, list: Data(list.utf8))
        XCTAssertFalse(out.contains("SEGRETO") || out.contains("amb") || out.contains("comuneprova"))
        XCTAssert(out.contains("arg7 = 1, arg8 = 0"))
        XCTAssert(out.contains("nome arg5 = nome documento 1: sì"))
        XCTAssert(out.contains("nome arg5 = nome documento 2: no"))
        XCTAssert(out.contains("cartella arg5 = cartella documento 2 sul server: sì"))
        XCTAssert(out.contains("file in arg2 = elenco di arg1: sì"))
    }
}
