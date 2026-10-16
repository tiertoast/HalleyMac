import AppKit
import Foundation

// Firma locale esistente: non invia il p7m e non tocca le sessioni Word.
// La restituzione opzionale avviene nel chiamante. Il processo helper richiede macOS 13+.
final class HalleySignumLocalCoordinator {
    enum Failure: LocalizedError {
        case busy, missingHelper, unsupportedOS, invalidPDF, cannotSave, cancelled, signingFailed, invalidOutput
        var errorDescription: String? {
            switch self {
            case .busy: return "Un'altra firma locale è già in corso."
            case .missingHelper: return "Helper Signum non installato in questa build di sviluppo."
            case .unsupportedOS: return "La firma tramite Signum richiede macOS 13 o successivo."
            case .invalidPDF: return "Il documento ricevuto non è un PDF valido o supera i 16 MiB."
            case .cannotSave: return "Impossibile conservare la copia privata del documento."
            case .cancelled: return "Firma locale annullata. Il gestionale non ha ricevuto alcun file."
            case .signingFailed: return "Firma non riuscita. Nessun documento è stato inviato a Halley."
            case .invalidOutput: return "Il risultato CAdES non è stato prodotto correttamente."
            }
        }
    }

    private var active = false
    private var child: Process?

    // Richiede chiamata dal main thread. Il downloader deve applicare la stessa
    // protezione HTTPS/tenant del bridge Word; nessun cookie/PIN viene fornito qui.
    func begin(pdfURL: URL,
               download: @escaping (URL, @escaping (Result<Data, Error>) -> Void) -> Void,
               completion: @escaping (Result<URL, Error>) -> Void) {
        assert(Thread.isMainThread)
        guard !active else { completion(.failure(Failure.busy)); return }
        guard #available(macOS 13, *) else { completion(.failure(Failure.unsupportedOS)); return }
        let helper = Bundle.main.bundleURL
            .appendingPathComponent("Contents/Helpers/HalleySignumBridge")
        guard FileManager.default.isExecutableFile(atPath: helper.path) else {
            completion(.failure(Failure.missingHelper)); return
        }

        let consent = NSAlert()
        consent.messageText = "Firma CAdES locale — prova HalleyMac"
        #if HALLEYMAC_CADES_RETURN_EXPERIMENTAL
        consent.informativeText = "Il PDF sarà scaricato dal tenant Halley e firmato con Signum. Dopo la firma potrai autorizzare separatamente l'invio sperimentale del .p7m. Senza quel consenso il file resterà sul Mac. Usa esclusivamente l'ambiente di collaudo e un documento fittizio."
        #else
        consent.informativeText = "Il PDF sarà scaricato dal tenant Halley e firmato con Signum. Il file .p7m resterà soltanto sul Mac: nessun upload o conferma verrà inviato al gestionale. Usa esclusivamente la funzione di test e un documento fittizio."
        #endif
        consent.alertStyle = .warning
        consent.addButton(withTitle: "Prosegui con la prova locale")
        consent.addButton(withTitle: "Annulla")
        guard consent.runModal() == .alertFirstButtonReturn else {
            completion(.failure(Failure.cancelled)); return
        }
        active = true
        download(pdfURL) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                switch result {
                case .failure(let error):
                    self.active = false
                    completion(.failure(error))
                case .success(let pdf):
                    guard HalleySignumLocalValidation.acceptsPDF(pdf) else {
                        self.active = false
                        completion(.failure(Failure.invalidPDF))
                        return
                    }
                    do {
                        let paths = try Self.savePrivatePDF(pdf, sourcePDFURL: pdfURL)
                        try self.launch(helper: helper, input: paths.input,
                                        output: paths.output, completion: completion)
                    } catch {
                        self.active = false
                        completion(.failure(error))
                    }
                }
            }
        }
    }

    private static func savePrivatePDF(_ data: Data, sourcePDFURL: URL) throws -> (input: URL, output: URL) {
        guard let signedName = HalleyCAdESSignedFilename.fromPDFURL(sourcePDFURL) else {
            throw Failure.invalidPDF
        }
        guard let support = FileManager.default.urls(for: .applicationSupportDirectory,
                                                     in: .userDomainMask).first else {
            throw Failure.cannotSave
        }
        let root = support.appendingPathComponent("HalleyMac/Firme-CAdES-Test", isDirectory: true)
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

    private func launch(helper: URL, input: URL, output: URL,
                        completion: @escaping (Result<URL, Error>) -> Void) throws {
        let process = Process()
        process.executableURL = helper
        process.arguments = ["--sign-cades", input.path, output.path]
        // Evita che eventuali diagnostiche del middleware e del motore vadano nei
        // log dell'app, nel terminale o nella console. PIN mai passato in argv.
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { [weak self] finished in
            DispatchQueue.main.async {
                guard let self else { return }
                self.child = nil
                self.active = false
                guard finished.terminationReason == .exit,
                      finished.terminationStatus == 0 else {
                    completion(.failure(Failure.signingFailed)); return
                }
                do {
                    let values = try output.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                    guard values.isRegularFile == true, values.isSymbolicLink != true else {
                        throw Failure.invalidOutput
                    }
                    let signed = try Data(contentsOf: output, options: [.mappedIfSafe])
                    guard HalleySignumLocalValidation.plausibleP7M(signed) else {
                        throw Failure.invalidOutput
                    }
                    completion(.success(output))
                } catch {
                    completion(.failure(Failure.invalidOutput))
                }
            }
        }
        child = process
        try process.run()
    }
}
