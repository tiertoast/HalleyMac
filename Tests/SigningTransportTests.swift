import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
@testable import HalleyMacCore

final class SigningTransportTests: XCTestCase {
    func testSigningTransport() throws {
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
        XCTAssert(Int64(body.count) == encoded.contentLength)
        XCTAssert(encoded.contentType == "multipart/form-data; boundary=TestBoundary42")
        XCTAssert(text.contains("name=\"nrec\"\r\n\r\n697\r\n"))
        XCTAssert(text.contains("name=\"destinazione-1\"\r\n\r\n/ht1/test/atto 1.pdf.p7m\r\n"))
        XCTAssert(text.contains("name=\"destinazione-2\""))
        XCTAssert(text.contains("name=\"file-1\"; filename=\"atto 1.pdf.p7m\""))
        XCTAssert(text.contains("Content-Type: application/x-pkcs7-mime\r\n\r\n"))
        XCTAssert(body.range(of: firstBytes) != nil && body.range(of: secondBytes) != nil)
        XCTAssert(text.hasSuffix("--TestBoundary42--\r\n"))
        let dest1 = text.range(of: "name=\"destinazione-1\"")!.lowerBound
        let dest2 = text.range(of: "name=\"destinazione-2\"")!.lowerBound
        let file1 = text.range(of: "name=\"file-1\"")!.lowerBound
        let file2 = text.range(of: "name=\"file-2\"")!.lowerBound
        XCTAssert(dest1 < dest2 && dest2 < file1 && file1 < file2)
        XCTAssert(!text.contains("ver_plugin") && !text.contains("zipfirma"))

        func rejects(_ record: String = "697", _ list: [HalleySigningAttachment],
                     boundary: String = "TestBoundary42") -> Bool {
            do { _ = try HalleySigningMultipartWriter.prepare(
                recordID: record, attachments: list, sessionDirectory: folder, boundary: boundary)
                return false
            } catch { return true }
        }
        XCTAssert(rejects("abc", [first]))
        XCTAssert(rejects("697\r\nInjected", [first]))
        XCTAssert(rejects("697", [first], boundary: "bad\r\n"))
        XCTAssert(rejects("697", []))
        XCTAssert(rejects("697", [first, first]))
        XCTAssert(rejects("697", [HalleySigningAttachment(localURL: first.localURL,
                                                       filename: "bad\"\r\nheader.p7m",
                                                       destinationPath: first.destinationPath)]))
        XCTAssert(rejects("697", [HalleySigningAttachment(localURL: first.localURL,
                                                       filename: first.filename,
                                                       destinationPath: "/ht1/../evil")]))
        let outside = fm.temporaryDirectory.appendingPathComponent("OutsideFirma-\(UUID().uuidString).p7m")
        try firstBytes.write(to: outside)
        defer { try? fm.removeItem(at: outside) }
        XCTAssert(rejects("697", [HalleySigningAttachment(localURL: outside,
                                                       filename: "other.p7m",
                                                       destinationPath: "/ht1/test/other.p7m")]))
        let link = folder.appendingPathComponent("link.p7m")
        try fm.createSymbolicLink(at: link, withDestinationURL: first.localURL)
        XCTAssert(rejects("697", [HalleySigningAttachment(localURL: link, filename: "link.p7m",
                                                       destinationPath: "/ht1/test/link.p7m")]))

        func response(_ code: Int, _ url: String = "https://alpha.halleyas.com/HH0:HHSHBROW.HBL") -> HTTPURLResponse {
            HTTPURLResponse(url: URL(string: url)!, statusCode: code,
                            httpVersion: "HTTP/1.1", headerFields: nil)!
        }
        let host = "alpha.halleyas.com"
        func evaluate(_ r: HTTPURLResponse?, _ d: Data? = Data(), _ e: Error? = nil) -> HalleySigningUploadOutcome {
            HalleySigningUploadOutcomePolicy.evaluate(response: r, body: d, error: e, expectedHost: host)
        }
        XCTAssert(evaluate(response(200)) == .transportSucceeded)
        XCTAssert(evaluate(response(200), Data("ERROR: documento non acquisito".utf8)) == .rejectedByServer)
        XCTAssert(evaluate(response(200), Data("{\"success\":false,\"message\":\"x\"}".utf8)) == .rejectedByServer)
        XCTAssert(evaluate(response(200), Data("{\"Success\":\"false\"}".utf8)) == .rejectedByServer)
        XCTAssert(evaluate(response(200), Data("{\"error\":\"firma non valida\"}".utf8)) == .rejectedByServer)
        XCTAssert(evaluate(response(200), Data("  Errore: destinazione".utf8)) == .rejectedByServer)
        XCTAssert(evaluate(response(200), Data("{\"success\":true,\"error\":null}".utf8)) == .transportSucceeded)
        XCTAssert(evaluate(response(200), Data("{\"success\":true,\"error\":\"\"}".utf8)) == .transportSucceeded)
        XCTAssert(evaluate(response(200), Data("<html><body>Errorless page</body></html>".utf8)) == .transportSucceeded)
        XCTAssert(evaluate(response(200), Data("Erroneous-but-not-error".utf8)) == .transportSucceeded)
        XCTAssert(evaluate(response(200), Data("OK".utf8)) == .transportSucceeded, "«OK» è la risposta alla richiesta di avvio")
        XCTAssert(evaluate(response(200), Data("ok".utf8)) == .confirmedByHalley)
        XCTAssert(evaluate(response(200), Data("ok\r\n".utf8)) == .confirmedByHalley)
        XCTAssert(evaluate(response(200), Data("ok, ma documento scartato".utf8)) == .transportSucceeded)
        XCTAssert(evaluate(response(200), Data("<html>ok</html>".utf8)) == .transportSucceeded)
        XCTAssert(evaluate(response(500), Data("ok".utf8)) != .confirmedByHalley)
        XCTAssert(evaluate(response(200), Data(" ok".utf8)) == .transportSucceeded)
        XCTAssert(evaluate(response(200), Data("ok\u{00A0}".utf8)) == .transportSucceeded)
        XCTAssert(evaluate(response(200), Data("ok\0".utf8)) == .transportSucceeded)
        XCTAssert(evaluate(response(200), Data("ok\n\n\n\n\n\n\n".utf8)) == .transportSucceeded)
        XCTAssert(evaluate(response(201)) == .uncertain(.unexpectedStatus))
        XCTAssert(evaluate(response(204)) == .uncertain(.unexpectedStatus))
        XCTAssert(evaluate(response(302)) == .uncertain(.unexpectedStatus))
        XCTAssert(evaluate(response(500)) == .uncertain(.unexpectedStatus))
        XCTAssert(evaluate(response(200, "https://beta.halleyas.com/HH0:HHSHBROW.HBL")) == .uncertain(.unexpectedEndpoint))
        XCTAssert(evaluate(response(200, "https://alpha.halleyas.com/other")) == .uncertain(.unexpectedEndpoint))
        XCTAssert(evaluate(response(200), Data(), URLError(.timedOut)) == .uncertain(.transport))
        XCTAssert(evaluate(response(200), Data(repeating: 0, count: 65537)) == .uncertain(.invalidResponse))
        XCTAssert(evaluate(response(200), nil) == .uncertain(.invalidResponse))
        print("OK: firma multipart su file, binari invariati, controlli input ed esiti HTTP distinti dall'acquisizione.")
    }
}
