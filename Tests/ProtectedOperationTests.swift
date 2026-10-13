import Foundation

@main struct ProtectedOperationTests {
    static func main() throws {
        let id = UUID()
        let prepared = HalleyProtectedOperation(
            id: id, host: "ComuneProva.Halleyas.Com", recordID: "697")!
        assert(prepared.isValid)
        assert(prepared.host == "comuneprova.halleyas.com")
        assert(prepared.stage == .prepared)

        let encoded = try JSONEncoder().encode(prepared)
        let restored = try JSONDecoder().decode(HalleyProtectedOperation.self, from: encoded)
        assert(restored.sessionID == id)
        assert(restored.recordID == "697")
        assert(restored.isValid)
        assert(restored.stage == .prepared)

        let attempted = prepared.asAttempted()!
        assert(attempted.stage == .attempted)
        assert(attempted.isValid)
        assert(attempted.asAttempted() == nil) // irreversibile
        let attemptedRoundTrip = try JSONDecoder().decode(
            HalleyProtectedOperation.self, from: JSONEncoder().encode(attempted))
        assert(attemptedRoundTrip.stage == .attempted)

        // Fail-closed: una POST gia' tentata, tenant diverso o nrec
        // non corrispondente non deve mai autorizzare un nuovo invio.
        assert(prepared.authorizesUpload(toHost: "COMUNEPROVA.HALLEYAS.COM", recordID: "697"))
        assert(!attempted.authorizesUpload(toHost: "comuneprova.halleyas.com", recordID: "697"))
        assert(!prepared.authorizesUpload(toHost: "altroente.halleyas.com", recordID: "697"))
        assert(!prepared.authorizesUpload(toHost: "comuneprova.halleyas.com", recordID: "698"))

        assert(HalleyProtectedOperation(id: id, host: "evil.example", recordID: "697") == nil)
        assert(HalleyProtectedOperation(id: id, host: "comuneprova.halleyas.com", recordID: "") == nil)
        assert(HalleyProtectedOperation(id: id, host: "comuneprova.halleyas.com", recordID: "1A") == nil)
        assert(HalleyProtectedOperation(id: id, host: "comuneprova.halleyas.com",
                                        recordID: "12345678901234567") == nil)

        let text = String(decoding: encoded, as: UTF8.self)
        let invalidVersion = Data(text.replacingOccurrences(
            of: "\"schemaVersion\":1", with: "\"schemaVersion\":99").utf8)
        let invalid = try JSONDecoder().decode(HalleyProtectedOperation.self, from: invalidVersion)
        assert(!invalid.isValid)

        print("OK: protected operation host/nrec validation, JSON round-trip, schema rejection, monotonic attempted flag.")
    }
}
