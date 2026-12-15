import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

@main struct SigningTransportTests {
    static func main() throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent("HalleyFirmaTests-\(UUID().uuidString)")
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: folder) }

        func attachment(_ name: String, _ destination: String, _ bytes: Data) throws -> HalleySigningAttachment {
            let url = folder.appendingPathComponent(name)
            try bytes.write(to: url)
            return HalleySigningAttachment(localURL: url, filename: name, destinationPath: destination)
        }
        let firstBytes = Data([0x30, 0x82, 0x00, 0xff, 0x0d, 0x0a, 0x00, 0x41])
        let secondBytes = Data([0x00, 0x01, 0xff, 0xfe])
        let first = try attachment("atto 1.pdf.p7m", "/ht1/test/atto 1.pdf.p7m", firstBytes)
        let second = try attachment("atto2.p7m", "/ht1/test/atto2.p7m", secondBytes)
        let encoded = try HalleySigningMultipartWriter.prepare(
            recordID: "697", attachments: [first, second], sessionDirectory: folder, boundary: "TestBoundary42")
        let body = try Data(contentsOf: encoded.fileURL)
        let text = String(decoding: body, as: UTF8.self)
        assert(Int64(body.count) == encoded.contentLength)
        assert(encoded.contentType == "multipart/form-data; boundary=TestBoundary42")
        assert(text.contains("name=\"nrec\"\r\n\r\n697\r\n"))
        assert(text.contains("name=\"destinazione-1\"\r\n\r\n/ht1/test/atto 1.pdf.p7m\r\n"))
        assert(text.contains("name=\"destinazione-2\""))
        assert(text.contains("name=\"file-1\"; filename=\"atto 1.pdf.p7m\""))
        assert(text.contains("Content-Type: application/x-pkcs7-mime\r\n\r\n"))
        assert(body.range(of: firstBytes) != nil && body.range(of: secondBytes) != nil)
        assert(text.hasSuffix("--TestBoundary42--\r\n"))
        let dest1 = text.range(of: "name=\"destinazione-1\"")!.lowerBound
        let dest2 = text.range(of: "name=\"destinazione-2\"")!.lowerBound
        let file1 = text.range(of: "name=\"file-1\"")!.lowerBound
        let file2 = text.range(of: "name=\"file-2\"")!.lowerBound
        assert(dest1 < dest2 && dest2 < file1 && file1 < file2)
        assert(!text.contains("ver_plugin") && !text.contains("zipfirma"))

        func rejects(_ record: String = "697", _ list: [HalleySigningAttachment],
                     boundary: String = "TestBoundary42") -> Bool {
            do { _ = try HalleySigningMultipartWriter.prepare(
                recordID: record, attachments: list, sessionDirectory: folder, boundary: boundary)
                return false
            } catch { return true }
        }
        assert(rejects("abc", [first]))
        assert(rejects("697\r\nInjected", [first]))
        assert(rejects("697", [first], boundary: "bad\r\n"))
        assert(rejects("697", []))
        assert(rejects("697", [first, first]))
        assert(rejects("697", [HalleySigningAttachment(localURL: first.localURL,
                                                       filename: "bad\"\r\nheader.p7m",
                                                       destinationPath: first.destinationPath)]))
        assert(rejects("697", [HalleySigningAttachment(localURL: first.localURL,
                                                       filename: first.filename,
                                                       destinationPath: "/ht1/../evil")]))
        let outside = fm.temporaryDirectory.appendingPathComponent("OutsideFirma-\(UUID().uuidString).p7m")
        try firstBytes.write(to: outside)
        defer { try? fm.removeItem(at: outside) }
        assert(rejects("697", [HalleySigningAttachment(localURL: outside,
                                                       filename: "other.p7m",
                                                       destinationPath: "/ht1/test/other.p7m")]))
        let link = folder.appendingPathComponent("link.p7m")
        try fm.createSymbolicLink(at: link, withDestinationURL: first.localURL)
        assert(rejects("697", [HalleySigningAttachment(localURL: link, filename: "link.p7m",
                                                       destinationPath: "/ht1/test/link.p7m")]))

        func response(_ code: Int, _ url: String = "https://alpha.halleyas.com/HH0:HHSHBROW.HBL") -> HTTPURLResponse {
            HTTPURLResponse(url: URL(string: url)!, statusCode: code,
                            httpVersion: "HTTP/1.1", headerFields: nil)!
        }
        let host = "alpha.halleyas.com"
        func evaluate(_ r: HTTPURLResponse?, _ d: Data? = Data(), _ e: Error? = nil) -> HalleySigningUploadOutcome {
            HalleySigningUploadOutcomePolicy.evaluate(response: r, body: d, error: e, expectedHost: host)
        }
        assert(evaluate(response(200)) == .transportSucceeded)
        assert(evaluate(response(200), Data("ERROR: documento non acquisito".utf8)) == .rejectedByServer)
        assert(evaluate(response(200), Data("{\"success\":false,\"message\":\"x\"}".utf8)) == .rejectedByServer)
        assert(evaluate(response(200), Data("{\"Success\":\"false\"}".utf8)) == .rejectedByServer)
        assert(evaluate(response(200), Data("{\"error\":\"firma non valida\"}".utf8)) == .rejectedByServer)
        assert(evaluate(response(200), Data("  Errore: destinazione".utf8)) == .rejectedByServer)
        assert(evaluate(response(200), Data("{\"success\":true,\"error\":null}".utf8)) == .transportSucceeded)
        assert(evaluate(response(200), Data("{\"success\":true,\"error\":\"\"}".utf8)) == .transportSucceeded)
        assert(evaluate(response(200), Data("<html><body>Errorless page</body></html>".utf8)) == .transportSucceeded)
        assert(evaluate(response(200), Data("Erroneous-but-not-error".utf8)) == .transportSucceeded)
        assert(evaluate(response(200), Data("OK".utf8)) == .transportSucceeded)
        assert(evaluate(response(201)) == .uncertain(.unexpectedStatus))
        assert(evaluate(response(204)) == .uncertain(.unexpectedStatus))
        assert(evaluate(response(302)) == .uncertain(.unexpectedStatus))
        assert(evaluate(response(500)) == .uncertain(.unexpectedStatus))
        assert(evaluate(response(200, "https://beta.halleyas.com/HH0:HHSHBROW.HBL")) == .uncertain(.unexpectedEndpoint))
        assert(evaluate(response(200, "https://alpha.halleyas.com/other")) == .uncertain(.unexpectedEndpoint))
        assert(evaluate(response(200), Data(), URLError(.timedOut)) == .uncertain(.transport))
        assert(evaluate(response(200), Data(repeating: 0, count: 65537)) == .uncertain(.invalidResponse))
        assert(evaluate(response(200), nil) == .uncertain(.invalidResponse))
        print("OK: firma multipart su file, binari invariati, controlli input ed esiti HTTP distinti dall'acquisizione.")
    }
}
