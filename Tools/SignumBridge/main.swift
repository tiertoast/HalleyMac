import AppKit
import Foundation
import SignumCore

// Helper standalone macOS 13+. Nessuna rete. Il PIN non transita per HalleyMac,
// riga di comando, file, log o Keychain. Driver PKCS#11 già installato dall'utente.
private enum BridgeError: LocalizedError {
    case invalidInvocation, invalidInput, noCertificates, cancelled, incorrectResult
    var errorDescription: String? {
        switch self {
        case .invalidInvocation: return "Argomenti del processo non validi."
        case .invalidInput: return "Documento locale non valido o percorso non sicuro."
        case .noCertificates: return "Nessun certificato di firma disponibile."
        case .cancelled: return "Operazione annullata."
        case .incorrectResult: return "La verifica crittografica locale del p7m non è riuscita."
        }
    }
}

private struct Candidate {
    let slot: UInt
    let certificate: SignumCertificate
    let title: String
}

@MainActor
private func showError(_ message: String) {
    let alert = NSAlert()
    alert.messageText = "Signum — firma CAdES non completata"
    alert.informativeText = message
    alert.alertStyle = .warning
    alert.addButton(withTitle: "Chiudi")
    alert.runModal()
}

@MainActor
private func sign() throws {
    let args = Array(CommandLine.arguments.dropFirst())
    guard args.count == 3, args[0] == "--sign-cades" else { throw BridgeError.invalidInvocation }
    let source = URL(fileURLWithPath: args[1]).standardizedFileURL
    let output = URL(fileURLWithPath: args[2]).standardizedFileURL
    let fm = FileManager.default
    guard args[1].hasPrefix("/"), args[2].hasPrefix("/"),
          source != output, source.pathExtension.lowercased() == "pdf",
          output.pathExtension.lowercased() == "p7m",
          source.deletingLastPathComponent() == output.deletingLastPathComponent(),
          !fm.fileExists(atPath: output.path) else { throw BridgeError.invalidInput }
    let info = try source.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
    guard info.isRegularFile == true, info.isSymbolicLink != true else { throw BridgeError.invalidInput }
    let size = try fm.attributesOfItem(atPath: source.path)[.size] as? NSNumber
    guard let size, size.intValue > 0, size.intValue <= CAdES.maximumDocumentBytes else {
        throw BridgeError.invalidInput
    }
    let pdf = try Data(contentsOf: source)
    guard pdf.starts(with: Data("%PDF-".utf8)), pdf.count <= CAdES.maximumDocumentBytes else {
        throw BridgeError.invalidInput
    }

    // Il percorso middleware NON deriva dai dati del server Halley.
    let provider = "/Library/bit4id/pkcs11/libbit4xpki.dylib"
    let module = try PKCS11Module(path: provider)
    var candidates: [Candidate] = []
    for token in try module.tokens() {
        for certificate in try module.certificates(slot: token.slot) {
            let name = (try? module.certificateIdentity(slot: token.slot, certificate: certificate).fullName)
                ?? certificate.label
            candidates.append(Candidate(slot: token.slot, certificate: certificate,
                                        title: "\(name) — \(token.label)"))
        }
    }
    guard !candidates.isEmpty else { throw BridgeError.noCertificates }

    let selection = NSAlert()
    selection.messageText = "Firma digitale — seleziona il certificato"
    selection.informativeText = "Documento di prova Halley. Scegli il certificato di firma, non quello di autenticazione. Nessun invio al server."
    let popup = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 390, height: 28))
    popup.addItems(withTitles: candidates.map(\.title))
    selection.accessoryView = popup
    selection.addButton(withTitle: "Continua")
    selection.addButton(withTitle: "Annulla")
    guard selection.runModal() == .alertFirstButtonReturn else { throw BridgeError.cancelled }
    guard candidates.indices.contains(popup.indexOfSelectedItem) else {
        throw BridgeError.cancelled
    }
    let selected = candidates[popup.indexOfSelectedItem]

    let dialog = NSAlert()
    dialog.messageText = "Signum — PIN del dispositivo"
    dialog.informativeText = "Il PIN viene utilizzato solo localmente dal middleware PKCS#11. Non viene passato a HalleyMac o al gestionale da questo helper."
    let input = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 28))
    input.placeholderString = "PIN del token"
    dialog.accessoryView = input
    dialog.addButton(withTitle: "Firma CAdES")
    dialog.addButton(withTitle: "Annulla")
    guard dialog.runModal() == .alertFirstButtonReturn else { throw BridgeError.cancelled }
    var secret = input.stringValue
    input.stringValue = ""
    defer { secret = "" } // Non costituisce una garanzia di azzeramento della memoria Swift.
    guard !secret.isEmpty else { throw BridgeError.cancelled }

    let signed = try module.createCAdES(document: pdf, slot: selected.slot,
                                         certificate: selected.certificate, pin: secret)
    secret = ""
    // Verifica del contenitore prima della conservazione; NON verifica qualificazione,
    // trust list, revoca o validità legale del certificato.
    let verified = try CAdESVerifier.verify(data: signed, filename: output.lastPathComponent)
    guard verified.originalDocument == pdf else { throw BridgeError.incorrectResult }
    try SignumFileOutput.writeNew(signed, to: output)
}

// L'entry point esegue sul thread principale. Swift 6 richiede che le
// chiamate a funzioni @MainActor siano esplicitamente isolate anche qui.
// Non introduce task asincroni e preserva il flusso sincrono di NSAlert.
MainActor.assumeIsolated {
    NSApplication.shared.setActivationPolicy(.regular)
    NSApplication.shared.activate(ignoringOtherApps: true)
    do {
        try sign()
        exit(EXIT_SUCCESS)
    } catch BridgeError.cancelled {
        exit(EXIT_FAILURE)
    } catch {
        // Mostrare solo il messaggio locale all'utente, MAI su stdout/stderr.
        showError(error.localizedDescription)
        exit(EXIT_FAILURE)
    }
}
