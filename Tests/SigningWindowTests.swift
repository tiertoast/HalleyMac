import AppKit
import Foundation
import XCTest
@testable import HalleyMacCore

final class SigningWindowTests: XCTestCase {
    func spin(_ condition: () -> Bool) {
        let deadline = Date().addingTimeInterval(8)
        while !condition() && Date() < deadline { RunLoop.current.run(until: Date().addingTimeInterval(0.01)) }
        XCTAssert(condition(), "UI test timed out")
    }
    func views(_ view: NSView) -> [NSView] { [view] + view.subviews.flatMap(views) }
    func testSigningWindow() throws {
        NSApplication.shared.setActivationPolicy(.accessory)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("HalleyUI-offline-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        var successNotifications = 0
        for scenario in ["success", "failed", "cancelled", "uncertain", "upload-uncertain", "already-sent", "cancel-before-pin", "malformed", "download-error", "premature-success", "oversized"] {
            let helper = root.appendingPathComponent(scenario)
            let code = ["failed": 1, "cancelled": 2, "uncertain": 3][scenario] ?? 0
            let offer = scenario == "malformed" ? "{}" : "{\"version\":1,\"certificates\":[\"Mario Rossi — token sintetico\"]}"
            var script = "#!/bin/bash\nIFS= read -r ready || exit 2\n[ -s \"$2\" ] || exit 1\nprintf '%s\\n' '\(offer)'\nIFS= read -r selection || exit 2\nprintf '\\060abcdefghijklmnop' > \"$3\"\nexit \(code)\n"
            if scenario == "premature-success" { script = "#!/bin/bash\nexit 0\n" }
            if scenario == "oversized" { script = "#!/bin/bash\nIFS= read -r ready || exit 2\n[ -s \"$2\" ] || exit 1\n/usr/bin/awk 'BEGIN {for(i=0;i<70000;i++) printf \"x\"}'\nIFS= read -r selection || exit 2\n" }
            try script.write(to: helper, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: helper.path)
            let coordinator = HalleySignumLocalCoordinator(helperURL: helper, storageRoot: root, defaults: UserDefaults(suiteName: "HalleyMacTests." + UUID().uuidString)!,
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
                        XCTAssert(coordinator.hasExplicitConsent)
                        if scenario == "upload-uncertain" { coordinator.uploadFailed(uncertain: true) }
                        else if scenario == "already-sent" { coordinator.uploadRecordAlreadySent() }
                        else { coordinator.uploadSucceeded(); coordinator.uploadSucceeded() }
                    case .failure: break
                    }
                })
            let windows = NSApp.windows.filter { $0.isVisible && $0.title == "HalleyMac — Firma documento" }
            XCTAssert(windows.count == 1)
            let window = windows[0]
            let all = views(window.contentView!)
            let button = all.compactMap { $0 as? NSButton }.first { $0.title == "Firma e carica" }!
            let cancel = all.compactMap { $0 as? NSButton }.first { $0.title == "Annulla" }!
            let pin = all.compactMap { $0 as? NSSecureTextField }.first!
            XCTAssert(!button.isEnabled && !coordinator.hasExplicitConsent)
            if scenario == "cancel-before-pin" { cancel.performClick(nil) }
            else if !["malformed", "download-error", "premature-success", "oversized"].contains(scenario) {
                spin { button.isEnabled }
                XCTAssert(pin.isEnabled)
                // Capture actual AppKit layout using synthetic labels only.
                if scenario == "success", let snapshot = ProcessInfo.processInfo.environment["HALLEYMAC_WINDOW_SNAPSHOT"] {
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
                        .representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: snapshot))
                }
                pin.stringValue = "offline-only"; button.performClick(nil); button.performClick(nil)
                XCTAssert(pin.stringValue.isEmpty && !button.isEnabled)
            }
            spin { callbacks == 1 }
            if scenario == "success" { XCTAssert(!coordinator.isBusy) }
            else {
                XCTAssert(coordinator.isBusy && cancel.title == "Chiudi")
                if scenario == "upload-uncertain" {
                    XCTAssert(all.compactMap { $0 as? NSTextField }.contains { $0.stringValue.contains("caricamento incerto") })
                }
                if scenario == "already-sent" {
                    XCTAssert(all.compactMap { $0 as? NSTextField }.contains { $0.stringValue.contains("record già usato") })
                }
                cancel.performClick(nil); XCTAssert(!coordinator.isBusy)
            }
            XCTAssert(callbacks == 1)
        }
        XCTAssert(successNotifications == 1)

        // PIN gia' digitato in Halley: casella nascosta, solo controllo certificato e conferma.
        for scenario in ["halley-pin", "halley-pin-rejected", "halley-pin-override"] {
            let helper = root.appendingPathComponent(scenario)
            let received = root.appendingPathComponent(scenario + ".selection")
            let code = scenario == "halley-pin-rejected" ? 1 : 0
            let offer = "{\"version\":1,\"certificates\":[\"Mario Rossi — token A\",\"Mario Rossi — token B\"]}"
            let script = "#!/bin/bash\nIFS= read -r ready || exit 2\n[ -s \"$2\" ] || exit 1\nprintf '%s\\n' '\(offer)'\nIFS= read -r selection || exit 2\nprintf '%s' \"$selection\" > '\(received.path)'\nprintf '\\060abcdefghijklmnop' > \"$3\"\nexit \(code)\n"
            try script.write(to: helper, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: helper.path)
            let coordinator = HalleySignumLocalCoordinator(helperURL: helper, storageRoot: root, defaults: UserDefaults(suiteName: "HalleyMacTests." + UUID().uuidString)!, notifySuccess: {})
            var callbacks = 0
            coordinator.begin(pdfURL: URL(string: "https://example.invalid/halley/Documento.pdf")!, halleyPIN: "16012002",
                destination: "example.invalid — /ambiente/Documento.pdf.p7m",
                download: { _, callback in callback(.success(Data("%PDF-offline".utf8))) },
                completion: { result in
                    callbacks += 1
                    if case .success = result { coordinator.uploadSucceeded() }
                })
            let window = NSApp.windows.filter { $0.isVisible && $0.title == "HalleyMac — Firma documento" }.first!
            let all = views(window.contentView!)
            let button = all.compactMap { $0 as? NSButton }.first { $0.title == "Firma e carica" }!
            let other = all.compactMap { $0 as? NSButton }.first { $0.title == "Usa un altro PIN" }!
            let cancel = all.compactMap { $0 as? NSButton }.first { $0.title == "Annulla" }!
            let pin = all.compactMap { $0 as? NSSecureTextField }.first!
            let labels = { all.compactMap { $0 as? NSTextField }.map(\.stringValue) }
            XCTAssert(pin.isHidden, "Con il PIN di Halley la casella non va mostrata")
            XCTAssert(!labels().contains { $0.contains("16012002") }, "Il PIN non compare mai a video")
            spin { button.isEnabled }
            XCTAssert(labels().contains { $0.contains("sono collegati 2 certificati") })
            XCTAssert(labels().contains { $0.contains("PIN inserito in Halley") })
            var expected = "16012002"
            if scenario == "halley-pin-override" {
                other.performClick(nil); XCTAssert(!pin.isHidden)
                pin.stringValue = "altro-PIN"; expected = "altro-PIN"
            }
            button.performClick(nil); button.performClick(nil)
            spin { callbacks == 1 }
            let selection = try JSONDecoder().decode(BridgeSessionSelection.self, from: Data(contentsOf: received))
            XCTAssert(selection.pin == expected && selection.index == 0)
            if scenario == "halley-pin-rejected" {
                XCTAssert(labels().contains { $0.contains("riprova da Halley") })
                XCTAssert(coordinator.isBusy && cancel.title == "Chiudi")
                cancel.performClick(nil)
            }
            XCTAssert(!coordinator.isBusy && callbacks == 1)
        }
        // Token non collegato: exit 4 alla prima ricerca, «Riprova» rilancia sullo
        // stesso documento (nessun nuovo download) e la seconda volta firma.
        do {
            let helper = root.appendingPathComponent("no-device")
            let runs = root.appendingPathComponent("no-device.runs")
            let offer = "{\"version\":1,\"certificates\":[\"Mario Rossi — token sintetico\"]}"
            let script = "#!/bin/bash\necho x >> '\(runs.path)'\n[ $(wc -l < '\(runs.path)') -eq 1 ] && exit 4\nIFS= read -r ready || exit 2\n[ -s \"$2\" ] || exit 1\nprintf '%s\\n' '\(offer)'\nIFS= read -r selection || exit 2\nprintf '\\060abcdefghijklmnop' > \"$3\"\nexit 0\n"
            try script.write(to: helper, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: helper.path)
            let defaults = UserDefaults(suiteName: "HalleyMacTests." + UUID().uuidString)!
            let coordinator = HalleySignumLocalCoordinator(helperURL: helper, storageRoot: root, defaults: defaults, notifySuccess: {})
            var callbacks = 0, downloads = 0
            coordinator.begin(pdfURL: URL(string: "https://example.invalid/halley/Documento.pdf")!, halleyPIN: "16012002",
                destination: "example.invalid — /ambiente/Documento.pdf.p7m",
                download: { _, callback in downloads += 1; callback(.success(Data("%PDF-offline".utf8))) },
                completion: { result in
                    callbacks += 1
                    if case .success = result { coordinator.uploadSucceeded() }
                })
            let window = NSApp.windows.filter { $0.isVisible && $0.title == "HalleyMac — Firma documento" }.first!
            let all = views(window.contentView!)
            let button = all.compactMap { $0 as? NSButton }.first { $0.title == "Firma e carica" }!
            let labels = { all.compactMap { $0 as? NSTextField }.map(\.stringValue) }
            spin { button.title == "Riprova" && button.isEnabled }
            XCTAssert(labels().contains { $0.contains("Collega il dispositivo") })
            XCTAssert(callbacks == 0 && coordinator.isBusy, "Nessun token: la finestra resta aperta, nessun esito")
            button.performClick(nil)
            spin { button.title == "Firma e carica" && button.isEnabled }
            button.performClick(nil)
            spin { callbacks == 1 }
            XCTAssert(downloads == 1, "Riprova non riscarica il documento")
            XCTAssertEqual(defaults.string(forKey: HalleySignumLocalCoordinator.lastCertificateKey), "Mario Rossi — token sintetico")
            let titles = ["Mario Rossi — token A", "Mario Rossi — token B"]
            XCTAssertEqual(HalleySignumLocalCoordinator.preferredCertificate(titles, remembered: "Mario Rossi — token B"), 1)
            XCTAssertEqual(HalleySignumLocalCoordinator.preferredCertificate(titles, remembered: "Token scollegato"), 0)
            XCTAssertEqual(HalleySignumLocalCoordinator.preferredCertificate(titles, remembered: nil), 0)
            XCTAssert(!coordinator.isBusy)
        }
        print("PASS: 10 native-window scenarios; one window/consent/notification, protected PIN, exits 0/1/2/3, pre-PIN cancel, malformed IPC, download failure, upload uncertainty; no network/token")
        print("PASS: PIN di Halley: casella nascosta e mai mostrata, avviso con due certificati, conferma unica, PIN rifiutato senza nuovo tentativo, «Usa un altro PIN»")
    }

    /// Ricerca in parallelo: il componente parte mentre il documento si scarica e
    /// lo legge solo dopo la riga «pronto». Se il download fallisce, si ferma e la
    /// cartella preparata viene tolta.
    func testCertificateSearchStartsDuringDownload() throws {
        NSApplication.shared.setActivationPolicy(.accessory)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("HalleyEarly-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        for scenario in ["ok", "download-error", "invalid-document"] {
            let helper = root.appendingPathComponent(scenario)
            let started = root.appendingPathComponent(scenario + ".started")
            let storage = root.appendingPathComponent("store-" + scenario, isDirectory: true)
            try FileManager.default.createDirectory(at: storage, withIntermediateDirectories: false)
            let offer = "{\"version\":1,\"certificates\":[\"Mario Rossi — token sintetico\"]}"
            let script = "#!/bin/bash\ntouch '\(started.path)'\nIFS= read -r ready || exit 2\n[ -s \"$2\" ] || exit 1\nprintf '%s\\n' '\(offer)'\nIFS= read -r selection || exit 2\nprintf '\\060abcdefghijklmnop' > \"$3\"\nexit 0\n"
            try script.write(to: helper, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: helper.path)
            let coordinator = HalleySignumLocalCoordinator(helperURL: helper, storageRoot: storage,
                defaults: UserDefaults(suiteName: "HalleyMacTests." + UUID().uuidString)!, notifySuccess: {})
            var pending: ((Result<Data, Error>) -> Void)?
            var outcome: Result<URL, Error>?
            coordinator.begin(pdfURL: URL(string: "https://example.invalid/halley/Documento.pdf")!, halleyPIN: "PIN-sintetico",
                destination: "example.invalid — /ambiente/Documento.pdf.p7m",
                download: { _, callback in pending = callback },
                completion: { result in
                    outcome = result
                    if case .success = result { coordinator.uploadSucceeded() }
                })
            let window = NSApp.windows.first { $0.isVisible && $0.title == "HalleyMac — Firma documento" }!
            let all = views(window.contentView!)
            let button = all.compactMap { $0 as? NSButton }.first { $0.title == "Firma e carica" }!
            let cancel = all.compactMap { $0 as? NSButton }.first { $0.title == "Annulla" }!
            spin { FileManager.default.fileExists(atPath: started.path) }
            XCTAssert(pending != nil && !button.isEnabled, "Il componente parte prima che il download finisca")
            switch scenario {
            case "ok":
                pending?(.success(Data("%PDF-offline".utf8)))
                spin { button.isEnabled }
                button.performClick(nil)
                spin { outcome != nil }
                if case .success = outcome {} else { XCTFail("La firma doveva riuscire") }
                XCTAssert(!coordinator.isBusy)
            default:
                pending?(scenario == "download-error" ? .failure(CocoaError(.fileReadUnknown)) : .success(Data("non è un PDF".utf8)))
                spin { outcome != nil }
                if case .success = outcome { XCTFail("Il documento non doveva essere firmato") }
                let left = (try? FileManager.default.contentsOfDirectory(atPath: storage.path)) ?? ["?"]
                XCTAssert(left.isEmpty, "Cartella preparata rimasta: \(left)")
                XCTAssert(cancel.title == "Chiudi")
                cancel.performClick(nil)
                XCTAssert(!coordinator.isBusy)
            }
        }
    }
}
