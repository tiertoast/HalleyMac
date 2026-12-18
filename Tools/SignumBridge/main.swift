import AppKit
import Foundation
import SignumCore
import HalleySignumBridgeCore
import Darwin

// PIN is acquired by this helper only. No credential argv/env/file/Keychain.
// Driver calls execute in the separately bundled, supervised Signum worker.
@MainActor
private func sign(request: BridgeRequest, operation: SigningOperation) async throws {
    let executable = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
        .deletingLastPathComponent().appendingPathComponent("SignumPKCS11Worker")
    guard FileManager.default.isExecutableFile(atPath: executable.path) else {
        throw SupervisedProcess.Failure.launch
    }
    let client = IsolatedPKCS11Client(executable: executable)
    let destination = try BridgeDestination(request)
    let snapshot = try await Task.detached { try request.capture(isCancelled: { operation.isCancellationRequested }) }.value
    defer { snapshot.close() }
    let routes = try await Task.detached {
        try BridgeEngine.discover(using: client, isCancelled: { operation.isCancellationRequested })
    }.value
    if operation.isCancellationRequested { throw SupervisedProcess.Failure.cancelled }

    let selection = NSAlert()
    selection.messageText = request.mode == .coSign ? "Firma parallela CAdES — seleziona il certificato"
                                                    : "Firma CAdES — seleziona il certificato"
    selection.informativeText = "Documento: \(request.source.lastPathComponent)\nSono mostrati soltanto certificati idonei ai controlli locali. Attendibilità CA, revoca e qualificazione non valutate."
    let popup = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 450, height: 28))
    popup.addItems(withTitles: routes.map { "\($0.title) — \($0.deviceDescription)" })
    selection.accessoryView = popup
    selection.addButton(withTitle: "Continua"); selection.addButton(withTitle: "Annulla")
    guard selection.runModal() == .alertFirstButtonReturn,
          routes.indices.contains(popup.indexOfSelectedItem) else { throw BridgeFailure.cancelled }
    let selected = routes[popup.indexOfSelectedItem]
    let job = try await Task.detached {
        try BridgeEngine.prepare(request: request, snapshot: snapshot, route: selected, client: client,
                                 isCancelled: { operation.isCancellationRequested })
    }.value
    if operation.isCancellationRequested { throw SupervisedProcess.Failure.cancelled }

    let dialog = NSAlert()
    dialog.messageText = "Signum — approva documento e PIN"
    dialog.informativeText = job.approvalDescription + "\n\nCertificato: " + selected.title +
        "\nSHA-256 certificato: " + job.certificateSHA256 +
        "\n\nIl PIN resta locale. Nessun invio a Halley da questo helper. Nessun tentativo automatico aggiuntivo."
    let input = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 28))
    input.placeholderString = "PIN del token"
    dialog.accessoryView = input
    dialog.addButton(withTitle: request.mode == .coSign ? "Aggiungi firma" : "Firma CAdES")
    dialog.addButton(withTitle: "Annulla")
    guard dialog.runModal() == .alertFirstButtonReturn else { input.stringValue = ""; throw BridgeFailure.cancelled }
    var secret = input.stringValue
    input.stringValue = ""
    defer { secret = "" } // Best effort only; Swift String copies are not securely erasable.
    try BridgeEngine.requirePIN(secret)
    let signingPIN = secret
    secret = ""
    try await Task.detached {
        try performSigning(request: request, job: job, client: client, pin: signingPIN,
                           operation: operation, destination: destination)
    }.value
}

// App-owned UI mode: only public certificate labels leave this process. The PIN
// arrives once over an anonymous pipe, never argv/env/files. No AppKit activation.
// I certificati si cercano subito, mentre HalleyMac scarica il documento; il
// documento si legge e si controlla solo dopo la riga «pronto» di HalleyMac.
private func signSession(arguments: [String], operation: SigningOperation) throws {
    let worker = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
        .deletingLastPathComponent().appendingPathComponent("SignumPKCS11Worker")
    guard FileManager.default.isExecutableFile(atPath: worker.path) else { throw SupervisedProcess.Failure.launch }
    let client = IsolatedPKCS11Client(executable: worker)
    let routes = try BridgeEngine.discover(using: client, isCancelled: { operation.isCancellationRequested })
    do { try BridgeSessionReady.read(from: .standardInput) }
    catch { throw operation.isCancellationRequested ? BridgeFailure.cancelled : BridgeFailure.invocation }
    guard !operation.isCancellationRequested else { throw BridgeFailure.cancelled }
    let request = try BridgeRequest(arguments: arguments)
    let destination = try BridgeDestination(request)
    let snapshot = try request.capture(isCancelled: { operation.isCancellationRequested })
    defer { snapshot.close() }
    let existing = request.mode == .coSign ? try BridgeRequest.existingSignatures(in: snapshot.approvedBytes) : nil
    let offer = BridgeSessionOffer(certificates: routes.map { "\($0.title) — \($0.deviceDescription)" },
                                   existingSignatures: existing)
    guard offer.valid else { throw BridgeFailure.noCertificates }
    var data = try JSONEncoder().encode(offer); data.append(10)
    guard data.count <= 65536 else { throw BridgeFailure.noCertificates }
    try FileHandle.standardOutput.write(contentsOf: data)
    var selection = try BridgeSessionSelection.read(from: .standardInput)
    defer { selection.pin = "" }
    guard !operation.isCancellationRequested else { throw BridgeFailure.cancelled }
    guard routes.indices.contains(selection.index) else { throw BridgeFailure.invocation }
    try BridgeEngine.requirePIN(selection.pin)
    let job = try BridgeEngine.prepare(request: request, snapshot: snapshot, route: routes[selection.index],
        client: client, isCancelled: { operation.isCancellationRequested })
    try performSigning(request: request, job: job, client: client, pin: selection.pin,
                       operation: operation, destination: destination)
}

private func performSigning(request: BridgeRequest, job: SigningJob, client: IsolatedPKCS11Client, pin: String,
                            operation: SigningOperation, destination: BridgeDestination) throws {
    switch request.mode {
    case .cades:
        try BridgeEngine.perform(job: job, client: client, pin: pin, operation: operation, destination: destination)
    case .coSign:
        let helper = BridgeEngine.verificationHelper(nextTo: URL(fileURLWithPath: CommandLine.arguments[0]))
        try BridgeEngine.performCoSign(job: job, client: client, pin: pin, operation: operation,
                                       destination: destination, verificationHelper: helper)
    }
}

// Malformed requests never load a provider or open a window.
var arguments = Array(CommandLine.arguments.dropFirst())
// --session-cades (PDF) e --session-cades-cosign (.p7m gia' firmato).
let sessionMode = arguments.first == "--session-cades" || arguments.first == "--session-cades-cosign"
if arguments.first == "--session-cades" { arguments[0] = "--sign-cades" }
if arguments.first == "--session-cades-cosign" { arguments[0] = "--sign-cades-cosign" }
// In sessione il documento può non esistere ancora: qui solo modalità e percorsi.
let request: BridgeRequest
 do { request = try BridgeRequest(arguments: arguments, requireSource: !sessionMode) }
 catch { exit(BridgeExit.failed.rawValue) }
let operation = SigningOperation()
signal(SIGINT, SIG_IGN); signal(SIGTERM, SIG_IGN)
let interrupts = [SIGINT, SIGTERM].map { signalNumber -> DispatchSourceSignal in
    let source = DispatchSource.makeSignalSource(signal: signalNumber, queue: .global(qos: .userInitiated))
    source.setEventHandler { operation.requestCancellation(preservingPrivateOutcome: true) }
    source.resume(); return source
}
if sessionMode {
    do { try signSession(arguments: arguments, operation: operation); exit(BridgeExit.success.rawValue) }
    catch { exit(BridgeEngine.exitStatus(for: error, operation: operation).rawValue) }
}
// Preserve standalone --sign-cades compatibility without a second Dock app.
NSApplication.shared.setActivationPolicy(.accessory)
if let icon = NSImage(contentsOf: URL(fileURLWithPath: CommandLine.arguments[0])
    .deletingLastPathComponent().appendingPathComponent("../Resources/AppIcon.icns").standardizedFileURL) {
    NSApplication.shared.applicationIconImage = icon
}
NSApplication.shared.activate(ignoringOtherApps: true)
Task { @MainActor in
    do { try await sign(request: request, operation: operation); exit(BridgeExit.success.rawValue) }
    catch { exit(BridgeEngine.exitStatus(for: error, operation: operation).rawValue) }
}
NSApplication.shared.run()
