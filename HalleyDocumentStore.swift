import Foundation
import CryptoKit

// Stato locale minimo, senza dominio, nrec, URL o contenuto del documento.
// Solo le sessioni con ricevuta HTTP OK possono essere candidate alla pulizia.
enum HalleyDocumentState: String, Codable {
    case pending
    case acknowledged
    case uncertain
}

struct HalleySessionManifest: Codable {
    let schemaVersion: Int
    let sessionID: String
    let createdAt: Date
    var state: HalleyDocumentState
    var acknowledgedAt: Date?
    var uploadedSHA256: String?
}

struct HalleyCacheStatistics {
    let total: Int
    let acknowledged: Int
    let protected: Int
}

struct HalleyCleanupResult {
    let removed: Int
    let failed: Int
    let skipped: Int
}

 // Queste informazioni sono ricostruite a ogni avvio dalle copie locali.
 // Non contengono host, nrec o URL di Halley e non autorizzano un invio.
enum HalleyRecoveryState {
    case pending
    case uncertain
    case unclassified
}

struct HalleyRecoverableDocument {
    let id: UUID
    let documentURL: URL
    let state: HalleyRecoveryState
    let createdAt: Date

    // Gli invii con esito incerto o senza dati protetti non sono recuperabili.
    // Il Keychain autorizza la POST solo se nessuna precedente POST e' tentata.
    func allowsExplicitResume(with operation: HalleyProtectedOperation?) -> Bool {
        guard case .pending = state,
              let operation = operation,
              operation.isValid, operation.sessionID == id,
              operation.stage == .prepared else { return false }
        return true
    }
}

// Marker locale di sola PRESENTAZIONE: non e' una ricevuta del server, non
// autorizza invii e non contiene dati di tenant o identificativi remoti.
// Il digest evita di nascondere una copia RTF modificata dopo l'archiviazione.
private struct HalleyReviewedCopyMarker: Codable {
    let schemaVersion: Int
    let sessionID: String
    let reviewedAt: Date
    let documentSHA256: String
}

final class HalleyDocumentStore {
    static let shared = HalleyDocumentStore()
    static let manifestFilename = ".halleymac-session.json"
    static let reviewedFilename = ".halleymac-reviewed.json"
    static let documentFilename = "DocumentoHalley.RTF"

    static var documentsRoot: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/HalleyMac/Documenti",
                                    isDirectory: true)
    }

    private let fm = FileManager.default
    private let root: URL
    private let lock = NSLock()
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(root: URL = HalleyDocumentStore.documentsRoot) {
        self.root = root
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
    }

    private func sessionID(for folder: URL) -> String? {
        guard folder.deletingLastPathComponent().standardizedFileURL ==
                root.standardizedFileURL,
              folder.lastPathComponent.hasPrefix("Sessione-") else { return nil }
        let id = String(folder.lastPathComponent.dropFirst("Sessione-".count))
        guard let uuid = UUID(uuidString: id) else { return nil }
        return uuid.uuidString
    }

    private func manifestURL(in folder: URL) -> URL {
        folder.appendingPathComponent(Self.manifestFilename, isDirectory: false)
    }

    private func reviewedURL(in folder: URL) -> URL {
        folder.appendingPathComponent(Self.reviewedFilename, isDirectory: false)
    }

    private func isReviewed(folder: URL, sessionID: String, documentURL: URL) -> Bool {
        let markerURL = reviewedURL(in: folder)
        guard let values = try? markerURL.resourceValues(forKeys: [
            .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey
        ]), values.isRegularFile == true, values.isSymbolicLink != true,
              let markerSize = values.fileSize, markerSize > 0, markerSize <= 1024,
              let markerData = try? Data(contentsOf: markerURL),
              let marker = try? decoder.decode(HalleyReviewedCopyMarker.self, from: markerData),
              marker.schemaVersion == 1, marker.sessionID == sessionID,
              marker.documentSHA256.count == 64,
              let bytes = try? Data(contentsOf: documentURL) else { return false }
        return digest(bytes) == marker.documentSHA256
    }

    // L'utente puo' togliere l'avviso SENZA cancellare la copia locale e
    // SENZA segnare come riuscito un invio che resta incerto.
    // Disponibile anche per RTF legacy privi di manifest.
    func markReviewed(documentURL: URL) throws {
        lock.lock()
        defer { lock.unlock() }
        let folder = documentURL.deletingLastPathComponent()
        guard documentURL.lastPathComponent == Self.documentFilename,
              let identifier = sessionID(for: folder),
              let folderProperties = try? folder.resourceValues(forKeys: [
                .isDirectoryKey, .isSymbolicLinkKey
              ]), folderProperties.isDirectory == true,
              folderProperties.isSymbolicLink != true,
              let values = try? documentURL.resourceValues(forKeys: [
                .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey
              ]), values.isRegularFile == true, values.isSymbolicLink != true,
              let size = values.fileSize, size > 0,
              size <= HalleyUploadMessage.maximumDocumentSize,
              let bytes = try? Data(contentsOf: documentURL),
              !bytes.isEmpty, bytes.count <= HalleyUploadMessage.maximumDocumentSize else {
            throw localError("La copia da archiviare non è disponibile o non è sicura")
        }
        if let manifest = try? load(from: folder), manifest.state == .acknowledged {
            throw localError("Una copia con ricevuta OK non richiede archiviazione")
        }
        let markerURL = reviewedURL(in: folder)
        if let properties = try? markerURL.resourceValues(forKeys: [.isSymbolicLinkKey]),
           properties.isSymbolicLink == true {
            throw localError("Segnalazione locale non sicura")
        }
        let marker = HalleyReviewedCopyMarker(
            schemaVersion: 1, sessionID: identifier,
            reviewedAt: Date(), documentSHA256: digest(bytes))
        try encoder.encode(marker).write(to: markerURL, options: .atomic)
        try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: markerURL.path)
    }

    func restoreReview(documentURL: URL) throws {
        lock.lock()
        defer { lock.unlock() }
        let folder = documentURL.deletingLastPathComponent()
        guard documentURL.lastPathComponent == Self.documentFilename,
              let identifier = sessionID(for: folder),
              isReviewed(folder: folder, sessionID: identifier,
                         documentURL: documentURL) else {
            throw localError("Copia archiviata non disponibile")
        }
        try fm.removeItem(at: reviewedURL(in: folder))
    }

    private func write(_ manifest: HalleySessionManifest, to folder: URL) throws {
        let data = try encoder.encode(manifest)
        let url = manifestURL(in: folder)
        try data.write(to: url, options: .atomic)
        try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    private func load(from folder: URL) throws -> HalleySessionManifest {
        guard let id = sessionID(for: folder) else { throw localError("Cartella sessione non valida") }
        let file = manifestURL(in: folder)
        let values = try file.resourceValues(forKeys: [.isSymbolicLinkKey, .isRegularFileKey])
        guard values.isSymbolicLink != true, values.isRegularFile == true else {
            throw localError("Registro sessione non valido")
        }
        let data = try Data(contentsOf: file)
        guard data.count < 4096 else { throw localError("Registro sessione troppo grande") }
        let manifest = try decoder.decode(HalleySessionManifest.self, from: data)
        guard manifest.schemaVersion == 1, manifest.sessionID == id,
              manifest.createdAt <= Date().addingTimeInterval(60) else {
            throw localError("Registro sessione incompatibile")
        }
        return manifest
    }

    private func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private func localError(_ message: String) -> NSError {
        NSError(domain: "HalleyDocumentStore", code: 1,
                userInfo: [NSLocalizedDescriptionKey: message])
    }

    // Da richiamare prima di scrivere l'RTF e prima di avviare Word.
    func registerSession(folder: URL) throws {
        lock.lock()
        defer { lock.unlock() }
        guard let id = sessionID(for: folder) else { throw localError("Cartella non autorizzata") }
        let values = try folder.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard values.isDirectory == true, values.isSymbolicLink != true,
              !fm.fileExists(atPath: manifestURL(in: folder).path) else {
            throw localError("Cartella sessione non sicura")
        }
        try write(HalleySessionManifest(schemaVersion: 1, sessionID: id,
                                        createdAt: Date(), state: .pending,
                                        acknowledgedAt: nil, uploadedSHA256: nil), to: folder)
    }

    func markAcknowledged(documentURL: URL, uploadedContents: Data) throws {
        // Registrare l'impronta dei byte realmente spediti, non una lettura
        // successiva potenzialmente diversa dal file ancora in modifica.
        guard !uploadedContents.isEmpty, uploadedContents.count <= 25 * 1024 * 1024 else {
            throw localError("Dimensione del documento non valida")
        }
        try transition(documentURL: documentURL, to: .acknowledged,
                       uploadedSHA256: digest(uploadedContents))
    }

    func markUncertain(documentURL: URL) throws {
        try transition(documentURL: documentURL, to: .uncertain)
    }

    private func transition(documentURL: URL, to next: HalleyDocumentState,
                            uploadedSHA256: String? = nil) throws {
        lock.lock()
        defer { lock.unlock() }
        guard documentURL.lastPathComponent == Self.documentFilename else {
            throw localError("Documento locale non valido")
        }
        let folder = documentURL.deletingLastPathComponent()
        var manifest = try load(from: folder)
        // Mai declassificare un invio già confermato.
        guard manifest.state != .acknowledged else { return }
        manifest.state = next
        if next == .acknowledged {
            guard let digest = uploadedSHA256 else { throw localError("Impronta non disponibile") }
            manifest.acknowledgedAt = Date()
            manifest.uploadedSHA256 = digest
        }
        try write(manifest, to: folder)
    }

    func statistics() -> HalleyCacheStatistics {
        lock.lock()
        defer { lock.unlock() }
        let folders = sessionFolders()
        var ack = 0
        for folder in folders {
            if let record = try? load(from: folder), record.state == .acknowledged {
                ack += 1
            }
        }
        return HalleyCacheStatistics(total: folders.count, acknowledged: ack,
                                     protected: folders.count - ack)
    }

    // Elenca tutte le copie non confermate, da controllare o gia' revisionate
    // dall'utente. Il flag revisionato e' SOLO LOCALE, mai un ACK HTTP.
    func recoverableDocuments(excluding activeIDs: Set<UUID> = []) -> [HalleyRecoverableDocument] {
        protectedDocuments(excluding: activeIDs, reviewed: false)
    }

    func reviewedDocuments(excluding activeIDs: Set<UUID> = []) -> [HalleyRecoverableDocument] {
        protectedDocuments(excluding: activeIDs, reviewed: true)
    }

    private func protectedDocuments(excluding activeIDs: Set<UUID>,
                                    reviewed: Bool) -> [HalleyRecoverableDocument] {
        lock.lock()
        defer { lock.unlock() }

        var recovered: [HalleyRecoverableDocument] = []
        for folder in sessionFolders() {
            guard let identifier = sessionID(for: folder),
                  let id = UUID(uuidString: identifier),
                  !activeIDs.contains(id) else { continue }

            let file = folder.appendingPathComponent(Self.documentFilename)
            guard let values = try? file.resourceValues(forKeys: [
                .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .creationDateKey
            ]),
                  values.isRegularFile == true, values.isSymbolicLink != true,
                  let size = values.fileSize, size > 0,
                  size <= HalleyUploadMessage.maximumDocumentSize else { continue }

            let state: HalleyRecoveryState
            var createdAt = values.creationDate ?? .distantPast
            if let manifest = try? load(from: folder) {
                createdAt = manifest.createdAt
                switch manifest.state {
                case .acknowledged: continue
                case .pending: state = .pending
                case .uncertain: state = .uncertain
                }
            } else {
                // Manifest mancante o non valido: mai trattarlo come ricevuto.
                state = .unclassified
            }
            guard isReviewed(folder: folder, sessionID: identifier,
                             documentURL: file) == reviewed else { continue }
            recovered.append(HalleyRecoverableDocument(
                id: id, documentURL: file, state: state, createdAt: createdAt))
        }
        // Le copie piu' recenti, comprese quelle riapribili, devono restare
        // visibili anche se esistono molte copie storiche protette.
        return recovered.sorted {
            if $0.createdAt != $1.createdAt { return $0.createdAt > $1.createdAt }
            return $0.id.uuidString < $1.id.uuidString
        }
    }

    // ageDays=0 è consentito SOLO a seguito della conferma manuale dell'utente.
    // La pulizia automatica non deve chiamare questo metodo con 0 (che significa Mai).
    @discardableResult
    func cleanup(olderThanDays ageDays: Int) -> HalleyCleanupResult {
        lock.lock()
        defer { lock.unlock() }
        guard ageDays >= 0 else { return HalleyCleanupResult(removed: 0, failed: 0, skipped: 0) }
        let folders = sessionFolders()
        let cutoff = Date().addingTimeInterval(-TimeInterval(ageDays) * 86_400)
        var removed = 0
        var failed = 0
        var skipped = 0

        for folder in folders {
            guard let manifest = try? load(from: folder),
                  manifest.state == .acknowledged,
                  let confirmedAt = manifest.acknowledgedAt,
                  confirmedAt >= manifest.createdAt,
                  confirmedAt <= cutoff,
                  let expectedDigest = manifest.uploadedSHA256,
                  expectedDigest.count == 64 else { skipped += 1; continue }

            let file = folder.appendingPathComponent(Self.documentFilename)
            guard let fileValues = try? file.resourceValues(forKeys: [
                .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey,
                .contentModificationDateKey
            ]),
                  fileValues.isRegularFile == true, fileValues.isSymbolicLink != true,
                  let size = fileValues.fileSize, size > 0, size <= 25 * 1024 * 1024,
                  let modified = fileValues.contentModificationDate,
                  modified <= confirmedAt.addingTimeInterval(2),
                  let content = try? Data(contentsOf: file),
                  digest(content) == expectedDigest else {
                // Se la copia è stata modificata dopo l'invio, non eliminarla.
                skipped += 1
                continue
            }

            // Se l'utente ha aggiunto altri file, non cancelliamo tutta la sessione.
            guard let items = try? fm.contentsOfDirectory(at: folder,
                includingPropertiesForKeys: [.isSymbolicLinkKey], options: []),
                  Set(items.map { $0.lastPathComponent }) ==
                    Set([Self.documentFilename, Self.manifestFilename]) else {
                skipped += 1
                continue
            }
            do {
                try fm.removeItem(at: folder)
                removed += 1
            } catch {
                failed += 1
            }
        }
        return HalleyCleanupResult(removed: removed, failed: failed, skipped: skipped)
    }

    private func sessionFolders() -> [URL] {
        let root = self.root
        guard let values = try? root.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
              values.isDirectory == true, values.isSymbolicLink != true,
              let items = try? fm.contentsOfDirectory(at: root,
                  includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
                  options: []) else { return [] }
        return items.filter { folder in
            guard sessionID(for: folder) != nil,
                  let v = try? folder.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]) else {
                return false
            }
            return v.isDirectory == true && v.isSymbolicLink != true
        }
    }
}
