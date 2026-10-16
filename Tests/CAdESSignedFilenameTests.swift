import Foundation

@main struct CAdESSignedFilenameTests {
    static func main() {
        func url(_ filename: String) -> URL {
            URL(string: "https://tenant.halleyas.com/halley/ht1/env/" + filename)!
        }
        let first = HalleyCAdESSignedFilename.fromPDFURL(url("DOCB489765.PDF"))
        let second = HalleyCAdESSignedFilename.fromPDFURL(url("DOCB489766.PDF"))
        assert(first == "DOCB489765.PDF.p7m")
        assert(second == "DOCB489766.PDF.p7m")
        assert(first != second)
        assert(HalleyCAdESSignedFilename.fromPDFURL(url("atto.pdf")) == "atto.pdf.p7m")
        assert(HalleyCAdESSignedFilename.fromPDFURL(url(".pdf")) == nil)
        assert(HalleyCAdESSignedFilename.fromPDFURL(url("foo.rtf")) == nil)
        assert(HalleyCAdESSignedFilename.fromPDFURL(url("a..b.pdf")) == nil)
        assert(HalleyCAdESSignedFilename.fromPDFURL(url("a:b.pdf")) == nil)
        assert(HalleyCAdESSignedFilename.fromPDFURL(url("a" + String(repeating: "x", count: 260) + ".pdf")) == nil)
        print("PASS: nomenclatura dinamica da arg1, isolamento nomi, input non supportati bloccati; nessuna rete")
    }
}
