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
        print("OK: validazione PDF/P7M locale; senza token, browser o richieste al server.")
    }
}
