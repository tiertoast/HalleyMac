import Foundation
import CryptoKit
import Security

// Portachiavi CAdES separato dalla gestione Word.
// La copia .p7m vive nella cartella privata Firme-CAdES/<UUID> (HalleyCAdESStorage).
// Solo identificativo Halley, host, hash e stato sono persistiti qui.
final class HalleyCAdESUploadKeychain {
    static let shared = HalleyCAdESUploadKeychain()
    // Nome storico del servizio, da non cambiare: conserva i blocchi anti-reinvio
    // e gli invii da recuperare creati dalle versioni precedenti.
    private let service = "it.local.halleymac.cades-upload.v1"

    private func query(_ id: UUID) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: id.uuidString]
    }

    private func problem(_ status: OSStatus) -> NSError {
        NSError(domain: "HalleyMac.CAdESKeychain", code: Int(status),
                userInfo: [NSLocalizedDescriptionKey:
                    "Stato protetto della firma non disponibile. Il documento resta sul Mac; nessun invio autorizzato."])
    }

    func load(_ id: UUID) throws -> HalleyCAdESUploadRecord? {
        var request = query(id)
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw problem(status) }
        guard let data = result as? Data, data.count <= 2048,
              let record = try? JSONDecoder().decode(HalleyCAdESUploadRecord.self, from: data),
              record.sessionID == id, record.isValid else { throw problem(errSecDecode) }
        return record
    }

    /// Lettura per menu e pulizia: non mostra mai la richiesta del Portachiavi.
    /// Gli elementi creati da una build con firma del codice diversa risultano
    /// illeggibili (errore) invece di chiedere il permesso uno per uno.
    /// API deprecata ma necessaria: con kSecUseAuthenticationUIFail la richiesta compare comunque.
    func loadWithoutPrompt(_ id: UUID) throws -> HalleyCAdESUploadRecord? {
        Self.promptLock.lock(); defer { Self.promptLock.unlock() }
        SecKeychainSetUserInteractionAllowed(false)
        defer { SecKeychainSetUserInteractionAllowed(true) }
        return try load(id)
    }
    private static let promptLock = NSLock()

    // Dopo la verifica CMS eseguita da Signum. Non tocca Word e non invia nulla.
    func registerSignedFile(_ file: URL, host: String, recordID: String) throws {
        guard let root = HalleyCAdESStorage.root() else { throw problem(errSecParam) }
        let folder = file.deletingLastPathComponent()
        // Il firmato deve avere il nome derivato dall'originale presente nella
        // medesima cartella privata (PDF accanto, .p7m cofirmato in Originale/).
        // Non fissare "DocumentoHalley.pdf.p7m".
        guard let original = HalleyCAdESSignedFilename.originalURL(forSigned: file),
              let signedName = HalleyCAdESSignedFilename.fromSourceURL(original),
              file.lastPathComponent == signedName,
              let id = UUID(uuidString: folder.lastPathComponent),
              file.standardizedFileURL == root.appendingPathComponent(id.uuidString, isDirectory: true)
                .appendingPathComponent(signedName).standardizedFileURL,
              let folderProperties = try? folder.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
              folderProperties.isDirectory == true, folderProperties.isSymbolicLink != true,
              let originalProperties = try? original.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]),
              originalProperties.isRegularFile == true, originalProperties.isSymbolicLink != true,
              let properties = try? file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
              properties.isRegularFile == true, properties.isSymbolicLink != true,
              let size = properties.fileSize, size >= 16,
              size <= HalleyCAdESUploadDraft.maximumSignedSize else {
            throw problem(errSecParam)
        }
        let bytes = try Data(contentsOf: file, options: [.mappedIfSafe])
        guard bytes.count == size, bytes.first == 0x30 else { throw problem(errSecParam) }
        let digest = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        guard let record = HalleyCAdESUploadRecord(
            sessionID: id, host: host, recordID: recordID,
            signedSHA256: digest, signedBytes: size) else { throw problem(errSecParam) }
        let data = try JSONEncoder().encode(record)
        var request = query(id)
        request[kSecValueData as String] = data
        request[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let status = SecItemAdd(request as CFDictionary, nil)
        guard status == errSecSuccess else { throw problem(status) }
        guard let confirmation = try load(id),
              confirmation.signedSHA256 == record.signedSHA256 else {
            throw problem(errSecDecode)
        }
    }

    // Per la futura POST: update persistente PRIMA dell'invio.
    // Chiamato esclusivamente dopo il claim atomico dell’operazione.
    private func markAttempted(_ id: UUID) throws {
        guard var record = try load(id) else { throw problem(errSecItemNotFound) }
        do { try record.markAttempted() } catch { throw problem(errSecParam) }
        let data = try JSONEncoder().encode(record)
        let status = SecItemUpdate(query(id) as CFDictionary,
                                   [kSecValueData as String: data] as CFDictionary)
        guard status == errSecSuccess else { throw problem(status) }
        guard let verified = try load(id), verified.phase == .attempted else {
            throw problem(errSecDecode)
        }
    }
    // SecItemAdd è atomico anche tra processi. Il claim è permanente: nrec
    // riutilizzato nello stesso host richiede verifica, mai un retry implicito.
    func claimAttempt(_ expected: HalleyCAdESUploadRecord) throws {
        guard let current = try load(expected.sessionID), current.canStartNewUpload,
              current.host == expected.host, current.recordID == expected.recordID,
              current.signedSHA256 == expected.signedSHA256,
              current.signedBytes == expected.signedBytes else { throw problem(errSecParam) }
        let identity = Data((current.host + "\n" + current.recordID).utf8)
        let account = "attempt-" + SHA256.hash(data: identity).map { String(format: "%02x", $0) }.joined()
        var claim: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service, kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData as String: Data(current.sessionID.uuidString.utf8)]
        let status = SecItemAdd(claim as CFDictionary, nil)
        if status == errSecDuplicateItem { throw HalleyCAdESUploadStateError.recordAlreadySent }
        guard status == errSecSuccess else { throw problem(status) }
        claim.removeValue(forKey: kSecValueData as String)
        claim.removeValue(forKey: kSecAttrAccessible as String)
        claim[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(claim as CFDictionary, &result) == errSecSuccess,
              result as? Data == Data(current.sessionID.uuidString.utf8) else { throw problem(errSecDecode) }
        // Un crash tra claim e attempted blocca conservativamente il nuovo invio.
        try markAttempted(current.sessionID)
    }

    // Più file in un solo invio (come il plugin Windows: file-1…file-n).
    // Stesso claim permanente host/nrec della firma singola: un nrec si invia
    // una volta sola, qualunque sia il numero di file. Poi ogni record attempted.
    func claimBatchAttempt(_ expected: [HalleyCAdESUploadRecord]) throws {
        guard let first = expected.first, Set(expected.map(\.sessionID)).count == expected.count else {
            throw problem(errSecParam)
        }
        for item in expected {
            guard let current = try load(item.sessionID), current.canStartNewUpload,
                  current.host == first.host, current.recordID == first.recordID,
                  current.host == item.host, current.recordID == item.recordID,
                  current.signedSHA256 == item.signedSHA256,
                  current.signedBytes == item.signedBytes else { throw problem(errSecParam) }
        }
        let identity = Data((first.host + "\n" + first.recordID).utf8)
        let account = "attempt-" + SHA256.hash(data: identity).map { String(format: "%02x", $0) }.joined()
        var claim: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service, kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData as String: Data(first.sessionID.uuidString.utf8)]
        let status = SecItemAdd(claim as CFDictionary, nil)
        if status == errSecDuplicateItem { throw HalleyCAdESUploadStateError.recordAlreadySent }
        guard status == errSecSuccess else { throw problem(status) }
        claim.removeValue(forKey: kSecValueData as String)
        claim.removeValue(forKey: kSecAttrAccessible as String)
        claim[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(claim as CFDictionary, &result) == errSecSuccess,
              result as? Data == Data(first.sessionID.uuidString.utf8) else { throw problem(errSecDecode) }
        for item in expected { try markAttempted(item.sessionID) }
    }

    func saveOutcome(_ id: UUID, outcome: HalleySigningUploadOutcome) throws {
        guard var record = try load(id) else { throw problem(errSecItemNotFound) }
        switch outcome {
        case .transportSucceeded: try record.observeHTTP(status: 200, trustedEndpoint: true)
        // Halley ha risposto ma ha dichiarato un errore: esito incerto, così la copia
        // firmata non viene mai cancellata dalla pulizia e il blocco anti-reinvio resta.
        case .rejectedByServer: try record.transportFailedOrTimedOut()
        case .confirmedByHalley: try record.observeHTTP(status: 200, trustedEndpoint: true, confirmed: true)
        case .uncertain: try record.transportFailedOrTimedOut()
        }
        let data = try JSONEncoder().encode(record)
        let status = SecItemUpdate(query(id) as CFDictionary,
                                   [kSecValueData as String: data] as CFDictionary)
        guard status == errSecSuccess, let verified = try load(id),
              verified.phase == record.phase else { throw problem(errSecDecode) }
    }

}
