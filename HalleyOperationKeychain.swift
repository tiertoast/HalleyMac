import Foundation
import Security

// I dati minimi per completare l'operazione originaria risiedono nel
// Portachiavi dell'utente, NON nella cartella dei documenti e NON nei log.
// Una POST e' consentita solo dopo il passaggio PERSISTENTE prepared -> attempted.
// Qualunque errore del Portachiavi comporta un blocco dell'invio (fail closed).
final class HalleyOperationKeychain {
    static let shared = HalleyOperationKeychain()
    // Nome storico del servizio, da non cambiare: conserva i blocchi anti-reinvio
    // e gli invii da recuperare creati dalle versioni precedenti.
    private let service = "it.local.halleymac.operation-recovery.v1"

    private func query(_ id: UUID) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: id.uuidString]
    }

    private func problem(_ code: OSStatus) -> NSError {
        NSError(domain: "HalleyMac.OperationKeychain", code: Int(code),
                userInfo: [NSLocalizedDescriptionKey:
                    "Il Portachiavi non ha confermato il salvataggio dello stato dell'operazione. Nessun invio e' autorizzato."])
    }

    func load(_ id: UUID) throws -> HalleyProtectedOperation? {
        var request = query(id)
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw problem(status) }
        guard let data = result as? Data, data.count <= 1024,
              let operation = try? JSONDecoder().decode(HalleyProtectedOperation.self, from: data),
              operation.isValid, operation.sessionID == id else {
            throw problem(errSecDecode)
        }
        return operation
    }

    // Non sostituiamo mai un nrec gia' associato allo stesso UUID.
    // La sessione puo' proseguire in Word solo dopo SecItemAdd riuscito.
    func savePrepared(id: UUID, host: String, recordID: String) throws {
        guard let operation = HalleyProtectedOperation(
            id: id, host: host, recordID: recordID) else { throw problem(errSecParam) }
        let data = try JSONEncoder().encode(operation)
        var request = query(id)
        request[kSecValueData as String] = data
        request[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let status = SecItemAdd(request as CFDictionary, nil)
        guard status == errSecSuccess else { throw problem(status) }
    }

    // E' intenzionale che un crash dopo questo update ma prima della POST
    // lasci lo stato "attempted": preferiamo un falso incerto a un doppio invio.
    func markAttempted(_ id: UUID) throws {
        guard let current = try load(id),
              let attempted = current.asAttempted() else { throw problem(errSecParam) }
        let data = try JSONEncoder().encode(attempted)
        let status = SecItemUpdate(query(id) as CFDictionary,
                                   [kSecValueData as String: data] as CFDictionary)
        guard status == errSecSuccess else { throw problem(status) }
    }

    // Eliminare solo DOPO aver persistito correttamente il manifest con ACK.
    func forgetAfterAcknowledgment(_ id: UUID) throws {
        let status = SecItemDelete(query(id) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw problem(status)
        }
    }
}
