import Foundation
import XCTest
@testable import HalleyMacCore

final class CAdESHTTPDiagnosticsTests: XCTestCase {
    func testCAdESHTTPDiagnostics() throws {
        let response = HTTPURLResponse(url: URL(string: "https://secret-host.invalid/private?token=secret-token")!,
            statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [
                "Content-Type": "text/html; charset=utf-8; private=secret-person",
                "Content-Length": "120", "Set-Cookie": "secret-cookie",
                "Authorization": "Bearer secret-auth", "X-Person": "secret-person",
                "Location": "https://secret-host.invalid/private?token=secret-token",
                "Content-Encoding": "gzip"])!
        let body = Data("<html>ERRORE secret-person secret@example.invalid PIN=987654 token=secret-token <script>secret-script</script></html>".utf8)
        func make(_ data: Data, response: HTTPURLResponse? = response) -> HalleyCAdESHTTPDiagnostics {
            HalleyCAdESHTTPDiagnostics(response: response, body: data, duration: 1.25,
                error: nil, limitExceeded: false, redirectStatus: nil,
                outcome: .transportSucceeded, outcomeSaved: true)
        }
        let diagnostic = make(body)
        let json = String(decoding: try JSONEncoder().encode(diagnostic), as: UTF8.self)
        for secret in ["secret", "987654", "Bearer", "Set-Cookie", "Authorization", "X-Person", "<html>"] {
            XCTAssert(!json.localizedCaseInsensitiveContains(secret), "Dati non consentiti nella diagnostica")
        }
        XCTAssert(diagnostic.durationMilliseconds == 1250 && diagnostic.status == 200)
        XCTAssert(diagnostic.headers["content-type"] == "text/html")
        XCTAssert(diagnostic.headers["charset"] == "utf-8")
        XCTAssert(diagnostic.headers["content-length"] == "120")
        XCTAssert(diagnostic.headers["location-present"] == "true")
        XCTAssert(diagnostic.bodySummary.contains("errore"))
        XCTAssert(diagnostic.outcome == "httpAcceptedUnverified")
        XCTAssert(make(Data()).bodySummary == "[empty]")
        let large = make(Data(repeating: 0xff, count: 65536))
        XCTAssert(large.bodyInspectedBytes == 4096 && large.bodyInspectionTruncated)
        XCTAssert(large.bodySummary == "[redacted]")
        let hostileHeaders = HTTPURLResponse(url: response.url!, statusCode: 200, httpVersion: nil,
            headerFields: ["Content-Type": "secret-type; charset=secret-charset",
                "Content-Encoding": "secret-encoding", "Content-Length": "secret-length"])!
        let hostile = make(Data(), response: hostileHeaders)
        XCTAssert(hostile.headers["content-type"] == "other" && hostile.headers["charset"] == "other")
        XCTAssert(hostile.headers["content-length"] == nil)
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: temp) }
        let folder = temp.appendingPathComponent("diagnostics")
        XCTAssert(diagnostic.persist(in: folder))
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        XCTAssert(files.count == 1)
        let attributes = try FileManager.default.attributesOfItem(atPath: files[0].path)
        XCTAssert((attributes[.posixPermissions] as? NSNumber)?.intValue == 0o600)
        let folderAttributes = try FileManager.default.attributesOfItem(atPath: folder.path)
        XCTAssert((folderAttributes[.posixPermissions] as? NSNumber)?.intValue == 0o700)
        let saved = try Data(contentsOf: files[0])
        let decoded = try JSONSerialization.jsonObject(with: saved)
        XCTAssert(decoded is [String: Any])
        let link = temp.appendingPathComponent("link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: folder)
        XCTAssert(!diagnostic.persist(in: link))
        print("OK: diagnostica HTTP limitata, oscuramento dati sensibili, header consentiti e file privati; nessuna rete.")
    }
}
