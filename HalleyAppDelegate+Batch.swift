import AppKit
import Foundation

// Firma di più file dal gestionale: elenco .tmp in arg1, un solo nrec.
// Ordine: elenco → controllo di TUTTE le destinazioni → finestra unica →
// firme in sequenza → registrazione protetta di ogni .p7m → UN solo invio
// multipart (file-1…file-n), come il plugin Windows. Nessun reinvio automatico.
#if HALLEYMAC_SIGNUM_LOCAL_TEST && HALLEYMAC_CADES_RETURN_EXPERIMENTAL
extension HalleyAppDelegate {
    func beginBatchSignature(sessionID id: UUID, instructions: String, host: String, invocation: String) {
        let input: HalleyLocalSignatureBatchInput
        do { input = try HalleyLocalSignatureBatchInput.parse(instructions, host: host) }
        catch let error as HalleyLocalSignatureError {
            cancelUnregisteredSession(id,
                message: "Istruzioni firma non compatibili [\(error.code)]. Nessuna operazione eseguita.",
                event: "signature.local.invalid")
            return
        } catch {
            cancelUnregisteredSession(id, message: "Istruzioni della firma non valide. Nessuna operazione eseguita.",
                                      event: "signature.local.invalid")
            return
        }
        do { try registry.cancelUnregistered(id) } catch { }
        sessionNumbers.removeValue(forKey: id)
        refreshSessionMenu()
        log("signature.local.batch_accepted")
        download(input.listURL, limit: HalleyLocalSignatureBatchInput.maximumListBytes) { [weak self] result in
            guard let self else { return }
            let documents: [URL]
            let contexts: [HalleyCAdESReturnContext]
            do {
                documents = try HalleyLocalSignatureBatchInput.documents(in: try result.get(), host: host)
                // Tutte le destinazioni verificate PRIMA di firmare: se una non è
                // sicura non si firma nulla.
                contexts = try documents.map { url in
                    guard let signedName = HalleyCAdESSignedFilename.fromSourceURL(url) else {
                        throw HalleyLocalSignatureError.unsafePDF
                    }
                    return try HalleyCAdESReturnContext.resolve(instructions: instructions, invocation: invocation,
                                                                signedFilename: signedName, listItem: url)
                }
            } catch let error as HalleyLocalSignatureError {
                self.log("signature.local.batch_list_failed")
                self.alert("Elenco dei documenti da firmare non utilizzabile [\(error.code)]. Nessuna firma e nessun invio.")
                return
            } catch is HalleyCAdESReturnContext.Failure {
                self.log("signature.return.context_rejected")
                self.alert("Destinazione dei documenti firmati non verificabile. Nessuna firma e nessun invio.")
                return
            } catch {
                self.log("signature.local.batch_list_failed")
                self.alert("Impossibile leggere l'elenco dei documenti da firmare. Nessuna firma e nessun invio.")
                return
            }
            self.signumLocalCoordinator.beginBatch(documents: documents, halleyPIN: input.halleyPIN,
                destination: host + " — " + "\(documents.count) file .p7m",
                download: { [weak self] url, finished in
                    guard let self else {
                        finished(.failure(HalleySignumLocalCoordinator.Failure.cancelled)); return
                    }
                    guard let kind = HalleySignatureSourceKind.of(url.lastPathComponent) else {
                        finished(.failure(HalleySignumLocalCoordinator.Failure.invalidPDF)); return
                    }
                    self.download(url, limit: HalleySignumLocalValidation.maximumSourceBytes(kind), completion: finished)
                },
                completion: { [weak self] outcome in
                    guard let self else { return }
                    switch outcome {
                    case .success(let signed):
                        self.returnBatch(signed, contexts: contexts, host: host, recordID: input.recordID)
                    case .failure:
                        self.log("signature.local.stopped")
                    }
                })
        }
    }

    private func returnBatch(_ signed: [URL], contexts: [HalleyCAdESReturnContext], host: String, recordID: String) {
        // Stesso ordine dell'elenco: il nome firmato deve corrispondere alla destinazione.
        guard signed.count == contexts.count,
              zip(signed, contexts).allSatisfy({ $0.lastPathComponent == $1.filename }) else {
            signumLocalCoordinator.uploadFailed(uncertain: false); return
        }
        do {
            for file in signed {
                try HalleyCAdESUploadKeychain.shared.registerSignedFile(file, host: host, recordID: recordID)
            }
            log("signature.local.state_saved")
        } catch {
            log("signature.local.state_not_saved")
            signumLocalCoordinator.uploadFailed(uncertain: false); return
        }
        guard signumLocalCoordinator.hasExplicitConsent else {
            signumLocalCoordinator.uploadFailed(uncertain: false); return
        }
        do {
            try HalleyCAdESReturnCoordinator.sendBatch(files: signed, contexts: contexts, explicitConsent: true,
                diagnostics: { [weak self] diagnostic in
                    let saved = diagnostic.persist()
                    DispatchQueue.main.async {
                        self?.log(saved ? "cades.http_diagnostic.saved" : "cades.http_diagnostic.failed")
                    }
                }) { [weak self] outcome in
                    switch outcome {
                    case .transportSucceeded: self?.signumLocalCoordinator.uploadSucceeded()
                    case .rejectedByServer:
                        self?.log("signature.return.rejected_by_server")
                        self?.signumLocalCoordinator.uploadRejected()
                    case .uncertain: self?.signumLocalCoordinator.uploadFailed(uncertain: true)
                    }
                }
        } catch {
            log("signature.return.blocked")
            signumLocalCoordinator.uploadFailed(uncertain: false)
        }
    }
}
#endif
