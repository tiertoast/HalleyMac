import Foundation

// Stato CAdES senza rete. Host/nrec e digest devono vivere esclusivamente
// nel Portachiavi: mai in UserDefaults, manifest RTF o log.
enum HalleyCAdESUploadPhase: String, Codable {
    case signedLocally, attempted, httpAcceptedUnverified, uncertain
}

enum HalleyCAdESUploadStateError: Error {
    case invalidMetadata, forbiddenTransition
    /// Il Portachiavi ha già un invio per questo host/nrec: Halley ha riusato
    /// il numero di una richiesta precedente. Nessun invio, copie locali conservate.
    case recordAlreadySent
}

struct HalleyCAdESUploadRecord: Codable, CustomStringConvertible, CustomDebugStringConvertible {
    static let currentSchema = 1
    let schemaVersion: Int
    let sessionID: UUID
    let host: String
    let recordID: String
    let signedSHA256: String
    let signedBytes: Int
    let createdAt: Date
    private(set) var phase: HalleyCAdESUploadPhase
    private(set) var attemptedAt: Date?
    // Ricevuta «ok» di Halley. Campo opzionale a parte, e non una nuova fase:
    // la Build 34 lo ignora e continua a leggere il record come httpAcceptedUnverified.
    private(set) var receiptConfirmed: Bool?

    init?(sessionID: UUID, host: String, recordID: String,
          signedSHA256: String, signedBytes: Int, createdAt: Date = Date()) {
        let normalizedHost = host.lowercased()
        guard HalleyHostPolicy.accepts(normalizedHost),
              (1...16).contains(recordID.utf8.count),
              recordID.utf8.allSatisfy({ (48...57).contains($0) }),
              signedSHA256.utf8.count == 64,
              signedSHA256.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }),
              (16...HalleyCAdESUploadDraft.maximumSignedSize).contains(signedBytes),
              createdAt <= Date().addingTimeInterval(60) else { return nil }
        schemaVersion = Self.currentSchema
        self.sessionID = sessionID
        self.host = normalizedHost
        self.recordID = recordID
        self.signedSHA256 = signedSHA256
        self.signedBytes = signedBytes
        self.createdAt = createdAt
        phase = .signedLocally
        attemptedAt = nil
    }

    var isValid: Bool {
        guard schemaVersion == Self.currentSchema,
              HalleyHostPolicy.accepts(host), host == host.lowercased(),
              (1...16).contains(recordID.utf8.count),
              recordID.utf8.allSatisfy({ (48...57).contains($0) }),
              signedSHA256.utf8.count == 64,
              signedSHA256.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }),
              (16...HalleyCAdESUploadDraft.maximumSignedSize).contains(signedBytes),
              createdAt <= Date().addingTimeInterval(60) else { return false }
        if receiptConfirmed != nil && phase != .httpAcceptedUnverified { return false }
        switch phase {
        case .signedLocally: return attemptedAt == nil
        case .attempted, .httpAcceptedUnverified, .uncertain:
            guard let attemptedAt else { return false }
            return attemptedAt >= createdAt && attemptedAt <= Date().addingTimeInterval(60)
        }
    }

    var description: String {
        "HalleyCAdESUploadRecord(phase=\(phase.rawValue), dati protetti omessi)"
    }
    var debugDescription: String { description }

    // Persistenza Keychain OBBLIGATORIA prima di qualunque futura POST.
    mutating func markAttempted(at date: Date = Date()) throws {
        guard isValid, phase == .signedLocally,
              date >= createdAt, date <= Date().addingTimeInterval(60) else {
            throw HalleyCAdESUploadStateError.forbiddenTransition
        }
        attemptedAt = date
        phase = .attempted
    }

    mutating func observeHTTP(status: Int, trustedEndpoint: Bool, confirmed: Bool = false) throws {
        guard isValid, phase == .attempted else {
            throw HalleyCAdESUploadStateError.forbiddenTransition
        }
        guard trustedEndpoint && status == 200 else { phase = .uncertain; return }
        phase = .httpAcceptedUnverified
        receiptConfirmed = confirmed ? true : nil
    }

    var isConfirmedByHalley: Bool { isValid && phase == .httpAcceptedUnverified && receiptConfirmed == true }

    mutating func transportFailedOrTimedOut() throws {
        guard isValid, phase == .attempted else {
            throw HalleyCAdESUploadStateError.forbiddenTransition
        }
        phase = .uncertain
    }

    // HTTP 200 da solo NON conferma l'acquisizione: serve il body «ok» (receiptConfirmed).
    var canStartNewUpload: Bool { isValid && phase == .signedLocally }
}
