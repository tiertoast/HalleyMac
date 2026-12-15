import Foundation
import XCTest
@testable import HalleyMacCore

final class ProtectedOperationTests: XCTestCase {
    func testProtectedOperation() throws {
        let id = UUID()
        let prepared = HalleyProtectedOperation(
            id: id, host: "ComuneProva.Halleyas.Com", recordID: "697")!
        XCTAssert(prepared.isValid)
        XCTAssert(prepared.host == "comuneprova.halleyas.com")
        XCTAssert(prepared.stage == .prepared)

        let encoded = try JSONEncoder().encode(prepared)
        let restored = try JSONDecoder().decode(HalleyProtectedOperation.self, from: encoded)
        XCTAssert(restored.sessionID == id)
        XCTAssert(restored.recordID == "697")
        XCTAssert(restored.isValid)
        XCTAssert(restored.stage == .prepared)

        let attempted = prepared.asAttempted()!
        XCTAssert(attempted.stage == .attempted)
        XCTAssert(attempted.isValid)
        XCTAssert(attempted.asAttempted() == nil) // irreversibile
        let attemptedRoundTrip = try JSONDecoder().decode(
            HalleyProtectedOperation.self, from: JSONEncoder().encode(attempted))
        XCTAssert(attemptedRoundTrip.stage == .attempted)

        // Fail-closed: una POST gia' tentata, tenant diverso o nrec
        // non corrispondente non deve mai autorizzare un nuovo invio.
        XCTAssert(prepared.authorizesUpload(toHost: "COMUNEPROVA.HALLEYAS.COM", recordID: "697"))
        XCTAssert(!attempted.authorizesUpload(toHost: "comuneprova.halleyas.com", recordID: "697"))
        XCTAssert(!prepared.authorizesUpload(toHost: "altroente.halleyas.com", recordID: "697"))
        XCTAssert(!prepared.authorizesUpload(toHost: "comuneprova.halleyas.com", recordID: "698"))

        XCTAssert(HalleyProtectedOperation(id: id, host: "evil.example", recordID: "697") == nil)
        XCTAssert(HalleyProtectedOperation(id: id, host: "comuneprova.halleyas.com", recordID: "") == nil)
        XCTAssert(HalleyProtectedOperation(id: id, host: "comuneprova.halleyas.com", recordID: "1A") == nil)
        XCTAssert(HalleyProtectedOperation(id: id, host: "comuneprova.halleyas.com",
                                        recordID: "12345678901234567") == nil)

        let text = String(decoding: encoded, as: UTF8.self)
        let invalidVersion = Data(text.replacingOccurrences(
            of: "\"schemaVersion\":1", with: "\"schemaVersion\":99").utf8)
        let invalid = try JSONDecoder().decode(HalleyProtectedOperation.self, from: invalidVersion)
        XCTAssert(!invalid.isValid)

        print("OK: protected operation host/nrec validation, JSON round-trip, schema rejection, monotonic attempted flag.")
    }
}
