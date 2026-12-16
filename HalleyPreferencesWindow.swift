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

// Build 35: il bundle id è passato da «it.local.halleymac.signum08» a
// «io.github.tiertoast.halleymac». Le preferenze del vecchio dominio vengono
// copiate una volta sola; i valori già presenti nel nuovo dominio restano.
enum HalleyPreferencesMigration {
    static let legacyDomain = "it.local.halleymac.signum08"
    static let doneKey = "HalleyMac.preferencesMigratedFromSignum08"

    @discardableResult
    static func run(legacy: [String: Any]?, into defaults: UserDefaults) -> Int {
        guard !defaults.bool(forKey: doneKey) else { return 0 }
        var copied = 0
        for (key, value) in legacy ?? [:] where copiedKey(key) && defaults.object(forKey: key) == nil {
            defaults.set(value, forKey: key)
            copied += 1
        }
        defaults.set(true, forKey: doneKey)
        return copied
    }

    // Solo le chiavi dell'app: impostazioni e ultimo certificato scelto.
    static func copiedKey(_ key: String) -> Bool {
        key.hasPrefix("HalleyMac.") || key == HalleySignumLocalCoordinator.lastCertificateKey
    }

    @discardableResult
    static func runForInstalledApp() -> Int {
        run(legacy: UserDefaults.standard.persistentDomain(forName: legacyDomain), into: .standard)
    }
}

// Preferenze locali: non vengono registrati URL, account o dati dei documenti.
enum HalleySettings {
    private static let retentionKey = "HalleyMac.documentRetentionDays"
    private static let appearanceKey = "HalleyMac.appearanceMode"
    private static let notificationsKey = "HalleyMac.uploadNotificationsEnabled"
    private static let midnightReminderKey = "HalleyMac.midnightReminderEnabled"
    private static let lastMidnightReminderKey = "HalleyMac.lastMidnightReminderDay"
    private static let showArchivedCopiesKey = "HalleyMac.showArchivedCopiesInMenu"
    private static let updateCheckKey = "HalleyMac.updateCheckEnabled"
    private static let autoUploadKey = "HalleyMac.autoUploadOnWordClose"

    // Invio automatico alla chiusura di Word: attivo finche' l'utente non lo
    // spegne dal menu; la scelta resta valida anche dopo il riavvio.
    static var autoUploadEnabled: Bool {
        get { UserDefaults.standard.object(forKey: autoUploadKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: autoUploadKey) }
    }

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

    // Soltanto visibilità del sottomenu: non cambia manifest, RTF o Portachiavi.
    // Avviso di nuova versione: attivo finché l'utente non lo spegne.
    static var updateCheckEnabled: Bool {
        get { UserDefaults.standard.object(forKey: updateCheckKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: updateCheckKey) }
    }

    static var showArchivedCopiesInMenu: Bool {
        get { UserDefaults.standard.object(forKey: showArchivedCopiesKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: showArchivedCopiesKey) }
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
    private var updateCheckbox: NSButton?
    private var archivedCopiesCheckbox: NSButton?
    var onAppearanceChanged: (() -> Void)?
    var onDocumentMenuChanged: (() -> Void)?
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
            selectArchivedCopiesValue()
            refreshStatistics()
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let width: CGFloat = 520
        let height: CGFloat = 585
        let contentWidth = width - 50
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
        created.appearance = nil

        let background = HalleyAdaptiveBackgroundView(
            frame: CGRect(x: 0, y: 0, width: width, height: height)
        )
        background.wantsLayer = true
        created.contentView = background

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 9
        stack.translatesAutoresizingMaskIntoConstraints = false
        background.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: background.leadingAnchor, constant: 25),
            stack.trailingAnchor.constraint(equalTo: background.trailingAnchor, constant: -25),
            stack.topAnchor.constraint(equalTo: background.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: background.bottomAnchor, constant: -16)
        ])

        // Larghezze esplicite per evitare il taglio delle note su macOS:
        // multilinea e misure effettive definite PRIMA di Auto Layout.
        func help(_ text: String, size: CGFloat = 11.5) -> NSTextField {
            let field = label(text, size: size, color: .secondaryLabelColor)
            field.maximumNumberOfLines = 0
            field.lineBreakMode = .byWordWrapping
            field.preferredMaxLayoutWidth = contentWidth
            field.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true
            return field
        }
        func divider() -> NSBox {
            let line = NSBox()
            line.boxType = .separator
            line.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true
            return line
        }
        func sectionTitle(_ text: String) -> NSTextField {
            label(text, size: 17, weight: .semibold)
        }

        // MARK: Aspetto
        stack.addArrangedSubview(sectionTitle("Aspetto"))
        let appearanceRow = NSStackView()
        appearanceRow.orientation = .horizontal
        appearanceRow.alignment = .centerY
        appearanceRow.spacing = 20
        appearanceRow.addArrangedSubview(label("Tema:", size: 13, weight: .medium))
        let appearance = NSPopUpButton(
            frame: NSRect(x: 0, y: 0, width: 215, height: 28), pullsDown: false
        )
        appearance.addItems(withTitles: ["Automatico (come macOS)", "Chiaro", "Scuro"])
        appearance.target = self
        appearance.action = #selector(updateAppearance(_:))
        appearance.setAccessibilityLabel("Aspetto dell'applicazione")
        appearance.setAccessibilityHelp("Automatico segue macOS; Chiaro e Scuro scelgono un tema per HalleyMac")
        appearancePopup = appearance
        appearanceRow.addArrangedSubview(appearance)
        stack.addArrangedSubview(appearanceRow)
        selectAppearanceValue()
        stack.setCustomSpacing(16, after: appearanceRow)

        // MARK: Notifiche
        stack.addArrangedSubview(divider())
        stack.addArrangedSubview(sectionTitle("Notifiche"))
        let notification = NSButton(
            checkboxWithTitle: "Conferma ricezione documenti",
            target: self, action: #selector(updateNotifications(_:))
        )
        notification.toolTip = "Notifica silenziosa solo dopo la conferma HTTP del server Halley."
        notification.setAccessibilityHelp("Avvisa soltanto dopo la conferma di ricezione del documento da Halley")
        notificationsCheckbox = notification
        stack.addArrangedSubview(notification)
        selectNotificationsValue()

        let notificationNote = help("Notifica silenziosa dopo la conferma dell'invio da parte di Halley.", size: 11)
        stack.addArrangedSubview(notificationNote)
        stack.setCustomSpacing(12, after: notificationNote)

        let midnightReminder = NSButton(
            checkboxWithTitle: "Avviso alle 23:50 per documenti Word da inviare",
            target: self, action: #selector(updateMidnightReminder(_:))
        )
        midnightReminder.toolTip = "Nessun avviso se non ci sono documenti Word da inviare. Nessun invio forzato."
        midnightReminder.setAccessibilityHelp(
            "Avviso alle 23:50 soltanto se Word ha documenti ancora in lavorazione e non inviati"
        )
        midnightReminderCheckbox = midnightReminder
        stack.addArrangedSubview(midnightReminder)
        selectMidnightReminderValue()

        let midnightNote = help(
            "Halley interrompe normalmente le sessioni web a mezzanotte. " +
            "Se Word ha documenti ancora da inviare, ti ricordiamo di salvarli e chiuderli in tempo.",
            size: 11
        )
        stack.addArrangedSubview(midnightNote)
        stack.setCustomSpacing(16, after: midnightNote)

        // MARK: Aggiornamenti
        stack.addArrangedSubview(divider())
        stack.addArrangedSubview(sectionTitle("Aggiornamenti"))
        let updates = NSButton(checkboxWithTitle: "Avvisa quando c'è una nuova versione",
                               target: self, action: #selector(updateUpdateCheck(_:)))
        updates.state = HalleySettings.updateCheckEnabled ? .on : .off
        updates.setAccessibilityHelp("Controlla su GitHub, al massimo una volta al giorno, se è uscita una nuova versione")
        updateCheckbox = updates
        stack.addArrangedSubview(updates)
        let updatesNote = help("Controlla su GitHub al massimo una volta al giorno, senza inviare dati di HalleyMac o di Halley (GitHub vede solo l'indirizzo IP, come per ogni sito). Mostra la novità nel menu; non scarica e non installa nulla.", size: 11)
        stack.addArrangedSubview(updatesNote)
        stack.setCustomSpacing(16, after: updatesNote)

        // MARK: Documenti temporanei
        stack.addArrangedSubview(divider())
        stack.addArrangedSubview(sectionTitle("Documenti temporanei"))
        let documentsNote = help("Le copie RTF locali rimangono disponibili anche se l'invio non si completa.", size: 11)
        stack.addArrangedSubview(documentsNote)

        let retentionRow = NSStackView()
        retentionRow.orientation = .horizontal
        retentionRow.alignment = .centerY
        retentionRow.spacing = 18
        retentionRow.addArrangedSubview(label("Conservazione:", size: 13, weight: .medium))
        let popup = NSPopUpButton(
            frame: NSRect(x: 0, y: 0, width: 195, height: 28), pullsDown: false
        )
        popup.addItems(withTitles: ["1 giorno", "7 giorni (consigliato)", "30 giorni", "Mai"])
        popup.target = self
        popup.action = #selector(updateRetention(_:))
        popup.setAccessibilityLabel("Conservazione dei documenti temporanei")
        popup.setAccessibilityHelp("Le copie pendenti, incerte e non classificate non vengono eliminate automaticamente")
        retentionPopup = popup
        retentionRow.addArrangedSubview(popup)
        stack.addArrangedSubview(retentionRow)
        selectCurrentValue()

        let explanation = help(
            "La pulizia automatica elimina soltanto le copie con ricezione confermata. " +
            "I documenti pendenti, incerti o modificati dopo l'invio restano protetti.",
            size: 11
        )
        stack.addArrangedSubview(explanation)
        stack.setCustomSpacing(11, after: explanation)

        let statistics = label("", size: 12, weight: .medium, color: .secondaryLabelColor)
        statisticsLabel = statistics
        statistics.setAccessibilityLabel("Statistiche dei documenti temporanei")
        stack.addArrangedSubview(statistics)
        refreshStatistics()
        stack.setCustomSpacing(11, after: statistics)

        let showArchived = NSButton(
            checkboxWithTitle: "Mostra copie archiviate nel menu",
            target: self, action: #selector(updateArchivedCopiesVisibility(_:))
        )
        showArchived.toolTip = "Nasconde soltanto il sottomenu; i documenti locali non vengono cancellati."
        showArchived.setAccessibilityHelp(
            "Mostra o nasconde il sottomenu Copie archiviate senza eliminare i file"
        )
        archivedCopiesCheckbox = showArchived
        stack.addArrangedSubview(showArchived)
        selectArchivedCopiesValue()
        let archiveNote = help(
            "Se disattivato, i file restano conservati e accessibili dalla cartella.",
            size: 11
        )
        stack.addArrangedSubview(archiveNote)
        stack.setCustomSpacing(13, after: archiveNote)

        // Comandi ordinari: due pulsanti AppKit allineati, senza superficie
        // Liquid Glass aggiuntiva. Le larghezze sono esplicite e il pulsante
        // distruttivo occupa ESATTAMENTE la larghezza complessiva del gruppo.
        let actions = NSStackView()
        actions.orientation = .horizontal
        actions.alignment = .centerY
        actions.spacing = 10

        let folder = NSButton(title: "Apri cartella", target: self,
                              action: #selector(openDocuments))
        folder.bezelStyle = .rounded
        folder.setAccessibilityHelp("Apre la cartella locale protetta dei documenti HalleyMac")
        folder.widthAnchor.constraint(equalToConstant: 135).isActive = true
        actions.addArrangedSubview(folder)

        let clean = NSButton(title: "Pulisci copie inviate…", target: self,
                             action: #selector(cleanAcknowledgedDocuments))
        clean.bezelStyle = .rounded
        clean.setAccessibilityHelp("Elimina soltanto copie inviate e verificate, dopo conferma")
        clean.widthAnchor.constraint(equalToConstant: 195).isActive = true
        actions.addArrangedSubview(clean)
        stack.addArrangedSubview(actions)

        let removeAll = NSButton(title: "Elimina tutto…", target: self,
                                 action: #selector(removeAllDocuments))
        removeAll.bezelStyle = .rounded
        // Rosso semibold nativo, senza un nuovo sfondo o un controllo custom.
        removeAll.attributedTitle = NSAttributedString(
            string: "Elimina tutto…",
            attributes: [
                .font: NSFont.systemFont(ofSize: NSFont.systemFontSize, weight: .semibold),
                .foregroundColor: NSColor.systemRed
            ]
        )
        removeAll.toolTip = "Include anche copie pendenti, incerte o create da versioni precedenti"
        removeAll.setAccessibilityHelp(
            "Operazione distruttiva: sposta tutte le copie locali nel Cestino dopo due conferme"
        )
        stack.setCustomSpacing(12, after: actions)
        stack.addArrangedSubview(removeAll)
        // I due controlli hanno ora un antenato comune (stack).
        // Attivare il vincolo PRIMA di addArrangedSubview genera un'eccezione
        // AppKit e impedisce l'apertura della finestra Impostazioni.
        NSLayoutConstraint.activate([
            removeAll.widthAnchor.constraint(equalTo: actions.widthAnchor),
            removeAll.leadingAnchor.constraint(equalTo: actions.leadingAnchor)
        ])

        let finalNote = help(
            "«Elimina tutto» sposta nel Cestino anche le copie non confermate, " +
            "solo dopo due conferme esplicite.",
            size: 11
        )
        stack.addArrangedSubview(finalNote)

        // Ordine Tab e Shift-Tab coerente con le tre sezioni.
        appearance.nextKeyView = notification
        notification.nextKeyView = midnightReminder
        if let updates = updateCheckbox {
            midnightReminder.nextKeyView = updates
            updates.nextKeyView = popup
        } else {
            midnightReminder.nextKeyView = popup
        }
        popup.nextKeyView = showArchived
        showArchived.nextKeyView = folder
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

    @objc private func updateUpdateCheck(_ sender: NSButton) {
        HalleySettings.updateCheckEnabled = sender.state == .on
        NotificationCenter.default.post(name: .halleyUpdateCheckChanged, object: nil)
    }

    @objc private func updateMidnightReminder(_ sender: NSButton) {
        HalleySettings.midnightReminderEnabled = (sender.state == .on)
        if HalleySettings.midnightReminderEnabled {
            HalleyNotificationService.shared.requestPermissionForMidnightReminderIfNeeded()
        }
    }

    private func selectArchivedCopiesValue() {
        archivedCopiesCheckbox?.state = HalleySettings.showArchivedCopiesInMenu ? .on : .off
    }

    @objc private func updateArchivedCopiesVisibility(_ sender: NSButton) {
        HalleySettings.showArchivedCopiesInMenu = (sender.state == .on)
        // Rifrescare subito il menu senza modificare gli RTF archiviati.
        onDocumentMenuChanged?()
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
        onDocumentMenuChanged?()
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
                // Il Cestino opera in asincrono. Qualunque sia l'esito,
                // ricostruire le voci del menu dal filesystem alla fine.
                defer {
                    self.refreshStatistics()
                    self.onDocumentMenuChanged?()
                }
                if let error = error {
                    let failure = NSAlert()
                    failure.messageText = "Impossibile spostare i documenti nel Cestino"
                    failure.informativeText = error.localizedDescription
                    failure.runModal()
                } else {
                    do {
                        try fm.createDirectory(at: root, withIntermediateDirectories: true)
                        try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: root.path)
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
