import Foundation

// Versioned adapter exit contract. Unknown exit/signal is conservative: a
// private request or output may exist. Never turns uncertainty into a retry.
enum HalleySignumBridgeStatus: Equatable {
    case success, cancelled, failed, uncertain
    static func classify(code: Int32, normalExit: Bool) -> Self {
        guard normalExit else { return .uncertain }
        switch code {
        case 0: return .success
        case 1: return .failed
        case 2: return .cancelled
        default: return .uncertain
        }
    }
}
