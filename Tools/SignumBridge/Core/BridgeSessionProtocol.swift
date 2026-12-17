import Foundation

// Versioned, bounded local IPC. Never log encoded selections or decoding errors.
public struct BridgeSessionOffer: Codable {
    public let version: Int
    public let certificates: [String]
    /// Solo per la cofirma: firme gia' presenti nella busta .p7m (assente per i PDF).
    public let existingSignatures: Int?
    public init(certificates: [String], existingSignatures: Int? = nil) {
        version = 1; self.certificates = certificates; self.existingSignatures = existingSignatures
    }
    public var valid: Bool {
        version == 1 && (1...128).contains(certificates.count) &&
        certificates.allSatisfy { !$0.isEmpty && $0.utf8.count <= 4096 } &&
        (existingSignatures.map { (1...32).contains($0) } ?? true)
    }
}
/// HalleyMac → helper: il documento è salvato e si può leggere. Fino a questa
/// riga il helper cerca soltanto i certificati, in parallelo al download.
public enum BridgeSessionReady {
    public static let line = Data(#"{"version":1,"ready":true}"#.utf8) + [10]
    private struct Message: Codable { let version: Int; let ready: Bool }
    public static func read(from handle: FileHandle) throws {
        var data = Data()
        while data.count < 64 {
            guard let byte = try handle.read(upToCount: 1), !byte.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
            if byte[0] == 10 {
                let message = try JSONDecoder().decode(Message.self, from: data)
                guard message.version == 1, message.ready else { throw CocoaError(.fileReadCorruptFile) }
                return
            }
            data.append(byte)
        }
        throw CocoaError(.fileReadCorruptFile)
    }
}
public struct BridgeSessionSelection: Codable {
    public let version: Int
    public let index: Int
    public var pin: String
    public init(index: Int, pin: String) { version = 1; self.index = index; self.pin = pin }
    public static func read(from handle: FileHandle) throws -> Self {
        var data = Data()
        defer { data.resetBytes(in: 0..<data.count) }
        while data.count < 4096 {
            guard let byte = try handle.read(upToCount: 1), !byte.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
            if byte[0] == 10 {
                let selection = try JSONDecoder().decode(Self.self, from: data)
                guard selection.version == 1, selection.index >= 0,
                      (1...64).contains(selection.pin.utf8.count),
                      !selection.pin.utf8.contains(where: { [0, 10, 13].contains($0) }) else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                return selection
            }
            data.append(byte)
        }
        throw CocoaError(.fileReadCorruptFile)
    }
}
