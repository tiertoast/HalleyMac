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
            case .invalidPDF: return "Il documento non è un PDF valido o supera i 16 MiB."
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

    func begin(pdfURL: URL, destination: String,
               download: @escaping (URL, @escaping (Result<Data, Error>) -> Void) -> Void,
               completion: @escaping (Result<URL, Error>) -> Void) {
        assert(Thread.isMainThread)
        guard window == nil else { window?.makeKeyAndOrderFront(nil); return }
        state = HalleySigningSessionState(); generation = UUID(); let current = generation
        signedCompletion = completion
        showWindow(document: pdfURL.lastPathComponent, destination: destination)
        guard #available(macOS 13, *) else { fail(Failure.unsupportedOS); return }
        let helper = helperOverride ?? Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/HalleySignumBridge")
        guard FileManager.default.isExecutableFile(atPath: helper.path) else { fail(Failure.missingHelper); return }
        download(pdfURL) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.generation == current, self.state.phase == .loading,
                      !self.state.cancellationRequested else { return }
                do {
                    let pdf = try result.mapError { _ in Failure.downloadFailed }.get()
                    guard HalleySignumLocalValidation.acceptsPDF(pdf) else { throw Failure.invalidPDF }
                    let paths = try Self.savePrivatePDF(pdf, sourcePDFURL: pdfURL, storageRoot: self.storageRoot)
                    try self.launch(helper: helper, input: paths.input, output: paths.output)
                } catch let error as Failure { self.fail(error) }
                  catch { self.fail(Failure.cannotSave) }
            }
        }
    }

    private func showWindow(document: String, destination: String) {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 650, height: 460),
                         styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = "HalleyMac — Firma documento"; w.isReleasedWhenClosed = false; w.delegate = self
        let title = NSTextField(labelWithString: "Firma e restituisci a Halley")
        title.font = .boldSystemFont(ofSize: 18)
        let details = NSTextField(wrappingLabelWithString: "Documento: \(document)\nDestinazione: \(destination)")
        details.isSelectable = true; details.maximumNumberOfLines = 3; details.toolTip = details.stringValue
        popup = NSPopUpButton(); popup.isEnabled = false
        pin = NSSecureTextField(); pin.placeholderString = "PIN del token"; pin.isEnabled = false
        status = NSTextField(wrappingLabelWithString: "Preparazione del documento e ricerca dei certificati…")
        let consent = NSTextField(wrappingLabelWithString: "Con «Firma e carica» autorizzi la firma del documento e un solo invio del .p7m alla destinazione indicata.")
        consent.font = .systemFont(ofSize: 12)
        approve = NSButton(title: "Firma e carica", target: self, action: #selector(signAndUpload))
        approve.bezelStyle = .rounded; approve.isEnabled = false; approve.keyEquivalent = "\r"
        cancel = NSButton(title: "Annulla", target: self, action: #selector(cancelPressed))
        cancel.bezelStyle = .rounded; cancel.keyEquivalent = "\u{1b}"
        let buttons = NSStackView(views: [cancel, approve]); buttons.orientation = .horizontal
        let stack = NSStackView(views: [title, details, popup, pin, consent, status, buttons])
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

    @objc private func signAndUpload() {
        guard !pin.stringValue.isEmpty, pin.stringValue.utf8.count <= 64,
              !pin.stringValue.utf8.contains(where: { [0,10,13].contains($0) }) else {
            status.stringValue = "Inserisci un PIN valido nella casella protetta."; return
        }
        guard popup.indexOfSelectedItem >= 0, state.approve() else { return }
        approve.isEnabled = false; popup.isEnabled = false; pin.isEnabled = false
        status.stringValue = "Firma del documento e verifica dell’integrità CMS…"
        var selection = BridgeSessionSelection(index: popup.indexOfSelectedItem, pin: pin.stringValue)
        pin.stringValue = ""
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
        signedCompletion = nil
    }
    private func fail(_ error: Error) {
        state.stop(); pin.stringValue = ""; pin.isEnabled = false; popup.isEnabled = false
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
    func uploadSucceeded() {
        guard state.succeed() else { return }
        closeWindow()
        notifySuccess()
    }

    private static func savePrivatePDF(_ data: Data, sourcePDFURL: URL, storageRoot: URL? = nil) throws -> (input: URL, output: URL) {
        guard let signedName = HalleyCAdESSignedFilename.fromPDFURL(sourcePDFURL) else {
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
        let input = folder.appendingPathComponent(sourcePDFURL.lastPathComponent)
        let output = folder.appendingPathComponent(signedName)
        guard FileManager.default.createFile(atPath: input.path, contents: data,
                                             attributes: [.posixPermissions: 0o600]) else {
            throw Failure.cannotSave
        }
        return (input, output)
    }

    private func launch(helper: URL, input: URL, output: URL) throws {
        let process = Process(); process.executableURL = helper
        process.arguments = ["--session-cades", input.path, output.path]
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
                    self.status.stringValue = "Seleziona il certificato di firma e inserisci il PIN."
                    self.window?.makeFirstResponder(self.pin)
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
                    self.fail(self.state.cancellationRequested ? Failure.cancelled : Failure.signingFailed); return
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
