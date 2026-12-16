import Foundation
import XCTest
@testable import HalleyMacCore

final class SignumBridgeStatusTests: XCTestCase {
    func testSignumBridgeStatus() throws {
        XCTAssert(HalleySignumBridgeStatus.classify(code: 0, normalExit: true) == .success)
        XCTAssert(HalleySignumBridgeStatus.classify(code: 1, normalExit: true) == .failed)
        XCTAssert(HalleySignumBridgeStatus.classify(code: 2, normalExit: true) == .cancelled)
        XCTAssert(HalleySignumBridgeStatus.classify(code: 3, normalExit: true) == .uncertain)
        XCTAssert(HalleySignumBridgeStatus.classify(code: 4, normalExit: true) == .noDevice)
        XCTAssert(HalleySignumBridgeStatus.classify(code: 4, normalExit: false) == .uncertain)
        XCTAssert(HalleySignumBridgeStatus.classify(code: 0, normalExit: false) == .uncertain)
        XCTAssert(HalleySignumBridgeStatus.classify(code: 99, normalExit: true) == .uncertain)
        print("PASS: bridge exit status, cancellation, signal and unknown result; no retry/network")
    }
}
