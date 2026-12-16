import XCTest
@testable import HalleyMacCore

final class PreferencesMigrationTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "HalleyMacTests.PreferencesMigration"

    override func setUp() {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() { defaults.removePersistentDomain(forName: suite) }

    func testCopiesOnlyAppKeysOnce() {
        let legacy: [String: Any] = ["HalleyMac.documentRetentionDays": 30,
                                     "SignumLocalLastCertificate": "Firma qualificata",
                                     "NSWindow Frame Preferenze": "0 0 10 10"]
        XCTAssertEqual(HalleyPreferencesMigration.run(legacy: legacy, into: defaults), 2)
        XCTAssertEqual(defaults.integer(forKey: "HalleyMac.documentRetentionDays"), 30)
        XCTAssertEqual(defaults.string(forKey: "SignumLocalLastCertificate"), "Firma qualificata")
        XCTAssertNil(defaults.object(forKey: "NSWindow Frame Preferenze"))
        // Seconda volta: niente, anche se il vecchio dominio cambia.
        XCTAssertEqual(HalleyPreferencesMigration.run(legacy: ["HalleyMac.appearanceMode": "dark"], into: defaults), 0)
        XCTAssertNil(defaults.object(forKey: "HalleyMac.appearanceMode"))
    }

    func testKeepsValuesAlreadyInNewDomain() {
        defaults.set(7, forKey: "HalleyMac.documentRetentionDays")
        HalleyPreferencesMigration.run(legacy: ["HalleyMac.documentRetentionDays": 30], into: defaults)
        XCTAssertEqual(defaults.integer(forKey: "HalleyMac.documentRetentionDays"), 7)
    }

    func testNoLegacyDomainStillMarksDone() {
        XCTAssertEqual(HalleyPreferencesMigration.run(legacy: nil, into: defaults), 0)
        XCTAssertTrue(defaults.bool(forKey: HalleyPreferencesMigration.doneKey))
    }
}
