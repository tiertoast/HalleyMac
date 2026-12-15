import Foundation
import XCTest
@testable import HalleyMacCore

// Nessuna rete: i task non vengono mai avviati, si chiamano direttamente i
// metodi del delegate con risposte sintetiche.
final class LimitedDownloadTests: XCTestCase {
    func testLimitedDownload() throws {
        let url = URL(string: "https://comuneprova.halleyas.com/halley/ht1/amb/FTPC000001.p7m")!
        func response(_ status: Int, length: Int? = nil, url responseURL: URL = url) -> HTTPURLResponse {
            var headers: [String: String] = [:]
            if let length { headers["Content-Length"] = String(length) }
            return HTTPURLResponse(url: responseURL, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
        }
        func run(_ status: Int, length: Int? = nil, url responseURL: URL = url, chunks: [Int], limit: Int = 10)
            -> (result: Result<Data, Error>?, calls: Int, disposition: URLSession.ResponseDisposition?, cancelled: Bool) {
            let task = URLSession.shared.dataTask(with: url) // mai avviato
            var result: Result<Data, Error>?, calls = 0, disposition: URLSession.ResponseDisposition?
            let download = HalleyLimitedDownload(limit: limit, expectedHost: url.host) { result = $0; calls += 1 }
            download.urlSession(URLSession.shared, dataTask: task, didReceive: response(status, length: length, url: responseURL)) {
                disposition = $0
            }
            if disposition == .allow {
                for size in chunks { download.urlSession(URLSession.shared, dataTask: task, didReceive: Data(repeating: 0x41, count: size)) }
            }
            download.urlSession(URLSession.shared, task: task, didCompleteWithError: nil)
            return (result, calls, disposition, task.state == .canceling || task.state == .completed)
        }
        func failure(_ r: Result<Data, Error>?) -> HalleyLimitedDownload.Failure? {
            if case .failure(let e)? = r { return e as? HalleyLimitedDownload.Failure }
            return nil
        }

        let ok = run(200, length: 10, chunks: [4, 6])
        XCTAssert(ok.calls == 1 && ok.disposition == .allow)
        if case .success(let data)? = ok.result { XCTAssert(data.count == 10) } else { fatalError("Atteso successo") }

        let declared = run(200, length: 11, chunks: [11])
        XCTAssert(failure(declared.result) == .tooLarge && declared.disposition == .cancel && declared.calls == 1,
                     "Content-Length oltre il limite: stop prima di ricevere dati")

        let streamed = run(200, chunks: [6, 6, 6])
        XCTAssert(failure(streamed.result) == .tooLarge && streamed.calls == 1 && streamed.cancelled,
                     "Senza Content-Length: stop appena superato il limite, una sola risposta")

        let status = run(404, chunks: [1])
        XCTAssert(failure(status.result) == .httpStatus && status.disposition == .cancel && status.calls == 1)

        let host = run(200, url: URL(string: "https://altro.example/halley/x.p7m")!, chunks: [1])
        XCTAssert(failure(host.result) == .unexpectedHost && host.calls == 1)
        let plain = run(200, url: URL(string: "http://comuneprova.halleyas.com/halley/x.p7m")!, chunks: [1])
        XCTAssert(failure(plain.result) == .unexpectedHost)

        print("PASS: download con limite durante la ricezione (Content-Length e flusso), HTTP 200, host e https; una sola risposta; nessuna rete")
    }
}
