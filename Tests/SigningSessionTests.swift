import Foundation

@main struct SigningSessionTests {
    static func main() throws {
        var s = HalleySigningSessionState()
        precondition(!s.approve() && !s.signed() && !s.succeed())
        precondition(s.ready() && !s.ready() && s.approve() && !s.approve())
        precondition(s.consent && s.signed() && !s.signed() && !s.cancel())
        precondition(s.succeed() && !s.succeed() && !s.approve())
        for afterApproval in [false, true] {
            var cancelled = HalleySigningSessionState()
            precondition(cancelled.ready())
            if afterApproval { precondition(cancelled.approve()) }
            precondition(cancelled.cancel() && !cancelled.signed())
            cancelled.stop(); precondition(!cancelled.approve() && !cancelled.succeed())
        }
        precondition(!BridgeSessionOffer(certificates: []).valid)
        precondition(BridgeSessionOffer(certificates: ["Certificato sintetico"]).valid)
        precondition(!BridgeSessionOffer(certificates: Array(repeating: "A", count: 129)).valid)
        func read(_ bytes: Data) throws -> BridgeSessionSelection {
            let pipe = Pipe(); try pipe.fileHandleForWriting.write(contentsOf: bytes)
            try pipe.fileHandleForWriting.close()
            return try BridgeSessionSelection.read(from: pipe.fileHandleForReading)
        }
        let selection = BridgeSessionSelection(index: 1, pin: "offline-only")
        var data = try JSONEncoder().encode(selection); data.append(10)
        let decoded = try read(data); precondition(decoded.index == 1)
        for bad in [Data(), Data("{}\n".utf8), Data("{\"version\":2,\"index\":0,\"pin\":\"x\"}\n".utf8),
                    Data("{\"version\":1,\"index\":-1,\"pin\":\"x\"}\n".utf8),
                    Data("{\"version\":1,\"index\":0,\"pin\":\"\"}\n".utf8),
                    Data(repeating: 65, count: 4096)] {
            do { _ = try read(bad); preconditionFailure("Malformed IPC accepted") } catch { }
        }
        print("PASS: single-use consent, duplicate clicks, cancellation, uncertain/terminal gates and bounded versioned PIN IPC")
    }
}
