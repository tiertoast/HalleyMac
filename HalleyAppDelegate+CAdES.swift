import AppKit
import Foundation

#if HALLEYMAC_SIGNUM_LOCAL_TEST
// Menu «Firme CAdES recenti»: documento, data, esito dell'invio, Finder e Signum.
// Nessun identificativo Halley, host o digest compare nel menu.
extension HalleyAppDelegate {
    static let signumBundleIdentifier = "io.github.tiertoast.Signum"
    static let cadesMenuLimit = 10

    func refreshCAdESMenu() {
        guard let root = HalleyCAdESStorage.root() else { cadesMenuItem?.isHidden = true; return }
        let entries = HalleyCAdESStorage.entries(root: root)
        cadesMenuItem?.isHidden = entries.isEmpty
        cadesMenuItem?.title = "Firme CAdES recenti (\(entries.count))"
        let menu = NSMenu(title: "Firme CAdES recenti")
        let dates = DateFormatter()
        dates.locale = Locale(identifier: "it_IT"); dates.dateStyle = .medium; dates.timeStyle = .short
        let signum = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.signumBundleIdentifier)
        // Durante una firma il Portachiavi resta all'invio: niente letture dal menu.
        let readKeychain = !signumLocalCoordinator.isBusy
        for entry in entries.prefix(Self.cadesMenuLimit) {
            let item = NSMenuItem(title: entry.displayName, action: nil, keyEquivalent: "")
            let record: HalleyCAdESUploadRecord?, readable: Bool
            do {
                guard readKeychain else { throw CocoaError(.userCancelled) }
                record = try HalleyCAdESUploadKeychain.shared.loadWithoutPrompt(entry.id); readable = true
            } catch { record = nil; readable = false }
            let actions = NSMenu(title: entry.displayName)
            for line in [dates.string(from: entry.createdAt) + (entry.isCoSign ? " · cofirma" : " · firma"),
                         HalleyCAdESStorage.outcomeLabel(entry, record: record, readable: readable)] {
                let info = NSMenuItem(title: line, action: nil, keyEquivalent: "")
                info.isEnabled = false
                actions.addItem(info)
            }
            actions.addItem(.separator())
            let reveal = NSMenuItem(title: "Mostra nel Finder", action: #selector(revealCAdESCopy(_:)), keyEquivalent: "")
            reveal.target = self; reveal.representedObject = (entry.signed ?? entry.original).path
            actions.addItem(reveal)
            if let signed = entry.signed {
                let open = NSMenuItem(title: "Apri in Signum", action: #selector(openCAdESCopyInSignum(_:)), keyEquivalent: "")
                open.target = self; open.representedObject = signed.path
                open.isEnabled = signum != nil
                if signum == nil { open.toolTip = "Signum non è installato." }
                actions.addItem(open)
            }
            item.submenu = actions
            menu.addItem(item)
        }
        if entries.count > Self.cadesMenuLimit {
            let more = NSMenuItem(title: "Altre \(entries.count - Self.cadesMenuLimit) firme nella cartella…",
                                  action: #selector(showCAdESFolder), keyEquivalent: "")
            more.target = self; menu.addItem(more)
        }
        menu.addItem(.separator())
        let folder = NSMenuItem(title: "Apri cartella delle firme", action: #selector(showCAdESFolder), keyEquivalent: "")
        folder.target = self; menu.addItem(folder)
        cadesMenuItem?.submenu = menu
    }

    /// Accetta solo file dentro la cartella delle firme (il menu può essere vecchio).
    private func cadesFile(_ sender: NSMenuItem) -> URL? {
        guard let path = sender.representedObject as? String, let root = HalleyCAdESStorage.root() else { return nil }
        let url = URL(fileURLWithPath: path).standardizedFileURL
        guard url.path.hasPrefix(root.standardizedFileURL.path + "/"),
              FileManager.default.fileExists(atPath: url.path) else {
            alert("La firma non è più sul Mac: forse è stata eliminata dalla pulizia automatica.")
            return nil
        }
        return url
    }

    @objc func revealCAdESCopy(_ sender: NSMenuItem) {
        guard let url = cadesFile(sender) else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    @objc func openCAdESCopyInSignum(_ sender: NSMenuItem) {
        guard let url = cadesFile(sender),
              let signum = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.signumBundleIdentifier) else { return }
        NSWorkspace.shared.open([url], withApplicationAt: signum, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            if error != nil {
                DispatchQueue.main.async { self.alert("Signum non è riuscito ad aprire la firma.") }
            }
        }
    }

    @objc func showCAdESFolder() {
        guard let root = HalleyCAdESStorage.root() else { return }
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        NSWorkspace.shared.open(root)
    }
}
#endif
