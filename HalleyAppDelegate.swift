import AppKit
import Carbon
import Foundation

// Client menu-bar: coordina protocollo Halley, Word e interfaccia macOS.
final class HalleyAppDelegate: NSObject, NSApplicationDelegate, URLSessionTaskDelegate, NSMenuDelegate {
    var statusItem: NSStatusItem?
    var statusMenuItems: [NSMenuItem] = []
    var sessionMenuItem: NSMenuItem?
    var recoveredMenuItem: NSMenuItem?
    var archivedMenuItem: NSMenuItem?
    var recoveredUploadsInProgress: Set<UUID> = []
    var autoUploadMenuItem: NSMenuItem?
    var autoUploadEnabled = HalleySettings.autoUploadEnabled
    var cleanupTimer: Timer?
    var midnightReminderTimer: Timer?
    var updateTimer: Timer?
    var firstUpdateCheck: DispatchWorkItem?
    var updateTask: URLSessionTask?
    var updateGeneration = 0
    var updateMenuItem: NSMenuItem?
    var availableUpdate: HalleyAvailableUpdate?
    var monitorTimer: Timer?
    var monitorInFlight: UUID?
    var monitorGeneration = UUID()
    var nextMonitorIndex = 0
    var registry = HalleySessionRegistry(maximumConcurrentSessions: 3)
    var sessionNumbers: [UUID: Int] = [:]
    var nextSessionNumber = 1
    let signumLocalCoordinator = HalleySignumLocalCoordinator()
    var cadesMenuItem: NSMenuItem?

    // Ogni WordMonitor mantiene il proprio stato OPEN -> CLOSED e la copia
    // originale. La richiesta AppleScript, invece, viene serializzata.
    struct WordMonitor {
        var closeTracker = DocumentCloseTracker()
        var consecutiveTransientErrors = 0
        let original: Data
        let startedAt: Date
        var enabled: Bool = true
    }
    var wordMonitors: [UUID: WordMonitor] = [:]
    let eventLogger = HalleyEventLogger()
    var logURL: URL { eventLogger.fileURL }

    lazy var session: URLSession = {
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
        // Prima di usare le impostazioni: al primo avvio col nuovo bundle id tema,
        // invio automatico e il resto devono già essere quelli dell'utente. Il valore
        // letto alla creazione del delegate (vecchio dominio vuoto) viene riletto qui.
        let migrated = HalleyPreferencesMigration.runForInstalledApp()
        autoUploadEnabled = HalleySettings.autoUploadEnabled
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
        let update = NSMenuItem(title: "", action: #selector(openAvailableUpdate), keyEquivalent: "")
        update.target = self
        update.isHidden = true
        menu.addItem(update)
        updateMenuItem = update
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
        let cades = NSMenuItem(title: "Firme CAdES recenti", action: nil, keyEquivalent: "")
        cades.submenu = NSMenu(title: "Firme CAdES recenti")
        cades.isHidden = true
        cadesMenuItem = cades
        menu.addItem(cades)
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
        let cadesLogItem = NSMenuItem(title: "Apri diagnostica HTTP CAdES", action: #selector(showCAdESHTTPDiagnostics), keyEquivalent: "")
        cadesLogItem.target = self
        menu.addItem(cadesLogItem)
        menu.addItem(NSMenuItem.separator())
        let quit = NSMenuItem(title: "Esci da HalleyMac", action: #selector(quitApp), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        item.menu = menu
        statusItem = item
        refreshSessionMenu()
        log("app.started")
        if migrated > 0 { log("preferences.migrated") }
        HalleyCAdESStorage.migrateLegacyFolder()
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
        NotificationCenter.default.addObserver(forName: .halleyUpdateCheckChanged, object: nil, queue: .main) {
            [weak self] _ in self?.scheduleUpdateChecks()
        }
        scheduleUpdateChecks()
    }

    // MARK: Avviso di nuova versione
    // Al massimo un controllo ogni 24 ore anche fra riavvii (data salvata), mai due
    // richieste insieme; il primo controllo dopo l'avvio è sparso fra 30 s e 10 min,
    // così molti Mac dietro lo stesso indirizzo non chiamano GitHub tutti insieme.
    func scheduleUpdateChecks() {
        updateTimer?.invalidate(); updateTimer = nil
        firstUpdateCheck?.cancel(); firstUpdateCheck = nil
        updateTask?.cancel(); updateTask = nil
        updateGeneration += 1
        guard HalleySettings.updateCheckEnabled else { showAvailableUpdate(nil); return }
        showAvailableUpdate(HalleyUpdateMemory.lastFound(currentVersion: currentVersion, currentBuild: currentBuild))
        let first = DispatchWorkItem { [weak self] in self?.checkForUpdatesIfDue() }
        firstUpdateCheck = first
        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(Int.random(in: 30...600)), execute: first)
        updateTimer = Timer.scheduledTimer(withTimeInterval: 60 * 60, repeats: true) {
            [weak self] _ in self?.checkForUpdatesIfDue()
        }
        updateTimer?.tolerance = 10 * 60
    }

    private var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }
    private var currentBuild: Int {
        Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? 0
    }

    func checkForUpdatesIfDue() {
        guard HalleySettings.updateCheckEnabled, updateTask == nil,
              HalleyUpdateMemory.isDue(lastAttempt: HalleyUpdateMemory.lastAttempt, now: Date()) else { return }
        // La data si salva PRIMA della richiesta: anche un errore o un limite di GitHub
        // aspettano il giorno dopo, senza ripetere.
        HalleyUpdateMemory.lastAttempt = Date()
        let generation = updateGeneration
        updateTask = HalleyUpdateCheck.fetch(currentVersion: currentVersion, currentBuild: currentBuild) {
            [weak self] result in
            guard let self, generation == self.updateGeneration else { return }
            self.updateTask = nil
            guard HalleySettings.updateCheckEnabled else { return }
            switch result {
            // Un errore non cancella un avviso già mostrato.
            case .unreachable, .invalidResponse: self.log("update.check_failed")
            case .upToDate:
                HalleyUpdateMemory.remember(nil)
                self.showAvailableUpdate(nil)
            case .available(let update):
                if update != self.availableUpdate { self.log("update.available") }
                HalleyUpdateMemory.remember(update)
                self.showAvailableUpdate(update)
            }
        }
    }

    func showAvailableUpdate(_ update: HalleyAvailableUpdate?) {
        availableUpdate = update
        updateMenuItem?.title = update?.menuTitle ?? ""
        updateMenuItem?.isHidden = update == nil
    }

    @objc func openAvailableUpdate() {
        guard let url = availableUpdate?.pageURL, HalleyUpdateCheck.trustedPage(url) else { return }
        NSWorkspace.shared.open(url)
    }

    func hasWordSessionAwaitingUpload() -> Bool {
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

    func checkMidnightReminder() {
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

    func runDocumentMaintenance() {
        let days = HalleySettings.retentionDays
        guard days > 0 else { return } // "Mai": nessuna eliminazione automatica.
        // Copie CAdES: stessa durata, mai durante una firma, mai invii incerti.
        if !signumLocalCoordinator.isBusy, let root = HalleyCAdESStorage.root() {
            let cades = HalleyCAdESStorage.cleanup(root: root, olderThanDays: days,
                                                   record: { try HalleyCAdESUploadKeychain.shared.loadWithoutPrompt($0) })
            if cades.removed > 0 { log("cades.cleanup.completed") }
            if cades.failed > 0 { log("cades.cleanup.failed") }
        }
        // Nessuna pulizia mentre Word è in esecuzione: potrebbero esserci
        // documenti locali riaperti senza ancora avere salvato le modifiche.
        guard NSRunningApplication.runningApplications(withBundleIdentifier: "com.microsoft.Word").isEmpty else { return }
        let result = HalleyDocumentStore.shared.cleanup(olderThanDays: days)
        if result.removed > 0 { log("cache.cleanup.completed") }
        if result.failed > 0 { log("cache.cleanup.failed") }
    }

    @objc func quitApp() {
        if signumLocalCoordinator.isBusy { signumLocalCoordinator.showExistingWindow(); return }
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

    func localError(_ message: String) -> NSError {
        NSError(domain: "HalleyMac", code: 2, userInfo: [NSLocalizedDescriptionKey: message])
    }

    func fail(_ id: UUID, _ message: String, event: String) {
        wordMonitors.removeValue(forKey: id)
        try? registry.markNeedsAttention(id)
        log(event)
        refreshSessionMenu()
        alert(message)
    }

    func alert(_ message: String) {
        DispatchQueue.main.async {
            let a = NSAlert()
            a.messageText = "HalleyMac"
            a.informativeText = message
            a.alertStyle = .warning
            NSApp.activate(ignoringOtherApps: true)
            a.runModal()
        }
    }

    func log(_ event: String) {
        eventLogger.append(event)
    }
}
