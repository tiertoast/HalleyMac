import AppKit
import Foundation

// Protocollo halley://: istruzioni, download limitato, firma e ritorno CAdES.
extension HalleyAppDelegate {
    @objc func handleURL(_ event: NSAppleEventDescriptor, withReplyEvent reply: NSAppleEventDescriptor) {
        guard !HalleyPreferencesWindow.shared.isRemovingAllDocuments else {
            alert("È in corso la pulizia dei documenti. Riprova tra qualche istante.")
            return
        }
        guard let rawURL = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue else {
            alert("Il browser non ha passato un URL valido.")
            return
        }
        do {
            let command = try HalleyInvocation.parse(rawURL)
            let id: UUID
            do { id = try registry.admit(command) }
            catch HalleySessionRegistryError.capacityReached {
                alert("Sono già in lavorazione 3 documenti Halley. Completa o verifica prima una sessione.")
                return
            } catch HalleySessionRegistryError.duplicateInvocation {
                alert("Questo documento Halley è già stato richiesto. Non verrà aperta una seconda copia.")
                return
            } catch {
                alert("Impossibile avviare una nuova sessione Halley.")
                return
            }
            sessionNumbers[id] = nextSessionNumber
            nextSessionNumber += 1
            refreshSessionMenu()
            log("operation.begin")
            download(command.instructionsURL, limit: 32 * 1024) { [weak self] result in
                guard let self = self, self.registry.session(id: id)?.phase == .preparing else { return }
                switch result {
                case .failure(let error):
                    self.cancelUnregisteredSession(id, message: "Impossibile leggere le istruzioni: \(error.localizedDescription)", event: "instructions.failed")
                case .success(let data): self.handleInstructionData(data, sessionID: id, signatureInvocation: rawURL)
                }
            }
        } catch { alert(error.localizedDescription) }
    }

    func cancelUnregisteredSession(_ id: UUID, message: String, event: String) {
        do {
            try registry.cancelUnregistered(id)
            sessionNumbers.removeValue(forKey: id)
        } catch { }
        log(event)
        refreshSessionMenu()
        alert(message)
    }

    #if HALLEYMAC_CADES_RETURN_EXPERIMENTAL
    @objc func showCAdESHTTPDiagnostics() {
        let folder = HalleyCAdESHTTPDiagnostics.directory
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                   attributes: [.posixPermissions: 0o700])
            NSWorkspace.shared.open(folder)
        } catch { alert("Impossibile aprire la cartella della diagnostica HTTP CAdES.") }
    }

    func offerCAdESReturn(_ signed: URL, instructions: String, invocation: String) {
        do {
            let context = try HalleyCAdESReturnContext.resolve(instructions: instructions,
                invocation: invocation, signedFilename: signed.lastPathComponent)
            guard signumLocalCoordinator.hasExplicitConsent else {
                signumLocalCoordinator.uploadFailed(uncertain: false); return
            }
            try HalleyCAdESReturnCoordinator.send(file: signed, context: context,
                explicitConsent: true, diagnostics: { [weak self] diagnostic in
                    let saved = diagnostic.persist()
                    DispatchQueue.main.async {
                        self?.log(saved ? "cades.http_diagnostic.saved" : "cades.http_diagnostic.failed")
                    }
                }) { [weak self] outcome in
                    switch outcome {
                    case .transportSucceeded:
                        self?.signumLocalCoordinator.uploadSucceeded()
                    case .rejectedByServer:
                        self?.log("signature.return.rejected_by_server")
                        self?.signumLocalCoordinator.uploadRejected()
                    case .uncertain:
                        self?.signumLocalCoordinator.uploadFailed(uncertain: true)
                    }
                }
        } catch is HalleyCAdESReturnContext.Failure {
            log("signature.return.context_rejected")
            signumLocalCoordinator.uploadFailed(uncertain: false)
        } catch {
            log("signature.return.blocked")
            signumLocalCoordinator.uploadFailed(uncertain: false)
        }
    }
    #endif

    func handleInstructionData(_ data: Data, sessionID id: UUID, signatureInvocation: String) {
        guard let record = registry.session(id: id), record.phase == .preparing else { return }
        guard let instructionText = String(data: data, encoding: .utf8)
                ?? String(data: data, encoding: .windowsCP1252) else {
            cancelUnregisteredSession(id, message: "File di istruzioni non leggibile.", event: "instructions.encoding_error")
            return
        }
        // 0.7.x: CAdES locale; restituzione solo con flag sperimentale e consenso.
        // Il bridge Word 0.6.1 conserva integralmente il percorso precedente.
        if instructionText.contains("funz=firma") {
            #if HALLEYMAC_SIGNUM_LOCAL_TEST && HALLEYMAC_CADES_RETURN_EXPERIMENTAL
            // Più file: arg1 è un elenco .tmp sul portale (vedi HalleyLocalSignatureBatch).
            if HalleyInstructionShape.listURL(in: instructionText, host: record.invocation.host) != nil {
                beginBatchSignature(sessionID: id, instructions: instructionText,
                                    host: record.invocation.host, invocation: signatureInvocation)
                return
            }
            #endif
            do {
                #if HALLEYMAC_SIGNUM_LOCAL_TEST
                let localSignature = try HalleyLocalSignatureInput.parse(
                    instructionText, host: record.invocation.host)
                #else
                let batch = try HalleySignatureInstructionBatch.parse(
                    instructionText, host: record.invocation.host)
                #endif
                #if HALLEYMAC_SIGNUM_LOCAL_TEST
                // PDF -> x.pdf.p7m; .p7m gia' firmato -> stesso nome (cofirma).
                guard let signedName = HalleyCAdESSignedFilename.fromSourceURL(localSignature.sourceURL) else {
                    throw HalleyLocalSignatureError.unsafePDF
                }
                let returnContext = try HalleyCAdESReturnContext.resolve(instructions: instructionText,
                    invocation: signatureInvocation, signedFilename: signedName)
                // Sessione Word rilasciata. Signum firma localmente; fdele non viene eseguito.
                try registry.cancelUnregistered(id)
                refreshSessionMenu()
                log("signature.local.accepted")
                announceSignatureStart(recordID: localSignature.recordID, host: record.invocation.host)
                signumLocalCoordinator.begin(pdfURL: localSignature.sourceURL, kind: localSignature.kind,
                    halleyPIN: localSignature.halleyPIN,
                    destination: returnContext.host + " — " + returnContext.destination,
                    download: { [weak self] url, finished in
                        guard let self = self else {
                            finished(.failure(HalleySignumLocalCoordinator.Failure.cancelled))
                            return
                        }
                        self.download(url,
                                      limit: HalleySignumLocalValidation.maximumSourceBytes(localSignature.kind),
                                      completion: finished)
                    },
                    completion: { [weak self] outcome in
                        guard let self = self else { return }
                        switch outcome {
                        case .success(let signed):
                            // Risultato CAdES già validato da Signum. Memorizziamo
                            // il nrec nel Portachiavi, non nei manifest locali.
                            // La restituzione separata richiede questo stato protetto; nessuna pulizia.
                            do {
                                try HalleyCAdESUploadKeychain.shared.registerSignedFile(
                                    signed, host: record.invocation.host,
                                    recordID: localSignature.recordID)
                                self.log("signature.local.state_saved")
                                #if HALLEYMAC_CADES_RETURN_EXPERIMENTAL
                                self.offerCAdESReturn(signed, instructions: instructionText,
                                                      invocation: signatureInvocation)
                                #else
                                self.alert("Firma CAdES completata. Copia locale conservata e stato protetto nel Portachiavi. Nessun file è stato inviato a Halley.")
                                #endif
                            } catch {
                                self.log("signature.local.state_not_saved")
                                self.signumLocalCoordinator.uploadFailed(uncertain: false)
                            }
                        case .failure(let error):
                            self.log("signature.local.stopped")
                            _ = error // Already presented in the signing window. Never log PIN or context.
                        }
                    })
                #else
                _ = batch
                cancelUnregisteredSession(id,
                    message: "Richiesta di firma integrata Halley riconosciuta. Questa versione di sviluppo esegue soltanto la diagnosi del protocollo: nessuna firma e nessun invio sono stati effettuati.",
                    event: "signature.instructions_recognized")
                #endif
            } catch let diagnostic as HalleyLocalSignatureError {
                // Solo un codice costante: mai URL, PIN o parametri. La struttura
                // (misure e conteggi, nessun valore) va in un file a parte per
                // riconoscere formati nuovi, come la firma di più file.
                let host = record.invocation.host
                let shape = HalleyInstructionShape.describe(instructionText, host: host, code: diagnostic.code)
                cancelUnregisteredSession(id,
                    message: "Istruzioni firma non compatibili [\(diagnostic.code)]. Nessuna operazione eseguita." +
                        " La struttura delle istruzioni, senza PIN né indirizzi, è nei registri di HalleyMac (cartella «Istruzioni-firma»).",
                    event: "signature.local.invalid")
                // Firma di più file: arg1 è un .tmp con l'elenco. Si scarica solo
                // per descriverne la struttura; nessuna firma, nessun invio.
                if let list = HalleyInstructionShape.listURL(in: instructionText, host: host) {
                    download(list, limit: 64 * 1024) { [weak self] result in
                        let extra: String
                        switch result {
                        case .success(let data): extra = HalleyInstructionShape.describeList(data, host: host) +
                            HalleyInstructionShape.describeRelations(instructions: instructionText, list: data)
                        case .failure: extra = "\nfile elenco in arg1 (.tmp): download non riuscito\n"
                        }
                        if HalleyInstructionShape.save(shape + extra) != nil { self?.log("signature.local.shape_saved") }
                    }
                } else if HalleyInstructionShape.save(shape) != nil {
                    log("signature.local.shape_saved")
                }
            } catch let signatureError as HalleySignatureError {
                // I messaggi di errore sono fissi, senza URL, PIN o parametri.
                cancelUnregisteredSession(id,
                    message: "Istruzioni firma rifiutate: \(signatureError.localizedDescription) Nessuna operazione eseguita.",
                    event: "signature.instructions_invalid")
            } catch {
                cancelUnregisteredSession(id,
                    message: "Istruzioni della firma non valide. Nessuna operazione eseguita.",
                    event: "signature.instructions_invalid")
            }
            return
        }
        do {
            let instruction = try HalleyInstruction.parse(instructionText, host: record.invocation.host)
            try registry.bind(instruction, to: id)
            log("instructions.valid")
            // Ordine invariato: GET .tmp -> POST iniziale -> GET RTF -> Word.
            registerStart(instruction, host: instruction.host) { [weak self] result in
                guard let self = self, self.registry.session(id: id)?.phase == .preparing else { return }
                switch result {
                case .failure(let error):
                    self.fail(id, "Registrazione iniziale non riuscita: \(error.localizedDescription)", event: "initial_post.failed")
                case .success:
                    self.log("initial_post.ok")
                    self.download(instruction.documentURL, limit: 25 * 1024 * 1024) { [weak self] result in
                        guard let self = self, self.registry.session(id: id)?.phase == .preparing else { return }
                        switch result {
                        case .failure(let error):
                            self.fail(id, "Download del documento non riuscito: \(error.localizedDescription)", event: "rtf.failed")
                        case .success(let contents):
                            self.openDocument(contents, sessionID: id)
                        }
                    }
                }
            }
        } catch {
            cancelUnregisteredSession(id, message: "Istruzioni non valide oppure operazione già in modifica.", event: "instructions.invalid")
        }
    }

    func registerStart(_ instruction: HalleyInstruction, host: String,
                               completion: @escaping (Result<Void, Error>) -> Void) {
        log("initial_post.sent")
        postStartMessage(recordID: instruction.recordID, host: host, completion: completion)
    }

    /// Build 34 (prova): come per Word, si annuncia subito a Halley che il plugin
    /// ha preso in carico la firma. Ipotesi: la pagina smette di contare i ~20 s
    /// di attesa. Non blocca la firma: l'esito va solo nel registro.
    func announceSignatureStart(recordID: String, host: String) {
        log("signature.start_post.sent")
        postStartMessage(recordID: recordID, host: host) { [weak self] result in
            switch result {
            case .success: self?.log("signature.start_post.ok")
            case .failure: self?.log("signature.start_post.failed")
            }
        }
    }

    func postStartMessage(recordID: String, host: String,
                          completion: @escaping (Result<Void, Error>) -> Void) {
        guard HalleyHostPolicy.accepts(host),
              let endpoint = URL(string: "https://" + host + HalleyStartMessage.endpointPath) else {
            completion(.failure(localError("Destinazione della registrazione non autorizzata.")))
            return
        }
        let boundary = "HalleyMac-" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let body = HalleyStartMessage(recordID: recordID).body(boundary: boundary)
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        request.httpBody = body
        session.dataTask(with: request) { data, response, error in
            DispatchQueue.main.async {
                if let error = error { completion(.failure(error)); return }
                guard let r = response as? HTTPURLResponse else {
                    completion(.failure(self.localError("Risposta HTTP mancante.")))
                    return
                }
                guard r.url?.scheme == "https", r.url?.host == host,
                      r.url?.path == HalleyStartMessage.endpointPath else {
                    completion(.failure(self.localError("La richiesta è stata reindirizzata.")))
                    return
                }
                guard r.statusCode == 200 else {
                    completion(.failure(self.localError("HTTP \(r.statusCode) dalla registrazione iniziale.")))
                    return
                }
                guard let data = data, data.count <= 1024, HalleyStartMessage.acknowledges(data) else {
                    completion(.failure(self.localError("Il server non ha risposto OK alla registrazione iniziale.")))
                    return
                }
                completion(.success(()))
            }
        }.resume()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        // Le POST del plugin non possono essere inoltrate ad altri endpoint.
        if task.originalRequest?.httpMethod == "POST" {
            completionHandler(nil)
            return
        }
        guard let url = request.url, url.scheme == "https",
              HalleyHostPolicy.accepts(url.host ?? ""),
              url.host == task.originalRequest?.url?.host, url.port == nil else {
            completionHandler(nil)
            return
        }
        completionHandler(request)
    }

    func download(_ url: URL, limit: Int, completion: @escaping (Result<Data, Error>) -> Void) {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.cachePolicy = .reloadIgnoringLocalCacheData
        // Limite controllato durante la ricezione: si interrompe appena superato.
        HalleyLimitedDownload.start(request, in: session, limit: limit) { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let data): completion(.success(data))
                case .failure(HalleyLimitedDownload.Failure.httpStatus):
                    completion(.failure(self.localError("Il server non ha restituito HTTP 200.")))
                case .failure(HalleyLimitedDownload.Failure.tooLarge):
                    completion(.failure(self.localError("Il documento supera il limite previsto.")))
                case .failure(HalleyLimitedDownload.Failure.unexpectedHost):
                    completion(.failure(self.localError("Reindirizzamento verso host non autorizzato.")))
                case .failure(let error): completion(.failure(error))
                }
            }
        }
    }
}
