import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

@main struct HalleyUploadOutcomeTests {
    static func main() {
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
        assert(classify(valid, ok) == .acknowledged)
        assert(classify(valid, ok, URLError(.timedOut)) == .uncertain(.transport))
        assert(classify(valid, ok, URLError(.networkConnectionLost)) == .uncertain(.transport))
        assert(classify(nil, nil) == .uncertain(.unexpectedEndpoint))
        assert(classify(response("http://alpha.halleyas.com/HH0:HHSHBROW.HBL"), ok) == .uncertain(.unexpectedEndpoint))
        assert(classify(response("https://beta.halleyas.com/HH0:HHSHBROW.HBL"), ok) == .uncertain(.unexpectedEndpoint))
        assert(classify(response("https://alpha.halleyas.com/other"), ok) == .uncertain(.unexpectedEndpoint))
        assert(classify(response("https://alpha.halleyas.com/HH0:HHSHBROW.HBL?x=1"), ok) == .uncertain(.unexpectedEndpoint))
        assert(classify(response("https://alpha.halleyas.com:8443/HH0:HHSHBROW.HBL"), ok) == .uncertain(.unexpectedEndpoint))
        for status in [201, 301, 401, 403, 408, 429, 500, 503] {
            assert(classify(response("https://alpha.halleyas.com/HH0:HHSHBROW.HBL", status), ok) == .uncertain(.unexpectedStatus))
        }
        assert(classify(valid, nil) == .uncertain(.invalidAcknowledgment))
        assert(classify(valid, Data("ERROR".utf8)) == .uncertain(.invalidAcknowledgment))
        assert(classify(valid, Data(repeating: 0x41, count: 1025)) == .uncertain(.invalidAcknowledgment))
        assert(classify(valid, Data("<html>OK</html>".utf8)) == .uncertain(.invalidAcknowledgment))
        print("OK: upload acknowledgments fail closed for network loss, timeout, redirects, wrong host/path, bad HTTP status, missing or invalid OK.")
    }
}
