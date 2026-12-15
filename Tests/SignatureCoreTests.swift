import Foundation
import XCTest
@testable import HalleyMacCore

final class SignatureCoreTests: XCTestCase {
    func testSignatureCore() throws {
        let host = "comuneprova.halleyas.com"
        let source = "https://\(host)/halley//ht1/amb1/input.pdf"
        let zip = "https://\(host)/halley//ht1/amb1/driver.zip"
        let aux = "https://\(host)/halley//ht1/amb1/aux"
        let opaque = "VALORE-RISERVATO-DA-NON-MOSTRARE"
        let instruction = "nrec=1234&funz=firma&arg1=\(source)&arg2=\(opaque)&arg3=7&arg4=1&arg5=codice&arg6=&arg7=0&arg8=1&arg9=\(zip)&argx=\(aux)&funz=fdele&arg1=C:%5Ctemp%5Coutfirma.txt&arg2=0&arg3=0&arg4=0&arg5=99"
        let batch = try HalleySignatureInstructionBatch.parse(instruction, host: host)
        XCTAssert(batch.recordID == "1234")
        XCTAssert(batch.pdfURL.pathExtension == "pdf")
        // Solo la firma locale ignora gli URL ausiliari. Il PDF resta validato.
        let extraHost = "https://untrusted.example/unused.zip"
        let localInstruction = instruction.replacingOccurrences(of: zip, with: extraHost)
        let localBatch = try HalleySignatureInstructionBatch.parse(
            localInstruction, host: host, validateUnusedAuxiliaryURLs: false)
        XCTAssert(localBatch.pdfURL == batch.pdfURL)
        do {
            _ = try HalleySignatureInstructionBatch.parse(localInstruction, host: host)
            fatalError("Controllo completo ausiliari non applicato")
        } catch HalleySignatureError.unsafeRemoteURL { }
        let hostileSource = localInstruction.replacingOccurrences(of: source, with: "https://untrusted.example/input.pdf")
        do {
            _ = try HalleySignatureInstructionBatch.parse(
                hostileSource, host: host, validateUnusedAuxiliaryURLs: false)
            fatalError("PDF esterno accettato nel test locale")
        } catch HalleySignatureError.unsafeRemoteURL { }
        XCTAssert(batch.commands.map(\.function) == ["firma", "fdele"])
        XCTAssert(batch.signatureCommand.argument("arg2") == opaque)
        XCTAssert(batch.cleanupCommand?.argument("arg1")?.hasSuffix("outfirma.txt") == true)
        XCTAssert(batch.signatureCommand.argumentNames == ["arg1", "arg2", "arg3", "arg4", "arg5", "arg6", "arg7", "arg8", "arg9", "argx"])
        XCTAssert(!batch.debugDescription.contains(opaque))
        XCTAssert(!String(describing: batch.signatureCommand).contains(opaque))
        for tampered in [
            instruction.replacingOccurrences(of: host, with: "evil.example"),
            instruction.replacingOccurrences(of: "nrec=1234", with: "nrec=123%0A4"),
            instruction.replacingOccurrences(of: "nrec=1234", with: "nrec=1234&nrec=9"),
            instruction.replacingOccurrences(of: "funz=firma", with: "funz=shell"),
            instruction.replacingOccurrences(of: "&arg3=7", with: "&arg1=dup"),
            instruction.replacingOccurrences(of: "input.pdf", with: "../../input.pdf"),
            instruction.replacingOccurrences(of: "&funz=fdele", with: "&funz=blobu"),
            instruction + "&funz=fdele",
            instruction.replacingOccurrences(of: "&arg9=\(zip)", with: "&arg9=http://\(host)/x.zip")
        ] {
            do { _ = try HalleySignatureInstructionBatch.parse(tampered, host: host); fatalError("Istruzioni alterate accettate") }
            catch { }
        }
        let cms = Data([0x30, 0x82, 0x01, 0x02, 0x00, 0xFF, 0x80]) // DER fittizio: NON una firma vera
        let draft = HalleyCAdESUploadDraft(recordID: "1234", index: 1,
                                          destination: "/ht1/amb1/OUT.p7m",
                                          filename: "FIRMA-1.p7m", signedDocument: cms)
        let bytes = try draft.multipartBody(boundary: "BoundaryTEST123")
        let text = String(decoding: bytes, as: UTF8.self)
        XCTAssert(text.contains("name=\"nrec\""))
        XCTAssert(text.contains("name=\"file-1\""))
        XCTAssert(text.contains("name=\"destinazione-1\""))
        XCTAssert(bytes.range(of: cms) != nil)
        // Ogni caso è etichettato: su macOS un fallimento deve identificare
        // immediatamente il dato rifiutato, senza mostrare informazioni private.
        let unsafeDrafts: [(label: String, draft: HalleyCAdESUploadDraft)] = [
            ("indice negativo", HalleyCAdESUploadDraft(recordID: "1234", index: -1,
                destination: "x", filename: "F.p7m", signedDocument: cms)),
            ("CRLF nella destinazione", HalleyCAdESUploadDraft(recordID: "1234", index: 1,
                destination: "x\r\nInjected: yes", filename: "F.p7m", signedDocument: cms)),
            ("CR isolato", HalleyCAdESUploadDraft(recordID: "1234", index: 1,
                destination: "x\rInjected", filename: "F.p7m", signedDocument: cms)),
            ("LF isolato", HalleyCAdESUploadDraft(recordID: "1234", index: 1,
                destination: "x\nInjected", filename: "F.p7m", signedDocument: cms)),
            ("NUL nella destinazione", HalleyCAdESUploadDraft(recordID: "1234", index: 1,
                destination: "x\0Injected", filename: "F.p7m", signedDocument: cms)),
            ("controllo C1", HalleyCAdESUploadDraft(recordID: "1234", index: 1,
                destination: "x\u{0085}Injected", filename: "F.p7m", signedDocument: cms)),
            ("nome file con directory", HalleyCAdESUploadDraft(recordID: "1234", index: 1,
                destination: "x", filename: "../F.p7m", signedDocument: cms)),
            ("allegato non DER", HalleyCAdESUploadDraft(recordID: "1234", index: 1,
                destination: "x", filename: "F.p7m", signedDocument: Data([0x50, 0x4B])))
        ]
        for item in unsafeDrafts {
            do {
                _ = try item.draft.multipartBody(boundary: "BoundaryTEST123")
                fatalError("Upload alterato accettato: \(item.label)")
            } catch is HalleySignatureError {
                // Rigetto atteso. Non mascherare eventuali altri errori.
            }
        }
        var tracker = HalleySignatureDeliveryTracker()
        do { try tracker.attemptUpload(); fatalError("Invio prematuro accettato") } catch { }
        try tracker.startSigning()
        try tracker.signed()
        try tracker.attemptUpload()
        try tracker.observeHTTP(status: 200)
        XCTAssert(tracker.state == .httpAcceptedUnverified)
        try tracker.observePortalVerification(success: true)
        XCTAssert(tracker.state == .confirmedByPortal)
        do { try tracker.attemptUpload(); fatalError("Invio duplicato accettato") } catch { }
        var uncertain = HalleySignatureDeliveryTracker()
        try uncertain.startSigning()
        try uncertain.signed()
        try uncertain.attemptUpload()
        try uncertain.transportFailure()
        XCTAssert(uncertain.state == .uncertain)
        do { try uncertain.attemptUpload(); fatalError("Retry automatico accettato") } catch { }
        print("OK: firma/fdele, tenant, segreti, multipart CAdES, stati e nessun retry: test offline superati.")
    }
}
