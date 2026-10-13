import AppKit
import Foundation

// Aspetto indipendente dall'impostazione di conservazione dei documenti.
enum HalleyAppearanceMode: String, CaseIterable {
    case automatic
    case light
    case dark

    var nativeAppearance: NSAppearance? {
        switch self {
        case .automatic: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

enum HalleyAppearance {
    static func apply() {
        NSApp.appearance = HalleySettings.appearanceMode.nativeAppearance
    }
}

// Sfondo bianco in tema chiaro; colore nativo di macOS in tema scuro.
// La risoluzione viene ricalcolata quando cambia l'aspetto del sistema o dell'app.
final class HalleyAdaptiveBackgroundView: NSView {
    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let isDark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let color = isDark ? NSColor.windowBackgroundColor : NSColor.white
            layer?.backgroundColor = color.cgColor
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}

// Preferenze locali: non vengono registrati URL, account o dati dei documenti.
enum HalleySettings {
    private static let retentionKey = "HalleyMac.documentRetentionDays"
    private static let appearanceKey = "HalleyMac.appearanceMode"
    private static let notificationsKey = "HalleyMac.uploadNotificationsEnabled"
    private static let midnightReminderKey = "HalleyMac.midnightReminderEnabled"
    private static let lastMidnightReminderKey = "HalleyMac.lastMidnightReminderDay"

    // Gli aggiornamenti dalla 0.5.0 mantengono le notifiche abilitate
    // finché l'utente non sceglie esplicitamente di disattivarle.
    static var uploadNotificationsEnabled: Bool {
        get { UserDefaults.standard.object(forKey: notificationsKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: notificationsKey) }
    }

    // Avviso preventivo delle 23:50, separato dalle notifiche di ricezione.
    // Nessun dominio/numero di atto e nessuna sessione Web in UserDefaults.
    static var midnightReminderEnabled: Bool {
        get { UserDefaults.standard.object(forKey: midnightReminderKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: midnightReminderKey) }
    }

    static var lastMidnightReminderDay: String? {
        get { UserDefaults.standard.string(forKey: lastMidnightReminderKey) }
        set { UserDefaults.standard.set(newValue, forKey: lastMidnightReminderKey) }
    }

    static var appearanceMode: HalleyAppearanceMode {
        get {
            guard let value = UserDefaults.standard.string(forKey: appearanceKey),
                  let mode = HalleyAppearanceMode(rawValue: value) else { return .automatic }
            return mode
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: appearanceKey) }
    }

    static let allowedDays = [1, 7, 30, 0]

    static var retentionDays: Int {
        get {
            guard let stored = UserDefaults.standard.object(forKey: retentionKey) as? Int,
                  allowedDays.contains(stored) else { return 7 }
            return stored
        }
        set {
            guard allowedDays.contains(newValue) else { return }
            UserDefaults.standard.set(newValue, forKey: retentionKey)
        }
    }

    static var documentsRoot: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/HalleyMac/Documenti",
                                    isDirectory: true)
    }
}

final class HalleyPreferencesWindow: NSObject {
    static let shared = HalleyPreferencesWindow()
    private var window: NSWindow?
    private var retentionPopup: NSPopUpButton?
    private var appearancePopup: NSPopUpButton?
    private var notificationsCheckbox: NSButton?
    private var midnightReminderCheckbox: NSButton?
    var onAppearanceChanged: (() -> Void)?
    private var statisticsLabel: NSTextField?
    // Fornita dal delegate: vieta la pulizia durante una richiesta Halley.
    var mayRemoveAllDocuments: (() -> Bool)?
    private var removalInProgress = false
    var isRemovingAllDocuments: Bool { removalInProgress }

    func show() {
        if let existing = window {
            selectCurrentValue()
            selectAppearanceValue()
            selectNotificationsValue()
            selectMidnightReminderValue()
            refreshStatistics()
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }
        let width: CGFloat = 475
        let height: CGFloat = 564
        let created = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.titled, .closable],
            backing: .buffered, defer: false
        )
        created.title = "Impostazioni di HalleyMac"
        created.isReleasedWhenClosed = false
        created.center()
        created.minSize = NSSize(width: width, height: height)
        created.maxSize = created.minSize

        // Segue l'aspetto globale di HalleyMac: automatico / chiaro / scuro.
        created.appearance = nil
        let background = HalleyAdaptiveBackgroundView(
            frame: CGRect(x: 0, y: 0, width: width, height: height)
        )
        background.wantsLayer = true
        created.contentView = background

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        background.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: background.leadingAnchor, constant: 25),
            stack.trailingAnchor.constraint(equalTo: background.trailingAnchor, constant: -25),
            stack.topAnchor.constraint(equalTo: background.topAnchor, constant: 30)
        ])

        stack.addArrangedSubview(label("Documenti temporanei", size: 19, weight: .semibold))
        let description = label("HalleyMac conserva copie locali dei documenti aperti in Word.",
                                size: 12, color: .secondaryLabelColor)
        stack.addArrangedSubview(description)
        stack.setCustomSpacing(16, after: description)

        let appearanceRow = NSStackView()
        appearanceRow.orientation = .horizontal
        appearanceRow.alignment = .centerY
        appearanceRow.spacing = 25
        appearanceRow.addArrangedSubview(label("Aspetto:", size: 13, weight: .medium))
        let appearance = NSPopUpButton(
            frame: NSRect(x: 0, y: 0, width: 215, height: 28), pullsDown: false
        )
        appearance.addItems(withTitles: [
            "Automatico (come macOS)", "Chiaro", "Scuro"
        ])
        appearance.target = self
        appearance.action = #selector(updateAppearance(_:))
        appearance.setAccessibilityLabel("Aspetto dell'applicazione")
        appearance.setAccessibilityHelp("Automatico segue l'aspetto di macOS; Chiaro e Scuro lo impostano per HalleyMac")
        appearancePopup = appearance
        appearanceRow.addArrangedSubview(appearance)
        stack.addArrangedSubview(appearanceRow)
        selectAppearanceValue()
        stack.setCustomSpacing(12, after: appearanceRow)

        let notification = NSButton(
            checkboxWithTitle: "Notifiche di ricezione documenti",
            target: self, action: #selector(updateNotifications(_:))
        )
        notification.toolTip = "Mostra una notifica silenziosa solo dopo la conferma HTTP del server Halley."
        notification.setAccessibilityHelp("Le notifiche sono mostrate soltanto dopo la conferma di ricezione del server")
        notificationsCheckbox = notification
        stack.addArrangedSubview(notification)
        selectNotificationsValue()
        let notificationNote = label(
            "Attive per impostazione predefinita, senza suoni. macOS può richiedere l'autorizzazione.",
            size: 11, color: .secondaryLabelColor
        )
        notificationNote.maximumNumberOfLines = 2
        notificationNote.preferredMaxLayoutWidth = width - 60
        stack.addArrangedSubview(notificationNote)
        stack.setCustomSpacing(10, after: notificationNote)

        let midnightReminder = NSButton(
            checkboxWithTitle: "Avvisa alle 23:50 se ci sono documenti Word da inviare",
            target: self, action: #selector(updateMidnightReminder(_:))
        )
        midnightReminder.toolTip = "Solo con sessioni Word in modifica, non ancora inviate. Nessun invio automatico a mezzanotte."
        midnightReminder.setAccessibilityHelp(
            "Una notifica silenziosa per giorno, soltanto alle 23:50 o poco dopo se un documento Word è ancora in lavorazione"
        )
        midnightReminderCheckbox = midnightReminder
        stack.addArrangedSubview(midnightReminder)
        selectMidnightReminderValue()
        stack.setCustomSpacing(14, after: midnightReminder)

        let row = NSStackView()
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 16
        row.addArrangedSubview(label("Conservazione:", size: 13, weight: .medium))
        let popup = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 175, height: 28),
                                  pullsDown: false)
        popup.addItems(withTitles: ["1 giorno", "7 giorni (consigliato)", "30 giorni", "Mai"])
        popup.target = self
        popup.action = #selector(updateRetention(_:))
        popup.setAccessibilityLabel("Conservazione dei documenti temporanei")
        popup.setAccessibilityHelp("Seleziona dopo quanti giorni eliminare solo le copie con ricezione confermata")
        retentionPopup = popup
        row.addArrangedSubview(popup)
        stack.addArrangedSubview(row)
        selectCurrentValue()
        let explanation = label("La pulizia automatica riguarderà soltanto documenti con ricezione confermata dal server. Le copie con invio pendente, incerto o non classificato saranno protette.",
                                size: 11.5, color: .secondaryLabelColor)
        explanation.maximumNumberOfLines = 3
        explanation.lineBreakMode = .byWordWrapping
        explanation.preferredMaxLayoutWidth = width - 60
        stack.addArrangedSubview(explanation)
        stack.setCustomSpacing(14, after: explanation)

        let statistics = label("", size: 12, weight: .medium,
                               color: .secondaryLabelColor)
        statisticsLabel = statistics
        statistics.setAccessibilityLabel("Statistiche dei documenti temporanei")
        stack.addArrangedSubview(statistics)
        refreshStatistics()
        let actions = NSStackView()
        actions.orientation = .horizontal
        actions.alignment = .centerY
        actions.spacing = 10
        let folder = NSButton(title: "Apri cartella", target: self,
                              action: #selector(openDocuments))
        folder.bezelStyle = .rounded
        folder.setAccessibilityHelp("Apre la cartella locale protetta dei documenti HalleyMac")
        actions.addArrangedSubview(folder)
        let clean = NSButton(title: "Pulisci documenti già inviati…", target: self,
                             action: #selector(cleanAcknowledgedDocuments))
        clean.bezelStyle = .rounded
        clean.setAccessibilityHelp("Elimina soltanto le copie locali già inviate e verificate, dopo conferma")
        actions.addArrangedSubview(clean)
        stack.addArrangedSubview(actions)
        let removeAll = NSButton(title: "Elimina tutto…", target: self,
                                 action: #selector(removeAllDocuments))
        removeAll.bezelStyle = .rounded
        removeAll.toolTip = "Anche copie pendenti, incerte o create da versioni precedenti"
        removeAll.setAccessibilityHelp("Operazione distruttiva: sposta tutte le copie locali nel Cestino dopo due conferme")
        stack.addArrangedSubview(removeAll)

        let note = label("La pulizia automatica protegge le copie non verificate. «Elimina tutto» le sposta nel Cestino solo dopo una doppia conferma.",
                         size: 11, color: .secondaryLabelColor)
        note.maximumNumberOfLines = 2
        note.lineBreakMode = .byWordWrapping
        note.preferredMaxLayoutWidth = width - 60
        stack.setCustomSpacing(9, after: removeAll)
        stack.addArrangedSubview(note)

        // Navigazione coerente con Tab e Shift-Tab, senza modificare il layout.
        appearance.nextKeyView = notification
        notification.nextKeyView = midnightReminder
        midnightReminder.nextKeyView = popup
        popup.nextKeyView = folder
        folder.nextKeyView = clean
        clean.nextKeyView = removeAll
        removeAll.nextKeyView = appearance
        created.initialFirstResponder = appearance

        window = created
        NSApp.activate(ignoringOtherApps: true)
        created.makeKeyAndOrderFront(nil)
    }

    private func selectCurrentValue() {
        let idx = HalleySettings.allowedDays.firstIndex(of: HalleySettings.retentionDays) ?? 1
        retentionPopup?.selectItem(at: idx)
    }

    private func selectAppearanceValue() {
        switch HalleySettings.appearanceMode {
        case .automatic: appearancePopup?.selectItem(at: 0)
        case .light: appearancePopup?.selectItem(at: 1)
        case .dark: appearancePopup?.selectItem(at: 2)
        }
    }

    private func selectNotificationsValue() {
        notificationsCheckbox?.state = HalleySettings.uploadNotificationsEnabled ? .on : .off
    }

    private func selectMidnightReminderValue() {
        midnightReminderCheckbox?.state = HalleySettings.midnightReminderEnabled ? .on : .off
    }

    @objc private func updateMidnightReminder(_ sender: NSButton) {
        HalleySettings.midnightReminderEnabled = (sender.state == .on)
        if HalleySettings.midnightReminderEnabled {
            HalleyNotificationService.shared.requestPermissionForMidnightReminderIfNeeded()
        }
    }

    @objc private func updateNotifications(_ sender: NSButton) {
        HalleySettings.uploadNotificationsEnabled = (sender.state == .on)
        if HalleySettings.uploadNotificationsEnabled {
            HalleyNotificationService.shared.requestPermissionIfNeeded()
        }
    }

    @objc private func updateAppearance(_ sender: NSPopUpButton) {
        switch sender.indexOfSelectedItem {
        case 0: HalleySettings.appearanceMode = .automatic
        case 1: HalleySettings.appearanceMode = .light
        case 2: HalleySettings.appearanceMode = .dark
        default: return
        }
        // Applica subito la scelta, anche con finestre già aperte.
        HalleyAppearance.apply()
        onAppearanceChanged?()
    }

    @objc private func updateRetention(_ sender: NSPopUpButton) {
        let idx = sender.indexOfSelectedItem
        guard HalleySettings.allowedDays.indices.contains(idx) else { return }
        HalleySettings.retentionDays = HalleySettings.allowedDays[idx]
    }

    private func refreshStatistics() {
        let stats = HalleyDocumentStore.shared.statistics()
        statisticsLabel?.stringValue =
            "Sessioni locali: \(stats.total)  ·  Ricezione OK: \(stats.acknowledged)  ·  Protette: \(stats.protected)"
    }

    @objc private func cleanAcknowledgedDocuments() {
        if !NSRunningApplication.runningApplications(withBundleIdentifier: "com.microsoft.Word").isEmpty {
            let alert = NSAlert()
            alert.messageText = "Chiudi Word prima della pulizia"
            alert.informativeText = "Per evitare di cancellare un documento locale aperto, la pulizia è disponibile soltanto quando Word non è in esecuzione."
            alert.alertStyle = .informational
            alert.runModal()
            return
        }
        let stats = HalleyDocumentStore.shared.statistics()
        guard stats.acknowledged > 0 else {
            let info = NSAlert()
            info.messageText = "Nessun documento eliminabile"
            info.informativeText = "Le copie pendenti, incerte o prive di registro vengono conservate."
            info.runModal()
            return
        }
        let confirm = NSAlert()
        confirm.messageText = "Pulisci i documenti già inviati?"
        confirm.informativeText =
            "HalleyMac controllerà fino a \(stats.acknowledged) sessioni con ricevuta HTTP OK. " +
            "Le copie non inviate, incerte, create da versioni precedenti " +
            "o modificate dopo l'invio saranno mantenute. L'eliminazione è definitiva."
        confirm.alertStyle = .warning
        confirm.addButton(withTitle: "Pulisci documenti")
        confirm.addButton(withTitle: "Annulla")
        NSApp.activate(ignoringOtherApps: true)
        guard confirm.runModal() == .alertFirstButtonReturn else { return }

        let result = HalleyDocumentStore.shared.cleanup(olderThanDays: 0)
        refreshStatistics()
        let outcome = NSAlert()
        outcome.messageText = "Pulizia completata"
        outcome.informativeText =
            "Sessioni eliminate: \(result.removed). " +
            "Sessioni protette o non idonee: \(result.skipped). " +
            "Errori di eliminazione: \(result.failed)."
        outcome.runModal()
    }

    @objc private func removeAllDocuments() {
        guard !removalInProgress else { return }
        if !NSRunningApplication.runningApplications(withBundleIdentifier: "com.microsoft.Word").isEmpty {
            let warning = NSAlert()
            warning.messageText = "Prima chiudi Microsoft Word"
            warning.informativeText = "Non è possibile rimuovere le copie locali mentre Word è in esecuzione."
            warning.alertStyle = .warning
            warning.runModal()
            return
        }
        guard mayRemoveAllDocuments?() == true else {
            let warning = NSAlert()
            warning.messageText = "Operazione Halley in corso"
            warning.informativeText = "Attendi la fine dell'operazione prima di eliminare le copie locali."
            warning.alertStyle = .warning
            warning.runModal()
            return
        }
        let root = HalleyDocumentStore.documentsRoot
        let fm = FileManager.default
        guard fm.fileExists(atPath: root.path) else {
            let info = NSAlert()
            info.messageText = "Nessun documento da eliminare"
            info.runModal()
            return
        }
        do {
            // Controlla che la cartella principale non sia un collegamento simbolico.
            let attrs = try root.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            guard attrs.isDirectory == true, attrs.isSymbolicLink != true else {
                throw NSError(domain: "HalleyMac", code: 3,
                              userInfo: [NSLocalizedDescriptionKey: "La cartella documenti non è una directory valida."])
            }
        } catch {
            let warning = NSAlert()
            warning.messageText = "La cartella non può essere rimossa"
            warning.informativeText = error.localizedDescription
            warning.runModal()
            return
        }

        let first = NSAlert()
        first.messageText = "Eliminare TUTTE le copie locali?"
        first.informativeText =
            "Questa operazione include anche i documenti non inviati, con esito incerto, " +
            "e quelli delle versioni precedenti di HalleyMac. Potresti perdere modifiche " +
            "non registrate su Halley. La cartella sarà spostata nel Cestino del Mac."
        first.alertStyle = .warning
        first.addButton(withTitle: "Continua…")
        first.addButton(withTitle: "Annulla")
        NSApp.activate(ignoringOtherApps: true)
        guard first.runModal() == .alertFirstButtonReturn else { return }

        let second = NSAlert()
        second.messageText = "Conferma definitiva"
        second.informativeText = "Per confermare, digita ELIMINA. Controlla prima che i documenti importanti siano salvati nel gestionale."
        second.alertStyle = .warning
        let textField = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 26))
        textField.placeholderString = "Scrivi ELIMINA"
        second.accessoryView = textField
        second.addButton(withTitle: "Sposta tutto nel Cestino")
        second.addButton(withTitle: "Annulla")
        guard second.runModal() == .alertFirstButtonReturn,
              textField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines) == "ELIMINA" else {
            return
        }
        // Ricontrolla dopo i dialoghi, nel caso sia stata avviata un'operazione nel frattempo.
        guard mayRemoveAllDocuments?() == true,
              NSRunningApplication.runningApplications(withBundleIdentifier: "com.microsoft.Word").isEmpty else {
            let warning = NSAlert()
            warning.messageText = "Pulizia interrotta"
            warning.informativeText = "Nel frattempo è iniziata un'operazione: i documenti sono rimasti intatti."
            warning.runModal()
            return
        }
        removalInProgress = true
        NSWorkspace.shared.recycle([root]) { [weak self] _, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.removalInProgress = false
                if let error = error {
                    let failure = NSAlert()
                    failure.messageText = "Impossibile spostare i documenti nel Cestino"
                    failure.informativeText = error.localizedDescription
                    failure.runModal()
                } else {
                    do {
                        try fm.createDirectory(at: root, withIntermediateDirectories: true)
                        try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: root.path)
                        self.refreshStatistics()
                        let success = NSAlert()
                        success.messageText = "Copie locali spostate nel Cestino"
                        success.informativeText = "I file possono essere recuperati dal Cestino finché non viene svuotato."
                        success.runModal()
                    } catch {
                        let failure = NSAlert()
                        failure.messageText = "Cartella documenti da ricreare"
                        failure.informativeText = error.localizedDescription
                        failure.runModal()
                    }
                }
            }
        }
    }

    @objc private func openDocuments() {
        let root = HalleySettings.documentsRoot
        do {
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            NSWorkspace.shared.open(root)
        } catch {
            let message = NSAlert()
            message.messageText = "Impossibile aprire la cartella"
            message.informativeText = error.localizedDescription
            message.runModal()
        }
    }

    private func label(_ title: String, size: CGFloat,
                       weight: NSFont.Weight = .regular,
                       color: NSColor = .labelColor) -> NSTextField {
        let field = NSTextField(labelWithString: title)
        field.font = .systemFont(ofSize: size, weight: weight)
        field.textColor = color
        return field
    }
}
