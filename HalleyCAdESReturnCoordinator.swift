import Foundation
import CryptoKit

protocol HalleyCAdESReturnStore: AnyObject {
    func load(_ id: UUID) throws -> HalleyCAdESUploadRecord?
    func claimAttempt(_ expected: HalleyCAdESUploadRecord) throws
    func saveOutcome(_ id: UUID, outcome: HalleySigningUploadOutcome) throws
}
extension HalleyCAdESUploadKeychain: HalleyCAdESReturnStore {}

// Nessun punto di ingresso di rete nelle build normali/local-only.
// Un'istanza per invio; URLSession trattiene il delegate fino a invalidazione.
#if HALLEYMAC_CADES_RETURN_EXPERIMENTAL
final class HalleyCAdESReturnCoordinator: NSObject, URLSessionDataDelegate, URLSessionTaskDelegate {
    private var response: HTTPURLResponse?
    private var received = Data()
    private var completion: ((HalleySigningUploadOutcome) -> Void)?
    private var diagnostics: ((HalleyCAdESHTTPDiagnostics) -> Void)?
    private var startedAt = ProcessInfo.processInfo.systemUptime
    private var limitExceeded = false
    private var redirectStatus: Int?
    private var observedBytes = 0
    private let id: UUID
    private let host: String
    private let store: HalleyCAdESReturnStore

    // Internal per verificare direttamente il delegate redirect senza rete.
    init(id: UUID, host: String, store: HalleyCAdESReturnStore) {
        self.id = id; self.host = host; self.store = store
    }

    static func send(file: URL, context: HalleyCAdESReturnContext, explicitConsent: Bool,
                     store: HalleyCAdESReturnStore = HalleyCAdESUploadKeychain.shared,
                     configuration: URLSessionConfiguration = .ephemeral,
                     diagnostics: @escaping (HalleyCAdESHTTPDiagnostics) -> Void = { _ = $0.persist() },
                     completion: @escaping (HalleySigningUploadOutcome) -> Void) throws {
        guard explicitConsent,
              let id = UUID(uuidString: file.deletingLastPathComponent().lastPathComponent),
              let record = try store.load(id), record.canStartNewUpload,
              record.host == context.host, record.recordID == context.recordID else {
            throw HalleyCAdESUploadStateError.invalidMetadata
        }
        let properties = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard properties.isRegularFile == true, properties.isSymbolicLink != true,
              properties.fileSize == record.signedBytes else { throw HalleyCAdESUploadStateError.invalidMetadata }
        // Snapshot in memoria: hash e multipart usano gli stessi byte, anche se
        // il file originale viene modificato durante la preparazione.
        let signed = try Data(contentsOf: file)
        guard signed.count == record.signedBytes,
              SHA256.hash(data: signed).map({ String(format: "%02x", $0) }).joined() == record.signedSHA256 else {
            throw HalleyCAdESUploadStateError.invalidMetadata
        }
        let payload = try HalleyCAdESUploadDraft(recordID: record.recordID, index: 1,
            destination: context.destination, filename: context.filename, signedDocument: signed)
            .multipartBody(boundary: "HalleyMac-\(id.uuidString)")
        var request = URLRequest(url: URL(string: "https://\(record.host)\(HalleySigningPreparedBody.endpointPath)")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("multipart/form-data; boundary=HalleyMac-\(id.uuidString)", forHTTPHeaderField: "Content-Type")
        request.setValue(String(payload.count), forHTTPHeaderField: "Content-Length")
        request.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
        if let ap = context.serverUsed { request.setValue("SERVER_USED=\(ap)", forHTTPHeaderField: "Cookie") }
        let config = configuration
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForResource = 90
        let worker = HalleyCAdESReturnCoordinator(id: id, host: record.host, store: store)
        worker.completion = completion
        worker.diagnostics = diagnostics
        // Claim atomico per host/nrec, attempted persistito e riletto prima di resume.
        try store.claimAttempt(record)
        guard let persisted = try store.load(id), persisted.phase == .attempted,
              persisted.sessionID == record.sessionID, persisted.host == record.host,
              persisted.recordID == record.recordID, persisted.signedSHA256 == record.signedSHA256,
              persisted.signedBytes == record.signedBytes else {
            throw HalleyCAdESUploadStateError.invalidMetadata
        }
        let session = URLSession(configuration: config, delegate: worker, delegateQueue: nil)
        worker.startedAt = ProcessInfo.processInfo.systemUptime
        session.uploadTask(with: request, from: payload).resume()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        redirectStatus = response.statusCode
        completionHandler(nil)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        completionHandler(challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust
                          ? .performDefaultHandling : .cancelAuthenticationChallenge, nil)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask,
                    didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        self.response = response as? HTTPURLResponse
        limitExceeded = response.expectedContentLength > Int64(HalleySigningUploadOutcomePolicy.maximumResponseBytes)
        completionHandler(limitExceeded ? .cancel : .allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        observedBytes += data.count
        guard received.count + data.count <= HalleySigningUploadOutcomePolicy.maximumResponseBytes else {
            limitExceeded = true
            dataTask.cancel(); return
        }
        received.append(data)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        var outcome = HalleySigningUploadOutcomePolicy.evaluate(response: response, body: received,
                                                                error: error, expectedHost: host)
        var outcomeSaved = true
        do { try store.saveOutcome(id, outcome: outcome) }
        catch { outcomeSaved = false; outcome = .uncertain(.transport) } // attempted rimane bloccante
        diagnostics?(HalleyCAdESHTTPDiagnostics(response: response, body: received,
            duration: ProcessInfo.processInfo.systemUptime - startedAt, error: error,
            limitExceeded: limitExceeded, redirectStatus: redirectStatus, observedBytes: observedBytes,
            outcome: outcome, outcomeSaved: outcomeSaved))
        diagnostics = nil
        session.finishTasksAndInvalidate()
        let callback = completion
        completion = nil
        let finalOutcome = outcome
        DispatchQueue.main.async { callback?(finalOutcome) }
    }
}
#endif
