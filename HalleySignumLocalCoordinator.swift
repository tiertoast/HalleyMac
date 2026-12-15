import AppKit
import Foundation
import Darwin

// HalleyMac owns the only operational window. The helper remains headless and
// keeps the existing isolated worker, snapshot, DER binding and CMS verification.
final class HalleySignumLocalCoordinator: NSObject, NSWindowDelegate {
    enum Failure: LocalizedError {
        case busy, missingHelper, unsupportedOS, downloadFailed, invalidPDF, cannotSave, cancelled, signingFailed, signingUncertain, invalidOutput
        var errorDescription: String? {
            switch self {
            case .busy: return "Un'altra firma è già in corso."
            case .missingHelper: return "Il componente di firma non è disponibile."
            case .unsupportedOS: return "La firma tramite Signum richiede macOS 13 o successivo."
            case .downloadFailed: return "Impossibile scaricare il documento da Halley. Nessuna firma o invio eseguiti."
            case .invalidPDF: return "Il documento non è un PDF valido (fino a 16 MiB) né una busta .p7m firmata valida (fino a 20 MiB)."
            case .cannotSave: return "Impossibile conservare la copia privata del documento."
            case .cancelled: return "Operazione annullata. Nessun documento inviato."
            case .signingFailed: return "Firma non riuscita. Controlla dispositivo, certificato e PIN. Nessun documento inviato; nessun nuovo tentativo automatico."
            case .signingUncertain: return "Esito della firma incerto. Conserva i file e verifica il dispositivo prima di ripetere. Nessun documento inviato."
            case .invalidOutput: return "Il risultato CAdES non è stato verificato. Nessun documento inviato."
            }
        }
    }
    private var window: NSWindow?
    private var popup = NSPopUpButton()
    private var pin = NSSecureTextField()
    private var status = NSTextField(wrappingLabelWithString: "")
    private var approve = NSButton()
    private var cancel = NSButton()
    private var state = HalleySigningSessionState()
    private var child: Process?
    private var inputPipe: Pipe?
    private var outputPipe: Pipe?
    private var offerBytes = Data()
    private var signedCompletion: ((Result<URL, Error>) -> Void)?
    private var generation = UUID()
    private var sourceKind: HalleySignatureSourceKind = .pdf
    // PIN gia' digitato in Halley: usato una sola volta, mai mostrato ne' registrato.
    private var providedPIN: String?
    private var usedProvidedPIN = false
    private var pinNote = NSTextField(labelWithString: "")
    private var otherPIN = NSButton()

    private let helperOverride: URL?
    private let storageRoot: URL?
    private let notifySuccess: () -> Void
    init(helperURL: URL? = nil, storageRoot: URL? = nil,
         notifySuccess: @escaping () -> Void = { HalleyNotificationService.shared.notifyAcknowledgedUpload(cades: true) }) {
        self.helperOverride = helperURL; self.storageRoot = storageRoot; self.notifySuccess = notifySuccess
        super.init()
    }
    var isBusy: Bool { window != nil }
    func showExistingWindow() { window?.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true) }
    var hasExplicitConsent: Bool { state.consent }

    func begin(pdfURL: URL, kind: HalleySignatureSourceKind = .pdf, halleyPIN: String? = nil, destination: String,
               download: @escaping (URL, @escaping (Result<Data, Error>) -> Void) -> Void,
               completion: @escaping (Result<URL, Error>) -> Void) {
        assert(Thread.isMainThread)
        guard window == nil else { window?.makeKeyAndOrderFront(nil); return }
        state = HalleySigningSessionState(); generation = UUID(); let current = generation
        signedCompletion = completion
        sourceKind = kind
        providedPIN = halleyPIN; usedProvidedPIN = false
        showWindow(document: pdfURL.lastPathComponent, destination: destination)
        guard #available(macOS 13, *) else { fail(Failure.unsupportedOS); return }
        let helper = helperOverride ?? Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/HalleySignumBridge")
        guard FileManager.default.isExecutableFile(atPath: helper.path) else { fail(Failure.missingHelper); return }
        download(pdfURL) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.generation == current, self.state.phase == .loading,
                      !self.state.cancellationRequested else { return }
                do {
                    let source = try result.mapError { _ in Failure.downloadFailed }.get()
                    guard HalleySignumLocalValidation.accepts(source, kind: kind) else { throw Failure.invalidPDF }
                    let paths = try Self.savePrivateSource(source, sourceURL: pdfURL, kind: kind,
                                                           storageRoot: self.storageRoot)
                    try self.launch(helper: helper, input: paths.input, output: paths.output, kind: kind)
                } catch let error as Failure { self.fail(error) }
                  catch { self.fail(Failure.cannotSave) }
            }
        }
    }

    private func showWindow(document: String, destination: String) {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 650, height: 460),
                         styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = "HalleyMac — Firma documento"; w.isReleasedWhenClosed = false; w.delegate = self
        let title = NSTextField(labelWithString: sourceKind == .pdf ? "Firma e restituisci a Halley"
                                                                   : "Aggiungi firma e restituisci a Halley")
        title.font = .boldSystemFont(ofSize: 18)
        let details = NSTextField(wrappingLabelWithString: "Documento: \(document)\nDestinazione: \(destination)")
        details.isSelectable = true; details.maximumNumberOfLines = 3; details.toolTip = details.stringValue
        popup = NSPopUpButton(); popup.isEnabled = false
        pin = NSSecureTextField(); pin.placeholderString = "PIN del token"; pin.isEnabled = false
        // Con il PIN gia' digitato in Halley la casella resta nascosta: basta
        // controllare il certificato e confermare. «Usa un altro PIN» la riapre.
        pinNote = NSTextField(labelWithString: "PIN: quello inserito in Halley")
        pinNote.font = .systemFont(ofSize: 12); pinNote.textColor = .secondaryLabelColor
        otherPIN = NSButton(title: "Usa un altro PIN", target: self, action: #selector(showPINField))
        otherPIN.bezelStyle = .inline; otherPIN.isEnabled = false
        let pinRow = NSStackView(views: [pinNote, otherPIN]); pinRow.orientation = .horizontal
        pin.isHidden = providedPIN != nil; pinRow.isHidden = providedPIN == nil
        status = NSTextField(wrappingLabelWithString: "Preparazione del documento e ricerca dei certificati…")
        let consent = NSTextField(wrappingLabelWithString: sourceKind == .pdf
            ? "Con «Firma e carica» autorizzi la firma del documento e un solo invio del .p7m alla destinazione indicata."
            : "Il documento è già firmato. Con «Firma e carica» aggiungi una firma parallela nella stessa busta .p7m (le firme esistenti restano invariate) e autorizzi un solo invio alla destinazione indicata.")
        consent.font = .systemFont(ofSize: 12)
        approve = NSButton(title: "Firma e carica", target: self, action: #selector(signAndUpload))
        approve.bezelStyle = .rounded; approve.isEnabled = false; approve.keyEquivalent = "\r"
        cancel = NSButton(title: "Annulla", target: self, action: #selector(cancelPressed))
        cancel.bezelStyle = .rounded; cancel.keyEquivalent = "\u{1b}"
        let buttons = NSStackView(views: [cancel, approve]); buttons.orientation = .horizontal
        let stack = NSStackView(views: [title, details, popup, pinRow, pin, consent, status, buttons])
        stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        w.contentView!.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: w.contentView!.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: w.contentView!.trailingAnchor, constant: -24),
            stack.topAnchor.constraint(equalTo: w.contentView!.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: w.contentView!.bottomAnchor, constant: -20),
            popup.widthAnchor.constraint(equalTo: stack.widthAnchor),
            pin.widthAnchor.constraint(equalToConstant: 300)
        ])
        w.center(); window = w; w.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func showPINField() {
        pin.isHidden = false; otherPIN.isEnabled = false
        pinNote.stringValue = "PIN: inseriscilo qui sotto"
        window?.makeFirstResponder(pin)
    }

    @objc private func signAndUpload() {
        // PIN digitato qui se la casella e' visibile, altrimenti quello di Halley.
        let typed = !pin.isHidden && !pin.stringValue.isEmpty
        let chosen = typed ? pin.stringValue : (pin.isHidden ? providedPIN ?? "" : "")
        guard !chosen.isEmpty, chosen.utf8.count <= 64,
              !chosen.utf8.contains(where: { [0,10,13].contains($0) }) else {
            status.stringValue = "Inserisci un PIN valido nella casella protetta."; return
        }
        guard popup.indexOfSelectedItem >= 0, state.approve() else { return }
        approve.isEnabled = false; popup.isEnabled = false; pin.isEnabled = false; otherPIN.isEnabled = false
        status.stringValue = "Firma del documento e verifica dell’integrità CMS…"
        usedProvidedPIN = !typed
        var selection = BridgeSessionSelection(index: popup.indexOfSelectedItem, pin: chosen)
        pin.stringValue = ""; providedPIN = nil
        defer { selection.pin = "" }
        do {
            var data = try JSONEncoder().encode(selection); data.append(10)
            defer { data.resetBytes(in: 0..<data.count) }
            guard let handle = inputPipe?.fileHandleForWriting else { throw Failure.signingUncertain }
            try handle.write(contentsOf: data); try handle.close()
        } catch {
            child?.terminate()
            // Wait for the supervised helper's final private-operation outcome.
            status.stringValue = "Verifica dell’esito della firma in corso…"
        }
    }

    @objc private func cancelPressed() {
        if state.phase == .stopped { closeWindow(); return }
        guard state.cancel() else { return }
        approve.isEnabled = false; cancel.isEnabled = false; pin.stringValue = ""
        status.stringValue = "Annullamento e verifica dell’esito in corso…"
        try? inputPipe?.fileHandleForWriting.close()
        if let child { child.terminate() }
        else { fail(Failure.cancelled) }
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if state.phase == .stopped { closeWindow(); return false }
        cancelPressed(); return false
    }
    private func closeWindow() {
        generation = UUID(); window?.orderOut(nil); window?.delegate = nil; window = nil
        providedPIN = nil
        signedCompletion = nil
    }
    /// Riepilogo prima della conferma: certificato da controllare, token multipli, firme esistenti.
    static func readyMessage(certificates: Int, existingSignatures: Int?, pinFromHalley: Bool) -> String {
        var parts: [String] = []
        if let existing = existingSignatures {
            parts.append("Il documento contiene già \(existing) firm\(existing == 1 ? "a" : "e"): ne verrà aggiunta una parallela.")
        }
        if certificates > 1 {
            parts.append("Attenzione: sono collegati \(certificates) certificati di firma. Scegli quello giusto nel menu.")
        } else {
            parts.append("Controlla che il certificato indicato sia il tuo.")
        }
        parts.append(pinFromHalley ? "Verrà usato il PIN inserito in Halley: premi «Firma e carica» per confermare."
                                   : "Inserisci il PIN e premi «Firma e carica».")
        return parts.joined(separator: " ")
    }

    private func fail(_ error: Error) {
        state.stop(); pin.stringValue = ""; pin.isEnabled = false; popup.isEnabled = false
        providedPIN = nil; otherPIN.isEnabled = false
        approve.isEnabled = false; cancel.title = "Chiudi"; cancel.isEnabled = true
        status.stringValue = error.localizedDescription
        let callback = signedCompletion; signedCompletion = nil; callback?(.failure(error))
    }
    func uploadFailed(uncertain: Bool) {
        fail(uncertain ? Failure.signingUncertain : Failure.invalidOutput)
        status.stringValue = uncertain
            ? "Esito del caricamento incerto. Verifica il documento in Halley prima di ripetere. Copie locali conservate; nessun reinvio automatico."
            : "Caricamento non avviato: integrità, destinazione o stato protetto non disponibili, oppure invio già tentato. Copie locali conservate."
    }
    // HTTP 200 con errore applicativo esplicito: nessuna notifica di successo,
    // nessun reinvio automatico (lo stato protetto resta già tentato).
    func uploadRejected() {
        fail(Failure.invalidOutput)
        status.stringValue = "Halley ha risposto segnalando un errore: il documento firmato potrebbe non essere stato acquisito. Verifica nel portale prima di ripetere. Copie locali conservate; nessun reinvio automatico."
    }
    func uploadSucceeded() {
        guard state.succeed() else { return }
        closeWindow()
        notifySuccess()
    }

    private static func savePrivateSource(_ data: Data, sourceURL: URL, kind: HalleySignatureSourceKind,
                                          storageRoot: URL? = nil) throws -> (input: URL, output: URL) {
        guard HalleySignatureSourceKind.of(sourceURL.lastPathComponent) == kind,
              let signedName = HalleyCAdESSignedFilename.fromSourceURL(sourceURL) else {
            throw Failure.invalidPDF
        }
        guard let support = FileManager.default.urls(for: .applicationSupportDirectory,
                                                     in: .userDomainMask).first else {
            throw Failure.cannotSave
        }
        let root = storageRoot ?? support.appendingPathComponent("HalleyMac/Firme-CAdES-Test", isDirectory: true)
        let folder = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        // PDF: accanto al .p7m prodotto. Cofirma: il .p7m originale in Originale/,
        // perche' la busta cofirmata mantiene lo stesso nome.
        var inputFolder = folder
        if kind == .signedEnvelope {
            inputFolder = folder.appendingPathComponent(HalleyCAdESSignedFilename.originalFolder, isDirectory: true)
            try FileManager.default.createDirectory(at: inputFolder, withIntermediateDirectories: false,
                                                    attributes: [.posixPermissions: 0o700])
        }
        let input = inputFolder.appendingPathComponent(sourceURL.lastPathComponent)
        let output = folder.appendingPathComponent(signedName)
        guard FileManager.default.createFile(atPath: input.path, contents: data,
                                             attributes: [.posixPermissions: 0o600]) else {
            throw Failure.cannotSave
        }
        return (input, output)
    }

    private func launch(helper: URL, input: URL, output: URL, kind: HalleySignatureSourceKind) throws {
        let process = Process(); process.executableURL = helper
        process.arguments = [kind == .pdf ? "--session-cades" : "--session-cades-cosign", input.path, output.path]
        let incoming = Pipe(), outgoing = Pipe()
        inputPipe = incoming; outputPipe = outgoing; offerBytes = Data()
        // A child may close its input at any time: an EPIPE must not kill HalleyMac.
        _ = fcntl(incoming.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        process.standardInput = incoming; process.standardOutput = outgoing
        process.standardError = FileHandle.nullDevice
        outgoing.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil; return }
            DispatchQueue.main.async {
                guard let self, self.state.phase == .loading, !self.state.cancellationRequested else { return }
                guard self.offerBytes.count + data.count <= 65536 else {
                    try? self.inputPipe?.fileHandleForWriting.close(); self.child?.terminate(); return
                }
                self.offerBytes.append(data)
                guard self.offerBytes.last == 10 else { return }
                do {
                    let offer = try JSONDecoder().decode(BridgeSessionOffer.self, from: self.offerBytes)
                    guard offer.valid, self.state.ready() else { throw Failure.signingFailed }
                    self.popup.addItems(withTitles: offer.certificates)
                    self.popup.isEnabled = true; self.pin.isEnabled = true; self.approve.isEnabled = true
                    self.otherPIN.isEnabled = self.pin.isHidden
                    self.status.stringValue = Self.readyMessage(certificates: offer.certificates.count,
                        existingSignatures: offer.existingSignatures, pinFromHalley: self.pin.isHidden)
                    self.window?.makeFirstResponder(self.pin.isHidden ? self.approve : self.pin)
                } catch { try? self.inputPipe?.fileHandleForWriting.close(); self.child?.terminate() }
            }
        }
        process.terminationHandler = { [weak self] finished in
            DispatchQueue.main.async {
                guard let self else { return }
                outgoing.fileHandleForReading.readabilityHandler = nil
                try? outgoing.fileHandleForReading.close(); try? incoming.fileHandleForWriting.close()
                self.child = nil; self.inputPipe = nil; self.outputPipe = nil
                let status = HalleySignumBridgeStatus.classify(code: finished.terminationStatus,
                    normalExit: finished.terminationReason == .exit)
                switch status {
                case .uncertain: self.fail(Failure.signingUncertain); return
                case .cancelled: self.fail(Failure.cancelled); return
                case .failed:
                    self.fail(self.state.cancellationRequested ? Failure.cancelled : Failure.signingFailed)
                    if !self.state.cancellationRequested && self.usedProvidedPIN {
                        // Un solo tentativo: un PIN errato ripetuto blocca il token.
                        self.status.stringValue = "Firma non riuscita. Se il token ha rifiutato il PIN inserito in Halley, riprova da Halley digitando il PIN corretto: dopo pochi tentativi errati il token si blocca. Nessun documento inviato."
                    }
                    return
                case .success: break
                }
                guard self.state.signed() else { self.fail(Failure.signingUncertain); return }
                do {
                    let values = try output.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                    guard values.isRegularFile == true, values.isSymbolicLink != true,
                          HalleySignumLocalValidation.plausibleP7M(try Data(contentsOf: output)) else {
                        throw Failure.invalidOutput
                    }
                    self.status.stringValue = "Documento firmato e verificato. Caricamento su Halley…"
                    self.cancel.isEnabled = false
                    let callback = self.signedCompletion; self.signedCompletion = nil
                    callback?(.success(output))
                } catch { self.fail(Failure.invalidOutput) }
            }
        }
        child = process
        do { try process.run() }
        catch {
            child = nil; outgoing.fileHandleForReading.readabilityHandler = nil
            try? incoming.fileHandleForWriting.close(); try? outgoing.fileHandleForReading.close()
            throw Failure.missingHelper
        }
    }
}
