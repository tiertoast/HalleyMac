import Foundation

// Single-use consent and terminal result gate. No retry transition exists.
struct HalleySigningSessionState {
    enum Phase: Equatable { case loading, ready, signing, uploading, finished, stopped }
    private(set) var phase: Phase = .loading
    private(set) var consent = false
    private(set) var cancellationRequested = false
    mutating func ready() -> Bool {
        guard phase == .loading, !cancellationRequested else { return false }
        phase = .ready; return true
    }
    mutating func approve() -> Bool {
        guard phase == .ready, !cancellationRequested else { return false }
        consent = true; phase = .signing; return true
    }
    mutating func signed() -> Bool {
        guard phase == .signing, consent, !cancellationRequested else { return false }
        phase = .uploading; return true
    }
    mutating func succeed() -> Bool {
        guard phase == .uploading else { return false }
        phase = .finished; return true
    }
    mutating func cancel() -> Bool {
        guard phase == .loading || phase == .ready || phase == .signing else { return false }
        cancellationRequested = true; return true
    }
    mutating func stop() { if phase != .finished { phase = .stopped } }
}
