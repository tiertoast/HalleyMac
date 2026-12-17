import AppKit
import Foundation
import CryptoKit
import XCTest
@testable import HalleyMacCore

// Firma di più file: dati sintetici, helper fittizi, nessuna rete né token.
final class BatchSigningTests: XCTestCase {
    let host = "comuneprova.halleyas.com"

    func instructions(list: String = "HP2C000010.tmp", arg5: String = "/ht1/amb/FTPC000099.pdf") -> String {
        "nrec=512&funz=firma&arg1=https://\(host)/halley//ht1/amb/\(list)" +
        "&arg2=firma_digitale.exe 4 \"bit4ipki.dll\" \"0\" \"C:\\h\\tmp\\\(list)\" \"12345678\" \"c:\\h\\tmp\" \"\" \"\" \"c:\\h\\tmp\\outfirma.txt\"" +
        "&arg3=4.4.1.0&arg4=1.0.50&arg5=\(arg5)&arg6=&arg7=0&arg8=1" +
        "&arg9=https://\(host)/halley//u/ghx/FIRMANEW/zip32.zip&argx=https://\(host)/halley//u/ghx/FIRMANEW/zip64.zip" +
        "\r\nnrec=513&funz=fdele&arg1=c:\\h\\log_script.txt&arg2=0&arg3=0&arg4=0&arg5=0\r\n"
    }
    var halleyInvocation: String {
        "halley://\(host)/HPlugin_2?verzip=5.5.12.0&vhp2=1.0.1.2&nomezip=client.zip&prot=https&tipofunz=all_exec&fileistr=https://\(host)/halley//ht1/amb/HP2C000011.tmp&ap=AP22"
    }
    func list(_ names: [String]) -> Data {
        Data((names.map { "https://\(host)/halley//ht1/amb/\($0)" }.joined(separator: "\r\n") + "\r\n").utf8)
    }

    func testRejectionCodeHasNoValues() throws {
        let doc = try HalleyLocalSignatureBatchInput.documents(in: list(["FTPC000001.pdf"]), host: host)[0]
        let ok = HalleyCAdESReturnContext.batchRejectionCode(instructions: instructions(), invocation: halleyInvocation,
                                                             signedFilename: "FTPC000001.pdf.p7m", listItem: doc)
        XCTAssert(ok.hasSuffix("ESITO=OK"), ok)
        let bad = HalleyCAdESReturnContext.batchRejectionCode(instructions: instructions(arg5: "/ht1/amb/x/FTPC000099.pdf"),
            invocation: halleyInvocation, signedFilename: "FTPC000001.pdf.p7m", listItem: doc)
        XCTAssert(bad.contains("CARTELLA_UGUALE=0") && bad.hasSuffix("ESITO=unsafeDestination"), bad)
        for secret in [host, "amb", "FTPC", "512"] { XCTAssertFalse(ok.contains(secret) || bad.contains(secret), secret) }
    }

    func testBatchInputAndList() throws {
        let input = try HalleyLocalSignatureBatchInput.parse(instructions(), host: host)
        XCTAssertEqual(input.recordID, "512")
        XCTAssertEqual(input.listURL.lastPathComponent, "HP2C000010.tmp")
        XCTAssertEqual(input.halleyPIN, "12345678", "PIN fittizio dalla riga di comando con l'elenco")
        XCTAssertFalse(String(describing: input).contains("12345678"))
        // La firma singola continua a rifiutare un .tmp.
        XCTAssertThrowsError(try HalleyLocalSignatureInput.parse(instructions(), host: host))

        let docs = try HalleyLocalSignatureBatchInput.documents(in: list(["FTPC000001.pdf", "FTPC000002.pdf"]), host: host)
        XCTAssertEqual(docs.map(\.lastPathComponent), ["FTPC000001.pdf", "FTPC000002.pdf"])
        for bad in [Data(), list(["A.pdf", "a.PDF"]), list(["A.pdf", "A.doc"]),
                    Data("https://altro.halleyas.com/halley//ht1/amb/A.pdf\r\n".utf8),
                    Data("https://\(host)/halley//ht1/amb/A.pdf?x=1\r\n".utf8),
                    list((1...11).map { "D\($0).pdf" })] {
            XCTAssertThrowsError(try HalleyLocalSignatureBatchInput.documents(in: bad, host: host))
        }
    }

    func testEachDocumentReturnsToItsOwnName() throws {
        let docs = try HalleyLocalSignatureBatchInput.documents(in: list(["FTPC000001.pdf", "FTPC000002.p7m"]), host: host)
        let contexts = try docs.map {
            try HalleyCAdESReturnContext.resolve(instructions: instructions(), invocation: halleyInvocation,
                signedFilename: HalleyCAdESSignedFilename.fromSourceURL($0)!, listItem: $0)
        }
        XCTAssertEqual(contexts.map(\.destination), ["/ht1/amb/FTPC000001.pdf.p7m", "/ht1/amb/FTPC000002.p7m"])
        XCTAssert(contexts.allSatisfy { $0.recordID == "512" && $0.host == host && $0.serverUsed == "AP22" })
        // arg5 nella forma «nome.» (osservata 2026-12-16): stessa cartella, nome di ciascun documento.
        let dotted = try docs.map {
            try HalleyCAdESReturnContext.resolve(instructions: instructions(arg5: "/ht1/amb/FTPC000099."),
                invocation: halleyInvocation, signedFilename: HalleyCAdESSignedFilename.fromSourceURL($0)!, listItem: $0)
        }
        XCTAssertEqual(dotted.map(\.destination), ["/ht1/amb/FTPC000001.pdf.p7m", "/ht1/amb/FTPC000002.p7m"])
        // arg5 in un'altra cartella o che nomina una cartella: nessuna destinazione.
        for arg5 in ["/ht1/altro/FTPC000099.pdf", "/ht1/altro/FTPC000099.", "/ht1/amb/x/FTPC000099.", "/ht1/amb/"] {
            XCTAssertThrowsError(try HalleyCAdESReturnContext.resolve(instructions: instructions(arg5: arg5),
                invocation: halleyInvocation, signedFilename: "FTPC000001.pdf.p7m", listItem: docs[0]))
        }
        // Senza listItem l'elenco .tmp non è un documento.
        XCTAssertThrowsError(try HalleyCAdESReturnContext.resolve(instructions: instructions(),
            invocation: halleyInvocation, signedFilename: "FTPC000001.pdf.p7m"))
    }

    func testBatchMultipartHasEveryFile() throws {
        let body = try HalleyCAdESUploadDraft.batchBody(recordID: "512", items: [
            (Data([0x30, 1, 2]), "FTPC000001.pdf.p7m", "/ht1/amb/FTPC000001.pdf.p7m"),
            (Data([0x30, 3, 4]), "FTPC000002.pdf.p7m", "/ht1/amb/FTPC000002.pdf.p7m")], boundary: "BatchTest-0001")
        let text = String(decoding: body, as: UTF8.self)
        for needle in ["name=\"nrec\"\r\n\r\n512", "name=\"destinazione-1\"\r\n\r\n/ht1/amb/FTPC000001.pdf.p7m",
                       "name=\"destinazione-2\"\r\n\r\n/ht1/amb/FTPC000002.pdf.p7m",
                       "name=\"file-1\"; filename=\"FTPC000001.pdf.p7m\"", "name=\"file-2\"; filename=\"FTPC000002.pdf.p7m\""] {
            XCTAssert(text.contains(needle), needle)
        }
        XCTAssert(text.range(of: "destinazione-2")!.lowerBound < text.range(of: "file-1")!.lowerBound,
                  "parametri prima degli allegati, come Chilkat")
        XCTAssertThrowsError(try HalleyCAdESUploadDraft.batchBody(recordID: "512", items: [
            (Data([0x30]), "A.p7m", "/ht1/amb/A.p7m"), (Data([0x30]), "a.P7M", "/ht1/amb/a.P7M")], boundary: "BatchTest-0001"))
    }

    // Finestra unica: una conferma, poi stesso certificato (per nome) e stesso PIN per ogni documento.
    func testOneConfirmationSignsEveryDocument() throws {
        NSApplication.shared.setActivationPolicy(.accessory)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("HalleyBatch-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        for scenario in ["ok", "certificate-gone", "first-fails"] {
            let helper = root.appendingPathComponent(scenario)
            let log = root.appendingPathComponent(scenario + ".selections")
            let counter = root.appendingPathComponent(scenario + ".count")
            // Dal secondo avvio l'ordine dei certificati cambia: conta l'etichetta, non la posizione.
            let first = "{\"version\":1,\"certificates\":[\"Mario Rossi — token A\",\"Mario Rossi — token B\"]}"
            let later = scenario == "certificate-gone"
                ? "{\"version\":1,\"certificates\":[\"Mario Rossi — token A\"]}"
                : "{\"version\":1,\"certificates\":[\"Mario Rossi — token B\",\"Mario Rossi — token A\"]}"
            let failCode = scenario == "first-fails" ? 1 : 0
            let script = """
            #!/bin/bash
            n=$(cat '\(counter.path)' 2>/dev/null || echo 0); n=$((n+1)); echo $n > '\(counter.path)'
            IFS= read -r ready || exit 2
            [ -s "$2" ] || exit 1
            if [ $n -eq 1 ]; then printf '%s\\n' '\(first)'; else printf '%s\\n' '\(later)'; fi
            IFS= read -r selection || exit 2
            printf '%s\\n' "$selection" >> '\(log.path)'
            printf '\\060abcdefghijklmnop' > "$3"
            if [ $n -eq 1 ]; then exit \(failCode); fi
            exit 0
            """
            try script.write(to: helper, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: helper.path)
            let coordinator = HalleySignumLocalCoordinator(helperURL: helper, storageRoot: root,
                defaults: UserDefaults(suiteName: "HalleyMacTests." + UUID().uuidString)!, notifySuccess: {})
            var result: Result<[URL], Error>?
            let docs = ["FTPC000001.pdf", "FTPC000002.pdf", "FTPC000003.pdf"].map {
                URL(string: "https://example.invalid/halley//ht1/amb/\($0)")!
            }
            coordinator.beginBatch(documents: docs, halleyPIN: "PIN-sintetico", destination: "example.invalid — 3 file .p7m",
                download: { _, done in done(.success(Data("%PDF-offline".utf8))) },
                completion: { result = $0 })
            let window = NSApp.windows.first { $0.isVisible && $0.title == "HalleyMac — Firma documenti" }!
            let all = SigningWindowTests().views(window.contentView!)
            XCTAssert(all.compactMap { $0 as? NSTextField }.contains { $0.stringValue == "Firma 3 documenti e restituisci a Halley" })
            let button = all.compactMap { $0 as? NSButton }.first { $0.title == "Firma e carica" }!
            let popup = all.compactMap { $0 as? NSPopUpButton }.first!
            SigningWindowTests().spin { button.isEnabled }
            popup.selectItem(withTitle: "Mario Rossi — token B")
            button.performClick(nil)
            SigningWindowTests().spin { result != nil }
            let selections = ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n")
            switch scenario {
            case "ok":
                let files = try result!.get()
                XCTAssertEqual(files.map(\.lastPathComponent), ["FTPC000001.pdf.p7m", "FTPC000002.pdf.p7m", "FTPC000003.pdf.p7m"])
                XCTAssertEqual(selections.count, 3)
                XCTAssert(selections.allSatisfy { $0.contains("PIN-sintetico") })
                XCTAssert(selections[0].contains("\"index\":1") && selections[1].contains("\"index\":0")
                          && selections[2].contains("\"index\":0"), "token B per etichetta")
                XCTAssert(coordinator.hasExplicitConsent && coordinator.isBusy)
                coordinator.uploadSucceeded()
                XCTAssert(!coordinator.isBusy)
            default:
                guard case .failure = result! else { return XCTFail("\(scenario) deve fermarsi") }
                XCTAssertEqual(selections.count, 1, "nessun documento firmato dopo l'errore")
                XCTAssert(coordinator.isBusy)
                all.compactMap { $0 as? NSButton }.first { $0.title == "Chiudi" }?.performClick(nil)
                XCTAssert(!coordinator.isBusy)
            }
        }
    }

    // Un solo POST con tutti i file; un solo claim; ogni record attempted e poi con esito.
    func testOneUploadForAllFiles() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("HalleyBatchUp-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = BatchStore()
        var files: [URL] = [], contexts: [HalleyCAdESReturnContext] = []
        let docs = try HalleyLocalSignatureBatchInput.documents(in: list(["FTPC000001.pdf", "FTPC000002.pdf"]), host: host)
        for (i, doc) in docs.enumerated() {
            let id = UUID()
            let folder = root.appendingPathComponent(id.uuidString)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let name = HalleyCAdESSignedFilename.fromSourceURL(doc)!
            let bytes = Data([0x30] + Array(repeating: UInt8(65 + i), count: 40))
            let file = folder.appendingPathComponent(name)
            try bytes.write(to: file)
            store.records[id] = HalleyCAdESUploadRecord(sessionID: id, host: host, recordID: "512",
                signedSHA256: SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined(),
                signedBytes: bytes.count)!
            files.append(file)
            contexts.append(try HalleyCAdESReturnContext.resolve(instructions: instructions(), invocation: halleyInvocation,
                                                                 signedFilename: name, listItem: doc))
        }
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [BatchProtocol.self]
        BatchProtocol.requests = 0
        var outcome: HalleySigningUploadOutcome?
        try HalleyCAdESReturnCoordinator.sendBatch(files: files, contexts: contexts, explicitConsent: true,
            store: store, configuration: config, diagnostics: { _ in }) { outcome = $0 }
        let deadline = Date().addingTimeInterval(8)
        while outcome == nil && Date() < deadline { RunLoop.current.run(until: Date().addingTimeInterval(0.01)) }
        XCTAssertNotNil(outcome)
        XCTAssertEqual(BatchProtocol.requests, 1)
        XCTAssertEqual(store.claims, 1)
        XCTAssert(BatchProtocol.lastBody.contains("name=\"file-2\"; filename=\"FTPC000002.pdf.p7m\""))
        XCTAssert(store.records.values.allSatisfy { $0.phase != .signedLocally && $0.phase != .attempted })
        // Secondo invio dello stesso nrec: rifiutato prima della rete.
        XCTAssertThrowsError(try HalleyCAdESReturnCoordinator.sendBatch(files: files, contexts: contexts,
            explicitConsent: true, store: store, configuration: config, diagnostics: { _ in }) { _ in })
        XCTAssertEqual(BatchProtocol.requests, 1)
        // Senza consenso esplicito: nessun invio.
        XCTAssertThrowsError(try HalleyCAdESReturnCoordinator.sendBatch(files: files, contexts: contexts,
            explicitConsent: false, store: store, configuration: config) { _ in })
    }
}

private final class BatchStore: HalleyCAdESReturnStore {
    var records: [UUID: HalleyCAdESUploadRecord] = [:]
    var claims = 0
    func load(_ id: UUID) throws -> HalleyCAdESUploadRecord? { records[id] }
    func claimAttempt(_ expected: HalleyCAdESUploadRecord) throws { throw HalleyCAdESUploadStateError.invalidMetadata }
    func claimBatchAttempt(_ expected: [HalleyCAdESUploadRecord]) throws {
        claims += 1
        for item in expected { try records[item.sessionID]!.markAttempted() }
    }
    func saveOutcome(_ id: UUID, outcome: HalleySigningUploadOutcome) throws {
        switch outcome {
        case .transportSucceeded: try records[id]!.observeHTTP(status: 200, trustedEndpoint: true)
        case .rejectedByServer: try records[id]!.transportFailedOrTimedOut()
        case .confirmedByHalley: try records[id]!.observeHTTP(status: 200, trustedEndpoint: true, confirmed: true)
        case .uncertain: try records[id]!.transportFailedOrTimedOut()
        }
    }
}

private final class BatchProtocol: URLProtocol {
    static var requests = 0
    static var lastBody = ""
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.requests += 1
        var body = request.httpBody ?? Data()
        if body.isEmpty, let stream = request.httpBodyStream {
            stream.open(); defer { stream.close() }
            var buffer = [UInt8](repeating: 0, count: 16 * 1024)
            while true { let n = stream.read(&buffer, maxLength: buffer.count); if n <= 0 { break }; body.append(buffer, count: n) }
        }
        Self.lastBody = String(decoding: body, as: UTF8.self)
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [:])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data("OK".utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}
