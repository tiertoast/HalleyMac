import AppKit
import Foundation

// Copie da verificare: menu di recupero, archivio e invio manuale protetto.
extension HalleyAppDelegate {
    // Le copie protette hanno metadati minimi e sopravvivono all'uscita
    // imprevista dell'app. Non ripristiniamo automaticamente l'upload:
    // host, nrec e stato di ricezione del server non sono ricostruibili.
    // Queste copie non sono necessariamente dovute a un crash: comprendono
    // anche sessioni con esito incerto chiuse o rimosse dal registro attivo.
    // Archiviazione ≠ ricevuta server; gli RTF restano recuperabili.
    func refreshRecoveryMenu() {
        let active = Set(registry.sessionsInAdmissionOrder.map(\.id))
        let store = HalleyDocumentStore.shared
        let recovered = store.recoverableDocuments(excluding: active)
        // Nascondere il sottomenu e' una scelta grafica: il marker locale
        // e le copie RTF archiviate NON vengono modificati.
        let archived = HalleySettings.showArchivedCopiesInMenu
            ? store.reviewedDocuments(excluding: active) : []

        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        func copyLabel(_ copy: HalleyRecoverableDocument, index: Int) -> String {
            let status: String
            let saved = try? HalleyOperationKeychain.shared.load(copy.id)
            switch copy.state {
            case .pending:
                status = saved?.stage == .attempted ? "Invio da verificare" : "Invio non confermato"
            case .uncertain: status = "Esito incerto"
            case .unclassified: status = "Stato sconosciuto"
            }
            let when = copy.createdAt == .distantPast ? "" :
                " · " + formatter.string(from: copy.createdAt)
            return "Copia \(index + 1) · \(status)\(when)"
        }
        func makeAction(_ title: String, selector: Selector, id: UUID) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: selector, keyEquivalent: "")
            item.target = self
            item.representedObject = id.uuidString
            return item
        }

        recoveredMenuItem?.isHidden = recovered.isEmpty
        recoveredMenuItem?.title = "Copie locali da verificare (\(recovered.count))"
        let pendingMenu = NSMenu(title: "Copie locali da verificare")
        for (index, copy) in recovered.prefix(12).enumerated() {
            let item = NSMenuItem(title: copyLabel(copy, index: index),
                                  action: nil, keyEquivalent: "")
            let actions = NSMenu(title: "Copia \(index + 1)")
            actions.addItem(makeAction("Mostra copia locale",
                                       selector: #selector(showRecoveredCopy(_:)), id: copy.id))
            let saved = try? HalleyOperationKeychain.shared.load(copy.id)
            if copy.allowsExplicitResume(with: saved),
               !recoveredUploadsInProgress.contains(copy.id) {
                actions.addItem(makeAction("Invio manuale",
                                           selector: #selector(resumeRecoveredOperation(_:)),
                                           id: copy.id))
            }
            if !recoveredUploadsInProgress.contains(copy.id) {
                actions.addItem(makeAction("Archivia avviso…",
                                           selector: #selector(archiveRecoveredCopy(_:)),
                                           id: copy.id))
            }
            item.submenu = actions
            pendingMenu.addItem(item)
        }
        if recovered.count > 12 {
            pendingMenu.addItem(makeAction(
                "Altre \(recovered.count - 12) copie nella cartella…",
                selector: #selector(showAllDocuments), id: UUID()))
        }
        if !recovered.isEmpty {
            pendingMenu.addItem(NSMenuItem.separator())
            pendingMenu.addItem(makeAction("Perché queste copie sono qui?…",
                                           selector: #selector(showRecoveryHelp), id: UUID()))
        }
        recoveredMenuItem?.submenu = pendingMenu

        archivedMenuItem?.isHidden = archived.isEmpty
        archivedMenuItem?.title = "Copie archiviate (\(archived.count))"
        let archiveMenu = NSMenu(title: "Copie archiviate")
        for (index, copy) in archived.prefix(12).enumerated() {
            let item = NSMenuItem(title: copyLabel(copy, index: index),
                                  action: nil, keyEquivalent: "")
            let actions = NSMenu(title: "Copia archiviata \(index + 1)")
            actions.addItem(makeAction("Mostra copia locale",
                                       selector: #selector(showRecoveredCopy(_:)), id: copy.id))
            actions.addItem(makeAction("Ripristina avviso",
                                       selector: #selector(restoreArchivedCopy(_:)), id: copy.id))
            item.submenu = actions
            archiveMenu.addItem(item)
        }
        if archived.count > 12 {
            archiveMenu.addItem(makeAction(
                "Altre \(archived.count - 12) copie nella cartella…",
                selector: #selector(showAllDocuments), id: UUID()))
        }
        archivedMenuItem?.submenu = archiveMenu
    }

    @objc func showRecoveredCopy(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let id = UUID(uuidString: raw) else { return }
        let active = Set(registry.sessionsInAdmissionOrder.map(\.id))
        let store = HalleyDocumentStore.shared
        let copy = (store.recoverableDocuments(excluding: active) +
                    store.reviewedDocuments(excluding: active)).first { $0.id == id }
        guard let file = copy?.documentURL else {
            refreshRecoveryMenu()
            alert("Questa copia locale non è più disponibile.")
            return
        }
        NSWorkspace.shared.open(file.deletingLastPathComponent())
    }

    @objc func archiveRecoveredCopy(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let id = UUID(uuidString: raw),
              !recoveredUploadsInProgress.contains(id),
              registry.session(id: id) == nil else { return }
        let store = HalleyDocumentStore.shared
        guard let copy = store.recoverableDocuments().first(where: { $0.id == id }) else {
            refreshRecoveryMenu()
            return
        }
        let confirm = NSAlert()
        confirm.messageText = "Archiviare l'avviso di questa copia?"
        confirm.informativeText = """
            Questo documento non risulta confermato da Halley.

            Archiviando l'avviso, la copia RTF resta protetta nella cartella locale e sarà accessibile da «Copie archiviate». Potrai ripristinare l'avviso quando vuoi.

            Nessun documento viene inviato o cancellato.
            """
        confirm.alertStyle = .informational
        confirm.addButton(withTitle: "Archivia avviso")
        confirm.addButton(withTitle: "Annulla")
        NSApp.activate(ignoringOtherApps: true)
        guard confirm.runModal() == .alertFirstButtonReturn else { return }
        do {
            try store.markReviewed(documentURL: copy.documentURL)
            log("operation.notice_dismissed")
            refreshRecoveryMenu()
        } catch {
            alert("Impossibile archiviare l'avviso. La copia locale resta protetta.")
        }
    }

    @objc func restoreArchivedCopy(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let id = UUID(uuidString: raw),
              !recoveredUploadsInProgress.contains(id),
              registry.session(id: id) == nil,
              let copy = HalleyDocumentStore.shared.reviewedDocuments()
                  .first(where: { $0.id == id }) else { return }
        do {
            try HalleyDocumentStore.shared.restoreReview(documentURL: copy.documentURL)
            refreshRecoveryMenu()
        } catch {
            alert("Impossibile ripristinare l'avviso. La copia locale resta protetta.")
        }
    }

    func endRecoveredTransfer(_ id: UUID, notice: String?) {
        recoveredUploadsInProgress.remove(id)
        refreshSessionMenu()
        if let notice = notice { alert(notice) }
    }

    @objc func resumeRecoveredOperation(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let id = UUID(uuidString: raw),
              !recoveredUploadsInProgress.contains(id),
              registry.session(id: id) == nil else { return }
        let active = Set(registry.sessionsInAdmissionOrder.map(\.id))
        guard let copy = HalleyDocumentStore.shared.recoverableDocuments(excluding: active)
            .first(where: { $0.id == id }) else { return }
        let operation: HalleyProtectedOperation
        do {
            guard let saved = try HalleyOperationKeychain.shared.load(id),
                  copy.allowsExplicitResume(with: saved) else { return }
            operation = saved
        } catch {
            alert("Impossibile leggere la sessione protetta dal Portachiavi. Non viene effettuato alcun invio.")
            return
        }

        recoveredUploadsInProgress.insert(id)
        refreshSessionMenu()
        let confirm = NSAlert()
        confirm.alertStyle = .warning
        confirm.messageText = "Invio manuale a Halley"
        confirm.informativeText = """
            Salva e chiudi il documento in Word. Verifica che la scheda Halley sia ancora in attesa.

            L'invio sarà tentato una sola volta. Se l'esito è incerto, controlla il portale prima di avviare una nuova modifica.
            """
        confirm.addButton(withTitle: "Verifica e invia")
        confirm.addButton(withTitle: "Annulla")
        NSApp.activate(ignoringOtherApps: true)
        guard confirm.runModal() == .alertFirstButtonReturn else {
            endRecoveredTransfer(id, notice: nil)
            return
        }
        // Non ci affidiamo solo alla dichiarazione dell'utente: chiediamo a
        // Word due volte se il RTF e' ancora aperto. Gli errori NON sono CLOSED.
        Self.queryWordDocument(copy.documentURL.path) { [weak self] first in
            guard let self = self, self.recoveredUploadsInProgress.contains(id) else { return }
            guard case .success(.closed) = first else {
                self.endRecoveredTransfer(id, notice:
                    "Word non ha confermato la chiusura. Salva e chiudi il documento prima di completare l'invio.")
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                guard let self = self, self.recoveredUploadsInProgress.contains(id) else { return }
                Self.queryWordDocument(copy.documentURL.path) { [weak self] second in
                    guard let self = self, self.recoveredUploadsInProgress.contains(id) else { return }
                    guard case .success(.closed) = second else {
                        self.endRecoveredTransfer(id, notice:
                            "Il documento e' ancora aperto o Word non ha risposto. Nessun invio e' stato eseguito.")
                        return
                    }
                    self.performRecoveredUpload(copy, operation: operation)
                }
            }
        }
    }

    func performRecoveredUpload(_ copy: HalleyRecoverableDocument,
                                        operation: HalleyProtectedOperation) {
        guard recoveredUploadsInProgress.contains(copy.id),
              registry.session(id: copy.id) == nil else { return }
        // Nuova verifica al momento dell'invio, dopo eventuali attese su Word.
        let active = Set(registry.sessionsInAdmissionOrder.map(\.id))
        let latest = HalleyDocumentStore.shared.recoverableDocuments(excluding: active)
            .first(where: { $0.id == copy.id })
        guard let latest = latest else {
            endRecoveredTransfer(copy.id, notice: "La copia locale non e' piu' disponibile.")
            return
        }
        do {
            guard let key = try HalleyOperationKeychain.shared.load(copy.id),
                  latest.allowsExplicitResume(with: key),
                  key.host == operation.host, key.recordID == operation.recordID,
                  !registry.sessionsInAdmissionOrder.contains(where: {
                      $0.instruction?.host == key.host && $0.instruction?.recordID == key.recordID
                  }),
                  HalleyHostPolicy.accepts(key.host),
                  let endpoint = URL(string: "https://" + key.host + HalleyStartMessage.endpointPath) else {
                endRecoveredTransfer(copy.id, notice:
                    "Questa operazione non e' piu' idonea all'invio. Controlla Halley; nessuna POST e' partita.")
                return
            }
            for otherID in recoveredUploadsInProgress where otherID != copy.id {
                if let other = try? HalleyOperationKeychain.shared.load(otherID),
                   other.host == key.host, other.recordID == key.recordID {
                    endRecoveredTransfer(copy.id, notice:
                        "Questa stessa operazione e' gia' in fase di recupero. Nessun invio duplicato e' stato avviato.")
                    return
                }
            }
            let bytes = try Data(contentsOf: latest.documentURL)
            let boundary = "HalleyMac-" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
            let uploadName = String(format: "hbfA%06d.RTF", Int.random(in: 0...999_999))
            let body = try HalleyUploadMessage(recordID: key.recordID)
                .body(boundary: boundary, filename: uploadName, contents: bytes)

            var request = URLRequest(url: endpoint)
            request.httpMethod = "POST"
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
            request.setValue("*/*", forHTTPHeaderField: "Accept")
            request.httpBody = body

            // Doppio vincolo persistente PRIMA di avviare la rete:
            // se il processo muore qui, resta un esito incerto, mai un retry.
            try HalleyOperationKeychain.shared.markAttempted(copy.id)
            try HalleyDocumentStore.shared.markUncertain(documentURL: latest.documentURL)
            log("upload.manual_started")
            log("upload.sent")
            refreshRecoveryMenu()

            session.dataTask(with: request) { [weak self] data, response, error in
                DispatchQueue.main.async {
                    guard let self = self,
                          self.recoveredUploadsInProgress.contains(copy.id) else { return }
                    let outcome = HalleyUploadOutcomePolicy.evaluate(
                        response: response as? HTTPURLResponse, data: data,
                        error: error, expectedHost: key.host,
                        expectedPath: HalleyStartMessage.endpointPath)
                    if case .uncertain(let reason) = outcome {
                        self.log(reason.rawValue)
                        self.log("upload.uncertain")
                        self.endRecoveredTransfer(copy.id, notice:
                            "L'invio originale NON è confermato. \(reason.message)\n\nLa copia locale è protetta. Verifica Halley prima di qualsiasi nuova modifica.")
                        return
                    }
                    self.log("upload.ok")
                    do {
                        try HalleyDocumentStore.shared.markAcknowledged(
                            documentURL: latest.documentURL, uploadedContents: bytes)
                        do {
                            try HalleyOperationKeychain.shared.forgetAfterAcknowledgment(copy.id)
                        } catch {
                            self.log("cache.state_save_failed")
                        }
                        HalleyNotificationService.shared.notifyAcknowledgedUpload()
                        self.endRecoveredTransfer(copy.id, notice: nil)
                    } catch {
                        self.log("cache.state_save_failed")
                        self.endRecoveredTransfer(copy.id, notice:
                            "Halley ha risposto OK, ma non e' stato possibile salvare la conferma locale. La copia resta protetta, senza altri invii.")
                    }
                }
            }.resume()
        } catch {
            // markAttempted potrebbe essere gia' riuscito: un errore
            // successivo NON autorizza mai a riprovare la POST.
            log("upload.local_invalid")
            endRecoveredTransfer(copy.id, notice:
                "Non e' stato possibile preparare l'invio in sicurezza. Nessun POST e' partito. Verifica la copia e lo stato dell'operazione prima di ulteriori azioni.")
        }
    }

    @objc func showRecoveryHelp() {
        let message = NSAlert()
        message.messageText = "Perché ci sono copie da verificare?"
        message.informativeText = """
            HalleyMac conserva l'RTF quando non può confermare che sia stato ricevuto. Può essere una copia di un test precedente, un invio interrotto, una sessione rimossa dall'elenco o un documento rimasto aperto dopo la chiusura dell'app.

            La data nel menu indica quando è stata creata la copia locale. Non significa che il documento sia stato riaperto o inviato di nuovo.

            «Mostra copia locale» permette di recuperare il file. Dopo aver controllato il portale, «Archivia avviso» toglie la segnalazione, senza cancellare l'RTF né registrare una ricevuta. Puoi sempre ripristinarla da «Copie archiviate».

            «Invio manuale» compare soltanto quando il Portachiavi indica che nessuna POST è stata tentata. In caso di esito incerto non ripetere l'invio.
            """
        message.alertStyle = .informational
        message.addButton(withTitle: "Ho capito")
        NSApp.activate(ignoringOtherApps: true)
        message.runModal()
    }
}
