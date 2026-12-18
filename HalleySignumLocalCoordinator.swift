import AppKit
import Foundation
import Darwin

// HalleyMac owns the only operational window. The helper remains headless and
// keeps the existing isolated worker, snapshot, DER binding and CMS verification.
final class HalleySignumLocalCoordinator: NSObject, NSWindowDelegate {
    enum Failure: LocalizedError {
        case busy, missingHelper, unsupportedOS, downloadFailed, invalidPDF, invalidPDFShapeSaved, cannotSave, cancelled, signingFailed, signingUncertain, invalidOutput
        var errorDescription: String? {
            switch self {
            case .busy: return "Un'altra firma è già in corso."
            case .missingHelper: return "Il componente di firma non è disponibile."
            case .unsupportedOS: return "La firma tramite Signum richiede macOS 13 o successivo."
            case .downloadFailed: return "Impossibile scaricare il documento da Halley. Nessuna firma o invio eseguiti."
            case .invalidPDF: return "Il documento non è un PDF valido (fino a 16 MiB) né una busta .p7m firmata valida (fino a 20 MiB)."
            case .invalidPDFShapeSaved: return "Il documento non è un PDF valido (fino a 16 MiB) né una busta .p7m firmata valida (fino a 20 MiB). La sua forma, senza contenuto, è nella cartella «Istruzioni-firma» dei log."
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
    private var spinner = NSProgressIndicator()
    private var offered: (certificates: Int, existing: Int?)?
    // Token non collegato: stessi percorsi per «Riprova», nessun nuovo download.
    private var lastLaunch: (helper: URL, input: URL, output: URL, kind: HalleySignatureSourceKind)?
    private var retryPending = false
    // Ricerca dei certificati in parallelo al download: il componente parte subito
    // e legge il documento solo dopo la riga «pronto», mandata quando è salvato.
    private var sourceReady = false
    private var readySent = false
    // Cartella creata prima del download: se il documento non arriva, si toglie.
    private var reservedFolder: URL?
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
    // Firma di più file: stesso certificato e stesso PIN per tutti i documenti,
    // confermati una sola volta. Il PIN resta in memoria solo fino all'ultimo
    // documento (o al primo errore), mai su disco né nei registri.
    private struct Batch {
        var paths: [(input: URL, output: URL, kind: HalleySignatureSourceKind)] = []
        var index = 0
        var pin: String?
        var certificate: String?
        var signed: [URL] = []
        var completion: (Result<[URL], Error>) -> Void
    }
    private var batch: Batch?

    private let helperOverride: URL?
    // Prenotazione di una firma di più file mentre si scarica l'elenco: nel frattempo
    // nessun'altra richiesta può partire (la finestra non è ancora aperta).
    private(set) var reserved = false

    var isBusy: Bool { window != nil || reserved }

    /// Sistema e componente di firma presenti: solo allora ha senso avvisare Halley.
    var componentAvailable: Bool {
        guard #available(macOS 13, *) else { return false }
        let helper = helperOverride ?? Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/HalleySignumBridge")
        return FileManager.default.isExecutableFile(atPath: helper.path)
    }

    func reserve() -> Bool {
        guard !isBusy else { return false }
        reserved = true
        return true
    }

    func releaseReservation() { reserved = false }

    func bringToFront() { window?.makeKeyAndOrderFront(nil) }
    private let storageRoot: URL?
    private let notifySuccess: () -> Void
    private let defaults: UserDefaults
    /// Etichetta pubblica (titolare — dispositivo) dell'ultimo certificato usato. Mai il PIN.
    static let lastCertificateKey = "SignumLocalLastCertificate"
    init(helperURL: URL? = nil, storageRoot: URL? = nil, defaults: UserDefaults = .standard,
         notifySuccess: @escaping () -> Void = { HalleyNotificationService.shared.notifyAcknowledgedUpload(cades: true) }) {
        self.helperOverride = helperURL; self.storageRoot = storageRoot; self.notifySuccess = notifySuccess
        self.defaults = defaults
        super.init()
    }
    func showExistingWindow() { window?.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true) }
    var hasExplicitConsent: Bool { state.consent }

    func begin(pdfURL: URL, kind: HalleySignatureSourceKind = .pdf, halleyPIN: String? = nil, destination: String,
               download: @escaping (URL, @escaping (Result<Data, Error>) -> Void) -> Void,
               completion: @escaping (Result<URL, Error>) -> Void) {
        assert(Thread.isMainThread)
        guard window == nil, !reserved else { window?.makeKeyAndOrderFront(nil); return }
        state = HalleySigningSessionState(); generation = UUID(); let current = generation
        offered = nil; lastLaunch = nil; retryPending = false
        sourceReady = false; reservedFolder = nil
        signedCompletion = completion
        sourceKind = kind
        providedPIN = halleyPIN; usedProvidedPIN = false
        showWindow(document: pdfURL.lastPathComponent, destination: destination)
        guard #available(macOS 13, *) else { fail(Failure.unsupportedOS); return }
        let helper = helperOverride ?? Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/HalleySignumBridge")
        guard FileManager.default.isExecutableFile(atPath: helper.path) else { fail(Failure.missingHelper); return }
        guard let paths = startEarly(helper: helper, sourceURL: pdfURL, kind: kind) else { return }
        download(pdfURL) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.generation == current, self.state.phase == .loading,
                      !self.state.cancellationRequested else { return }
                do {
                    let source = try result.mapError { _ in Failure.downloadFailed }.get()
                    guard HalleySignumLocalValidation.accepts(source, kind: kind) else {
                        let saved = HalleyInstructionShape.save(HalleySignumLocalValidation.describeRejected(source, kind: kind))
                        throw saved != nil ? Failure.invalidPDFShapeSaved : Failure.invalidPDF
                    }
                    try Self.writePrivateSource(source, to: paths.input)
                    self.reservedFolder = nil
                    self.sourceReady = true
                    self.sendReadyIfPossible()
                } catch let error as Failure { self.fail(error) }
                  catch { self.fail(Failure.cannotSave) }
            }
        }
    }

    /// Più documenti dallo stesso comando Halley: una finestra, una conferma,
    /// firme in sequenza sullo stesso token, poi un solo invio (lo fa il chiamante).
    func beginBatch(documents: [URL], halleyPIN: String? = nil, destination: String,
                    download: @escaping (URL, @escaping (Result<Data, Error>) -> Void) -> Void,
                    completion: @escaping (Result<[URL], Error>) -> Void) {
        assert(Thread.isMainThread)
        reserved = false
        guard window == nil else { window?.makeKeyAndOrderFront(nil); return }
        guard !documents.isEmpty else { completion(.failure(Failure.invalidPDF)); return }
        state = HalleySigningSessionState(); generation = UUID(); let current = generation
        offered = nil; lastLaunch = nil; retryPending = false
        sourceReady = false; reservedFolder = nil
        let kinds = documents.compactMap { HalleySignatureSourceKind.of($0.lastPathComponent) }
        guard kinds.count == documents.count else { completion(.failure(Failure.invalidPDF)); return }
        sourceKind = kinds.allSatisfy({ $0 == .pdf }) ? .pdf : .signedEnvelope
        providedPIN = halleyPIN; usedProvidedPIN = false
        batch = Batch(completion: completion)
        signedCompletion = { [weak self] result in
            // Solo gli errori arrivano qui: i successi passano da batchItemSigned.
            guard let self, let current = self.batch else { return }
            self.endBatch()
            if case .failure(let error) = result { current.completion(.failure(error)) }
        }
        let names = documents.map(\.lastPathComponent)
        showWindow(document: Self.batchSummary(names), destination: destination, documentCount: documents.count)
        guard #available(macOS 13, *) else { fail(Failure.unsupportedOS); return }
        let helper = helperOverride ?? Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/HalleySignumBridge")
        guard FileManager.default.isExecutableFile(atPath: helper.path) else { fail(Failure.missingHelper); return }
        // Il componente parte sul primo documento e cerca i certificati mentre
        // si scaricano tutti; la conferma arriva solo quando sono tutti salvati.
        guard let firstPaths = startEarly(helper: helper, sourceURL: documents[0], kind: kinds[0]) else { return }
        var remaining = Array(zip(documents, kinds))
        func next() {
            guard self.generation == current, self.state.phase == .loading,
                  !self.state.cancellationRequested else { return }
            guard !remaining.isEmpty else {
                guard self.batch?.paths.first != nil else { self.fail(Failure.invalidPDF); return }
                self.sourceReady = true
                self.sendReadyIfPossible()
                return
            }
            let (url, kind) = remaining.removeFirst()
            let isFirst = remaining.count == documents.count - 1
            if !retryPending {
                setStatus("Preparazione del documento \(documents.count - remaining.count) di \(documents.count)…", .progress)
            }
            download(url) { [weak self] result in
                DispatchQueue.main.async {
                    guard let self, self.generation == current, self.state.phase == .loading,
                          !self.state.cancellationRequested else { return }
                    do {
                        let source = try result.mapError { _ in Failure.downloadFailed }.get()
                        guard HalleySignumLocalValidation.accepts(source, kind: kind) else {
                            let saved = HalleyInstructionShape.save(HalleySignumLocalValidation.describeRejected(source, kind: kind))
                            throw saved != nil ? Failure.invalidPDFShapeSaved : Failure.invalidPDF
                        }
                        let paths: (input: URL, output: URL)
                        if isFirst {
                            try Self.writePrivateSource(source, to: firstPaths.input)
                            self.reservedFolder = nil
                            paths = (firstPaths.input, firstPaths.output)
                        } else {
                            paths = try Self.savePrivateSource(source, sourceURL: url, kind: kind,
                                                               storageRoot: self.storageRoot)
                        }
                        self.batch?.paths.append((paths.input, paths.output, kind))
                        next()
                    } catch let error as Failure { self.fail(error) }
                      catch { self.fail(Failure.cannotSave) }
                }
            }
        }
        next()
    }

    static func batchSummary(_ names: [String]) -> String {
        "\(names.count) documenti: " + names.joined(separator: ", ")
    }

    /// Prepara la cartella del documento e avvia subito il componente, che intanto
    /// cerca i certificati. Nil se qualcosa non va (la finestra mostra già l'errore).
    private func startEarly(helper: URL, sourceURL: URL, kind: HalleySignatureSourceKind) -> (input: URL, output: URL)? {
        do {
            let paths = try Self.reservePrivateSource(sourceURL: sourceURL, kind: kind, storageRoot: storageRoot)
            reservedFolder = paths.folder
            try launch(helper: helper, input: paths.input, output: paths.output, kind: kind)
            return (paths.input, paths.output)
        } catch let error as Failure {
            fail(error); return nil
        } catch {
            fail(Failure.cannotSave); return nil
        }
    }

    /// Documento salvato e componente in attesa: una sola riga «pronto».
    private func sendReadyIfPossible() {
        guard sourceReady, !readySent, child != nil, let handle = inputPipe?.fileHandleForWriting else { return }
        readySent = true
        do { try handle.write(contentsOf: BridgeSessionReady.line) }
        catch { child?.terminate() }
    }

    /// Cartella preparata ma documento mai scritto: si toglie, se è ancora vuota.
    private func discardReservedFolder() {
        guard let folder = reservedFolder else { return }
        reservedFolder = nil
        let fm = FileManager.default
        let items = (try? fm.subpathsOfDirectory(atPath: folder.path)) ?? ["?"]
        guard items.allSatisfy({ $0 == HalleyCAdESSignedFilename.originalFolder }) else { return }
        try? fm.removeItem(at: folder)
    }

    private func endBatch() {
        batch?.pin = nil
        batch = nil
    }

    /// Documento k firmato e verificato: passa al successivo con lo stesso
    /// certificato e PIN, senza nuove conferme. Dopo l'ultimo, il chiamante invia.
    private func batchItemSigned(_ output: URL) {
        guard var current = batch else { return }
        current.signed.append(output)
        current.index += 1
        batch = current
        if current.index < current.paths.count {
            let item = current.paths[current.index]
            // Nuovo stato per il documento successivo: il consenso dato per tutti
            // vale anche qui e viene riapplicato senza passare dall'utente.
            state = HalleySigningSessionState()
            setStatus("Firma del documento \(current.index + 1) di \(current.paths.count)…", .progress)
            guard let helper = lastLaunch?.helper else { fail(Failure.missingHelper); return }
            do { try launch(helper: helper, input: item.input, output: item.output, kind: item.kind) }
            catch { fail(Failure.missingHelper) }
            return
        }
        let completion = current.completion
        let files = current.signed
        endBatch()
        signedCompletion = nil
        setStatus("\(files.count) documenti firmati e verificati. Caricamento su Halley…", .progress)
        cancel.isEnabled = false
        completion(.success(files))
    }

    /// Documenti dopo il primo: stesso certificato (per etichetta) e stesso PIN.
    /// Se il certificato non c'è più, ci si ferma: mai un altro certificato.
    private func continueBatchSelection(_ certificates: [String]) {
        guard let current = batch, let title = current.certificate, let chosen = current.pin,
              let index = certificates.firstIndex(of: title), state.approve() else {
            try? inputPipe?.fileHandleForWriting.close(); child?.terminate(); return
        }
        var selection = BridgeSessionSelection(index: index, pin: chosen)
        defer { selection.pin = "" }
        do {
            var data = try JSONEncoder().encode(selection); data.append(10)
            defer { data.resetBytes(in: 0..<data.count) }
            guard let handle = inputPipe?.fileHandleForWriting else { throw Failure.signingUncertain }
            try handle.write(contentsOf: data); try handle.close()
        } catch {
            child?.terminate()
        }
    }

    enum StatusTone { case progress, info, warning, error }

    /// Testo di stato con tono visivo: rotella durante le attese, arancio per
    /// gli avvisi (più certificati), rosso per errori ed esiti incerti.
    private func setStatus(_ text: String, _ tone: StatusTone) {
        status.stringValue = text
        switch tone {
        case .progress, .info: status.textColor = .labelColor
        case .warning: status.textColor = .systemOrange
        case .error: status.textColor = .systemRed
        }
        if tone == .progress { spinner.isHidden = false; spinner.startAnimation(nil) }
        else { spinner.stopAnimation(nil); spinner.isHidden = true }
    }

    /// "host — /percorso/file.p7m" → host e nome del file restituito.
    static func splitDestination(_ destination: String) -> (host: String, file: String) {
        let parts = destination.components(separatedBy: " — ")
        guard parts.count == 2 else { return (destination, "") }
        let file = (parts[1] as NSString).lastPathComponent
        return (parts[0], file.isEmpty ? parts[1] : file)
    }

    private func showWindow(document: String, destination: String, documentCount: Int = 1) {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 300),
                         styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = documentCount > 1 ? "HalleyMac — Firma documenti" : "HalleyMac — Firma documento"
        w.isReleasedWhenClosed = false; w.delegate = self

        // Intestazione: icona, titolo e tipo di operazione.
        let icon = NSImageView(image: NSApp.applicationIconImage ?? NSImage())
        icon.imageScaling = .scaleProportionallyUpOrDown
        let title = NSTextField(labelWithString: documentCount > 1
            ? "Firma \(documentCount) documenti e restituisci a Halley"
            : sourceKind == .pdf ? "Firma e restituisci a Halley" : "Aggiungi una firma e restituisci a Halley")
        title.font = .boldSystemFont(ofSize: 15)
        let subtitle = NSTextField(labelWithString: documentCount > 1
            ? (sourceKind == .pdf ? "Firma CAdES dei documenti PDF, uno dopo l'altro"
                                  : "Firma CAdES o cofirma, uno dopo l'altro; le firme esistenti restano invariate")
            : sourceKind == .pdf ? "Firma CAdES del documento PDF"
            : "Cofirma: il documento è già firmato, le firme esistenti restano invariate")
        subtitle.font = .systemFont(ofSize: 12); subtitle.textColor = .secondaryLabelColor
        let titles = NSStackView(views: [title, subtitle])
        titles.orientation = .vertical; titles.alignment = .leading; titles.spacing = 2
        let header = NSStackView(views: [icon, titles])
        header.orientation = .horizontal; header.alignment = .centerY; header.spacing = 12

        // Dettagli in griglia: etichette a destra, valori a sinistra.
        let target = Self.splitDestination(destination)
        let documentValue = Self.value(document, bold: true)
        let hostValue = Self.value(target.host)
        let fileValue = Self.value(target.file)
        hostValue.toolTip = destination; fileValue.toolTip = destination
        popup = NSPopUpButton(); popup.isEnabled = false
        popup.addItem(withTitle: "Ricerca dei certificati…")
        pin = NSSecureTextField(); pin.placeholderString = "PIN del token"; pin.isEnabled = false
        // Con il PIN gia' digitato in Halley la casella resta nascosta: basta
        // controllare il certificato e confermare. «Usa un altro PIN» la riapre.
        pinNote = NSTextField(labelWithString: "PIN inserito in Halley")
        otherPIN = NSButton(title: "Usa un altro PIN", target: self, action: #selector(showPINField))
        otherPIN.isBordered = false; otherPIN.isEnabled = false
        otherPIN.attributedTitle = NSAttributedString(string: "Usa un altro PIN", attributes: [
            .foregroundColor: NSColor.linkColor, .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)])
        let pinRow = NSStackView(views: [pinNote, otherPIN, pin])
        pinRow.orientation = .horizontal; pinRow.spacing = 8
        pin.isHidden = providedPIN != nil; pinNote.isHidden = providedPIN == nil; otherPIN.isHidden = providedPIN == nil

        let grid = NSGridView(views: [
            [Self.label(documentCount > 1 ? "Documenti" : "Documento"), documentValue],
            [Self.label("Invio a"), hostValue],
            [Self.label(documentCount > 1 ? "File restituiti" : "File restituito"), fileValue],
            [Self.label("Certificato"), popup],
            [Self.label("PIN"), pinRow],
        ])
        grid.rowSpacing = 8; grid.columnSpacing = 12
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        grid.row(at: 3).yPlacement = .center; grid.row(at: 4).yPlacement = .center

        // Stato con rotella, poi consenso esplicito in piccolo.
        spinner = NSProgressIndicator(); spinner.style = .spinning; spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        status = NSTextField(wrappingLabelWithString: "")
        let statusRow = NSStackView(views: [spinner, status])
        statusRow.orientation = .horizontal; statusRow.alignment = .top; statusRow.spacing = 8
        setStatus("Preparazione del documento e ricerca dei certificati…", .progress)
        let consent = NSTextField(wrappingLabelWithString: documentCount > 1
            ? "Con «Firma e carica» autorizzi la firma di tutti i \(documentCount) documenti con il certificato e il PIN scelti qui, e un solo invio dei .p7m alla destinazione indicata."
            : sourceKind == .pdf
            ? "Con «Firma e carica» autorizzi la firma del documento e un solo invio del .p7m alla destinazione indicata."
            : "Con «Firma e carica» aggiungi una firma parallela nella stessa busta .p7m e autorizzi un solo invio alla destinazione indicata.")
        consent.font = .systemFont(ofSize: 11); consent.textColor = .secondaryLabelColor

        // Pulsanti in basso a destra, come nelle finestre di sistema.
        approve = NSButton(title: "Firma e carica", target: self, action: #selector(signAndUpload))
        approve.bezelStyle = .rounded; approve.isEnabled = false; approve.keyEquivalent = "\r"
        cancel = NSButton(title: "Annulla", target: self, action: #selector(cancelPressed))
        cancel.bezelStyle = .rounded; cancel.keyEquivalent = "\u{1b}"
        let spacer = NSView(); spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let buttons = NSStackView(views: [spacer, cancel, approve]); buttons.orientation = .horizontal

        let separator = NSBox(); separator.boxType = .separator
        let stack = NSStackView(views: [header, grid, separator, statusRow, consent, buttons])
        stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 16
        stack.setCustomSpacing(12, after: statusRow)
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 24, bottom: 20, right: 24)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let content = w.contentView!
        content.addSubview(stack)
        let inner = { (v: NSView) in v.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -48) }
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            stack.widthAnchor.constraint(equalToConstant: 560),
            icon.widthAnchor.constraint(equalToConstant: 48), icon.heightAnchor.constraint(equalToConstant: 48),
            inner(grid), inner(separator), inner(statusRow), inner(consent), inner(buttons),
            popup.widthAnchor.constraint(equalToConstant: 360),
            pin.widthAnchor.constraint(equalToConstant: 200),
            approve.widthAnchor.constraint(greaterThanOrEqualToConstant: 110),
            cancel.widthAnchor.constraint(greaterThanOrEqualToConstant: 90),
        ])
        documentValue.toolTip = document
        for v in [documentValue, hostValue, fileValue] {
            v.widthAnchor.constraint(lessThanOrEqualToConstant: 360).isActive = true
        }
        w.setContentSize(stack.fittingSize)
        w.center(); window = w; w.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private static func label(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.textColor = .secondaryLabelColor; field.alignment = .right
        return field
    }
    private static func value(_ text: String, bold: Bool = false) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = bold ? .boldSystemFont(ofSize: NSFont.systemFontSize) : .systemFont(ofSize: NSFont.systemFontSize)
        field.lineBreakMode = .byTruncatingMiddle; field.isSelectable = true
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    @objc private func showPINField() {
        pin.isHidden = false; pinNote.isHidden = true; otherPIN.isHidden = true
        window?.makeFirstResponder(pin)
        if approve.isEnabled { showReadyMessage() }
    }

    private func showReadyMessage() {
        guard let offered else { return }
        let message = Self.readyMessage(certificates: offered.certificates, existingSignatures: offered.existing,
                                        pinFromHalley: pin.isHidden)
        setStatus(message, .info)
        // Solo l'avviso sui certificati multipli in evidenza, il resto in colore normale.
        let styled = NSMutableAttributedString(string: message, attributes: [
            .foregroundColor: NSColor.labelColor, .font: NSFont.systemFont(ofSize: NSFont.systemFontSize)])
        let warning = (message as NSString).range(of: "Attenzione:[^\n]*", options: .regularExpression)
        if warning.location != NSNotFound {
            styled.addAttributes([.foregroundColor: NSColor.systemOrange,
                                  .font: NSFont.systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)], range: warning)
        }
        status.attributedStringValue = styled
    }

    @objc private func signAndUpload() {
        if retryPending { retrySearch(); return }
        // PIN digitato qui se la casella e' visibile, altrimenti quello di Halley.
        let typed = !pin.isHidden && !pin.stringValue.isEmpty
        let chosen = typed ? pin.stringValue : (pin.isHidden ? providedPIN ?? "" : "")
        guard !chosen.isEmpty, chosen.utf8.count <= 64,
              !chosen.utf8.contains(where: { [0,10,13].contains($0) }) else {
            setStatus("Inserisci un PIN valido nella casella protetta.", .warning); return
        }
        guard popup.indexOfSelectedItem >= 0, state.approve() else { return }
        approve.isEnabled = false; popup.isEnabled = false; pin.isEnabled = false; otherPIN.isEnabled = false
        setStatus(batch.map { "Firma del documento 1 di \($0.paths.count) e verifica dell’integrità CMS…" }
                  ?? "Firma del documento e verifica dell’integrità CMS…", .progress)
        usedProvidedPIN = !typed
        if let title = popup.titleOfSelectedItem { defaults.set(title, forKey: Self.lastCertificateKey) }
        if batch != nil { batch?.pin = chosen; batch?.certificate = popup.titleOfSelectedItem }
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
            setStatus("Verifica dell’esito della firma in corso…", .progress)
        }
    }

    /// Nessun token trovato: l'utente lo collega e preme «Riprova».
    private func offerRetry() {
        retryPending = true
        approve.title = "Riprova"; approve.isEnabled = true
        setStatus("Nessun token o smart card con un certificato di firma. Collega il dispositivo e premi «Riprova».", .warning)
        window?.makeFirstResponder(approve)
    }
    private func retrySearch() {
        guard let last = lastLaunch, state.phase == .loading, !state.cancellationRequested else { return }
        retryPending = false
        approve.title = "Firma e carica"; approve.isEnabled = false
        setStatus("Ricerca dei certificati…", .progress)
        do { try launch(helper: last.helper, input: last.input, output: last.output, kind: last.kind) }
        catch { fail(Failure.missingHelper) }
    }

    @objc private func cancelPressed() {
        if state.phase == .stopped { closeWindow(); return }
        guard state.cancel() else { return }
        approve.isEnabled = false; cancel.isEnabled = false; pin.stringValue = ""
        setStatus("Annullamento e verifica dell’esito in corso…", .progress)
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
        providedPIN = nil; batch?.pin = nil; batch = nil
        signedCompletion = nil
    }
    /// Preseleziona l'ultimo certificato usato se è ancora collegato, altrimenti il primo.
    static func preferredCertificate(_ titles: [String], remembered: String?) -> Int {
        remembered.flatMap { titles.firstIndex(of: $0) } ?? 0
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
        return parts.joined(separator: "\n")
    }

    private func fail(_ error: Error) {
        // Solo prima della firma (download o documento non valido): il componente
        // aspetta ancora la riga «pronto» e si ferma senza aver letto nulla.
        if let child { try? inputPipe?.fileHandleForWriting.close(); child.terminate() }
        discardReservedFolder()
        retryPending = false; approve.title = "Firma e carica"
        state.stop(); pin.stringValue = ""; pin.isEnabled = false; popup.isEnabled = false
        providedPIN = nil; otherPIN.isEnabled = false; batch?.pin = nil
        approve.isEnabled = false; cancel.title = "Chiudi"; cancel.isEnabled = true
        setStatus(error.localizedDescription, .error)
        let callback = signedCompletion; signedCompletion = nil; callback?(.failure(error))
    }
    func uploadFailed(uncertain: Bool) {
        fail(uncertain ? Failure.signingUncertain : Failure.invalidOutput)
        setStatus(uncertain
            ? "Esito del caricamento incerto. Verifica il documento in Halley prima di ripetere. Copie locali conservate; nessun reinvio automatico."
            : "Caricamento non avviato: integrità, destinazione o stato protetto non disponibili, oppure invio già tentato. Copie locali conservate.", .error)
    }
    /// Halley ha indicato un nrec già usato per un invio precedente: il blocco
    /// evita di caricare la firma sul record sbagliato.
    func uploadRecordAlreadySent() {
        fail(Failure.invalidOutput)
        setStatus("Caricamento non avviato: Halley ha indicato un record già usato per un invio precedente. Chiudi e ripeti la richiesta di firma da Halley. Copie locali conservate.", .error)
    }
    // HTTP 200 con errore applicativo esplicito: nessuna notifica di successo,
    // nessun reinvio automatico (lo stato protetto resta già tentato).
    func uploadRejected() {
        fail(Failure.invalidOutput)
        setStatus("Halley ha risposto segnalando un errore: il documento firmato potrebbe non essere stato acquisito. Verifica nel portale prima di ripetere. Copie locali conservate; nessun reinvio automatico.", .error)
    }
    func uploadSucceeded() {
        guard state.succeed() else { return }
        closeWindow()
        notifySuccess()
    }

    private static func savePrivateSource(_ data: Data, sourceURL: URL, kind: HalleySignatureSourceKind,
                                          storageRoot: URL? = nil) throws -> (input: URL, output: URL) {
        let paths = try reservePrivateSource(sourceURL: sourceURL, kind: kind, storageRoot: storageRoot)
        try writePrivateSource(data, to: paths.input)
        return (paths.input, paths.output)
    }

    private static func writePrivateSource(_ data: Data, to input: URL) throws {
        guard FileManager.default.createFile(atPath: input.path, contents: data,
                                             attributes: [.posixPermissions: 0o600]) else {
            throw Failure.cannotSave
        }
    }

    private static func reservePrivateSource(sourceURL: URL, kind: HalleySignatureSourceKind,
                                             storageRoot: URL? = nil) throws -> (folder: URL, input: URL, output: URL) {
        guard HalleySignatureSourceKind.of(sourceURL.lastPathComponent) == kind,
              let signedName = HalleyCAdESSignedFilename.fromSourceURL(sourceURL) else {
            throw Failure.invalidPDF
        }
        guard let root = storageRoot ?? HalleyCAdESStorage.root() else { throw Failure.cannotSave }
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
        return (folder, input, output)
    }

    private func launch(helper: URL, input: URL, output: URL, kind: HalleySignatureSourceKind) throws {
        lastLaunch = (helper, input, output, kind)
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
                    if let current = self.batch, current.index > 0 {
                        self.continueBatchSelection(offer.certificates); return
                    }
                    self.popup.removeAllItems(); self.popup.addItems(withTitles: offer.certificates)
                    self.popup.selectItem(at: Self.preferredCertificate(offer.certificates,
                        remembered: self.defaults.string(forKey: Self.lastCertificateKey)))
                    self.popup.isEnabled = true; self.pin.isEnabled = true; self.approve.isEnabled = true
                    self.otherPIN.isEnabled = self.pin.isHidden
                    self.offered = (offer.certificates.count, offer.existingSignatures)
                    self.showReadyMessage()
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
                // Fermato da fail() prima della firma: l'esito è già stato dato.
                guard self.state.phase != .stopped else { return }
                let status = HalleySignumBridgeStatus.classify(code: finished.terminationStatus,
                    normalExit: finished.terminationReason == .exit)
                switch status {
                case .uncertain: self.fail(Failure.signingUncertain); return
                case .cancelled: self.fail(Failure.cancelled); return
                case .noDevice:
                    if self.state.cancellationRequested { self.fail(Failure.cancelled) } else { self.offerRetry() }
                    return
                case .failed:
                    self.fail(self.state.cancellationRequested ? Failure.cancelled : Failure.signingFailed)
                    if !self.state.cancellationRequested && self.usedProvidedPIN {
                        // Un solo tentativo: un PIN errato ripetuto blocca il token.
                        self.setStatus("Firma non riuscita. Se il token ha rifiutato il PIN inserito in Halley, riprova da Halley digitando il PIN corretto: dopo pochi tentativi errati il token si blocca. Nessun documento inviato.", .error)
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
                    if self.batch != nil { self.batchItemSigned(output); return }
                    self.setStatus("Documento firmato e verificato. Caricamento su Halley…", .progress)
                    self.cancel.isEnabled = false
                    let callback = self.signedCompletion; self.signedCompletion = nil
                    callback?(.success(output))
                } catch { self.fail(Failure.invalidOutput) }
            }
        }
        child = process; readySent = false
        do { try process.run() }
        catch {
            child = nil; outgoing.fileHandleForReading.readabilityHandler = nil
            try? incoming.fileHandleForWriting.close(); try? outgoing.fileHandleForReading.close()
            throw Failure.missingHelper
        }
        sendReadyIfPossible()
    }
}
