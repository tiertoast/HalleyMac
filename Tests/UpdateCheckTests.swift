import Foundation
import XCTest
@testable import HalleyMacCore

final class UpdateCheckTests: XCTestCase {
    private func release(_ tag: String, _ name: String, draft: Bool = false, assets: [String] = [],
                         page: String? = nil) -> [String: Any] {
        ["tag_name": tag, "name": name, "draft": draft, "prerelease": true,
         "html_url": page ?? "https://github.com/tiertoast/HalleyMac/releases/tag/\(tag)",
         "assets": assets.map { ["name": $0] }]
    }
    private func json(_ list: [[String: Any]]) -> Data { try! JSONSerialization.data(withJSONObject: list) }

    func testNewestPublishedReleaseWins() {
        let data = json([
            release("v0.9.0-beta", "HalleyMac 0.9.0 Beta · Build 40", draft: true),
            release("v0.8.1-beta", "HalleyMac 0.8.1 Beta · Build 34 — firma digitale"),
            release("v0.8.2-beta", "HalleyMac 0.8.2 Beta", assets: ["HalleyMac-0.8.2-beta-build36-universal.dmg"]),
            release("v0.6.1-beta", "HalleyMac 0.6.1 Beta · Build 21"),
        ])
        let newest = HalleyUpdateCheck.newest(in: data)
        XCTAssertEqual(newest?.version, "0.8.2"); XCTAssertEqual(newest?.build, 36)
        XCTAssertEqual(newest?.menuTitle, "Nuova versione disponibile: 0.8.2 Build 36…")
    }

    func testComparison() {
        let u = HalleyAvailableUpdate(version: "0.8.1", build: 35, pageURL: URL(string: "https://github.com/tiertoast/HalleyMac/releases/tag/v0.8.1-beta")!)
        XCTAssertTrue(HalleyUpdateCheck.isNewer(u, thanVersion: "0.8.1", build: 34))
        XCTAssertFalse(HalleyUpdateCheck.isNewer(u, thanVersion: "0.8.1", build: 35))
        XCTAssertFalse(HalleyUpdateCheck.isNewer(u, thanVersion: "0.9", build: 1))
        XCTAssertTrue(HalleyUpdateCheck.isNewer(u, thanVersion: "0.8.0", build: 99))
    }

    func testParsing() {
        XCTAssertEqual(HalleyUpdateCheck.parseBuild("HalleyMac 0.8.1 Beta · Build 34"), 34)
        XCTAssertEqual(HalleyUpdateCheck.parseBuild("HalleyMac-0.8.1-beta-build34-universal.dmg"), 34)
        XCTAssertNil(HalleyUpdateCheck.parseBuild("HalleyMac 0.7 CAdES"))
        XCTAssertEqual(HalleyUpdateCheck.version(fromTag: "v0.8.1-beta"), "0.8.1")
        XCTAssertEqual(HalleyUpdateCheck.version(fromTag: "v0.7.0-cades-e2e-20261016"), "0.7.0")
        XCTAssertNil(HalleyUpdateCheck.version(fromTag: "v0.x.1"))
        XCTAssertNil(HalleyUpdateCheck.version(fromTag: "latest"))
    }

    func testOnlyThisRepositoryPagesAreOpened() {
        let data = json([release("v9.0.0", "Build 99", page: "https://evil.example/tiertoast/HalleyMac/releases/tag/v9")])
        XCTAssertNil(HalleyUpdateCheck.newest(in: data))
        XCTAssertFalse(HalleyUpdateCheck.trustedPage(URL(string: "https://github.com/altro/HalleyMac/releases/tag/v1")!))
        XCTAssertFalse(HalleyUpdateCheck.trustedPage(URL(string: "http://github.com/tiertoast/HalleyMac/releases/tag/v1")!))
        XCTAssertTrue(HalleyUpdateCheck.trustedPage(URL(string: "https://github.com/tiertoast/HalleyMac/releases/tag/v0.8.1-beta")!))
    }

    func testGarbageIsIgnored() {
        XCTAssertNil(HalleyUpdateCheck.newest(in: Data("<html>rate limit</html>".utf8)))
        XCTAssertNil(HalleyUpdateCheck.newest(in: Data(count: HalleyUpdateCheck.maximumBytes + 1)))
    }
}
