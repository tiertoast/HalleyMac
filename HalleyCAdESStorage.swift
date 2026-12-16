import Foundation
import CryptoKit

/// Copie locali delle firme CAdES: una cartella privata per firma,
/// `Application Support/HalleyMac/Firme-CAdES/<UUID>/`.
/// - firma PDF: `<nome>.pdf` e `<nome>.pdf.p7m` affiancati;
/// - cofirma: `Originale/<nome>.p7m` (busta ricevuta) e `<nome>.p7m` (cofirmata).
/// Lo stato dell'invio vive nel Portachiavi (HalleyCAdESUploadKeychain), mai qui.
enum HalleyCAdESStorage {
    static let folderName = "Firme-CAdES"
    /// Nome della fase sperimentale, migrato una sola volta.
    static let legacyFolderName = "Firme-CAdES-Test"

    static func root(support: URL? = nil) -> URL? {
        guard let base = support ?? FileManager.default.urls(for: .applicationSupportDirectory,
                                                             in: .userDomainMask).first else { return nil }
        return base.appendingPathComponent("HalleyMac/" + folderName, isDirectory: true)
    }

    /// Sposta le copie da `Firme-CAdES-Test` a `Firme-CAdES`. Le cartelle UUID
    /// mantengono il nome, quindi i record del Portachiavi restano validi.
    @discardableResult
    static func migrateLegacyFolder(support: URL? = nil, fileManager fm: FileManager = .default) -> Int {
        guard let root = root(support: support) else { return 0 }
        let legacy = root.deletingLastPathComponent().appendingPathComponent(legacyFolderName, isDirectory: true)
        guard isPlainDirectory(legacy) else { return 0 }
        if !fm.fileExists(atPath: root.path) {
            do { try fm.moveItem(at: legacy, to: root); return (try? fm.contentsOfDirectory(atPath: root.path).count) ?? 0 }
            catch { return 0 }
        }
        var moved = 0
        for item in (try? fm.contentsOfDirectory(at: legacy, includingPropertiesForKeys: nil)) ?? [] {
            let target = root.appendingPathComponent(item.lastPathComponent)
            guard UUID(uuidString: item.lastPathComponent) != nil, !fm.fileExists(atPath: target.path) else { continue }
            if (try? fm.moveItem(at: item, to: target)) != nil { moved += 1 }
        }
        if ((try? fm.contentsOfDirectory(atPath: legacy.path)) ?? ["?"]).isEmpty { try? fm.removeItem(at: legacy) }
        return moved
    }

    struct Entry: Equatable {
        let id: UUID
        let folder: URL
        /// Documento ricevuto da Halley (PDF, o busta .p7m per la cofirma).
        let original: URL
        /// Busta firmata prodotta da HalleyMac; nil se la firma non è stata completata.
        let signed: URL?
        let isCoSign: Bool
        let createdAt: Date
        var displayName: String { original.lastPathComponent }
    }

    /// Firme presenti, dalla più recente. Ignora cartelle estranee o collegamenti.
    static func entries(root: URL, fileManager fm: FileManager = .default) -> [Entry] {
        let folders = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.creationDateKey])) ?? []
        return folders.compactMap { entry(folder: $0, fileManager: fm) }.sorted { $0.createdAt > $1.createdAt }
    }

    static func entry(folder: URL, fileManager fm: FileManager = .default) -> Entry? {
        guard let id = UUID(uuidString: folder.lastPathComponent), isPlainDirectory(folder),
              let created = try? folder.resourceValues(forKeys: [.creationDateKey]).creationDate else { return nil }
        let originalFolder = folder.appendingPathComponent(HalleyCAdESSignedFilename.originalFolder, isDirectory: true)
        if isPlainDirectory(originalFolder) {
            guard let names = try? fm.contentsOfDirectory(atPath: originalFolder.path), names.count == 1,
                  HalleySignatureSourceKind.of(names[0]) == .signedEnvelope else { return nil }
            let original = originalFolder.appendingPathComponent(names[0])
            let signed = folder.appendingPathComponent(names[0])
            return Entry(id: id, folder: folder, original: original,
                         signed: isPlainFile(signed) ? signed : nil, isCoSign: true, createdAt: created)
        }
        guard let names = try? fm.contentsOfDirectory(atPath: folder.path),
              let pdf = names.first(where: { HalleySignatureSourceKind.of($0) == .pdf }) else { return nil }
        let original = folder.appendingPathComponent(pdf)
        let signed = HalleyCAdESSignedFilename.fromSourceURL(original).map { folder.appendingPathComponent($0) }
        return Entry(id: id, folder: folder, original: original,
                     signed: signed.flatMap { isPlainFile($0) ? $0 : nil }, isCoSign: false, createdAt: created)
    }

    /// Esito mostrato nel menu. HTTP 200 non conferma l'accettazione del portale.
    static func outcomeLabel(_ entry: Entry, record: HalleyCAdESUploadRecord?, readable: Bool = true) -> String {
        guard entry.signed != nil else { return "Firma non completata" }
        guard readable else { return "Esito dell'invio non disponibile" }
        switch record?.phase {
        case nil, .signedLocally?: return "Firmato, non inviato a Halley"
        case .confirmed?: return "Ricevuto da Halley"
        case .httpAcceptedUnverified?: return "Inviato a Halley (risposta ricevuta)"
        case .attempted?, .uncertain?: return "Invio incerto: verifica in Halley"
        }
    }

    /// Pulizia con la stessa durata degli RTF (Preferenze). Elimina soltanto:
    /// - firme inviate con risposta del server (fase httpAcceptedUnverified) più
    ///   vecchie della soglia, con il .p7m identico a quello registrato e
    ///   nessun file aggiunto nella cartella;
    /// - firme mai completate (nessun .p7m e nessun record) più vecchie della soglia.
    /// Restano sempre: invii incerti o tentati, firme non inviate, record illeggibili.
    static func cleanup(root: URL, olderThanDays days: Int, now: Date = Date(),
                        record: (UUID) throws -> HalleyCAdESUploadRecord?,
                        fileManager fm: FileManager = .default) -> HalleyCleanupResult {
        guard days > 0 else { return HalleyCleanupResult(removed: 0, failed: 0, skipped: 0) }
        let cutoff = now.addingTimeInterval(-TimeInterval(days) * 86_400)
        var removed = 0, failed = 0, skipped = 0
        for item in entries(root: root, fileManager: fm) {
            let stored: HalleyCAdESUploadRecord?
            do { stored = try record(item.id) } catch { skipped += 1; continue } // Portachiavi illeggibile: conserva.
            let removable: Bool
            if let stored {
                removable = (stored.phase == .httpAcceptedUnverified || stored.phase == .confirmed)
                    && (stored.attemptedAt.map { $0 <= cutoff } ?? false)
                    && item.signed.map { signed in
                        (try? Data(contentsOf: signed)).map {
                            SHA256.hash(data: $0).map { String(format: "%02x", $0) }.joined() == stored.signedSHA256
                        } ?? false
                    } ?? false
                    && onlyExpectedFiles(item, fileManager: fm)
            } else {
                removable = item.signed == nil && item.createdAt <= cutoff && onlyExpectedFiles(item, fileManager: fm)
            }
            guard removable else { skipped += 1; continue }
            if (try? fm.removeItem(at: item.folder)) != nil { removed += 1 } else { failed += 1 }
        }
        return HalleyCleanupResult(removed: removed, failed: failed, skipped: skipped)
    }

    private static func onlyExpectedFiles(_ item: Entry, fileManager fm: FileManager) -> Bool {
        guard let top = try? fm.contentsOfDirectory(atPath: item.folder.path) else { return false }
        var expected = Set([item.isCoSign ? HalleyCAdESSignedFilename.originalFolder : item.original.lastPathComponent])
        if let signed = item.signed { expected.insert(signed.lastPathComponent) }
        guard Set(top) == expected else { return false }
        if item.isCoSign {
            let inner = try? fm.contentsOfDirectory(atPath: item.original.deletingLastPathComponent().path)
            return inner == [item.original.lastPathComponent]
        }
        return true
    }

    private static func isPlainDirectory(_ url: URL) -> Bool {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        return values?.isDirectory == true && values?.isSymbolicLink != true
    }
    private static func isPlainFile(_ url: URL) -> Bool {
        let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        return values?.isRegularFile == true && values?.isSymbolicLink != true
    }
}
