import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

@main struct CAdESReceiptPolicyTests {
    static func main() throws {
        let host = "comuneprova.halleyas.com"
        let path = "/halley/HH0:HHSHBROW.HBL" // URL sintetico: non prova endpoint CAdES.
        func reply(_ url: String, _ status: Int) -> HTTPURLResponse {
            HTTPURLResponse(url: URL(string: url)!, statusCode: status,
                            httpVersion: "HTTP/1.1", headerFields: nil)!
        }
        let ok = reply("https://\(host)\(path)", 200)
        func verify(_ response: HTTPURLResponse?, _ body: Data? = Data("OK".utf8),
                    _ error: Error? = nil) -> HalleyCAdESReceiptObservation {
            HalleyCAdESReceiptPolicy.evaluate(response: response, data: body, error: error,
                                              expectedHost: host, expectedPath: path)
        }
        assert(verify(ok) == .httpAcceptedUnverified)
        assert(verify(ok, Data("{\"success\":true}".utf8)) == .httpAcceptedUnverified)
        assert(verify(ok, Data()) == .httpAcceptedUnverified)
        assert(!verify(ok).authorizesDeletionOrRetry)
        assert(verify(ok, nil, NSError(domain: "offline", code: -1001)) == .uncertain(.transport))
        assert(verify(nil) == .uncertain(.endpoint))
        assert(verify(reply("http://\(host)\(path)", 200)) == .uncertain(.endpoint))
        assert(verify(reply("https://\(host):8443\(path)", 200)) == .uncertain(.endpoint))
        assert(verify(reply("https://other.halleyas.com\(path)", 200)) == .uncertain(.endpoint))
        assert(verify(reply("https://\(host)\(path)?redirect=1", 200)) == .uncertain(.endpoint))
        assert(verify(reply("https://\(host)/halley/another", 200)) == .uncertain(.endpoint))
        assert(verify(reply("https://\(host)\(path)", 302)) == .uncertain(.status))
        assert(verify(reply("https://\(host)\(path)", 500)) == .uncertain(.status))
        assert(verify(ok, Data(repeating: 0x41, count: 4097)) == .uncertain(.oversizedResponse))
        assert(verify(ok, Data(repeating: 0x41, count: 4096)) == .httpAcceptedUnverified)
        print("OK: osservazione risposta CAdES offline; HTTP 200/OK non è conferma Halley, nessun retry.")
    }
}
