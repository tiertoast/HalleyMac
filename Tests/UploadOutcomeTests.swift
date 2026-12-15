import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
@testable import HalleyMacCore

final class HalleyUploadOutcomeTests: XCTestCase {
    func testUploadOutcome() throws {
        let host = "alpha.halleyas.com", path = "/HH0:HHSHBROW.HBL"
        func response(_ url: String, _ code: Int = 200) -> HTTPURLResponse {
            HTTPURLResponse(url: URL(string: url)!, statusCode: code,
                            httpVersion: "HTTP/1.1", headerFields: nil)!
        }
        let valid = response("https://alpha.halleyas.com/HH0:HHSHBROW.HBL")
        let ok = Data("OK\r\n".utf8)
        func classify(_ response: HTTPURLResponse? = nil,
                      _ data: Data? = nil, _ error: Error? = nil) -> HalleyUploadOutcome {
            HalleyUploadOutcomePolicy.evaluate(
                response: response, data: data, error: error,
                expectedHost: host, expectedPath: path)
        }
        XCTAssert(classify(valid, ok) == .acknowledged)
        XCTAssert(classify(valid, ok, URLError(.timedOut)) == .uncertain(.transport))
        XCTAssert(classify(valid, ok, URLError(.networkConnectionLost)) == .uncertain(.transport))
        XCTAssert(classify(nil, nil) == .uncertain(.unexpectedEndpoint))
        XCTAssert(classify(response("http://alpha.halleyas.com/HH0:HHSHBROW.HBL"), ok) == .uncertain(.unexpectedEndpoint))
        XCTAssert(classify(response("https://beta.halleyas.com/HH0:HHSHBROW.HBL"), ok) == .uncertain(.unexpectedEndpoint))
        XCTAssert(classify(response("https://alpha.halleyas.com/other"), ok) == .uncertain(.unexpectedEndpoint))
        XCTAssert(classify(response("https://alpha.halleyas.com/HH0:HHSHBROW.HBL?x=1"), ok) == .uncertain(.unexpectedEndpoint))
        XCTAssert(classify(response("https://alpha.halleyas.com:8443/HH0:HHSHBROW.HBL"), ok) == .uncertain(.unexpectedEndpoint))
        for status in [201, 301, 401, 403, 408, 429, 500, 503] {
            XCTAssert(classify(response("https://alpha.halleyas.com/HH0:HHSHBROW.HBL", status), ok) == .uncertain(.unexpectedStatus))
        }
        XCTAssert(classify(valid, nil) == .uncertain(.invalidAcknowledgment))
        XCTAssert(classify(valid, Data("ERROR".utf8)) == .uncertain(.invalidAcknowledgment))
        XCTAssert(classify(valid, Data(repeating: 0x41, count: 1025)) == .uncertain(.invalidAcknowledgment))
        XCTAssert(classify(valid, Data("<html>OK</html>".utf8)) == .uncertain(.invalidAcknowledgment))
        print("OK: upload acknowledgments fail closed for network loss, timeout, redirects, wrong host/path, bad HTTP status, missing or invalid OK.")
    }
}
