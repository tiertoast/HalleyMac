import AppKit
import Foundation

// Invio dell'RTF salvato a Halley ed esiti (riuscito, rifiutato, incerto).
extension HalleyAppDelegate {
    func performUpload(sessionID id: UUID, automatic: Bool) {
        guard let record = registry.session(id: id),
              let pending = record.instruction,
              let documentURL = record.localDocumentURL,
              (automatic && record.phase == .editing) ||
              (!automatic && (record.phase == .editing || record.phase == .needsAttention)) else { return }
        // Convalida prima tutto il contenuto e il body: se fallisce nessun POST
        // viene avviato. Mai passare a .uploading finché non si è pronti.
        do {
            let bytes = try Data(contentsOf: documentURL)
            let boundary = "HalleyMac-" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
            let uploadName = String(format: "hbfA%06d.RTF", Int.random(in: 0...999_999))
            let body = try HalleyUploadMessage(recordID: pending.recordID)
                .body(boundary: boundary, filename: uploadName, contents: bytes)
            guard let endpoint = URL(string: "https://" + pending.host + HalleyStartMessage.endpointPath),
                  HalleyHostPolicy.accepts(pending.host) else {
                throw localError("Destinazione non autorizzata.")
            }
            var request = URLRequest(url: endpoint)
            request.httpMethod = "POST"
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
            request.setValue("*/*", forHTTPHeaderField: "Accept")
            request.httpBody = body

            // Scrittura persistente PRIMA della POST: dopo un crash non
            // consentire alcun secondo tentativo automatico o manuale.
            // Fail-closed prima di qualunque segnale di invio. Un UUID con
            // Portachiavi mancante, corrotto o gia' attempted NON puo' essere
            // riutilizzato per una seconda POST (anche su un tenant diverso).
            guard let protected = try HalleyOperationKeychain.shared.load(id),
                  protected.authorizesUpload(toHost: pending.host,
                                              recordID: pending.recordID) else {
                throw localError("La sessione protetta non autorizza un nuovo invio. Verifica prima il portale Halley.")
            }
            try HalleyOperationKeychain.shared.markAttempted(id)
            try HalleyDocumentStore.shared.markUncertain(documentURL: documentURL)
            if automatic { try registry.beginUpload(id) }
            else { try registry.beginManualUpload(id) }
            wordMonitors.removeValue(forKey: id)
            log(automatic ? "upload.auto_started" : "upload.manual_started")
            log("upload.sent")
            refreshSessionMenu()

            session.dataTask(with: request) { [weak self] data, response, error in
                DispatchQueue.main.async {
                    guard let self = self, self.registry.session(id: id)?.phase == .uploading else { return }
                    let outcome = HalleyUploadOutcomePolicy.evaluate(
                        response: response as? HTTPURLResponse, data: data,
                        error: error, expectedHost: pending.host,
                        expectedPath: HalleyStartMessage.endpointPath)
                    if case .uncertain(let reason) = outcome {
                        self.log(reason.rawValue)
                        self.uploadFailed(sessionID: id, details: reason.message)
                        return
                    }
                    self.log("upload.ok")
                    do {
                        try HalleyDocumentStore.shared.markAcknowledged(
                            documentURL: documentURL, uploadedContents: bytes)
                        // La ricevuta deve essere persistita prima di togliere
                        // il record protetto che bloccava i nuovi tentativi.
                        do { try HalleyOperationKeychain.shared.forgetAfterAcknowledgment(id) }
                        catch { self.log("cache.state_save_failed") }
                    } catch {
                        self.log("cache.state_save_failed")
                        self.alert("Il server ha confermato l'invio, ma non è stato possibile aggiornare il registro locale. La copia resta protetta.")
                    }
                    try? self.registry.acknowledge(id)
                    self.sessionNumbers.removeValue(forKey: id)
                    self.wordMonitors.removeValue(forKey: id)
                    self.refreshSessionMenu()
                    HalleyNotificationService.shared.notifyAcknowledgedUpload()
                    if !automatic {
                        self.alert("Il server ha confermato questo invio. Controlla anche il documento nel portale Halley. La copia locale resta disponibile.")
                    }
                }
            }.resume()
        } catch {
            log("upload.local_invalid")
            wordMonitors.removeValue(forKey: id)
            if record.phase == .editing {
                try? registry.markNeedsAttention(id)
            }
            refreshSessionMenu()
            alert("L'invio non è stato avviato: \(error.localizedDescription). Nessun POST è stato effettuato. Se il Portachiavi ha registrato il tentativo, verifica prima Halley per evitare duplicazioni. La copia locale resta protetta.")
        }
    }

    func uploadFailed(sessionID id: UUID, details: String) {
        guard let record = registry.session(id: id), record.phase == .uploading else { return }
        if let file = record.localDocumentURL {
            // L'esito è incerto anche quando la risposta HTTP è un errore:
            // il server potrebbe aver ricevuto il documento.
            try? HalleyDocumentStore.shared.markUncertain(documentURL: file)
        }
        try? registry.markUncertain(id)
        log("upload.uncertain")
        refreshSessionMenu()
        let localCopy = record.localDocumentURL
        DispatchQueue.main.async {
            let warning = NSAlert()
            warning.messageText = "Invio non confermato"
            warning.informativeText = """
                HalleyMac non ha ricevuto una conferma dell'invio.

                Motivo: \(details)

                La copia locale è protetta. Controlla l'esito nel portale Halley prima di iniziare una nuova modifica.
                """
            warning.alertStyle = .warning
            warning.addButton(withTitle: "Ho capito")
            if localCopy != nil {
                warning.addButton(withTitle: "Mostra copia locale")
            }
            NSApp.activate(ignoringOtherApps: true)
            if warning.runModal() == .alertSecondButtonReturn, let localCopy = localCopy {
                NSWorkspace.shared.open(localCopy.deletingLastPathComponent())
            }
        }
    }
}
