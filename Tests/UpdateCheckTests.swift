import Foundation
import XCTest
@testable import HalleyMacCore

final class UpdateCheckTests: XCTestCase {
    private func release(_ tag: String, _ name: String, draft: Any? = false, assets: [String] = []) -> [String: Any] {
        var r: [String: Any] = ["tag_name": tag, "name": name, "prerelease": true,
                                "html_url": "https://github.com/tiertoast/HalleyMac/releases/download/x/evil.dmg",
                                "assets": assets.map { ["name": $0] }]
        if let draft { r["draft"] = draft }
        return r
    }
    private func json(_ list: [[String: Any]]) -> Data { try! JSONSerialization.data(withJSONObject: list) }
    private func evaluate(_ data: Data, status: Int = 200, version: String = "0.8.1", build: Int = 35) -> HalleyUpdateCheckResult {
        HalleyUpdateCheck.evaluate(status: status, data: data, currentVersion: version, currentBuild: build)
    }

    func testNewestPublishedReleaseWins() {
        let data = json([
            release("v0.9.0-beta", "HalleyMac 0.9.0 Beta · Build 40", draft: true),
            release("v0.9.1-beta", "HalleyMac 0.9.1 Beta · Build 41", draft: nil),
            release("v0.8.1-beta", "HalleyMac 0.8.1 Beta · Build 34 — firma digitale"),
            release("v0.8.2-beta", "HalleyMac 0.8.2 Beta", assets: ["HalleyMac-0.8.2-beta-build36-universal.dmg", "DMG_SHA256SUMS.txt"]),
        ])
        guard case .available(let u) = evaluate(data) else { return XCTFail() }
        XCTAssertEqual(u.version, "0.8.2"); XCTAssertEqual(u.build, 36)
        XCTAssertEqual(u.pageURL.absoluteString, "https://github.com/tiertoast/HalleyMac/releases/tag/v0.8.2-beta",
                       "La pagina si costruisce dal tag, mai da html_url")
    }

    func testResultKinds() {
        XCTAssertEqual(evaluate(json([release("v0.8.1-beta", "HalleyMac 0.8.1 Beta · Build 34")])), .upToDate)
        XCTAssertEqual(evaluate(json([])), .upToDate)
        XCTAssertEqual(evaluate(Data("<html>rate limit</html>".utf8)), .invalidResponse)
        XCTAssertEqual(evaluate(Data()), .invalidResponse)
        XCTAssertEqual(evaluate(Data(count: HalleyUpdateCheck.maximumBytes + 1)), .invalidResponse)
        XCTAssertEqual(evaluate(Data("[]".utf8), status: 403), .unreachable)
        XCTAssertEqual(evaluate(Data("[]".utf8), status: 429), .unreachable)
    }

    func testComparison() {
        let u = HalleyAvailableUpdate(version: "0.8.1", build: 36, tag: "v0.8.1-beta")
        XCTAssertTrue(HalleyUpdateCheck.isNewer(u, thanVersion: "0.8.1", build: 35))
        XCTAssertFalse(HalleyUpdateCheck.isNewer(u, thanVersion: "0.8.1", build: 36))
        XCTAssertFalse(HalleyUpdateCheck.isNewer(u, thanVersion: "0.9", build: 1))
        XCTAssertTrue(HalleyUpdateCheck.isNewer(u, thanVersion: "0.8.0", build: 99))
        XCTAssertFalse(HalleyUpdateCheck.isNewer(u, thanVersion: "0.x", build: 1), "Versione locale illeggibile: nessun avviso")
    }

    func testStrictBuildAndVersionParsing() {
        XCTAssertEqual(HalleyUpdateCheck.build(title: "HalleyMac 0.8.1 Beta · Build 34 — firma digitale", assets: []), 34)
        XCTAssertEqual(HalleyUpdateCheck.build(title: nil, assets: ["HalleyMac-0.8.1-beta-build34-universal.dmg"]), 34)
        XCTAssertNil(HalleyUpdateCheck.build(title: "HalleyMac · Build 123456", assets: []))
        XCTAssertNil(HalleyUpdateCheck.build(title: "rebuild45", assets: []))
        XCTAssertNil(HalleyUpdateCheck.build(title: nil, assets: ["notes-build45.txt"]))
        XCTAssertNil(HalleyUpdateCheck.build(title: "Build 34", assets: ["HalleyMac-0.8.1-beta-build35-universal.dmg"]),
                     "Titolo e DMG discordi: release ignorata")
        XCTAssertEqual(HalleyUpdateCheck.version(fromTag: "v0.7.0-cades-e2e-20261016"), "0.7.0")
        XCTAssertNil(HalleyUpdateCheck.version(fromTag: "v0.x.1"))
        XCTAssertNil(HalleyUpdateCheck.version(fromTag: "v99999999999999999999.1"))
        XCTAssertNil(HalleyUpdateCheck.version(fromTag: "v1.0/../../x"))
    }

    func testOnlyReleaseTagPagesAreOpened() {
        XCTAssertTrue(HalleyUpdateCheck.trustedPage(URL(string: "https://github.com/tiertoast/HalleyMac/releases/tag/v0.8.1-beta")!))
        for bad in ["https://github.com/tiertoast/HalleyMac/releases/download/v1/asset.dmg",
                    "https://github.com/tiertoast/HalleyMac/releases/new",
                    "https://github.com/tiertoast/HalleyMac/releases/tag/v1?x=1",
                    "https://github.com/altro/HalleyMac/releases/tag/v1",
                    "http://github.com/tiertoast/HalleyMac/releases/tag/v1",
                    "https://evil.example/tiertoast/HalleyMac/releases/tag/v1"] {
            XCTAssertFalse(HalleyUpdateCheck.trustedPage(URL(string: bad)!), bad)
        }
    }

    func testDailyScheduleSurvivesRestarts() {
        let now = Date()
        XCTAssertTrue(HalleyUpdateMemory.isDue(lastAttempt: nil, now: now))
        XCTAssertFalse(HalleyUpdateMemory.isDue(lastAttempt: now.addingTimeInterval(-3600), now: now))
        XCTAssertTrue(HalleyUpdateMemory.isDue(lastAttempt: now.addingTimeInterval(-25 * 3600), now: now))
        XCTAssertTrue(HalleyUpdateMemory.isDue(lastAttempt: now.addingTimeInterval(3 * 86400), now: now), "Orologio spostato indietro")
    }

    func testRememberedNoticeOnlyIfStillNewer() {
        let defaults = UserDefaults(suiteName: "UpdateCheckTests-\(UUID())")!
        HalleyUpdateMemory.remember(HalleyAvailableUpdate(version: "0.8.1", build: 36, tag: "v0.8.1-beta"), defaults: defaults)
        XCTAssertEqual(HalleyUpdateMemory.lastFound(currentVersion: "0.8.1", currentBuild: 35, defaults: defaults)?.build, 36)
        XCTAssertNil(HalleyUpdateMemory.lastFound(currentVersion: "0.8.1", currentBuild: 36, defaults: defaults))
        defaults.set(["tag": "v0.8.1-beta", "version": "0.9", "build": 99], forKey: HalleyUpdateMemory.lastFoundKey)
        XCTAssertNil(HalleyUpdateMemory.lastFound(currentVersion: "0.8.1", currentBuild: 35, defaults: defaults))
    }
}
