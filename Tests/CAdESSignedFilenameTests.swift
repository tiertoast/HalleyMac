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
        // Cofirma: il .p7m gia' firmato mantiene il proprio nome.
        assert(HalleyCAdESSignedFilename.fromSourceURL(url("FTPC000001.p7m")) == "FTPC000001.p7m")
        assert(HalleyCAdESSignedFilename.fromSourceURL(url("atto.pdf.P7M")) == "atto.pdf.P7M")
        assert(HalleyCAdESSignedFilename.fromSourceURL(url("atto.pdf")) == "atto.pdf.p7m")
        assert(HalleyCAdESSignedFilename.fromPDFURL(url("FTPC000001.p7m")) == nil)
        assert(HalleyCAdESSignedFilename.fromSourceURL(url("atto.p7s")) == nil)
        assert(HalleyCAdESSignedFilename.fromSourceURL(url(".p7m")) == nil)
        assert(HalleyCAdESSignedFilename.fromSourceURL(url("a..b.p7m")) == nil)
        // Ricostruzione dell'originale locale a partire dal file firmato.
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent("HalleyNames-" + UUID().uuidString)
        try! fm.createDirectory(at: folder.appendingPathComponent("Originale"), withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: folder) }
        let pdf = folder.appendingPathComponent("atto.pdf")
        try! Data("%PDF-1.7".utf8).write(to: pdf)
        assert(HalleyCAdESSignedFilename.originalURL(forSigned: folder.appendingPathComponent("atto.pdf.p7m")) == pdf)
        let envelope = folder.appendingPathComponent("Originale/FTPC000001.p7m")
        try! Data([0x30]).write(to: envelope)
        assert(HalleyCAdESSignedFilename.originalURL(forSigned: folder.appendingPathComponent("FTPC000001.p7m")) == envelope)
        assert(HalleyCAdESSignedFilename.originalURL(forSigned: folder.appendingPathComponent("assente.p7m")) == nil)
        print("PASS: nomenclatura dinamica da arg1, isolamento nomi, input non supportati bloccati; nessuna rete")
    }
}
