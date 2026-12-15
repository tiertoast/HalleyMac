import AppKit
import Carbon
import Foundation

// Client menu-bar: coordina protocollo Halley, Word e interfaccia macOS.
final class HalleyAppDelegate: NSObject, NSApplicationDelegate, URLSessionTaskDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var statusMenuItems: [NSMenuItem] = []
    private var sessionMenuItem: NSMenuItem?
    private var recoveredMenuItem: NSMenuItem?
    private var archivedMenuItem: NSMenuItem?
    private var recoveredUploadsInProgress: Set<UUID> = []
    private var autoUploadMenuItem: NSMenuItem?
    private var autoUploadEnabled = HalleySettings.autoUploadEnabled
    private var cleanupTimer: Timer?
    private var midnightReminderTimer: Timer?
    private var monitorTimer: Timer?
    private var monitorInFlight: UUID?
    private var monitorGeneration = UUID()
    private var nextMonitorIndex = 0
    private var registry = HalleySessionRegistry(maximumConcurrentSessions: 3)
    private var sessionNumbers: [UUID: Int] = [:]
    private var nextSessionNumber = 1
    #if HALLEYMAC_SIGNUM_LOCAL_TEST
    private let signumLocalCoordinator = HalleySignumLocalCoordinator()
    #endif

    // Ogni WordMonitor mantiene il proprio stato OPEN -> CLOSED e la copia
    // originale. La richiesta AppleScript, invece, viene serializzata.
    private struct WordMonitor {
        var closeTracker = DocumentCloseTracker()
        var consecutiveTransientErrors = 0
        let original: Data
        let startedAt: Date
        var enabled: Bool = true
    }
    private var wordMonitors: [UUID: WordMonitor] = [:]
    private let eventLogger = HalleyEventLogger()
    private var logURL: URL { eventLogger.fileURL }

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 180
        // Non importare o salvare cookie di browser/sessioni lavorative.
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleURL(_:withReplyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        HalleyAppearance.apply()
        HalleyNotificationService.shared.start()
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let iconPath = Bundle.main.path(forResource: "MenuBarTemplate_256", ofType: "png"),
           let icon = NSImage(contentsOfFile: iconPath) {
            icon.isTemplate = true
            // Risoluzione elevata per un simbolo nitido anche in Retina.
            icon.size = NSSize(width: 18, height: 18)
            item.button?.image = icon
            item.button?.imagePosition = .imageOnly
            item.button?.toolTip = "HalleyMac"
            item.button?.setAccessibilityLabel("HalleyMac, stato: Pronto")
            item.button?.setAccessibilityHelp("Apri il menu di HalleyMac per conoscere lo stato delle operazioni")
        } else {
            item.button?.title = "Halley"
            item.button?.setAccessibilityLabel("HalleyMac, stato: Pronto")
            item.button?.setAccessibilityHelp("Apri il menu di HalleyMac per conoscere lo stato delle operazioni")
        }
        let menu = NSMenu()
        menu.delegate = self
        menu.appearance = HalleySettings.appearanceMode.nativeAppearance
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let heading = NSMenuItem(title: "HalleyMac \(version) Beta", action: nil, keyEquivalent: "")
        heading.attributedTitle = NSAttributedString(
            string: "HalleyMac \(version) Beta",
            attributes: [.font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                         .foregroundColor: NSColor.labelColor]
        )
        heading.isEnabled = false
        menu.addItem(heading)
        // Una riga grigia per ciascuna fase reale: modifica, verifica,
        // invio e preparazione non vengono sommate in un generico errore.
        for index in 0..<5 {
            let row = NSMenuItem(title: "", action: nil, keyEquivalent: "")
            row.isEnabled = false
            row.isHidden = index != 0
            menu.addItem(row)
            statusMenuItems.append(row)
        }
        menu.addItem(NSMenuItem.separator())
        let autoItem = NSMenuItem(title: "Invio automatico alla chiusura di Word", action: #selector(toggleAutoUpload), keyEquivalent: "")
        autoItem.target = self
        autoItem.state = autoUploadEnabled ? .on : .off
        menu.addItem(autoItem)
        autoUploadMenuItem = autoItem
        let active = NSMenuItem(title: "Documenti in lavorazione (0/3)", action: nil, keyEquivalent: "")
        active.submenu = NSMenu(title: "Documenti in lavorazione")
        sessionMenuItem = active
        menu.addItem(active)
        let recovered = NSMenuItem(title: "Copie locali da verificare", action: nil, keyEquivalent: "")
        recovered.submenu = NSMenu(title: "Copie locali da verificare")
        recovered.isHidden = true
        recoveredMenuItem = recovered
        menu.addItem(recovered)
        let archived = NSMenuItem(title: "Copie archiviate", action: nil, keyEquivalent: "")
        archived.submenu = NSMenu(title: "Copie archiviate")
        archived.isHidden = true
        archivedMenuItem = archived
        menu.addItem(archived)
        let documents = NSMenuItem(title: "Apri cartella documenti temporanei", action: #selector(showAllDocuments), keyEquivalent: "")
        documents.target = self
        menu.addItem(documents)
        menu.addItem(NSMenuItem.separator())
        let preferences = NSMenuItem(title: "Impostazioni…", action: #selector(showPreferencesWindow), keyEquivalent: ",")
        preferences.target = self
        menu.addItem(preferences)
        let about = NSMenuItem(title: "Informazioni su HalleyMac…", action: #selector(showAboutWindow), keyEquivalent: "")
        about.target = self
        menu.addItem(about)
        let logItem = NSMenuItem(title: "Mostra registro diagnostico", action: #selector(showLog), keyEquivalent: "l")
        logItem.target = self
        menu.addItem(logItem)
        #if HALLEYMAC_CADES_RETURN_EXPERIMENTAL
        let cadesLogItem = NSMenuItem(title: "Apri diagnostica HTTP CAdES", action: #selector(showCAdESHTTPDiagnostics), keyEquivalent: "")
        cadesLogItem.target = self
        menu.addItem(cadesLogItem)
        #endif
        menu.addItem(NSMenuItem.separator())
        let quit = NSMenuItem(title: "Esci da HalleyMac", action: #selector(quitApp), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        item.menu = menu
        statusItem = item
        refreshSessionMenu()
        log("app.started")
        runDocumentMaintenance()
        cleanupTimer = Timer.scheduledTimer(withTimeInterval: 12 * 60 * 60, repeats: true) {
            [weak self] _ in self?.runDocumentMaintenance()
        }
        // Un controllo leggero ogni 30 secondi: così vengono coperte anche
        // sessioni Word iniziate dopo le 23:50 e il ritorno dallo standby.
        midnightReminderTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) {
            [weak self] _ in self?.checkMidnightReminder()
        }
        midnightReminderTimer?.tolerance = 5
        checkMidnightReminder()
    }

    private func hasWordSessionAwaitingUpload() -> Bool {
        // Non includere semplici copie recuperabili, fasi di preparazione,
        // upload in corso, ACK incerti o Word non ancora aperto.
        guard HalleyMidnightReminderPolicy.hasWordDocumentAwaitingUpload(
            registry, wordMonitorIDs: Set(wordMonitors.keys)) else { return false }

        // In caso di un tentativo di POST gia' persistito nel Portachiavi,
        // il documento NON e' piu' in attesa di essere inviato per la prima volta.
        return registry.sessionsInAdmissionOrder.contains { item in
            guard item.phase == .editing,
                  item.localDocumentURL != nil,
                  wordMonitors[item.id] != nil,
                  let instruction = item.instruction,
                  let protected = try? HalleyOperationKeychain.shared.load(item.id) else {
                return false
            }
            return protected.authorizesUpload(toHost: instruction.host,
                                             recordID: instruction.recordID)
        }
    }

    private func checkMidnightReminder() {
        let now = Date()
        guard HalleySettings.midnightReminderEnabled,
              HalleyMidnightReminderPolicy.isReminderWindow(now) else { return }

        let day = HalleyMidnightReminderPolicy.dayIdentifier(for: now)
        guard HalleySettings.lastMidnightReminderDay != day,
              hasWordSessionAwaitingUpload(),
              HalleyMidnightReminderPolicy.shouldNotify(
                  at: now, enabled: HalleySettings.midnightReminderEnabled,
                  hasWordDocumentAwaitingUpload: true,
                  lastNotificationDay: HalleySettings.lastMidnightReminderDay) else { return }

        // Memorizzato prima della richiesta asincrona al centro notifiche.
        // Se macOS nega il permesso non verranno prodotti popup o ripetizioni.
        HalleySettings.lastMidnightReminderDay = day
        HalleyNotificationService.shared.notifyPendingWordAtMidnight {
            [weak self] in
            guard let self = self, HalleySettings.midnightReminderEnabled,
                  HalleyMidnightReminderPolicy.isReminderWindow(Date()) else { return false }
            return self.hasWordSessionAwaitingUpload()
        }
    }

    private func runDocumentMaintenance() {
        let days = HalleySettings.retentionDays
        guard days > 0 else { return } // "Mai": nessuna eliminazione automatica.
        // Nessuna pulizia mentre Word è in esecuzione: potrebbero esserci
        // documenti locali riaperti senza ancora avere salvato le modifiche.
        guard NSRunningApplication.runningApplications(withBundleIdentifier: "com.microsoft.Word").isEmpty else { return }
        let result = HalleyDocumentStore.shared.cleanup(olderThanDays: days)
        if result.removed > 0 { log("cache.cleanup.completed") }
        if result.failed > 0 { log("cache.cleanup.failed") }
    }

    @objc private func quitApp() {
        #if HALLEYMAC_SIGNUM_LOCAL_TEST
        if signumLocalCoordinator.isBusy { signumLocalCoordinator.showExistingWindow(); return }
        #endif
        if !recoveredUploadsInProgress.isEmpty {
            alert("Un recupero sta inviando dati a Halley. Attendi l'esito prima di chiudere HalleyMac.")
            return
        }
        if !registry.isEmpty {
            let confirm = NSAlert()
            confirm.messageText = "Documenti in lavorazione"
            confirm.informativeText = """
                Uscendo ora, Halley potrebbe rimanere in attesa dell'invio.

                Le copie locali saranno conservate, ma gli invii non ripartiranno automaticamente.

                Se possibile, completa prima le modifiche aperte.
                """
            confirm.alertStyle = .warning
            confirm.addButton(withTitle: "Rimani in HalleyMac")
            confirm.addButton(withTitle: "Esci comunque")
            NSApp.activate(ignoringOtherApps: true)
            guard confirm.runModal() == .alertSecondButtonReturn else { return }
        }
        stopWordMonitor()
        cleanupTimer?.invalidate()
        midnightReminderTimer?.invalidate()
        NSApp.terminate(nil)
    }
    private func updateStatus(_ lines: [String]) {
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

    @objc private func showPreferencesWindow() {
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
    @objc private func showAboutWindow() {
        HalleyAboutWindow.shared.show()
    }
    @objc private func showAllDocuments() {
        let root = HalleySettings.documentsRoot
        do {
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            NSWorkspace.shared.open(root)
        } catch {
            alert("Impossibile aprire la cartella dei documenti temporanei: \(error.localizedDescription)")
        }
    }

    @objc private func toggleAutoUpload() {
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
    private func selectedSession(_ sender: NSMenuItem) -> UUID? {
        guard let text = sender.representedObject as? String,
              let id = UUID(uuidString: text),
              registry.session(id: id) != nil else { return nil }
        return id
    }

    @objc private func showDocumentFolder(_ sender: NSMenuItem) {
        guard let id = selectedSession(sender),
              let file = registry.session(id: id)?.localDocumentURL else { return }
        NSWorkspace.shared.open(file.deletingLastPathComponent())
    }

    @objc private func releaseReviewedSession(_ sender: NSMenuItem) {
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

    private func refreshSessionMenu() {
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
    }

    // Le copie protette hanno metadati minimi e sopravvivono all'uscita
    // imprevista dell'app. Non ripristiniamo automaticamente l'upload:
    // host, nrec e stato di ricezione del server non sono ricostruibili.
    // Queste copie non sono necessariamente dovute a un crash: comprendono
    // anche sessioni con esito incerto chiuse o rimosse dal registro attivo.
    // Archiviazione ≠ ricevuta server; gli RTF restano recuperabili.
    private func refreshRecoveryMenu() {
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

    @objc private func showRecoveredCopy(_ sender: NSMenuItem) {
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

    @objc private func archiveRecoveredCopy(_ sender: NSMenuItem) {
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

    @objc private func restoreArchivedCopy(_ sender: NSMenuItem) {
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

    private func endRecoveredTransfer(_ id: UUID, notice: String?) {
        recoveredUploadsInProgress.remove(id)
        refreshSessionMenu()
        if let notice = notice { alert(notice) }
    }

    @objc private func resumeRecoveredOperation(_ sender: NSMenuItem) {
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

    private func performRecoveredUpload(_ copy: HalleyRecoverableDocument,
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

    @objc private func showRecoveryHelp() {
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

    @objc private func showLog() {
        eventLogger.createFileIfNeeded()
        NSWorkspace.shared.open(logURL)
    }

    @objc func handleURL(_ event: NSAppleEventDescriptor, withReplyEvent reply: NSAppleEventDescriptor) {
        guard !HalleyPreferencesWindow.shared.isRemovingAllDocuments else {
            alert("È in corso la pulizia dei documenti. Riprova tra qualche istante.")
            return
        }
        guard let rawURL = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue else {
            alert("Il browser non ha passato un URL valido.")
            return
        }
        do {
            let command = try HalleyInvocation.parse(rawURL)
            let id: UUID
            do { id = try registry.admit(command) }
            catch HalleySessionRegistryError.capacityReached {
                alert("Sono già in lavorazione 3 documenti Halley. Completa o verifica prima una sessione.")
                return
            } catch HalleySessionRegistryError.duplicateInvocation {
                alert("Questo documento Halley è già stato richiesto. Non verrà aperta una seconda copia.")
                return
            } catch {
                alert("Impossibile avviare una nuova sessione Halley.")
                return
            }
            sessionNumbers[id] = nextSessionNumber
            nextSessionNumber += 1
            refreshSessionMenu()
            log("operation.begin")
            download(command.instructionsURL, limit: 32 * 1024) { [weak self] result in
                guard let self = self, self.registry.session(id: id)?.phase == .preparing else { return }
                switch result {
                case .failure(let error):
                    self.cancelUnregisteredSession(id, message: "Impossibile leggere le istruzioni: \(error.localizedDescription)", event: "instructions.failed")
                case .success(let data): self.handleInstructionData(data, sessionID: id, signatureInvocation: rawURL)
                }
            }
        } catch { alert(error.localizedDescription) }
    }

    private func cancelUnregisteredSession(_ id: UUID, message: String, event: String) {
        do {
            try registry.cancelUnregistered(id)
            sessionNumbers.removeValue(forKey: id)
        } catch { }
        log(event)
        refreshSessionMenu()
        alert(message)
    }

    #if HALLEYMAC_CADES_RETURN_EXPERIMENTAL
    @objc private func showCAdESHTTPDiagnostics() {
        let folder = HalleyCAdESHTTPDiagnostics.directory
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                   attributes: [.posixPermissions: 0o700])
            NSWorkspace.shared.open(folder)
        } catch { alert("Impossibile aprire la cartella della diagnostica HTTP CAdES.") }
    }

    private func offerCAdESReturn(_ signed: URL, instructions: String, invocation: String) {
        do {
            let context = try HalleyCAdESReturnContext.resolve(instructions: instructions,
                invocation: invocation, signedFilename: signed.lastPathComponent)
            guard signumLocalCoordinator.hasExplicitConsent else {
                signumLocalCoordinator.uploadFailed(uncertain: false); return
            }
            try HalleyCAdESReturnCoordinator.send(file: signed, context: context,
                explicitConsent: true, diagnostics: { [weak self] diagnostic in
                    let saved = diagnostic.persist()
                    DispatchQueue.main.async {
                        self?.log(saved ? "cades.http_diagnostic.saved" : "cades.http_diagnostic.failed")
                    }
                }) { [weak self] outcome in
                    switch outcome {
                    case .transportSucceeded:
                        self?.signumLocalCoordinator.uploadSucceeded()
                    case .rejectedByServer:
                        self?.log("signature.return.rejected_by_server")
                        self?.signumLocalCoordinator.uploadRejected()
                    case .uncertain:
                        self?.signumLocalCoordinator.uploadFailed(uncertain: true)
                    }
                }
        } catch is HalleyCAdESReturnContext.Failure {
            log("signature.return.context_rejected")
            signumLocalCoordinator.uploadFailed(uncertain: false)
        } catch {
            log("signature.return.blocked")
            signumLocalCoordinator.uploadFailed(uncertain: false)
        }
    }
    #endif

    private func handleInstructionData(_ data: Data, sessionID id: UUID, signatureInvocation: String) {
        guard let record = registry.session(id: id), record.phase == .preparing else { return }
        guard let instructionText = String(data: data, encoding: .utf8)
                ?? String(data: data, encoding: .windowsCP1252) else {
            cancelUnregisteredSession(id, message: "File di istruzioni non leggibile.", event: "instructions.encoding_error")
            return
        }
        // 0.7.x: CAdES locale; restituzione solo con flag sperimentale e consenso.
        // Il bridge Word 0.6.1 conserva integralmente il percorso precedente.
        if instructionText.contains("funz=firma") {
            do {
                #if HALLEYMAC_SIGNUM_LOCAL_TEST
                let localSignature = try HalleyLocalSignatureInput.parse(
                    instructionText, host: record.invocation.host)
                #else
                let batch = try HalleySignatureInstructionBatch.parse(
                    instructionText, host: record.invocation.host)
                #endif
                #if HALLEYMAC_SIGNUM_LOCAL_TEST
                // PDF -> x.pdf.p7m; .p7m gia' firmato -> stesso nome (cofirma).
                guard let signedName = HalleyCAdESSignedFilename.fromSourceURL(localSignature.sourceURL) else {
                    throw HalleyLocalSignatureError.unsafePDF
                }
                let returnContext = try HalleyCAdESReturnContext.resolve(instructions: instructionText,
                    invocation: signatureInvocation, signedFilename: signedName)
                // Sessione Word rilasciata. Signum firma localmente; fdele non viene eseguito.
                try registry.cancelUnregistered(id)
                refreshSessionMenu()
                log("signature.local_test.accepted")
                signumLocalCoordinator.begin(pdfURL: localSignature.sourceURL, kind: localSignature.kind,
                    halleyPIN: localSignature.halleyPIN,
                    destination: returnContext.host + " — " + returnContext.destination,
                    download: { [weak self] url, finished in
                        guard let self = self else {
                            finished(.failure(HalleySignumLocalCoordinator.Failure.cancelled))
                            return
                        }
                        self.download(url,
                                      limit: HalleySignumLocalValidation.maximumSourceBytes(localSignature.kind),
                                      completion: finished)
                    },
                    completion: { [weak self] outcome in
                        guard let self = self else { return }
                        switch outcome {
                        case .success(let signed):
                            // Risultato CAdES già validato da Signum. Memorizziamo
                            // il nrec nel Portachiavi, non nei manifest locali.
                            // La restituzione separata richiede questo stato protetto; nessuna pulizia.
                            do {
                                try HalleyCAdESUploadKeychain.shared.registerSignedFile(
                                    signed, host: record.invocation.host,
                                    recordID: localSignature.recordID)
                                self.log("signature.local_test.state_saved")
                                #if HALLEYMAC_CADES_RETURN_EXPERIMENTAL
                                self.offerCAdESReturn(signed, instructions: instructionText,
                                                      invocation: signatureInvocation)
                                #else
                                self.alert("Firma CAdES completata. Copia locale conservata e stato protetto nel Portachiavi. Nessun file è stato inviato a Halley.")
                                #endif
                            } catch {
                                self.log("signature.local_test.state_not_saved")
                                self.signumLocalCoordinator.uploadFailed(uncertain: false)
                            }
                        case .failure(let error):
                            self.log("signature.local_test.stopped")
                            _ = error // Already presented in the signing window. Never log PIN or context.
                        }
                    })
                #else
                _ = batch
                cancelUnregisteredSession(id,
                    message: "Richiesta di firma integrata Halley riconosciuta. Questa versione di sviluppo esegue soltanto la diagnosi del protocollo: nessuna firma e nessun invio sono stati effettuati.",
                    event: "signature.instructions_recognized")
                #endif
            } catch let diagnostic as HalleyLocalSignatureError {
                // Solo un codice costante: mai URL, PIN o parametri.
                cancelUnregisteredSession(id,
                    message: "Istruzioni firma non compatibili [\(diagnostic.code)]. Nessuna operazione eseguita.",
                    event: "signature.local_test.invalid")
            } catch let signatureError as HalleySignatureError {
                // I messaggi di errore sono fissi, senza URL, PIN o parametri.
                cancelUnregisteredSession(id,
                    message: "Istruzioni firma rifiutate: \(signatureError.localizedDescription) Nessuna operazione eseguita.",
                    event: "signature.instructions_invalid")
            } catch {
                cancelUnregisteredSession(id,
                    message: "Istruzioni della firma non valide. Nessuna operazione eseguita.",
                    event: "signature.instructions_invalid")
            }
            return
        }
        do {
            let instruction = try HalleyInstruction.parse(instructionText, host: record.invocation.host)
            try registry.bind(instruction, to: id)
            log("instructions.valid")
            // Ordine invariato: GET .tmp -> POST iniziale -> GET RTF -> Word.
            registerStart(instruction, host: instruction.host) { [weak self] result in
                guard let self = self, self.registry.session(id: id)?.phase == .preparing else { return }
                switch result {
                case .failure(let error):
                    self.fail(id, "Registrazione iniziale non riuscita: \(error.localizedDescription)", event: "initial_post.failed")
                case .success:
                    self.log("initial_post.ok")
                    self.download(instruction.documentURL, limit: 25 * 1024 * 1024) { [weak self] result in
                        guard let self = self, self.registry.session(id: id)?.phase == .preparing else { return }
                        switch result {
                        case .failure(let error):
                            self.fail(id, "Download del documento non riuscito: \(error.localizedDescription)", event: "rtf.failed")
                        case .success(let contents):
                            self.openDocument(contents, sessionID: id)
                        }
                    }
                }
            }
        } catch {
            cancelUnregisteredSession(id, message: "Istruzioni non valide oppure operazione già in modifica.", event: "instructions.invalid")
        }
    }

    private func registerStart(_ instruction: HalleyInstruction, host: String,
                               completion: @escaping (Result<Void, Error>) -> Void) {
        guard HalleyHostPolicy.accepts(host),
              let endpoint = URL(string: "https://" + host + HalleyStartMessage.endpointPath) else {
            completion(.failure(localError("Destinazione della registrazione non autorizzata.")))
            return
        }
        let boundary = "HalleyMac-" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let body = HalleyStartMessage(recordID: instruction.recordID).body(boundary: boundary)
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        request.httpBody = body
        log("initial_post.sent")
        session.dataTask(with: request) { data, response, error in
            DispatchQueue.main.async {
                if let error = error { completion(.failure(error)); return }
                guard let r = response as? HTTPURLResponse else {
                    completion(.failure(self.localError("Risposta HTTP mancante.")))
                    return
                }
                guard r.url?.scheme == "https", r.url?.host == host,
                      r.url?.path == HalleyStartMessage.endpointPath else {
                    completion(.failure(self.localError("La richiesta è stata reindirizzata.")))
                    return
                }
                guard r.statusCode == 200 else {
                    completion(.failure(self.localError("HTTP \(r.statusCode) dalla registrazione iniziale.")))
                    return
                }
                guard let data = data, data.count <= 1024, HalleyStartMessage.acknowledges(data) else {
                    completion(.failure(self.localError("Il server non ha risposto OK alla registrazione iniziale.")))
                    return
                }
                completion(.success(()))
            }
        }.resume()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        // Le POST del plugin non possono essere inoltrate ad altri endpoint.
        if task.originalRequest?.httpMethod == "POST" {
            completionHandler(nil)
            return
        }
        guard let url = request.url, url.scheme == "https",
              HalleyHostPolicy.accepts(url.host ?? ""),
              url.host == task.originalRequest?.url?.host, url.port == nil else {
            completionHandler(nil)
            return
        }
        completionHandler(request)
    }

    private func download(_ url: URL, limit: Int, completion: @escaping (Result<Data, Error>) -> Void) {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.cachePolicy = .reloadIgnoringLocalCacheData
        // Limite controllato durante la ricezione: si interrompe appena superato.
        HalleyLimitedDownload.start(request, in: session, limit: limit) { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let data): completion(.success(data))
                case .failure(HalleyLimitedDownload.Failure.httpStatus):
                    completion(.failure(self.localError("Il server non ha restituito HTTP 200.")))
                case .failure(HalleyLimitedDownload.Failure.tooLarge):
                    completion(.failure(self.localError("Il documento supera il limite previsto.")))
                case .failure(HalleyLimitedDownload.Failure.unexpectedHost):
                    completion(.failure(self.localError("Reindirizzamento verso host non autorizzato.")))
                case .failure(let error): completion(.failure(error))
                }
            }
        }
    }

    private func openDocument(_ data: Data, sessionID id: UUID) {
        guard let record = registry.session(id: id), record.phase == .preparing,
              record.instruction != nil else { return }
        guard data.prefix(64).range(of: Data("{\\rtf".utf8)) != nil else {
            fail(id, "Il documento ricevuto non sembra RTF.", event: "rtf.invalid")
            return
        }
        do {
            let root = HalleySettings.documentsRoot
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: root.path)
            // Un UUID per sessione; la copia e il manifest persistente condividono l'identità.
            let folder = root.appendingPathComponent("Sessione-\(id.uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
            try HalleyDocumentStore.shared.registerSession(folder: folder)
            let rtf = folder.appendingPathComponent(HalleyDocumentStore.documentFilename)
            try data.write(to: rtf, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: rtf.path)
            // Prima di consegnare il file a Word: persistiamo la destinazione
            // originale. In caso di errore la copia RTF resta protetta.
            guard let instruction = record.instruction else { return }
            try HalleyOperationKeychain.shared.savePrepared(
                id: id, host: instruction.host, recordID: instruction.recordID)
            // Associa la copia anche se l'apertura di Word fallisce: recupero per sessione.
            try registry.beginEditing(id, localDocumentURL: rtf)
            refreshSessionMenu()
            guard let word = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.microsoft.Word") else {
                fail(id, "Microsoft Word non trovato. La copia RTF resta nella cartella privata.", event: "word.not_found")
                return
            }
            NSWorkspace.shared.open([rtf], withApplicationAt: word,
                                    configuration: NSWorkspace.OpenConfiguration()) { [weak self] _, error in
                DispatchQueue.main.async {
                    guard let self = self, self.registry.session(id: id)?.phase == .editing else { return }
                    if let error = error {
                        self.fail(id, "Word non è riuscito ad aprire il documento: \(error.localizedDescription)", event: "word.open_failed")
                        return
                    }
                    self.wordMonitors[id] = WordMonitor(original: data, startedAt: Date(),
                                                        enabled: self.autoUploadEnabled)
                    self.log("word.opened")
                    self.refreshSessionMenu()
                    if self.autoUploadEnabled { self.startWordMonitor() }
                }
            }
        } catch {
            fail(id, "Impossibile preparare o proteggere la copia RTF locale: \(error.localizedDescription)", event: "rtf.write_failed")
        }
    }

    // Un timer condiviso ma stati OPEN/CLOSED separati per ogni RTF.
    // Interroghiamo Word serialmente: i comandi AppleScript non si sovrappongono.
    private func startWordMonitor() {
        guard autoUploadEnabled else { return }
        if monitorTimer == nil {
            monitorTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) {
                [weak self] _ in self?.pollNextWordDocument()
            }
            monitorTimer?.tolerance = 0.4
        }
        pollNextWordDocument()
    }

    private func stopWordMonitor() {
        monitorTimer?.invalidate()
        monitorTimer = nil
        monitorInFlight = nil
        monitorGeneration = UUID() // Scarta callback AppleScript ormai obsolete.
    }

    private func monitoringFallback(_ id: UUID, event: String, message: String) {
        wordMonitors.removeValue(forKey: id)
        do { try registry.markNeedsAttention(id) } catch { return }
        log(event)
        refreshSessionMenu()
        alert(message + " La copia locale resta protetta. Dopo avere salvato e CHIUSO il documento, seleziona il suo invio manuale dal menu HalleyMac.")
    }

    private func pollNextWordDocument() {
        guard monitorInFlight == nil, autoUploadEnabled else { return }
        let ids = registry.sessionsInAdmissionOrder
            .filter { $0.phase == .editing && wordMonitors[$0.id]?.enabled == true }
            .map(\.id)
        guard !ids.isEmpty else { return }
        let id = ids[nextMonitorIndex % ids.count]
        nextMonitorIndex += 1
        guard let record = registry.session(id: id),
              let file = record.localDocumentURL,
              let monitor = wordMonitors[id] else { return }

        let wordRunning = !NSRunningApplication.runningApplications(
            withBundleIdentifier: "com.microsoft.Word").isEmpty
        if !wordRunning {
            if monitor.closeTracker.observedOpen {
                monitoringFallback(id, event: "word.monitor_no_open",
                                   message: "Microsoft Word è stato chiuso. Verifica il salvataggio prima dell'invio.")
            } else if Date().timeIntervalSince(monitor.startedAt) > 90 {
                monitoringFallback(id, event: "word.monitor_no_open",
                                   message: "Non è stato possibile confermare l'apertura in Word.")
            }
            return
        }
        if !monitor.closeTracker.observedOpen &&
           Date().timeIntervalSince(monitor.startedAt) > 90 {
            monitoringFallback(id, event: "word.monitor_no_open",
                               message: "Word non ha confermato l'apertura del documento.")
            return
        }

        monitorInFlight = id
        let generation = monitorGeneration
        Self.queryWordDocument(file.path) { [weak self] result in
            guard let self = self, self.monitorGeneration == generation,
                  self.monitorInFlight == id else { return }
            self.monitorInFlight = nil
            guard self.registry.session(id: id)?.phase == .editing,
                  self.wordMonitors[id] != nil else { return }
            switch result {
            case .success(let state):
                // Anche una risposta CLOSED ripristina il conteggio, ma la POST
                // richiede comunque OPEN osservato e due letture stabili.
                self.wordMonitors[id]?.consecutiveTransientErrors = 0
                self.processWordStatus(state, sessionID: id, file: file)
            case .failure(let error):
                let code = (error as NSError).code
                self.log("word.monitor_osascript_error_code.\(code)")
                if var monitor = self.wordMonitors[id] {
                    monitor.consecutiveTransientErrors += 1
                    self.wordMonitors[id] = monitor
                    if WordMonitorRetryPolicy.shouldRetry(
                        code: code, consecutiveFailures: monitor.consecutiveTransientErrors) {
                        self.log("word.monitor_transient_retry")
                        return  // La sessione resta in modifica; nessun upload.
                    }
                }
                let message: String
                switch code {
                case -1743:
                    message = "macOS ha negato l'automazione di Word (codice -1743). Controlla Impostazioni di Sistema → Privacy e sicurezza → Automazione."
                case -2740, -2741, -2742:
                    message = "Errore di interpretazione AppleScript (codice \(code))."
                case -1708:
                    message = "Microsoft Word non ha gestito il comando AppleScript (codice -1708)."
                case -1728:
                    message = "Microsoft Word non riconosce una proprietà del documento (codice -1728)."
                case -1700:
                    message = "Word ha restituito un percorso documento temporaneamente non leggibile (codice -1700). Dopo alcuni tentativi non è stato possibile verificare la chiusura."
                case -1712:
                    message = "Microsoft Word non ha risposto entro il limite previsto (codice -1712)."
                default:
                    message = "Word non ha risposto correttamente al monitoraggio (codice \(code))."
                }
                self.monitoringFallback(id, event: "word.monitor_permission_or_error",
                                        message: message)
            }
        }
    }

    private static func queryWordDocument(_ path: String,
                                          completion: @escaping (Result<WordDocumentState, Error>) -> Void) {
        guard let scriptURL = Bundle.main.url(forResource: "WordStatus", withExtension: "scpt") else {
            completion(.failure(NSError(domain: "HalleyMac.WordAutomation", code: -10,
                userInfo: [NSLocalizedDescriptionKey: "WordStatus.scpt assente dall'applicazione"])))
            return
        }
        DispatchQueue.global(qos: .utility).async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            process.arguments = [scriptURL.path, path]
            let out = Pipe()
            let err = Pipe()
            process.standardOutput = out
            process.standardError = err
            do {
                try process.run()
                let timeout = DispatchWorkItem {
                    if process.isRunning { process.terminate() }
                }
                DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 12, execute: timeout)
                process.waitUntilExit()
                timeout.cancel()
                let output = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                // Esempio: "... not authorized ... (-1743)". NON salvare stderr perché
                // potrebbe includere il percorso privato del documento in lavorazione.
                let stderrText = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                var diagnosticCode: Int? = nil
                if let regex = try? NSRegularExpression(pattern: #"\((-?[0-9]+)\)"#),
                   let match = regex.firstMatch(in: stderrText, range: NSRange(stderrText.startIndex..., in: stderrText)),
                   let numericRange = Range(match.range(at: 1), in: stderrText) {
                    diagnosticCode = Int(stderrText[numericRange])
                }
                let state: WordDocumentState?
                switch output {
                case "OPEN": state = .open
                case "CLOSED": state = .closed
                default: state = nil
                }
                DispatchQueue.main.async {
                    if process.terminationStatus == 0, let state = state {
                        completion(.success(state))
                    } else {
                        completion(.failure(NSError(domain: "HalleyMac.WordAutomation",
                            code: diagnosticCode ?? Int(process.terminationStatus))))
                    }
                }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    private func processWordStatus(_ state: WordDocumentState, sessionID id: UUID, file: URL) {
        guard registry.session(id: id)?.phase == .editing,
              var monitor = wordMonitors[id] else { return }
        if state == .open {
            let firstOpen = !monitor.closeTracker.observedOpen
            monitor.closeTracker.observeOpen()
            wordMonitors[id] = monitor
            if firstOpen { log("word.monitor_seen_open") }
            return
        }
        // Dopo OPEN -> CLOSED occorrono due letture con contenuto identico.
        guard monitor.closeTracker.observedOpen else { return }
        let bytes: Data
        do {
            bytes = try Data(contentsOf: file)
            guard !bytes.isEmpty,
                  bytes.count <= HalleyUploadMessage.maximumDocumentSize,
                  bytes.prefix(64).range(of: Data("{\\rtf".utf8)) != nil else {
                monitoringFallback(id, event: "word.monitor_invalid_rtf",
                                   message: "Il documento locale non è più un RTF valido.")
                return
            }
        } catch {
            monitoringFallback(id, event: "word.monitor_read_failed",
                               message: "Impossibile leggere la copia locale.")
            return
        }
        guard monitor.closeTracker.observeClosedFile(contents: bytes) else {
            wordMonitors[id] = monitor
            return
        }
        wordMonitors.removeValue(forKey: id)
        log("word.monitor_closed_stable")
        log(bytes == monitor.original ? "word.monitor_unchanged_autosend" :
            "word.monitor_modified_autosend")
        performUpload(sessionID: id, automatic: true)
    }

    @objc private func sendSavedDocument(_ sender: NSMenuItem) {
        guard let id = selectedSession(sender),
              let record = registry.session(id: id),
              record.localDocumentURL != nil,
              record.phase == .editing || record.phase == .needsAttention else { return }
        let confirm = NSAlert()
        confirm.messageText = "Hai salvato e CHIUSO questo documento in Word?"
        confirm.informativeText = "L'invio riguarda esclusivamente la sessione selezionata. In caso di esito dubbio non ripetere l'operazione prima di aver verificato Halley."
        confirm.alertStyle = .warning
        confirm.addButton(withTitle: "Invia questo documento")
        confirm.addButton(withTitle: "Annulla")
        NSApp.activate(ignoringOtherApps: true)
        guard confirm.runModal() == .alertFirstButtonReturn else { return }
        performUpload(sessionID: id, automatic: false)
    }

    private func performUpload(sessionID id: UUID, automatic: Bool) {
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

    private func uploadFailed(sessionID id: UUID, details: String) {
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

    private func localError(_ message: String) -> NSError {
        NSError(domain: "HalleyMac", code: 2, userInfo: [NSLocalizedDescriptionKey: message])
    }

    private func fail(_ id: UUID, _ message: String, event: String) {
        wordMonitors.removeValue(forKey: id)
        try? registry.markNeedsAttention(id)
        log(event)
        refreshSessionMenu()
        alert(message)
    }

    private func alert(_ message: String) {
        DispatchQueue.main.async {
            let a = NSAlert()
            a.messageText = "HalleyMac"
            a.informativeText = message
            a.alertStyle = .warning
            NSApp.activate(ignoringOtherApps: true)
            a.runModal()
        }
    }

    private func log(_ event: String) {
        eventLogger.append(event)
    }
}

let app = NSApplication.shared
let delegate = HalleyAppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
