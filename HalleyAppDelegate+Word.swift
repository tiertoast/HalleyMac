import AppKit
import Foundation

// Apertura dell'RTF in Word e monitoraggio OPEN/CLOSED via AppleScript.
extension HalleyAppDelegate {
    func openDocument(_ data: Data, sessionID id: UUID) {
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
    func startWordMonitor() {
        guard autoUploadEnabled else { return }
        if monitorTimer == nil {
            monitorTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) {
                [weak self] _ in self?.pollNextWordDocument()
            }
            monitorTimer?.tolerance = 0.4
        }
        pollNextWordDocument()
    }

    func stopWordMonitor() {
        monitorTimer?.invalidate()
        monitorTimer = nil
        monitorInFlight = nil
        monitorGeneration = UUID() // Scarta callback AppleScript ormai obsolete.
    }

    func monitoringFallback(_ id: UUID, event: String, message: String) {
        wordMonitors.removeValue(forKey: id)
        do { try registry.markNeedsAttention(id) } catch { return }
        log(event)
        refreshSessionMenu()
        alert(message + " La copia locale resta protetta. Dopo avere salvato e CHIUSO il documento, seleziona il suo invio manuale dal menu HalleyMac.")
    }

    func pollNextWordDocument() {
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

    static func queryWordDocument(_ path: String,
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

    func processWordStatus(_ state: WordDocumentState, sessionID id: UUID, file: URL) {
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

    @objc func sendSavedDocument(_ sender: NSMenuItem) {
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
}
