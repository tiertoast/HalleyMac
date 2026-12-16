import Foundation
import XCTest
@testable import HalleyMacCore

final class SignumLocalValidationTests: XCTestCase {
    func testSignumLocalValidation() throws {
        let pdf = Data("%PDF-1.7\n% prova sintetica\n".utf8)
        XCTAssert(HalleySignumLocalValidation.acceptsPDF(pdf))
        XCTAssert(!HalleySignumLocalValidation.acceptsPDF(Data("%PDF".utf8)))
        XCTAssert(!HalleySignumLocalValidation.acceptsPDF(Data("<html>".utf8)))
        XCTAssert(!HalleySignumLocalValidation.acceptsPDF(Data()))
        XCTAssert(!HalleySignumLocalValidation.acceptsPDF(Data(repeating: 0, count: 16 * 1024 * 1024 + 1)))
        XCTAssert(!HalleySignumLocalValidation.plausibleP7M(Data("%PDF-1.7".utf8)))
        XCTAssert(!HalleySignumLocalValidation.plausibleP7M(Data([0x30])))
        XCTAssert(HalleySignumLocalValidation.plausibleP7M(Data([0x30] + Array(repeating: 0, count: 15))))
        // SignedData: SEQUENCE { OID 1.2.840.113549.1.7.2, [0] ... }
        let signedData = Data([0x30, 0x80, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x07, 0x02, 0xA0, 0x80]
            + Array(repeating: 0, count: 16))
        XCTAssert(HalleySignumLocalValidation.acceptsSignedEnvelope(signedData))
        XCTAssert(HalleySignumLocalValidation.accepts(signedData, kind: .signedEnvelope))
        XCTAssert(!HalleySignumLocalValidation.accepts(signedData, kind: .pdf))
        XCTAssert(!HalleySignumLocalValidation.accepts(pdf, kind: .signedEnvelope))
        var envelopedData = signedData; envelopedData[12] = 0x03 // EnvelopedData: non e' una firma
        XCTAssert(!HalleySignumLocalValidation.acceptsSignedEnvelope(envelopedData))
        XCTAssert(!HalleySignumLocalValidation.acceptsSignedEnvelope(Data(repeating: 0x30, count: 20 * 1024 * 1024 + 1)))
        XCTAssert(HalleySignumLocalValidation.maximumSourceBytes(.signedEnvelope) == 20 * 1024 * 1024)
        print("OK: validazione PDF/P7M locale; senza token, browser o richieste al server.")
    }
}

final class RejectedSourceShapeTests: XCTestCase {
    func testHeaderClasses() {
        let der = Data([0x30, 0x83, 0x03, 0x6a, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x07, 0x02])
        XCTAssertEqual(HalleySignumLocalValidation.headerClass(der), "DER SignedData")
        XCTAssertEqual(HalleySignumLocalValidation.headerClass(Data([0x30, 0x80, 0x06])), "DER/BER a lunghezza indefinita")
        XCTAssertEqual(HalleySignumLocalValidation.headerClass(Data("MIIGx3YJKoZIhvcNAQcCoIIG".utf8)), "Base64 (testo)")
        XCTAssertEqual(HalleySignumLocalValidation.headerClass(Data("-----BEGIN PKCS7-----\nMII".utf8)), "PEM (testo)")
        XCTAssertEqual(HalleySignumLocalValidation.headerClass(Data("\r\n<html><body>Errore".utf8)), "HTML o XML")
        XCTAssertEqual(HalleySignumLocalValidation.headerClass(Data("%PDF-1.7".utf8)), "PDF")
        XCTAssertEqual(HalleySignumLocalValidation.headerClass(Data()), "vuoto")
        XCTAssertEqual(HalleySignumLocalValidation.headerClass(Data([0xFF, 0xD8, 0xFF])), "binario sconosciuto")
    }

    func testDescriptionHasNoContent() {
        let secret = Data("<html>Comune di Esempio nrec=4521 utente mario.rossi</html>".utf8)
        let text = HalleySignumLocalValidation.describeRejected(secret, kind: .signedEnvelope)
        XCTAssert(text.contains("busta .p7m firmata") && text.contains("HTML o XML") && text.contains("meno di 1 KiB"))
        for word in ["Esempio", "4521", "mario", "html>"] { XCTAssertFalse(text.contains(word), word) }
    }
}
