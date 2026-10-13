import Foundation

// Modello puro e verificabile offline. NON serializzare mai host/nrec nei log,
// nei manifest RTF o in UserDefaults; solo il Portachiavi salva questi campi.
enum HalleyProtectedUploadStage: String, Codable {
    case prepared       // la POST del file non e' ancora stata tentata
    case attempted      // potrebbe gia' essere stata ricevuta dal server
}

struct HalleyProtectedOperation: Codable {
    static let currentSchema = 1
    let schemaVersion: Int
    let sessionID: UUID
    let host: String
    let recordID: String
    let stage: HalleyProtectedUploadStage

    init?(id: UUID, host: String, recordID: String,
          stage: HalleyProtectedUploadStage = .prepared) {
        let host = host.lowercased()
        guard HalleyHostPolicy.accepts(host),
              !recordID.isEmpty, recordID.utf8.count <= 16,
              recordID.utf8.allSatisfy({ $0 >= 48 && $0 <= 57 }) else {
            return nil
        }
        self.schemaVersion = Self.currentSchema
        self.sessionID = id
        self.host = host
        self.recordID = recordID
        self.stage = stage
    }

    func asAttempted() -> HalleyProtectedOperation? {
        guard stage == .prepared else { return nil }
        return HalleyProtectedOperation(id: sessionID, host: host,
                                        recordID: recordID, stage: .attempted)
    }

    // Un record gia' attempted, corrotto o riferito a un altro tenant/nrec
    // non autorizza MAI una seconda POST.
    func authorizesUpload(toHost targetHost: String, recordID targetRecordID: String) -> Bool {
        isValid && stage == .prepared &&
        host == targetHost.lowercased() && recordID == targetRecordID
    }

    var isValid: Bool {
        schemaVersion == Self.currentSchema &&
        HalleyProtectedOperation(id: sessionID, host: host,
                                 recordID: recordID, stage: stage) != nil
    }
}
