import Foundation

// Download con limite applicato mentre i dati arrivano: la richiesta viene
// interrotta appena Content-Length dichiara troppo, oppure appena i byte
// ricevuti superano il limite (anche senza Content-Length). Prima il file
// veniva scaricato tutto in memoria e scartato solo alla fine.
//
// Delegate per singolo task (URLSessionTask.delegate, macOS 12+): i metodi
// non implementati qui, come il controllo dei reindirizzamenti, restano al
// delegate della sessione.
final class HalleyLimitedDownload: NSObject, URLSessionDataDelegate {
    enum Failure: Error, Equatable {
        case httpStatus, tooLarge, unexpectedHost
    }

    private let limit: Int
    private let expectedHost: String?
    private var received = Data()
    private var completion: ((Result<Data, Error>) -> Void)?

    init(limit: Int, expectedHost: String?, completion: @escaping (Result<Data, Error>) -> Void) {
        self.limit = limit; self.expectedHost = expectedHost; self.completion = completion
        super.init()
    }

    /// Avvia il task. completion e' chiamato una sola volta, sulla coda del delegate.
    @discardableResult
    static func start(_ request: URLRequest, in session: URLSession, limit: Int,
                      completion: @escaping (Result<Data, Error>) -> Void) -> URLSessionDataTask {
        let task = session.dataTask(with: request)
        task.delegate = HalleyLimitedDownload(limit: limit, expectedHost: request.url?.host, completion: completion)
        task.resume()
        return task
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            stop(dataTask, .httpStatus); completionHandler(.cancel); return
        }
        guard http.url?.scheme == "https", http.url?.host == expectedHost else {
            stop(dataTask, .unexpectedHost); completionHandler(.cancel); return
        }
        if http.expectedContentLength > Int64(limit) {
            stop(dataTask, .tooLarge); completionHandler(.cancel); return
        }
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard completion != nil else { return }
        guard received.count + data.count <= limit else { stop(dataTask, .tooLarge); return }
        received.append(data)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error { finish(.failure(error)) } else { finish(.success(received)) }
    }

    private func stop(_ task: URLSessionTask, _ failure: Failure) {
        finish(.failure(failure))
        task.cancel()
    }

    private func finish(_ result: Result<Data, Error>) {
        guard let completion else { return }
        self.completion = nil
        received = Data()
        completion(result)
    }
}
