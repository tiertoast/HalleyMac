import AppKit
import Foundation

// Preferenze locali: non vengono registrati URL, account o dati dei documenti.
enum HalleySettings {
    private static let retentionKey = "HalleyMac.documentRetentionDays"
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
    private var statisticsLabel: NSTextField?

    func show() {
        if let existing = window {
            selectCurrentValue()
            refreshStatistics()
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }
        let width: CGFloat = 475
        let height: CGFloat = 380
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

        let background = NSVisualEffectView(frame: CGRect(x: 0, y: 0, width: width, height: height))
        background.material = .underWindowBackground
        background.blendingMode = .behindWindow
        background.state = .active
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
        stack.setCustomSpacing(18, after: description)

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
        stack.addArrangedSubview(statistics)
        refreshStatistics()
        let actions = NSStackView()
        actions.orientation = .horizontal
        actions.alignment = .centerY
        actions.spacing = 10
        let folder = NSButton(title: "Apri cartella", target: self,
                              action: #selector(openDocuments))
        folder.bezelStyle = .rounded
        actions.addArrangedSubview(folder)
        let clean = NSButton(title: "Pulisci documenti già inviati…", target: self,
                             action: #selector(cleanAcknowledgedDocuments))
        clean.bezelStyle = .rounded
        actions.addArrangedSubview(clean)
        stack.addArrangedSubview(actions)

        let note = label("I documenti creati da versioni precedenti, privi di stato verificabile, non saranno rimossi automaticamente.",
                         size: 11, color: .tertiaryLabelColor)
        note.maximumNumberOfLines = 2
        note.lineBreakMode = .byWordWrapping
        note.preferredMaxLayoutWidth = width - 60
        stack.setCustomSpacing(12, after: actions)
        stack.addArrangedSubview(note)

        window = created
        NSApp.activate(ignoringOtherApps: true)
        created.makeKeyAndOrderFront(nil)
    }

    private func selectCurrentValue() {
        let idx = HalleySettings.allowedDays.firstIndex(of: HalleySettings.retentionDays) ?? 1
        retentionPopup?.selectItem(at: idx)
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
