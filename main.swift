import AppKit
import Carbon
import Foundation

// Client menu-bar: coordina protocollo Halley, Word e interfaccia macOS.
final class HalleyAppDelegate: NSObject, NSApplicationDelegate, URLSessionTaskDelegate {
    private var statusItem: NSStatusItem?
    private var statusMenuItem: NSMenuItem?
    private var sessionMenuItem: NSMenuItem?
    private var autoUploadMenuItem: NSMenuItem?
    private var autoUploadEnabled = true
    private var cleanupTimer: Timer?
    private var monitorTimer: Timer?
    private var monitorInFlight: UUID?
    private var nextMonitorIndex = 0
    private var registry = HalleySessionRegistry(maximumConcurrentSessions: 3)

    // Ogni WordMonitor mantiene il proprio stato OPEN -> CLOSED e la copia
    // originale. La richiesta AppleScript, invece, viene serializzata.
    private struct WordMonitor {
        var closeTracker = DocumentCloseTracker()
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
        let state = NSMenuItem(title: "Stato: Pronto", action: nil, keyEquivalent: "")
        state.attributedTitle = NSAttributedString(
            string: "Stato: Pronto",
            attributes: [.font: NSFont.systemFont(ofSize: 12),
                         .foregroundColor: NSColor.secondaryLabelColor]
        )
        state.isEnabled = false
        menu.addItem(state)
        statusMenuItem = state
        menu.addItem(NSMenuItem.separator())
        let autoItem = NSMenuItem(title: "Invio automatico alla chiusura di Word", action: #selector(toggleAutoUpload), keyEquivalent: "")
        autoItem.target = self
        autoItem.state = .on
        menu.addItem(autoItem)
        autoUploadMenuItem = autoItem
        let active = NSMenuItem(title: "Documenti in lavorazione (0/3)", action: nil, keyEquivalent: "")
        active.submenu = NSMenu(title: "Documenti in lavorazione")
        sessionMenuItem = active
        menu.addItem(active)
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
        if !registry.isEmpty {
            let confirm = NSAlert()
            confirm.messageText = "È in corso un'operazione Halley"
            confirm.informativeText = "Il documento potrebbe non essere stato registrato. La copia locale rimarrà disponibile nella cartella dei documenti temporanei."
            confirm.alertStyle = .warning
            confirm.addButton(withTitle: "Rimani in HalleyMac")
            confirm.addButton(withTitle: "Esci comunque")
            NSApp.activate(ignoringOtherApps: true)
            guard confirm.runModal() == .alertSecondButtonReturn else { return }
        }
        stopWordMonitor()
        cleanupTimer?.invalidate()
        NSApp.terminate(nil)
    }
    private func updateStatus(_ label: String) {
        let title = "Stato: \(label)"
        statusMenuItem?.title = title
        // L’elemento della barra dei menu espone lo stato anche a VoiceOver.
        if let button = statusItem?.button {
            button.setAccessibilityLabel("HalleyMac, stato: \(label)")
            NSAccessibility.post(element: button, notification: .valueChanged)
        }
        statusMenuItem?.attributedTitle = NSAttributedString(
            string: title,
            attributes: [.font: NSFont.systemFont(ofSize: 12),
                         .foregroundColor: NSColor.secondaryLabelColor]
        )
    }

    @objc private func showPreferencesWindow() {
        HalleyPreferencesWindow.shared.onAppearanceChanged = { [weak self] in
            guard let self = self else { return }
            self.statusItem?.menu?.appearance = HalleySettings.appearanceMode.nativeAppearance
        }
        HalleyPreferencesWindow.shared.mayRemoveAllDocuments = { [weak self] in
            guard let self = self else { return false }
            return self.registry.isEmpty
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
        warning.messageText = "Liberare questa sessione?"
        warning.informativeText = "Controlla prima il risultato sul portale Halley. L'operazione NON invia alcun documento. La copia locale viene conservata per il recupero. Un invio precedente potrebbe essere già stato ricevuto dal server."
        warning.alertStyle = .warning
        warning.addButton(withTitle: "Ho verificato: libera sessione")
        warning.addButton(withTitle: "Annulla")
        NSApp.activate(ignoringOtherApps: true)
        guard warning.runModal() == .alertFirstButtonReturn else { return }
        do {
            try registry.releaseAfterManualReview(id)
            wordMonitors.removeValue(forKey: id)
            log("operation.reviewed")
            refreshSessionMenu()
        } catch { alert("Non è stato possibile liberare la sessione.") }
    }

    private func refreshSessionMenu() {
        let list = registry.sessionsInAdmissionOrder
        sessionMenuItem?.title = "Documenti in lavorazione (\(list.count)/3)"
        let submenu = NSMenu(title: "Documenti in lavorazione")
        if list.isEmpty {
            let empty = NSMenuItem(title: "Nessun documento", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            submenu.addItem(empty)
        }
        for (index, record) in list.enumerated() {
            let state: String
            switch record.phase {
            case .preparing: state = "Apertura"
            case .editing: state = "In modifica"
            case .uploading: state = "Invio in corso"
            case .uncertain: state = "Invio da verificare"
            case .needsAttention: state = "Intervento necessario"
            }
            let document = NSMenuItem(title: "Documento \(index + 1) · \(state)",
                                      action: nil, keyEquivalent: "")
            let actions = NSMenu(title: "Documento \(index + 1)")
            func action(_ title: String, _ selector: Selector) {
                let item = NSMenuItem(title: title, action: selector, keyEquivalent: "")
                item.target = self
                item.representedObject = record.id.uuidString
                actions.addItem(item)
            }
            if record.localDocumentURL != nil {
                action("Mostra copia locale", #selector(showDocumentFolder(_:)))
                if record.phase == .editing || record.phase == .needsAttention {
                    action("Invia documento salvato a Halley…", #selector(sendSavedDocument(_:)))
                }
            }
            if record.phase == .needsAttention || record.phase == .uncertain {
                action("Dopo verifica in Halley: libera sessione…", #selector(releaseReviewedSession(_:)))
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

        let state: String
        if list.isEmpty { state = "Pronto" }
        else if list.contains(where: { $0.phase == .uncertain || $0.phase == .needsAttention }) {
            state = "Intervento necessario · \(list.count) documenti"
        } else if list.contains(where: { $0.phase == .uploading }) {
            state = "Invio in corso · \(list.count) documenti"
        } else if list.contains(where: { $0.phase == .preparing }) {
            state = "Apertura documento · \(list.count)/3"
        } else { state = "Documento in modifica · \(list.count)/3" }
        updateStatus(state)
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
            }
            refreshSessionMenu()
            log("operation.begin")
            download(command.instructionsURL, limit: 32 * 1024) { [weak self] result in
                guard let self = self, self.registry.session(id: id)?.phase == .preparing else { return }
                switch result {
                case .failure(let error):
                    self.cancelUnregisteredSession(id, message: "Impossibile leggere le istruzioni: \(error.localizedDescription)", event: "instructions.failed")
                case .success(let data): self.handleInstructionData(data, sessionID: id)
                }
            }
        } catch { alert(error.localizedDescription) }
    }

    private func cancelUnregisteredSession(_ id: UUID, message: String, event: String) {
        do { try registry.cancelUnregistered(id) } catch { }
        log(event)
        refreshSessionMenu()
        alert(message)
    }

    private func handleInstructionData(_ data: Data, sessionID id: UUID) {
        guard let record = registry.session(id: id), record.phase == .preparing else { return }
        guard let instructionText = String(data: data, encoding: .utf8)
                ?? String(data: data, encoding: .windowsCP1252) else {
            cancelUnregisteredSession(id, message: "File di istruzioni non leggibile.", event: "instructions.encoding_error")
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
        session.dataTask(with: request) { data, response, error in
            DispatchQueue.main.async {
                if let error = error { completion(.failure(error)); return }
                guard let r = response as? HTTPURLResponse, r.statusCode == 200 else {
                    completion(.failure(self.localError("Il server non ha restituito HTTP 200.")))
                    return
                }
                guard let data = data, data.count <= limit else {
                    completion(.failure(self.localError("Il documento supera il limite previsto.")))
                    return
                }
                guard response?.url?.scheme == "https", response?.url?.host == url.host else {
                    completion(.failure(self.localError("Reindirizzamento verso host non autorizzato.")))
                    return
                }
                completion(.success(data))
            }
        }.resume()
    }

    private func openDocument(_ data: Data, instruction: HalleyInstruction) {
        guard data.prefix(64).range(of: Data("{\\rtf".utf8)) != nil else {
            fail("Il documento ricevuto non sembra RTF.", event: "rtf.invalid")
            return
        }
        // L'operazione iniziale e' gia' stata confermata dal server.
        // Apriamo Word subito, senza un dialogo di conferma aggiuntivo.
        // I messaggi d'errore e il recupero con invio manuale rimangono invariati.
        do {
            let root = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support/HalleyMac/Documenti", isDirectory: true)
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: root.path)
            let folder = root.appendingPathComponent("Sessione-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
            try HalleyDocumentStore.shared.registerSession(folder: folder)
            let rtf = folder.appendingPathComponent("DocumentoHalley.RTF")
            try data.write(to: rtf, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: rtf.path)
            lastDocumentFolder = folder
            showFolderMenuItem?.isEnabled = true
            guard let word = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.microsoft.Word") else {
                fail("Microsoft Word non trovato; il documento resta nella cartella privata di HalleyMac.", event: "word.not_found")
                return
            }
            NSWorkspace.shared.open([rtf], withApplicationAt: word,
                                    configuration: NSWorkspace.OpenConfiguration()) { _, error in
                DispatchQueue.main.async {
                    if let error = error {
                        self.log("word.open_failed")
                        self.updateStatus("Attenzione richiesta")
                        self.alert("Word non è riuscito ad aprire l'RTF: \(error.localizedDescription)")
                    } else {
                        self.pendingUpload = (instruction: instruction, documentURL: rtf)
                        self.updateStatus("Documento in modifica")
                        self.downloadedOriginal = data
                        self.uploadAttempted = false
                        self.uploadMenuItem?.isEnabled = true
                        self.log("word.opened")
                        if self.autoUploadEnabled {
                            self.startWordMonitor(for: rtf)
                        }
                    }
                }
            }
        } catch { fail("Impossibile creare il file RTF locale: \(error.localizedDescription)", event: "rtf.write_failed") }
    }

    // Il comando AppleScript è contenuto in WordStatus.applescript e compilato
    // a build-time in Contents/Resources/WordStatus.scpt; a runtime solo OPEN/CLOSED.

    private func startWordMonitor(for document: URL) {
        stopWordMonitor()
        closeTracker = DocumentCloseTracker()
        monitorStartedAt = Date()
        monitorID = UUID()
        let id = monitorID!
        log("word.monitor_started")
        monitorTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.pollWordDocument(document, monitorID: id)
        }
        monitorTimer?.tolerance = 0.4
        pollWordDocument(document, monitorID: id)
    }

    private func stopWordMonitor() {
        monitorTimer?.invalidate()
        monitorTimer = nil
        monitorID = nil
        monitorStartedAt = nil
        monitorInFlight = false
    }

    private func monitoringFallback(_ event: String, _ message: String) {
        stopWordMonitor()
        log(event)
        alert(message + " Per continuare usa «Invia documento salvato a Halley…» dopo aver salvato e chiuso il file RTF.")
    }

    private func pollWordDocument(_ file: URL, monitorID id: UUID) {
        guard self.monitorID == id, !monitorInFlight,
              pendingUpload?.documentURL == file, !uploadAttempted else { return }
        if !closeTracker.observedOpen,
           let started = monitorStartedAt, Date().timeIntervalSince(started) > 45 {
            monitoringFallback("word.monitor_no_open", "Impossibile confermare che il documento sia aperto in Word.")
            return
        }
        // Evita che AppleScript riavvii Word se il programma è stato chiuso del tutto.
        let running = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.microsoft.Word").isEmpty
        if !running {
            processWordStatus(.closed, file: file, monitorID: id)
            return
        }
        monitorInFlight = true
        Self.queryWordDocument(file.path) { result in
            guard self.monitorID == id else { return }
            self.monitorInFlight = false
            switch result {
            case .success(let state): self.processWordStatus(state, file: file, monitorID: id)
            case .failure(let error):
                // Non registriamo stderr, percorsi o titoli documenti: soltanto codici numerici.
                let code = (error as NSError).code
                self.log("word.monitor_osascript_error_code.\(code)")
                switch code {
                case -1743:
                    self.monitoringFallback("word.monitor_permission_denied",
                        "macOS ha negato l'accesso Automazione a Word (codice -1743). Controlla Impostazioni di Sistema > Privacy e sicurezza > Automazione e abilita Microsoft Word per HalleyMac (o il programma indicato).")
                case -2740, -2741, -2742:
                    self.monitoringFallback("word.monitor_script_syntax_error",
                        "Il comando AppleScript non è stato interpretato correttamente (codice \(code)). Non è necessariamente un problema di autorizzazioni.")
                case -1708:
                    self.monitoringFallback("word.monitor_command_not_handled",
                        "Microsoft Word non ha gestito il comando per controllare il documento (codice -1708). Nessun invio automatico e stato eseguito.")
                case -1728:
                    self.monitoringFallback("word.monitor_script_property_error",
                        "Microsoft Word non riconosce una proprietà del documento richiesta dal monitor (codice -1728).")
                case -1712:
                    self.monitoringFallback("word.monitor_script_timeout",
                        "Microsoft Word non ha risposto in tempo al comando di automazione (codice -1712).")
                default:
                    self.monitoringFallback("word.monitor_unknown_error",
                        "Non riesco a leggere lo stato del documento in Word (codice \(code)). Il registro permette di distinguere un errore AppleScript da un problema di autorizzazione.")
                }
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

    private func processWordStatus(_ state: WordDocumentState, file: URL, monitorID id: UUID) {
        guard monitorID == id, !uploadAttempted else { return }
        if state == .open {
            let firstOpen = !closeTracker.observedOpen
            closeTracker.observeOpen()
            if firstOpen { log("word.monitor_seen_open") }
            return
        }
        // Dopo la chiusura attendiamo due letture identiche del file, separate da 2 s.
        guard closeTracker.observedOpen else { return }
        let bytes: Data
        do {
            bytes = try Data(contentsOf: file)
            guard !bytes.isEmpty, bytes.count <= HalleyUploadMessage.maximumDocumentSize,
                  bytes.prefix(64).range(of: Data("{\\rtf".utf8)) != nil else {
                monitoringFallback("word.monitor_invalid_rtf", "Il documento locale non è più un RTF valido.")
                return
            }
        } catch {
            monitoringFallback("word.monitor_read_failed", "Non riesco a leggere il documento locale.")
            return
        }
        guard closeTracker.observeClosedFile(contents: bytes) else { return }
        stopWordMonitor()
        log("word.monitor_closed_stable")
        // Il plugin Windows completa l'operazione anche senza modifiche.
        // L'invio è consentito soltanto dopo OPEN -> CLOSED e due letture stabili,
        // indipendentemente dal fatto che i byte siano cambiati.
        if let original = downloadedOriginal, original == bytes {
            log("word.monitor_unchanged_autosend")
        } else {
            log("word.monitor_modified_autosend")
        }
        performUpload(automatic: true)
    }

    @objc private func sendSavedDocument() {
        guard pendingUpload != nil, !uploadAttempted else { return }
        let confirm = NSAlert()
        confirm.messageText = "Hai salvato e CHIUSO il documento in Word?"
        confirm.informativeText = "Assicurati che Word abbia finito di salvare l'RTF. Questo comando è alternativo all'invio automatico. In caso di esito HTTP dubbio non ripetere senza verificare il gestionale."
        confirm.alertStyle = .warning
        confirm.addButton(withTitle: "Invia al gestionale")
        confirm.addButton(withTitle: "Annulla")
        NSApp.activate(ignoringOtherApps: true)
        guard confirm.runModal() == .alertFirstButtonReturn else { return }
        performUpload(automatic: false)
    }

    private func performUpload(automatic: Bool) {
        guard let pending = pendingUpload, !uploadAttempted else { return }
        stopWordMonitor()
        log(automatic ? "upload.auto_started" : "upload.manual_started")
        do {
            let bytes = try Data(contentsOf: pending.documentURL)
            let boundary = "HalleyMac-" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
            // Windows invia il campo multipart 'file', con filename locale hbfA######.RTF.
            // Il numero tecnico locale non deriva da arg2, che identifica la destinazione server.
            let uploadName = String(format: "hbfA%06d.RTF", Int.random(in: 0...999_999))
            let body = try HalleyUploadMessage(recordID: pending.instruction.recordID)
                .body(boundary: boundary, filename: uploadName, contents: bytes)
            guard let endpoint = URL(string: "https://" + pending.instruction.host + HalleyStartMessage.endpointPath) else {
                throw localError("Endpoint non valido.")
            }
            var request = URLRequest(url: endpoint)
            request.httpMethod = "POST"
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
            request.setValue("*/*", forHTTPHeaderField: "Accept")
            request.httpBody = body
            uploadAttempted = true
            uploadMenuItem?.isEnabled = false
            log("upload.sent")
            updateStatus("Invio in corso")
            session.dataTask(with: request) { data, response, error in
                DispatchQueue.main.async {
                    if let error = error {
                        self.uploadFailed("Errore di rete: \(error.localizedDescription)")
                        return
                    }
                    guard let r = response as? HTTPURLResponse,
                          r.url?.scheme == "https", r.url?.host == pending.instruction.host,
                          r.url?.path == HalleyStartMessage.endpointPath,
                          r.statusCode == 200,
                          let data = data, data.count <= 1024,
                          HalleyStartMessage.acknowledges(data) else {
                        self.uploadFailed("Il server non ha confermato il completamento con HTTP 200 e OK.")
                        return
                    }
                    self.log("upload.ok")
                    // Se il salvataggio del registro fallisce, la sessione
                    // rimane pending e NON verra cancellata automaticamente.
                    do {
                        try HalleyDocumentStore.shared.markAcknowledged(documentURL: pending.documentURL, uploadedContents: bytes)
                    } catch {
                        self.log("cache.state_save_failed")
                    }
                    self.updateStatus("Ultimo invio riuscito")
                    HalleyNotificationService.shared.notifyAcknowledgedUpload()
                    self.pendingUpload = nil
                    self.downloadedOriginal = nil
                    self.working = false
                    if !automatic {
                        self.alert("Il server ha risposto OK. Attendi il completamento del gestionale e verifica il documento. La copia locale resta disponibile dal menu Halley.")
                    }
                }
            }.resume()
        } catch {
            log("upload.local_invalid")
            updateStatus("Attenzione richiesta")
            alert("Il file locale non è pronto o non è un RTF valido: \(error.localizedDescription). Nessun documento è stato inviato. Verifica la copia locale prima di un nuovo tentativo.")
        }
    }

    private func uploadFailed(_ details: String) {
        if let pending = pendingUpload {
            // Incertezza sulla risposta HTTP: preservare la copia locale.
            try? HalleyDocumentStore.shared.markUncertain(documentURL: pending.documentURL)
        }
        log("upload.uncertain")
        updateStatus("Attenzione richiesta")
        alert("L'invio NON è confermato. \(details) La copia locale è conservata. Non ripetere la richiesta senza prima verificare lo stato dell'atto nel gestionale.")
    }

    private func localError(_ message: String) -> NSError {
        NSError(domain: "HalleyMac", code: 2, userInfo: [NSLocalizedDescriptionKey: message])
    }

    private func fail(_ message: String, event: String) {
        working = false
        log(event)
        updateStatus("Attenzione richiesta")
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
