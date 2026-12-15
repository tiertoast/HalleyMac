import Foundation
import XCTest
@testable import HalleyMacCore

// Test solo offline: nessun token, Keychain o POST.
final class CAdESArg8ZeroIntegrationTests: XCTestCase {
    func testCAdESArg8ZeroIntegration() throws {
        let host = "comuneprova.halleyas.com"
        let invocation = "halley://\(host)/HPlugin_2?tipofunz=esegui&fileistr=https://\(host)/halley//ht1/amb/HP2B123.tmp&prot=https"
        func resolve(_ mode: String, _ dest: String,
                     filename: String = "DocumentoHalley.pdf.p7m",
                     source: String = "ATTO.pdf") throws -> HalleyCAdESReturnContext {
            let instructions = "nrec=1234&funz=firma&arg1=https://\(host)/halley//ht1/amb/\(source)&arg5=\(dest)&arg8=\(mode)"
            return try HalleyCAdESReturnContext.resolve(
                instructions: instructions, invocation: invocation, signedFilename: filename)
        }
        // Ramo 0: nome di output diverso da quello originale -> directory arg5 + output.
        let modeZero = try resolve("10", "/ht1/amb/ORIGINALE.pdf.p7m")
        XCTAssert(modeZero.destination == "/ht1/amb/DocumentoHalley.pdf.p7m")
        XCTAssert(modeZero.filename == "DocumentoHalley.pdf.p7m")
        // Ramo normale senza 0: stesso risultato documentato, invariato.
        let ordinary = try resolve("1", "/ht1/amb/ORIGINALE.pdf.p7m")
        XCTAssert(ordinary.destination == modeZero.destination)
        // "generic" non e' un valore speciale: e' solo un nome come gli altri.
        let generic = try resolve("0", "/ht1/amb/ORIGINALE.pdf.p7m", source: "generic.pdf")
        XCTAssert(generic.destination == "/ht1/amb/DocumentoHalley.pdf.p7m")
        // Cofirma di un .p7m: nome firmato identico ad arg1 -> arg5 invariato
        // (ramo Windows "nomi coincidenti", ora raggiungibile).
        let coSigned = try resolve("0", "/ht1/amb/ATTO.p7m", filename: "ATTO.p7m", source: "ATTO.p7m")
        XCTAssert(coSigned.destination == "/ht1/amb/ATTO.p7m" && coSigned.filename == "ATTO.p7m")
        do {
            _ = try resolve("0", "/ht1/amb/ATTO.p7m", filename: "ATTO.p7m", source: "ATTO.p7s")
            fatalError("Sorgente non supportata accettata")
        } catch is HalleyCAdESReturnContext.Failure {}
        // Un host/tenant differente deve bloccare il mapping.
        func rejects(_ text: String, _ mode: String, source: String = "ATTO.pdf") {
            do {
                _ = try resolve(mode, text, source: source)
                fatalError("Destinazione non consentita")
            } catch { }
        }
        rejects("/ht1/altro/ORIGINALE.pdf.p7m", "0")
        rejects("/ht1/amb/../altro/ORIGINALE.p7m", "0")
        rejects("/ht1/amb/", "0")
        rejects("/ht1/amb/ATTO.p7m", "0", source: "Nòme.pdf") // codifica non comprovata
        print("OK: arg8 contenente 0 (caso ordinario), ramo precedente e rifiuti: nessuna rete")
    }
}
