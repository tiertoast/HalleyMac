import Foundation
import XCTest
@testable import HalleyMacCore

final class CoreTests: XCTestCase {
    func testCore() throws {
        let valid = "halley://comunealpha.halleyas.com/HPlugin_2?tipofunz=esegui&fileistr=https://comunealpha.halleyas.com/halley//ht1/ambiente1/HP2B123456.tmp"
        let inv = try HalleyInvocation.parse(valid)
        XCTAssert(inv.host == "comunealpha.halleyas.com")
        // La firma integrata usa tipofunz=all_exec; il bridge Word usa esegui.
        let signatureInvocation = valid.replacingOccurrences(of: "tipofunz=esegui", with: "tipofunz=all_exec")
        let signed = try HalleyInvocation.parse(signatureInvocation)
        XCTAssert(signed.host == inv.host)
        XCTAssert(signed.instructionsURL == inv.instructionsURL)
        for unsupported in ["all_exec_extra", "lanciaexe", "ALL_EXEC", ""] {
            let bad = valid.replacingOccurrences(of: "tipofunz=esegui", with: "tipofunz=\(unsupported)")
            do {
                _ = try HalleyInvocation.parse(bad)
                fatalError("tipofunz inatteso accettato")
            } catch HalleyParseError.unsupportedCommand { }
        }
        let raw = "nrec=697&funz=blobu&arg1=https://comunealpha.halleyas.com/halley//ht1/ambiente1/HP2B654321.RTF&arg2=/ht1/ambiente1/DOCB123456.RTF&arg3=0&arg4=0&arg5="
        let cmd = try HalleyInstruction.parse(raw, host: inv.host)
        XCTAssert(cmd.recordID == "697")
        XCTAssert(cmd.documentURL.pathExtension.lowercased() == "rtf")
        XCTAssert(cmd.destinationPath == "/ht1/ambiente1/DOCB123456.RTF")

        // Variante multi-ente: nessuna lista fissa di Comuni.
        let anotherHost = "comuneprova.halleyas.com"
        let otherLink = valid.replacingOccurrences(of: "comunealpha.halleyas.com", with: anotherHost)
        let otherInstruction = raw
            .replacingOccurrences(of: "comunealpha.halleyas.com", with: anotherHost)
            .replacingOccurrences(of: "/ambiente1/", with: "/prova23/")
        let otherInv = try HalleyInvocation.parse(otherLink.replacingOccurrences(of: "/ambiente1/", with: "/prova23/"))
        XCTAssert(otherInv.host == anotherHost)
        let otherDoc = try HalleyInstruction.parse(otherInstruction, host: otherInv.host)
        XCTAssert(otherDoc.host == anotherHost)
        XCTAssert(otherDoc.destinationPath == "/ht1/prova23/DOCB123456.RTF")
        for hostileHost in ["halleyas.com", "halleyas.com.evil.example",
                            "comune.halleyas.com.evil.example",
                            "x.comune.halleyas.com", "-bad.halleyas.com"] {
            XCTAssert(!HalleyHostPolicy.accepts(hostileHost))
        }
        XCTAssert(HalleyHostPolicy.accepts(anotherHost))
        for tampered in [
            otherInstruction.replacingOccurrences(of: "arg2=/ht1/prova23/", with: "arg2=/ht1/diverso/"),
            otherInstruction.replacingOccurrences(of: "arg1=https://comuneprova.halleyas.com",
                                                  with: "arg1=https://altro.halleyas.com")
        ] {
            var rejected = false
            do { _ = try HalleyInstruction.parse(tampered, host: otherInv.host) }
            catch { rejected = true }
            XCTAssert(rejected)
        }

        for bad in [
            valid.replacingOccurrences(of: "comunealpha.halleyas.com/HPlugin_2", with: "evil.example/HPlugin_2"),
            valid.replacingOccurrences(of: "tipofunz=esegui", with: "tipofunz=lanciaexe"),
            valid + "&fileistr=https://evil.example/x.tmp"
        ] {
            do { _ = try HalleyInvocation.parse(bad); fatalError("Accettato URL non consentito") }
            catch { }
        }
        for bad in [
            raw.replacingOccurrences(of: "funz=blobu", with: "funz=lanciaexe"),
            raw.replacingOccurrences(of: "/ht1/ambiente1/DOCB123456.RTF", with: "/ht1/ambiente1/../../X.RTF")
        ] {
            do { _ = try HalleyInstruction.parse(bad, host: inv.host); fatalError("Accettata istruzione non consentita") }
            catch { }
        }
        for bad in [
            raw.replacingOccurrences(of: "nrec=697", with: "nrec=abc"),
            raw.replacingOccurrences(of: "nrec=697", with: "nrec=697%0D%0A"),
            raw.replacingOccurrences(of: "nrec=697&", with: ""),
            raw.replacingOccurrences(of: "nrec=697", with: "nrec=12345678901234567")
        ] {
            do { _ = try HalleyInstruction.parse(bad, host: inv.host); fatalError("Accettato nrec non valido") }
            catch { }
        }
        let body = HalleyStartMessage(recordID: cmd.recordID).body(boundary: "TestBoundary42")
        let bodyText = String(data: body, encoding: .utf8)!
        XCTAssert(bodyText == "--TestBoundary42\r\n" +
               "Content-Disposition: form-data; name=\"nrec\"\r\n\r\n697\r\n" +
               "--TestBoundary42\r\n" +
               "Content-Disposition: form-data; name=\"ver_plugin\"\r\n\r\nversione corretta\r\n" +
               "--TestBoundary42--\r\n")
        XCTAssert(HalleyStartMessage.acknowledges(Data("OK\r\n".utf8)))
        XCTAssert(!HalleyStartMessage.acknowledges(Data("KO\r\n".utf8)))
        XCTAssert(!HalleyStartMessage.acknowledges(Data("<html>OK</html>".utf8)))

        let editedRTF = Data("{\\rtf1\\ansi Documento di test!}\r\n".utf8)
        let upload = try HalleyUploadMessage(recordID: cmd.recordID).body(
            boundary: "TestUploadBoundary", filename: "hbfA001155.RTF", contents: editedRTF)
        let prefix = "--TestUploadBoundary\r\n" +
                     "Content-Disposition: form-data; name=\"nrec\"\r\n\r\n697\r\n" +
                     "--TestUploadBoundary\r\n" +
                     "Content-Disposition: form-data; name=\"file\"; filename=\"hbfA001155.RTF\"\r\n" +
                     "Content-Type: application/rtf\r\n\r\n"
        XCTAssert(upload.starts(with: Data(prefix.utf8)))
        XCTAssert(upload.suffix(Data("\r\n--TestUploadBoundary--\r\n".utf8).count) ==
               Data("\r\n--TestUploadBoundary--\r\n".utf8))
        XCTAssert(upload.range(of: editedRTF) != nil)
        for (filename, rtf) in [("../file.RTF", editedRTF), ("evil\".RTF", editedRTF),
                                ("file.docx", editedRTF), ("file.RTF", Data("<html></html>".utf8))] {
            do {
                _ = try HalleyUploadMessage(recordID: cmd.recordID)
                    .body(boundary: "TestUploadBoundary", filename: filename, contents: rtf)
                fatalError("Upload non valido accettato")
            } catch { }
        }
        // Chiusura non confermata prima di aver osservato l'apertura del file giusto.
        var tracker = DocumentCloseTracker()
        let first = Data("{\\rtf1 first}".utf8)
        let saved = Data("{\\rtf1 saved}".utf8)
        XCTAssert(!tracker.observeClosedFile(contents: first))
        tracker.observeOpen()
        XCTAssert(!tracker.observeClosedFile(contents: first))
        tracker.observeOpen() // Documento riaperto: deve annullare la chiusura provvisoria.
        XCTAssert(!tracker.observeClosedFile(contents: first))
        XCTAssert(!tracker.observeClosedFile(contents: saved)) // File ancora in modifica.
        XCTAssert(tracker.observeClosedFile(contents: saved)) // Seconda osservazione stabile.
        tracker.observeOpen() // Dopo riapertura la stabilità va riconfermata.
        XCTAssert(!tracker.observeClosedFile(contents: saved))
        XCTAssert(tracker.observeClosedFile(contents: saved))
        // Regressione: Word aperto e richiuso senza alcuna modifica. Il monitor
        // deve segnalare la chiusura stabile anche quando l'RTF è identico.
        var noChanges = DocumentCloseTracker()
        XCTAssert(!noChanges.observeClosedFile(contents: first)) // non visto aperto
        noChanges.observeOpen()
        XCTAssert(!noChanges.observeClosedFile(contents: first)) // prima lettura
        XCTAssert(noChanges.observeClosedFile(contents: first))  // seconda lettura identica
        // Dopo la riapertura deve nuovamente attendere due letture.
        noChanges.observeOpen()
        XCTAssert(!noChanges.observeClosedFile(contents: first))
        XCTAssert(noChanges.observeClosedFile(contents: first))
        // Test isolati su una cartella temporanea: mai toccare dati reali.
        let fm = FileManager.default
        let testRoot = fm.temporaryDirectory.appendingPathComponent("HalleyCacheTest-\(UUID().uuidString)",
                                                                   isDirectory: true)
        try fm.createDirectory(at: testRoot, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: testRoot) }
        let store = HalleyDocumentStore(root: testRoot)

        func mockSession(_ store: HalleyDocumentStore, state: HalleyDocumentState?) throws -> URL {
            let folder = testRoot.appendingPathComponent("Sessione-\(UUID().uuidString)", isDirectory: true)
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            let doc = folder.appendingPathComponent("DocumentoHalley.RTF")
            if state != nil { try store.registerSession(folder: folder) }
            try Data("{\\rtf1\\ansi Test di conservazione}".utf8).write(to: doc)
            if state == .acknowledged { try store.markAcknowledged(documentURL: doc, uploadedContents: try Data(contentsOf: doc)) }
            if state == .uncertain { try store.markUncertain(documentURL: doc) }
            return doc
        }

        let acknowledged = try mockSession(store, state: .acknowledged)
        let pending = try mockSession(store, state: .pending)
        let uncertain = try mockSession(store, state: .uncertain)
        let legacy = try mockSession(store, state: nil) // Versione precedente senza manifest.
        let modifiedAfterUpload = try mockSession(store, state: .acknowledged)
        try fm.setAttributes([.modificationDate: Date().addingTimeInterval(120)],
                             ofItemAtPath: modifiedAfterUpload.path)
        let withChangedContent = try mockSession(store, state: .acknowledged)
        try Data("{\\rtf1\\ansi MODIFICATO dopo l'invio}".utf8).write(to: withChangedContent)
        let withExtraFile = try mockSession(store, state: .acknowledged)
        try Data("copia personale".utf8).write(
            to: withExtraFile.deletingLastPathComponent().appendingPathComponent("Conserva.txt"))

        let reloaded = HalleyDocumentStore(root: testRoot)
        XCTAssert(reloaded.statistics().total == 7) // Lo stato è persistente dopo il riavvio.
        XCTAssert(reloaded.statistics().acknowledged == 4)
        XCTAssert(reloaded.cleanup(olderThanDays: 7).removed == 0)
        let clean = reloaded.cleanup(olderThanDays: 0) // Simula conferma manuale.
        XCTAssert(clean.removed == 1)
        XCTAssert(!fm.fileExists(atPath: acknowledged.path))
        XCTAssert(fm.fileExists(atPath: pending.path))
        XCTAssert(fm.fileExists(atPath: uncertain.path))
        XCTAssert(fm.fileExists(atPath: legacy.path))
        XCTAssert(fm.fileExists(atPath: modifiedAfterUpload.path))
        XCTAssert(fm.fileExists(atPath: withChangedContent.path))
        XCTAssert(fm.fileExists(atPath: withExtraFile.path))
        XCTAssert(reloaded.statistics().total == 6)

        // Dopo riavvio la cache recupera i soli documenti senza ricevuta.
        // Il FileManager può rappresentare la stessa cartella temporanea
        // tramite /var o /private/var: confrontiamo sempre gli URL normalizzati
        // (come già verificato nel set iniziale), non la loro forma testuale.
        func sameDocument(_ first: URL, _ second: URL) -> Bool {
            first.standardizedFileURL == second.standardizedFileURL
        }
        let recovered = reloaded.recoverableDocuments()
        let expected = Set([pending, uncertain, legacy].map { $0.standardizedFileURL })
        XCTAssert(Set(recovered.map { $0.documentURL.standardizedFileURL }) == expected)
        XCTAssert(recovered.count == 3)
        XCTAssert(recovered.contains {
            sameDocument($0.documentURL, pending) && $0.state == .pending
        })
        XCTAssert(recovered.contains {
            sameDocument($0.documentURL, uncertain) && $0.state == .uncertain
        })
        XCTAssert(recovered.contains {
            sameDocument($0.documentURL, legacy) && $0.state == .unclassified
        })
        let excludedID = UUID(uuidString: String(
            pending.deletingLastPathComponent().lastPathComponent.dropFirst("Sessione-".count)))!
        XCTAssert(!reloaded.recoverableDocuments(excluding: [excludedID]).contains {
            sameDocument($0.documentURL, pending)
        })
        // Un file RTF simbolico non deve essere proposto come copia recuperabile.
        let linkFolder = testRoot.appendingPathComponent("Sessione-\(UUID().uuidString)",
                                                         isDirectory: true)
        try fm.createDirectory(at: linkFolder, withIntermediateDirectories: true)
        try reloaded.registerSession(folder: linkFolder)
        let linkFile = linkFolder.appendingPathComponent(HalleyDocumentStore.documentFilename)
        try fm.createSymbolicLink(at: linkFile, withDestinationURL: pending)
        XCTAssert(!reloaded.recoverableDocuments().contains { sameDocument($0.documentURL, linkFile) })

        // Recupero originale consentito solo se l'RTF e' pendente, l'UUID
        // corrisponde e nel Portachiavi non risulta nessuna POST precedente.
        let readyCopy = recovered.first { sameDocument($0.documentURL, pending) }!
        let uncertainCopy = recovered.first { sameDocument($0.documentURL, uncertain) }!
        let legacyCopy = recovered.first { sameDocument($0.documentURL, legacy) }!
        let readyOperation = HalleyProtectedOperation(
            id: readyCopy.id, host: "comunealpha.halleyas.com", recordID: "697")!
        XCTAssert(readyCopy.allowsExplicitResume(with: readyOperation))
        XCTAssert(!readyCopy.allowsExplicitResume(with: readyOperation.asAttempted()))
        XCTAssert(!readyCopy.allowsExplicitResume(with: nil))
        XCTAssert(!uncertainCopy.allowsExplicitResume(with: HalleyProtectedOperation(
            id: uncertainCopy.id, host: "comunealpha.halleyas.com", recordID: "697")))
        XCTAssert(!legacyCopy.allowsExplicitResume(with: HalleyProtectedOperation(
            id: legacyCopy.id, host: "comunealpha.halleyas.com", recordID: "697")))
        XCTAssert(!readyCopy.allowsExplicitResume(with: HalleyProtectedOperation(
            id: UUID(), host: "comunealpha.halleyas.com", recordID: "697")))
        XCTAssert(HalleyProtectedOperation(
            id: readyCopy.id, host: "example.com", recordID: "697") == nil)
        XCTAssert(HalleyProtectedOperation(
            id: readyCopy.id, host: "comunealpha.halleyas.com", recordID: "697X") == nil)

        // Un invio incerto, se esaminato dall'utente, puo' sparire dagli
        // avvisi senza perdere la copia e SENZA diventare acknowledged.
        let beforeReview = reloaded.statistics()
        try reloaded.markReviewed(documentURL: uncertain)
        XCTAssert(fm.fileExists(atPath: uncertain.path))
        XCTAssert(!reloaded.recoverableDocuments().contains {
            sameDocument($0.documentURL, uncertain)
        })
        XCTAssert(reloaded.reviewedDocuments().contains {
            sameDocument($0.documentURL, uncertain) && $0.state == .uncertain
        })
        let afterRestart = HalleyDocumentStore(root: testRoot)
        XCTAssert(afterRestart.reviewedDocuments().contains {
            sameDocument($0.documentURL, uncertain)
        })
        XCTAssert(afterRestart.statistics().acknowledged == beforeReview.acknowledged)
        XCTAssert(afterRestart.statistics().protected == beforeReview.protected)
        XCTAssert(afterRestart.cleanup(olderThanDays: 0).removed == 0)
        XCTAssert(fm.fileExists(atPath: uncertain.path))
        // Ripristina l'avviso senza inviare file o cambiare il manifest.
        try afterRestart.restoreReview(documentURL: uncertain)
        XCTAssert(afterRestart.recoverableDocuments().contains {
            sameDocument($0.documentURL, uncertain) && $0.state == .uncertain
        })
        XCTAssert(!afterRestart.reviewedDocuments().contains {
            sameDocument($0.documentURL, uncertain)
        })

        // Il marker locale non cambia il Portachiavi e non toglie la
        // possibilità di completare in futuro una copia PENDING preparata.
        try afterRestart.markReviewed(documentURL: pending)
        XCTAssert(afterRestart.reviewedDocuments().contains {
            sameDocument($0.documentURL, pending)
        })
        try afterRestart.restoreReview(documentURL: pending)
        let restoredPending = afterRestart.recoverableDocuments().first {
            sameDocument($0.documentURL, pending)
        }!
        XCTAssert(restoredPending.allowsExplicitResume(with: readyOperation))

        // Marker non valido o alterato: fallimento prudente, l'avviso ritorna.
        let uncertainMarker = uncertain.deletingLastPathComponent()
            .appendingPathComponent(HalleyDocumentStore.reviewedFilename)
        try Data("marker non valido".utf8).write(to: uncertainMarker)
        XCTAssert(afterRestart.recoverableDocuments().contains {
            sameDocument($0.documentURL, uncertain)
        })
        XCTAssert(!afterRestart.reviewedDocuments().contains {
            sameDocument($0.documentURL, uncertain)
        })

        // Anche una copia legacy, senza manifest, puo' essere archiviata.
        try afterRestart.markReviewed(documentURL: legacy)
        XCTAssert(afterRestart.reviewedDocuments().contains {
            sameDocument($0.documentURL, legacy) && $0.state == .unclassified
        })
        // Se l'RTF viene modificato DOPO l'archiviazione, l'avviso ritorna:
        // un marker creato per una copia vecchia non puo' nascondere la nuova.
        try Data("{\\rtf1\\ansi COPIA RIELABORATA}".utf8).write(to: legacy)
        XCTAssert(afterRestart.recoverableDocuments().contains {
            sameDocument($0.documentURL, legacy)
        })
        XCTAssert(!afterRestart.reviewedDocuments().contains {
            sameDocument($0.documentURL, legacy)
        })
        // Un RTF simbolico non si puo' archiviare per errore.
        do {
            try afterRestart.markReviewed(documentURL: linkFile)
            fatalError("Archiviazione di un link simbolico accettata")
        } catch { }

        // Simulazione isolata della rimozione TOTALE della cartella nel
        // Cestino, seguita dalla ricreazione: nessuna vecchia voce deve
        // sopravvivere nel catalogo, neppure tra le copie archiviate.
        // Si opera esclusivamente dentro testRoot creato da questa suite.
        try fm.removeItem(at: testRoot)
        try fm.createDirectory(at: testRoot, withIntermediateDirectories: true)
        let afterTrash = HalleyDocumentStore(root: testRoot)
        XCTAssert(afterTrash.statistics().total == 0)
        XCTAssert(afterTrash.recoverableDocuments().isEmpty)
        XCTAssert(afterTrash.reviewedDocuments().isEmpty)
        print("OK: parsing, multipart, risposta server, monitor, chiusura; archivio reversibile e pulizia completa della cache verificati.")
    }
}
