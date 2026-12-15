import Foundation

// Versioned adapter exit contract. Unknown exit/signal is conservative: a
// private request or output may exist. Never turns uncertainty into a retry.
enum HalleySignumBridgeStatus: Equatable {
    // noDevice: nessun token/certificato trovato prima di chiedere il PIN.
    case success, cancelled, failed, uncertain, noDevice
    static func classify(code: Int32, normalExit: Bool) -> Self {
        guard normalExit else { return .uncertain }
        switch code {
        case 0: return .success
        case 1: return .failed
        case 2: return .cancelled
        case 4: return .noDevice
        default: return .uncertain
        }
    }
}
