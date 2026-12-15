import AppKit
import Foundation

// Menu della barra: stato, sessioni, preferenze, registro diagnostico.
extension HalleyAppDelegate {
    func updateStatus(_ lines: [String]) {
        for (index, item) in statusMenuItems.enumerated() {
            guard index < lines.count else {
                item.isHidden = true
                continue
            }
            let title = lines[index]
            item.isHidden = false
            item.title = title
            item.attributedTitle = NSAttributedString(
                string: title,
                attributes: [.font: NSFont.systemFont(ofSize: 12),
                             .foregroundColor: NSColor.secondaryLabelColor]
            )
        }
        // Sintesi delle diverse fasi anche in VoiceOver.
        if let button = statusItem?.button {
            button.setAccessibilityLabel("HalleyMac, " + lines.joined(separator: ". "))
            NSAccessibility.post(element: button, notification: .valueChanged)
        }
    }

    // Ricostruisce le voci a ogni apertura del menu: copre anche
    // cancellazioni effettuate nel Finder quando l'app era già avviata.
    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === statusItem?.menu else { return }
        refreshSessionMenu()
    }

    @objc func showPreferencesWindow() {
        HalleyPreferencesWindow.shared.onDocumentMenuChanged = { [weak self] in
            self?.refreshSessionMenu()
        }
        HalleyPreferencesWindow.shared.onAppearanceChanged = { [weak self] in
            guard let self = self else { return }
            self.statusItem?.menu?.appearance = HalleySettings.appearanceMode.nativeAppearance
        }
        HalleyPreferencesWindow.shared.mayRemoveAllDocuments = { [weak self] in
            guard let self = self else { return false }
            return self.registry.isEmpty && self.recoveredUploadsInProgress.isEmpty
        }
        HalleyPreferencesWindow.shared.show()
    }
    @objc func showAboutWindow() {
        HalleyAboutWindow.shared.show()
    }
    @objc func showAllDocuments() {
        let root = HalleySettings.documentsRoot
        do {
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            NSWorkspace.shared.open(root)
        } catch {
            alert("Impossibile aprire la cartella dei documenti temporanei: \(error.localizedDescription)")
        }
    }

    @objc func toggleAutoUpload() {
        autoUploadEnabled.toggle()
        HalleySettings.autoUploadEnabled = autoUploadEnabled
        autoUploadMenuItem?.state = autoUploadEnabled ? .on : .off
        log(autoUploadEnabled ? "auto.enabled" : "auto.disabled")
        for id in Array(wordMonitors.keys) {
            wordMonitors[id]?.enabled = autoUploadEnabled
        }
        if autoUploadEnabled { startWordMonitor() }
        else { stopWordMonitor() }
        refreshSessionMenu()
    }

    // Ogni voce è identificata da un UUID interno: nessun URL o identificativo
    // amministrativo viene mostrato nel menu.
    func selectedSession(_ sender: NSMenuItem) -> UUID? {
        guard let text = sender.representedObject as? String,
              let id = UUID(uuidString: text),
              registry.session(id: id) != nil else { return nil }
        return id
    }

    @objc func showDocumentFolder(_ sender: NSMenuItem) {
        guard let id = selectedSession(sender),
              let file = registry.session(id: id)?.localDocumentURL else { return }
        NSWorkspace.shared.open(file.deletingLastPathComponent())
    }

    @objc func releaseReviewedSession(_ sender: NSMenuItem) {
        guard let id = selectedSession(sender),
              let record = registry.session(id: id),
              record.phase == .needsAttention || record.phase == .uncertain else { return }
        let warning = NSAlert()
        warning.messageText = "Rimuovere l'avviso?"
        warning.informativeText = """
            Questa segnalazione riguarda HalleyMac, non la scheda Halley nel browser.

            Rimuoverla non invia o elimina documenti: la copia RTF viene conservata tra le «Copie archiviate». L'invio NON viene considerato confermato.

            Potrai riaprire la copia o ripristinare l'avviso in qualsiasi momento. Prima di una nuova modifica, controlla l'esito su Halley per evitare duplicati.
            """
        warning.alertStyle = .informational
        warning.addButton(withTitle: "Ho capito, rimuovi avviso")
        warning.addButton(withTitle: "Annulla")
        NSApp.activate(ignoringOtherApps: true)
        guard warning.runModal() == .alertFirstButtonReturn else { return }
        do {
            // Archiviare PRIMA di liberare lo slot: dopo un riavvio l'avviso
            // non deve ricomparire. Se la scrittura locale fallisce, lo slot
            // resta protetto e nessun esito HTTP viene falsificato.
            if let localCopy = record.localDocumentURL {
                try HalleyDocumentStore.shared.markReviewed(documentURL: localCopy)
            }
            try registry.releaseAfterManualReview(id)
            sessionNumbers.removeValue(forKey: id)
            wordMonitors.removeValue(forKey: id)
            log("operation.notice_dismissed")
            refreshSessionMenu()
        } catch { alert("Non è stato possibile rimuovere l'avviso. La copia locale resta protetta.") }
    }

    func refreshSessionMenu() {
        let list = registry.sessionsInAdmissionOrder
        // Anche le sessioni da verificare occupano uno dei 3 slot finché
        // l'utente non le rimuove esplicitamente.
        sessionMenuItem?.title = "Documenti in lavorazione (\(list.count)/3)"
        let submenu = NSMenu(title: "Documenti in lavorazione")
        if list.isEmpty {
            let empty = NSMenuItem(title: "Nessun documento", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            submenu.addItem(empty)
        }
        for record in list {
            let number = sessionNumbers[record.id] ?? 0
            let state: String
            switch record.phase {
            case .preparing: state = "Apertura"
            case .editing: state = "In modifica"
            case .uploading: state = "Invio in corso"
            case .uncertain: state = "Invio da verificare"
            case .needsAttention: state = "Intervento necessario"
            }
            let document = NSMenuItem(title: "Documento \(number) · \(state)",
                                      action: nil, keyEquivalent: "")
            let actions = NSMenu(title: "Documento \(number)")
            func action(_ title: String, _ selector: Selector) {
                let item = NSMenuItem(title: title, action: selector, keyEquivalent: "")
                item.target = self
                item.representedObject = record.id.uuidString
                actions.addItem(item)
            }
            if record.localDocumentURL != nil {
                action("Mostra copia locale", #selector(showDocumentFolder(_:)))
                // Il menu non propone un secondo invio se nel Portachiavi
                // risulta gia' salvato attempted, anche quando il registro
                // runtime e' rimasto in needsAttention dopo un errore locale.
                let protected = try? HalleyOperationKeychain.shared.load(record.id)
                if (record.phase == .editing || record.phase == .needsAttention),
                   let instruction = record.instruction,
                   protected?.authorizesUpload(toHost: instruction.host,
                                                recordID: instruction.recordID) == true {
                    action("Invia documento salvato a Halley…", #selector(sendSavedDocument(_:)))
                }
            }
            if record.phase == .needsAttention || record.phase == .uncertain {
                action("Rimuovi avviso…", #selector(releaseReviewedSession(_:)))
            }
            if actions.items.isEmpty {
                let waiting = NSMenuItem(title: "Operazione in corso", action: nil, keyEquivalent: "")
                waiting.isEnabled = false
                actions.addItem(waiting)
            }
            document.submenu = actions
            submenu.addItem(document)
        }
        sessionMenuItem?.submenu = submenu

        let summary = HalleySessionStatusSummary(
            sessions: list, recoveredUploads: recoveredUploadsInProgress.count)
        updateStatus(summary.lines)
        refreshRecoveryMenu()
        #if HALLEYMAC_SIGNUM_LOCAL_TEST
        refreshCAdESMenu()
        #endif
    }


    @objc func showLog() {
        eventLogger.createFileIfNeeded()
        NSWorkspace.shared.open(logURL)
    }
}
