import Foundation

@main struct SignumLocalValidationTests {
    static func main() {
        let pdf = Data("%PDF-1.7\n% prova sintetica\n".utf8)
        assert(HalleySignumLocalValidation.acceptsPDF(pdf))
        assert(!HalleySignumLocalValidation.acceptsPDF(Data("%PDF".utf8)))
        assert(!HalleySignumLocalValidation.acceptsPDF(Data("<html>".utf8)))
        assert(!HalleySignumLocalValidation.acceptsPDF(Data()))
        assert(!HalleySignumLocalValidation.acceptsPDF(Data(repeating: 0, count: 16 * 1024 * 1024 + 1)))
        assert(!HalleySignumLocalValidation.plausibleP7M(Data("%PDF-1.7".utf8)))
        assert(!HalleySignumLocalValidation.plausibleP7M(Data([0x30])))
        assert(HalleySignumLocalValidation.plausibleP7M(Data([0x30] + Array(repeating: 0, count: 15))))
        // SignedData: SEQUENCE { OID 1.2.840.113549.1.7.2, [0] ... }
        let signedData = Data([0x30, 0x80, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x07, 0x02, 0xA0, 0x80]
            + Array(repeating: 0, count: 16))
        assert(HalleySignumLocalValidation.acceptsSignedEnvelope(signedData))
        assert(HalleySignumLocalValidation.accepts(signedData, kind: .signedEnvelope))
        assert(!HalleySignumLocalValidation.accepts(signedData, kind: .pdf))
        assert(!HalleySignumLocalValidation.accepts(pdf, kind: .signedEnvelope))
        var envelopedData = signedData; envelopedData[12] = 0x03 // EnvelopedData: non e' una firma
        assert(!HalleySignumLocalValidation.acceptsSignedEnvelope(envelopedData))
        assert(!HalleySignumLocalValidation.acceptsSignedEnvelope(Data(repeating: 0x30, count: 20 * 1024 * 1024 + 1)))
        assert(HalleySignumLocalValidation.maximumSourceBytes(.signedEnvelope) == 20 * 1024 * 1024)
        print("OK: validazione PDF/P7M locale; senza token, browser o richieste al server.")
    }
}
