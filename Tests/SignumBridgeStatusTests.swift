import Foundation

@main struct SignumBridgeStatusTests {
    static func main() {
        precondition(HalleySignumBridgeStatus.classify(code: 0, normalExit: true) == .success)
        precondition(HalleySignumBridgeStatus.classify(code: 1, normalExit: true) == .failed)
        precondition(HalleySignumBridgeStatus.classify(code: 2, normalExit: true) == .cancelled)
        precondition(HalleySignumBridgeStatus.classify(code: 3, normalExit: true) == .uncertain)
        precondition(HalleySignumBridgeStatus.classify(code: 0, normalExit: false) == .uncertain)
        precondition(HalleySignumBridgeStatus.classify(code: 99, normalExit: true) == .uncertain)
        print("PASS: bridge exit status, cancellation, signal and unknown result; no retry/network")
    }
}
