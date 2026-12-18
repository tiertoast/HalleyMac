import Foundation
import CryptoKit
import XCTest
@testable import HalleyMacCore

private final class MemoryStore: HalleyCAdESReturnStore {
    var record: HalleyCAdESUploadRecord
    var failClaim = false
    var duplicateClaim = false
    var omitAttempted = false
    var failSave = false
    init(_ record: HalleyCAdESUploadRecord) { self.record = record }
    func load(_ id: UUID) throws -> HalleyCAdESUploadRecord? { record }
    func claimAttempt(_ expected: HalleyCAdESUploadRecord) throws {
        if failClaim { throw HalleyCAdESUploadStateError.invalidMetadata }
        if duplicateClaim { throw HalleyCAdESUploadStateError.recordAlreadySent }
        if !omitAttempted { try record.markAttempted() }
    }
    func claimBatchAttempt(_ expected: [HalleyCAdESUploadRecord]) throws {
        if failClaim { throw HalleyCAdESUploadStateError.invalidMetadata }
        if duplicateClaim { throw HalleyCAdESUploadStateError.recordAlreadySent }
        if !omitAttempted { try record.markAttempted() }
    }
    func saveOutcome(_ id: UUID, outcome: HalleySigningUploadOutcome) throws {
        if failSave { throw HalleyCAdESUploadStateError.invalidMetadata }
        switch outcome {
        case .transportSucceeded: try record.observeHTTP(status: 200, trustedEndpoint: true)
        case .rejectedByServer: try record.transportFailedOrTimedOut()
        case .confirmedByHalley: try record.observeHTTP(status: 200, trustedEndpoint: true, confirmed: true)
        case .uncertain: try record.transportFailedOrTimedOut()
        }
    }
}

// Intercetta ogni richiesta, senza socket, DNS, Portachiavi o server Halley.
private final class OfflineProtocol: URLProtocol {
    static var count = 0
    static var status = 200
    static var fail = false
    static var responseSize = 2
    static var responseBody: Data?
    static var check: (() -> Void)?
    static var expectedSignedBytes = Data()
    static var expectedRecordID = ""
    static var expectedDestination = ""
    static var expectedFilename = ""

    private static func readBody(_ request: URLRequest) -> Data? {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var body = Data()
        var buffer = [UInt8](repeating: 0, count: 16 * 1024)
        while true {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count < 0 { return nil }
            if count == 0 { break }
            body.append(buffer, count: count)
        }
        return body
    }

    private static func multipartParts(_ body: Data, boundary: String)
        -> [(headers: String, bytes: Data)]? {
        let marker = Data("--\(boundary)".utf8)
        let headerBreak = Data("\r\n\r\n".utf8)
        var cursor = 0
        guard body.starts(with: marker + Data("\r\n".utf8)) else { return nil }
        cursor += marker.count + 2
        var parts: [(headers: String, bytes: Data)] = []

        while cursor <= body.count {
            guard let headerRange = body.range(of: headerBreak, in: cursor..<body.count) else {
                return nil
            }
            let headerData = body.subdata(in: cursor..<headerRange.lowerBound)
            let dataStart = headerRange.upperBound
            let delimiter = Data("\r\n".utf8) + marker
            guard let next = body.range(of: delimiter, in: dataStart..<body.count) else {
                return nil
            }
            let value = body.subdata(in: dataStart..<next.lowerBound)
            let headers = String(decoding: headerData, as: UTF8.self)
            parts.append((headers, value))
            cursor = next.upperBound

            guard cursor + 2 <= body.count else { return nil }
            if body.subdata(in: cursor..<cursor + 2) == Data("--".utf8) {
                cursor += 2
                guard body.subdata(in: cursor..<body.count) == Data("\r\n".utf8) else {
                    return nil
                }
                return parts
            }
            guard body.subdata(in: cursor..<cursor + 2) == Data("\r\n".utf8) else {
                return nil
            }
            cursor += 2
        }
        return nil
    }

    private static func assertUploadedMultipart(_ request: URLRequest) {
        guard let contentType = request.value(forHTTPHeaderField: "Content-Type"),
              let boundaryRange = contentType.range(of: "boundary=") else {
            fatalError("Content-Type multipart/boundary assente")
        }
        let boundary = String(contentType[boundaryRange.upperBound...])
            .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"")))
        guard !boundary.isEmpty, let body = readBody(request) else {
            fatalError("URLProtocol non ha esposto il body dell'upload task")
        }
        guard let contentLength = request.value(forHTTPHeaderField: "Content-Length"),
              Int(contentLength) == body.count else {
            fatalError("Content-Length non corrisponde ai byte del body intercettato")
        }
        guard let parts = multipartParts(body, boundary: boundary), parts.count == 3 else {
            fatalError("Struttura multipart incompleta o boundary incoerente")
        }

        func field(_ name: String) -> Data? {
            let prefix = "Content-Disposition: form-data; name=\"\(name)\""
            let matches = parts.filter { $0.headers.hasPrefix(prefix) }
            return matches.count == 1 ? matches[0].bytes : nil
        }
        guard let recordID = field("nrec"),
              String(decoding: recordID, as: UTF8.self) == expectedRecordID,
              let destination = field("destinazione-1"),
              String(decoding: destination, as: UTF8.self) == expectedDestination,
              expectedDestination.hasPrefix("/"),
              !expectedDestination.contains(".."),
              let filePart = parts.first(where: {
                  $0.headers.hasPrefix("Content-Disposition: form-data; name=\"file-1\";")
              }) else {
            fatalError("Campi nrec, destinazione-1 o file-1 mancanti o errati")
        }

        let dispositionLines = filePart.headers.components(separatedBy: "\r\n")
        guard dispositionLines.count == 2,
              dispositionLines[0] == "Content-Disposition: form-data; name=\"file-1\"; filename=\"\(expectedFilename)\"",
              dispositionLines[1] == "Content-Type: application/x-pkcs7-mime" else {
            fatalError("Filename o MIME del file-1 non corrispondono")
        }
        let digest = SHA256.hash(data: filePart.bytes).map { String(format: "%02x", $0) }.joined()
        let expectedDigest = SHA256.hash(data: expectedSignedBytes).map {
            String(format: "%02x", $0)
        }.joined()
        let signedDataOID = Data([0x06, 0x09, 0x2a, 0x86, 0x48, 0x86, 0xf7, 0x0d, 0x01, 0x07, 0x02])
        guard digest == expectedDigest,
              filePart.bytes.starts(with: Data([0x30])),
              filePart.bytes.range(of: signedDataOID) != nil,
              !filePart.bytes.starts(with: Data("%PDF-".utf8)) else {
            fatalError("file-1 non è il CMS sintetico originale o è un PDF")
        }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.count += 1
        Self.check?()
        XCTAssert(request.httpMethod == "POST")
        XCTAssert(request.url?.absoluteString == "https://test.halleyas.com/HH0:HHSHBROW.HBL")
        XCTAssert(request.value(forHTTPHeaderField: "Cookie") == "SERVER_USED=node1")
        XCTAssert(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
        Self.assertUploadedMultipart(request)
        if Self.fail {
            client?.urlProtocol(self, didFailWithError: URLError(.timedOut)); return
        }
        let response = HTTPURLResponse(url: request.url!, statusCode: Self.status,
                                       httpVersion: "HTTP/1.1", headerFields: [
                                        "Content-Type": "text/html; charset=utf-8",
                                        "Set-Cookie": "secret-cookie",
                                        "Location": "https://other.invalid/private?token=secret-token"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.responseBody ?? Data(repeating: 65, count: Self.responseSize))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

final class CAdESReturnCoordinatorTests: XCTestCase {
    func testCAdESReturnCoordinator() throws {
        let id = UUID()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(id.uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("DocumentoHalley.pdf.p7m")
        // Contenitore CMS SignedData sintetico, detached e senza signer: fixture
        // strutturale, non una firma reale né un documento operativo.
        let bytes = Data([
            0x30, 0x23, 0x06, 0x09, 0x2a, 0x86, 0x48, 0x86, 0xf7, 0x0d, 0x01, 0x07, 0x02,
            0xa0, 0x16, 0x30, 0x14, 0x02, 0x01, 0x01, 0x31, 0x00,
            0x30, 0x0b, 0x06, 0x09, 0x2a, 0x86, 0x48, 0x86, 0xf7, 0x0d, 0x01, 0x07, 0x01,
            0x31, 0x00
        ])
        try bytes.write(to: file)
        let hash = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        let record = HalleyCAdESUploadRecord(sessionID: id, host: "test.halleyas.com",
            recordID: "17", signedSHA256: hash, signedBytes: bytes.count)!
        let context = HalleyCAdESReturnContext(host: record.host, recordID: record.recordID,
            destination: "/ht1/test/DocumentoHalley.pdf.p7m", filename: file.lastPathComponent, serverUsed: "node1")
        OfflineProtocol.expectedSignedBytes = bytes
        OfflineProtocol.expectedRecordID = record.recordID
        OfflineProtocol.expectedDestination = context.destination
        OfflineProtocol.expectedFilename = context.filename
        func config() -> URLSessionConfiguration {
            let c = URLSessionConfiguration.ephemeral
            c.protocolClasses = [OfflineProtocol.self]
            return c
        }
        var lastDiagnostic: HalleyCAdESHTTPDiagnostics?
        func run(_ store: MemoryStore) throws -> HalleySigningUploadOutcome {
            var result: HalleySigningUploadOutcome?
            lastDiagnostic = nil
            OfflineProtocol.check = { XCTAssert(store.record.phase == .attempted) }
            try HalleyCAdESReturnCoordinator.send(file: file, context: context, explicitConsent: true,
                store: store, configuration: config(), diagnostics: { lastDiagnostic = $0 }) { result = $0 }
            let deadline = Date().addingTimeInterval(5)
            while result == nil && Date() < deadline {
                _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.01))
            }
            guard let result else { fatalError("Callback offline non ricevuta") }
            XCTAssert(lastDiagnostic != nil)
            return result
        }
        let success = MemoryStore(record)
        let successResult = try run(success)
        XCTAssert(successResult == .transportSucceeded)
        XCTAssert(success.record.phase == .httpAcceptedUnverified)
        XCTAssert(lastDiagnostic?.status == 200 && lastDiagnostic?.outcomeSaved == true)
        let previous = OfflineProtocol.count
        do { _ = try run(success); fatalError("Reinvio consentito") } catch { }
        XCTAssert(OfflineProtocol.count == previous)
        OfflineProtocol.responseBody = Data("{\"success\":false,\"message\":\"errore secret-person secret-token\"}".utf8)
        let applicationError = MemoryStore(record)
        let errorResult = try run(applicationError)
        XCTAssert(errorResult == .rejectedByServer)
        XCTAssert(applicationError.record.phase == .uncertain, "Un rifiuto non rende la copia eliminabile")
        XCTAssert(lastDiagnostic?.bodySummary.contains("errore") == true)
        XCTAssert(lastDiagnostic?.bodySummary.contains("secret") == false)
        OfflineProtocol.responseBody = Data()
        let empty = try run(MemoryStore(record))
        XCTAssert(empty == .transportSucceeded && lastDiagnostic?.bodySummary == "[empty]")
        OfflineProtocol.responseBody = nil
        OfflineProtocol.status = 302
        let beforeRedirect = OfflineProtocol.count
        let redirected = try run(MemoryStore(record))
        XCTAssert(redirected == .uncertain(.unexpectedStatus))
        XCTAssert(OfflineProtocol.count == beforeRedirect + 1)
        // URLProtocol non completa in modo affidabile una redirezione rifiutata.
        // Esercitiamo quindi anche il vero delegate con task MAI avviato.
        let delegate = HalleyCAdESReturnCoordinator(id: id, host: record.host, store: MemoryStore(record))
        let redirectSession = URLSession(configuration: config())
        let suspended = redirectSession.dataTask(with: URL(string: "https://test.halleyas.com/HH0:HHSHBROW.HBL")!)
        let redirectResponse = HTTPURLResponse(url: suspended.originalRequest!.url!, statusCode: 302,
            httpVersion: nil, headerFields: ["Location": "https://other.invalid/"])!
        var redirectCallback = false
        delegate.urlSession(redirectSession, task: suspended, willPerformHTTPRedirection: redirectResponse,
            newRequest: URLRequest(url: URL(string: "https://other.invalid/")!)) {
                XCTAssert($0 == nil); redirectCallback = true
            }
        XCTAssert(redirectCallback && OfflineProtocol.count == beforeRedirect + 1)
        redirectSession.invalidateAndCancel()
        for status in [201, 204, 302, 500] {
            OfflineProtocol.status = status
            let store = MemoryStore(record)
            let result = try run(store)
            XCTAssert(result == .uncertain(.unexpectedStatus))
            XCTAssert(store.record.phase == .uncertain)
        }
        OfflineProtocol.status = 200
        OfflineProtocol.fail = true
        let timeout = try run(MemoryStore(record))
        XCTAssert(timeout == .uncertain(.transport))
        XCTAssert(lastDiagnostic?.urlErrorCode == URLError.timedOut.rawValue)
        OfflineProtocol.fail = false
        OfflineProtocol.responseSize = 65537
        let oversized = try run(MemoryStore(record))
        XCTAssert(oversized != .transportSucceeded)
        XCTAssert(lastDiagnostic?.responseLimitExceeded == true)
        OfflineProtocol.responseSize = 2
        let saveFailure = MemoryStore(record); saveFailure.failSave = true
        let failedSave = try run(saveFailure)
        XCTAssert(failedSave == .uncertain(.transport))
        XCTAssert(saveFailure.record.phase == .attempted)
        XCTAssert(lastDiagnostic?.outcomeSaved == false)
        for failure in 0...2 {
            let store = MemoryStore(record)
            store.failClaim = failure == 0
            store.omitAttempted = failure == 1
            if failure == 2 { try Data(repeating: 42, count: bytes.count).write(to: file) }
            let before = OfflineProtocol.count
            do { _ = try run(store); fatalError("POST autorizzata senza verifica") } catch { }
            XCTAssert(OfflineProtocol.count == before)
        }
        try bytes.write(to: file)
        // Halley riusa un nrec già inviato: errore dedicato, nessuna POST.
        let duplicate = MemoryStore(record); duplicate.duplicateClaim = true
        let beforeDuplicate = OfflineProtocol.count
        do { _ = try run(duplicate); fatalError("POST su un record già inviato") }
        catch HalleyCAdESUploadStateError.recordAlreadySent { }
        XCTAssert(OfflineProtocol.count == beforeDuplicate)
        let before = OfflineProtocol.count
        do {
            try HalleyCAdESReturnCoordinator.send(file: file, context: context, explicitConsent: false,
                store: MemoryStore(record), configuration: config()) { _ in fatalError("Consenso ignorato") }
            fatalError("Consenso assente accettato")
        } catch { }
        XCTAssert(OfflineProtocol.count == before)
        XCTAssert(FileManager.default.fileExists(atPath: file.path))
        print("OK: POST intercettate offline, attempted prima della rete, consenso, integrità, timeout, status, cap risposta, persistenza e nessun retry.")
    }
}
