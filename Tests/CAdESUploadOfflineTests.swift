import Foundation
import CryptoKit

@main struct CAdESUploadOfflineTests {
    static func main() throws {
        let cms = Data([0x30] + Array(repeating: 0x12, count: 63)) // sintetico, non una vera firma
        let sha = SHA256.hash(data: cms).map { String(format: "%02x", $0) }.joined()
        let id = UUID()
        let host = "comuneprova.halleyas.com"
        guard let signed = HalleyCAdESUploadRecord(
            sessionID: id, host: host, recordID: "10001",
            signedSHA256: sha, signedBytes: cms.count) else {
            fatalError("Record di prova rifiutato")
        }
        assert(signed.canStartNewUpload)
        let roundtrip = try JSONDecoder().decode(HalleyCAdESUploadRecord.self,
                                                from: JSONEncoder().encode(signed))
        assert(roundtrip.isValid && roundtrip.sessionID == id)
        assert(!roundtrip.debugDescription.contains(host))
        assert(!roundtrip.description.contains("10001"))
        assert(HalleyCAdESUploadRecord(sessionID: id, host: "bad.example",
               recordID: "10001", signedSHA256: sha, signedBytes: cms.count) == nil)
        assert(HalleyCAdESUploadRecord(sessionID: id, host: host,
               recordID: "1x01", signedSHA256: sha, signedBytes: cms.count) == nil)
        assert(HalleyCAdESUploadRecord(sessionID: id, host: host,
               recordID: "10001", signedSHA256: "invalid", signedBytes: cms.count) == nil)

        func simulate(_ outcome: HalleyCAdESSimulatedTransport) throws -> HalleyCAdESSimulationReport {
            try HalleyCAdESUploadSimulator.run(record: signed, signedDocument: cms,
                explicitIndex: 1, explicitDestination: "/ht1/test/DEST.p7m",
                filename: "FIRMA.p7m", transport: outcome)
        }
        let ok = try simulate(.http(200, endpointTrusted: true))
        assert(ok.resultingPhase == .httpAcceptedUnverified) // NON ricevuta Halley!
        assert(ok.wouldCreateFields == ["nrec", "destinazione-1", "file-1"])
        assert(ok.wouldCreateMultipartBytes > cms.count)
        assert(!ok.summary.contains(host) && !ok.summary.contains("10001"))
        assert(signed.phase == .signedLocally) // simulazione SENZA persistenza
        // Protegge anche da un .p7m sostituito mantenendo la stessa dimensione.
        var tampered = cms
        tampered[tampered.startIndex + 8] ^= 0x01
        do {
            _ = try HalleyCAdESUploadSimulator.run(
                record: signed, signedDocument: tampered, explicitIndex: 1,
                explicitDestination: "/ht1/test/DEST.p7m", filename: "FIRMA.p7m",
                transport: .http(200, endpointTrusted: true))
            fatalError("Digest differente accettato dalla simulazione")
        } catch is HalleyCAdESUploadStateError { }
        let lost = try simulate(.connectionLost)
        let rejected = try simulate(.http(500, endpointTrusted: true))
        let wrongEndpoint = try simulate(.http(200, endpointTrusted: false))
        assert(lost.resultingPhase == .uncertain)
        assert(rejected.resultingPhase == .uncertain)
        assert(wrongEndpoint.resultingPhase == .uncertain)

        var once = signed
        try once.markAttempted()
        assert(once.isValid && !once.canStartNewUpload)
        do {
            try once.markAttempted()
            fatalError("Doppio tentativo accettato")
        } catch is HalleyCAdESUploadStateError { }
        try once.observeHTTP(status: 200, trustedEndpoint: true)
        assert(once.phase == .httpAcceptedUnverified && !once.canStartNewUpload)
        let restored = try JSONDecoder().decode(HalleyCAdESUploadRecord.self,
                                                from: JSONEncoder().encode(once))
        assert(restored.isValid && !restored.canStartNewUpload)
        do {
            _ = try HalleyCAdESUploadSimulator.run(
                record: restored, signedDocument: cms, explicitIndex: 1,
                explicitDestination: "/ht1/test/DEST.p7m", filename: "FIRMA.p7m",
                transport: .connectionLost)
            fatalError("Simulazione duplicata accettata")
        } catch is HalleyCAdESUploadStateError { }
        for destination in ["x\r\nInjected", "x\nInjected", "x\u{0085}Injected"] {
            do {
                _ = try HalleyCAdESUploadSimulator.run(
                    record: signed, signedDocument: cms, explicitIndex: 1,
                    explicitDestination: destination, filename: "FIRMA.p7m",
                    transport: .connectionLost)
                fatalError("Campo HTTP alterato accettato")
            } catch is HalleySignatureError { }
        }
        print("OK: CAdES offline: stato Codable, multipart, HTTP200 non confermato, timeout, sicurezza e nessun reinvio.")
    }
}
