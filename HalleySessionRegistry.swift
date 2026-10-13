import Foundation

// 0.6.0, fase 1: registro delle operazioni indipendenti, senza rete né AppKit.
// Mutare solo sul main thread quando collegato al controller macOS.
// Le copie locali e le ricevute persistenti restano responsabilità di HalleyDocumentStore.
enum HalleySessionPhase: Equatable {
    case preparing       // richiesta accettata; handshake/RTF ancora in corso
    case editing         // RTF locale assegnato e aperto da Word
    case uploading       // una sola richiesta POST consentita
    case needsAttention  // errore locale: richiede recupero/decisione esplicita
    case uncertain       // POST tentato senza conferma HTTP 200 + OK
}

enum HalleySessionRegistryError: Error, Equatable {
    case capacityReached
    case duplicateInvocation
    case duplicateOperation
    case duplicateLocalDocument
    case mismatchedHost
    case unknownSession
    case invalidTransition
}

struct HalleyEditingSession {
    let id: UUID
    let invocation: HalleyInvocation
    fileprivate(set) var instruction: HalleyInstruction?
    fileprivate(set) var localDocumentURL: URL?
    fileprivate(set) var phase: HalleySessionPhase = .preparing
}

struct HalleySessionRegistry {
    let maximumConcurrentSessions: Int
    private var records: [UUID: HalleyEditingSession] = [:]
    private var order: [UUID] = []

    init(maximumConcurrentSessions: Int = 3) {
        precondition(maximumConcurrentSessions > 0)
        self.maximumConcurrentSessions = maximumConcurrentSessions
    }

    var activeCount: Int { records.count }
    var isEmpty: Bool { records.isEmpty }
    var sessionsInAdmissionOrder: [HalleyEditingSession] {
        order.compactMap { records[$0] }
    }

    func session(id: UUID) -> HalleyEditingSession? { records[id] }

    // Non accodare automaticamente: una chiamata halley:// rifiutata deve
    // risultare visibile al chiamante per evitare timeout silenziosi del portale.
    mutating func admit(_ invocation: HalleyInvocation) throws -> UUID {
        if records.values.contains(where: {
            $0.invocation.host == invocation.host &&
            $0.invocation.instructionsURL == invocation.instructionsURL
        }) { throw HalleySessionRegistryError.duplicateInvocation }
        guard records.count < maximumConcurrentSessions else {
            throw HalleySessionRegistryError.capacityReached
        }
        let id = UUID()
        records[id] = HalleyEditingSession(id: id, invocation: invocation)
        order.append(id)
        return id
    }

    // Prima di ogni POST e senza istruzione associata la richiesta può essere
    // scartata senza creare un'operazione remota, liberando subito lo slot.
    mutating func cancelUnregistered(_ id: UUID) throws {
        guard let record = records[id] else { throw HalleySessionRegistryError.unknownSession }
        guard record.phase == .preparing && record.instruction == nil else {
            throw HalleySessionRegistryError.invalidTransition
        }
        remove(id)
    }

    // Ricontrolla sempre host e identificatori anche dopo il GET .tmp.
    // Record ID e destinazione sono confrontati SOLO nello stesso tenant.
    mutating func bind(_ instruction: HalleyInstruction, to id: UUID) throws {
        guard var record = records[id] else { throw HalleySessionRegistryError.unknownSession }
        guard record.phase == .preparing, record.instruction == nil else {
            throw HalleySessionRegistryError.invalidTransition
        }
        guard instruction.host == record.invocation.host else {
            throw HalleySessionRegistryError.mismatchedHost
        }
        if records.values.contains(where: { current in
            guard current.id != id, current.invocation.host == instruction.host,
                  let existing = current.instruction else { return false }
            return existing.recordID == instruction.recordID ||
                existing.destinationPath == instruction.destinationPath ||
                existing.documentURL == instruction.documentURL
        }) { throw HalleySessionRegistryError.duplicateOperation }
        record.instruction = instruction
        records[id] = record
    }

    // La transizione a editing non certifica che Word abbia aperto il documento:
    // il controller dovrà confermare OPEN prima di autorizzare CLOSED + upload.
    mutating func beginEditing(_ id: UUID, localDocumentURL: URL) throws {
        guard var record = records[id] else { throw HalleySessionRegistryError.unknownSession }
        guard record.phase == .preparing, record.instruction != nil,
              localDocumentURL.isFileURL else {
            throw HalleySessionRegistryError.invalidTransition
        }
        if records.values.contains(where: {
            $0.id != id && $0.localDocumentURL?.standardizedFileURL == localDocumentURL.standardizedFileURL
        }) { throw HalleySessionRegistryError.duplicateLocalDocument }
        record.localDocumentURL = localDocumentURL.standardizedFileURL
        record.phase = .editing
        records[id] = record
    }

    mutating func beginUpload(_ id: UUID) throws {
        guard var record = records[id] else { throw HalleySessionRegistryError.unknownSession }
        guard record.phase == .editing, record.instruction != nil,
              record.localDocumentURL != nil else {
            throw HalleySessionRegistryError.invalidTransition
        }
        record.phase = .uploading
        records[id] = record
    }

    // L'invio manuale è permesso dopo il monitor fallito, ma mai dopo un POST
    // incerto: in quel caso il server potrebbe avere già ricevuto il file.
    mutating func beginManualUpload(_ id: UUID) throws {
        guard var record = records[id] else { throw HalleySessionRegistryError.unknownSession }
        guard (record.phase == .editing || record.phase == .needsAttention),
              record.instruction != nil, record.localDocumentURL != nil else {
            throw HalleySessionRegistryError.invalidTransition
        }
        record.phase = .uploading
        records[id] = record
    }

    // Nessuna seconda POST in assenza di conferma. La sessione incerta conserva
    // il posto nel registro fino a una risoluzione umana esplicita.
    mutating func markUncertain(_ id: UUID) throws {
        guard var record = records[id] else { throw HalleySessionRegistryError.unknownSession }
        guard record.phase == .uploading else {
            throw HalleySessionRegistryError.invalidTransition
        }
        record.phase = .uncertain
        records[id] = record
    }

    mutating func markNeedsAttention(_ id: UUID) throws {
        guard var record = records[id] else { throw HalleySessionRegistryError.unknownSession }
        guard record.phase == .preparing || record.phase == .editing else {
            throw HalleySessionRegistryError.invalidTransition
        }
        record.phase = .needsAttention
        records[id] = record
    }

    // Solo dopo ACK HTTP 200 + OK. Non elimina la cartella del documento:
    // la pulizia persistente è gestita separatamente dal document store.
    mutating func acknowledge(_ id: UUID) throws {
        guard let record = records[id] else { throw HalleySessionRegistryError.unknownSession }
        guard record.phase == .uploading else {
            throw HalleySessionRegistryError.invalidTransition
        }
        remove(id)
    }

    // Utilizzare SOLO dopo che l'utente ha verificato la situazione in Halley
    // ed è stato informato che la copia locale resta protetta.
    mutating func releaseAfterManualReview(_ id: UUID) throws {
        guard let record = records[id] else { throw HalleySessionRegistryError.unknownSession }
        guard record.phase == .needsAttention || record.phase == .uncertain else {
            throw HalleySessionRegistryError.invalidTransition
        }
        remove(id)
    }

    private mutating func remove(_ id: UUID) {
        records.removeValue(forKey: id)
        order.removeAll { $0 == id }
    }
}
