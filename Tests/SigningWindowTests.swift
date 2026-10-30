import AppKit
import Foundation

@main struct SigningWindowTests {
    static func spin(_ condition: () -> Bool) {
        let deadline = Date().addingTimeInterval(8)
        while !condition() && Date() < deadline { RunLoop.current.run(until: Date().addingTimeInterval(0.01)) }
        precondition(condition(), "UI test timed out")
    }
    static func views(_ view: NSView) -> [NSView] { [view] + view.subviews.flatMap(views) }
    static func main() throws {
        NSApplication.shared.setActivationPolicy(.accessory)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("HalleyUI-offline-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        var successNotifications = 0
        for scenario in ["success", "failed", "cancelled", "uncertain", "upload-uncertain", "cancel-before-pin", "malformed", "download-error", "premature-success", "oversized"] {
            let helper = root.appendingPathComponent(scenario)
            let code = ["failed": 1, "cancelled": 2, "uncertain": 3][scenario] ?? 0
            let offer = scenario == "malformed" ? "{}" : "{\"version\":1,\"certificates\":[\"Mario Rossi — token sintetico\"]}"
            var script = "#!/bin/bash\nprintf '%s\\n' '\(offer)'\nIFS= read -r selection || exit 2\nprintf '\\060abcdefghijklmnop' > \"$3\"\nexit \(code)\n"
            if scenario == "premature-success" { script = "#!/bin/bash\nexit 0\n" }
            if scenario == "oversized" { script = "#!/bin/bash\n/usr/bin/awk 'BEGIN {for(i=0;i<70000;i++) printf \"x\"}'\nIFS= read -r selection || exit 2\n" }
            try script.write(to: helper, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: helper.path)
            let coordinator = HalleySignumLocalCoordinator(helperURL: helper, storageRoot: root,
                notifySuccess: { successNotifications += 1 })
            var callbacks = 0
            coordinator.begin(pdfURL: URL(string: "https://example.invalid/halley/Documento.pdf")!,
                destination: "example.invalid — /ambiente/Documento.pdf.p7m",
                download: { _, callback in
                    callback(scenario == "download-error" ? .failure(CocoaError(.fileReadUnknown)) : .success(Data("%PDF-offline".utf8)))
                }, completion: { result in
                    callbacks += 1
                    switch result {
                    case .success:
                        precondition(coordinator.hasExplicitConsent)
                        if scenario == "upload-uncertain" { coordinator.uploadFailed(uncertain: true) }
                        else { coordinator.uploadSucceeded(); coordinator.uploadSucceeded() }
                    case .failure: break
                    }
                })
            let windows = NSApp.windows.filter { $0.isVisible && $0.title == "HalleyMac — Firma documento" }
            precondition(windows.count == 1)
            let window = windows[0]
            let all = views(window.contentView!)
            let button = all.compactMap { $0 as? NSButton }.first { $0.title == "Firma e carica" }!
            let cancel = all.compactMap { $0 as? NSButton }.first { $0.title == "Annulla" }!
            let pin = all.compactMap { $0 as? NSSecureTextField }.first!
            precondition(!button.isEnabled && !coordinator.hasExplicitConsent)
            if scenario == "cancel-before-pin" { cancel.performClick(nil) }
            else if !["malformed", "download-error", "premature-success", "oversized"].contains(scenario) {
                spin { button.isEnabled }
                precondition(pin.isEnabled)
                // Capture actual AppKit layout using synthetic labels only.
                if scenario == "success", CommandLine.arguments.count > 1 {
                    window.contentView!.layoutSubtreeIfNeeded()
                    let view = window.contentView!
                    let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
                    view.cacheDisplay(in: view.bounds, to: bitmap)
                    let composite = NSImage(size: view.bounds.size)
                    composite.lockFocus()
                    NSColor.windowBackgroundColor.setFill(); NSBezierPath(rect: view.bounds).fill()
                    bitmap.draw(in: view.bounds)
                    composite.unlockFocus()
                    try NSBitmapImageRep(data: composite.tiffRepresentation!)!
                        .representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
                }
                pin.stringValue = "offline-only"; button.performClick(nil); button.performClick(nil)
                precondition(pin.stringValue.isEmpty && !button.isEnabled)
            }
            spin { callbacks == 1 }
            if scenario == "success" { precondition(!coordinator.isBusy) }
            else {
                precondition(coordinator.isBusy && cancel.title == "Chiudi")
                if scenario == "upload-uncertain" {
                    precondition(all.compactMap { $0 as? NSTextField }.contains { $0.stringValue.contains("caricamento incerto") })
                }
                cancel.performClick(nil); precondition(!coordinator.isBusy)
            }
            precondition(callbacks == 1)
        }
        precondition(successNotifications == 1)
        print("PASS: 10 native-window scenarios; one window/consent/notification, protected PIN, exits 0/1/2/3, pre-PIN cancel, malformed IPC, download failure, upload uncertainty; no network/token")
    }
}
