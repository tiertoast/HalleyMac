import Foundation
import XCTest
@testable import HalleyMacCore

// Build 34: all'avvio della firma HalleyMac manda a Halley lo stesso messaggio
// del flusso Word, così la pagina non dichiara «HPlugin_2 non risponde» dopo
// ~20 s. Qui si verifica la richiesta, senza rete.
final class SignatureStartMessageTests: XCTestCase {
    let host = "comuneprova.halleyas.com"

    func instructions(arg1: String) -> String {
        "nrec=3442&funz=firma&arg1=https://\(host)/halley//ht1/amb/\(arg1)" +
        "&arg2=firma_digitale.exe 4 \"bit4ipki.dll\" \"0\" \"C:\\h\\tmp\\\(arg1)\" \"12345678\" \"c:\\h\\tmp\" \"\" \"\" \"c:\\h\\tmp\\outfirma.txt\"" +
        "&arg3=4.4.1.0&arg4=1.0.50&arg5=/ht1/amb/FTPC000002.&arg6=&arg7=0&arg8=0" +
        "&arg9=https://\(host)/halley//u/ghx/FIRMANEW/zip32.zip&argx=https://\(host)/halley//u/ghx/FIRMANEW/zip64.zip" +
        "\nnrec=3443&funz=fdele&arg1=c:\\h\\log_script.txt&arg2=0&arg3=0&arg4=0&arg5=0"
    }

    private func fields(_ request: URLRequest, boundary: String) -> [String: String] {
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        var out: [String: String] = [:]
        for part in text.components(separatedBy: "--\(boundary)") {
            guard let range = part.range(of: "name=\""), let end = part[range.upperBound...].firstIndex(of: "\""),
                  let value = part.components(separatedBy: "\r\n\r\n").dropFirst().first else { continue }
            out[String(part[range.upperBound..<end])] = value.replacingOccurrences(of: "\r\n", with: "")
        }
        return out
    }

    func testSingleSignatureRequest() throws {
        let input = try HalleyLocalSignatureInput.parse(instructions(arg1: "FTPC000002.pdf"), host: host)
        let request = try XCTUnwrap(HalleyStartMessage(recordID: input.recordID).request(host: host, boundary: "B1"))
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.absoluteString, "https://\(host)/HH0:HHSHBROW.HBL")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "multipart/form-data; boundary=B1")
        XCTAssertEqual(fields(request, boundary: "B1"), ["nrec": "3442", "ver_plugin": "versione corretta"])
        // Mai il PIN né altri campi delle istruzioni.
        XCTAssertFalse(String(decoding: request.httpBody!, as: UTF8.self).contains("12345678"))
    }

    func testBatchSignatureRequest() throws {
        let input = try HalleyLocalSignatureBatchInput.parse(instructions(arg1: "HP2C000010.tmp"), host: host)
        let request = try XCTUnwrap(HalleyStartMessage(recordID: input.recordID).request(host: host, boundary: "B2"))
        XCTAssertEqual(fields(request, boundary: "B2")["nrec"], "3442")
    }

    func testRefusesForeignHostOrBadRecord() {
        XCTAssertNil(HalleyStartMessage(recordID: "3442").request(host: "evil.example", boundary: "B"))
        XCTAssertNil(HalleyStartMessage(recordID: "34a2").request(host: host, boundary: "B"))
        XCTAssertNil(HalleyStartMessage(recordID: "").request(host: host, boundary: "B"))
    }

    /// Una seconda richiesta durante il download dell'elenco trova la firma occupata;
    /// senza componente di firma Halley non viene avvisato.
    func testReservationAndComponentCheck() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let missing = root.appendingPathComponent("nessun-helper")
        let coordinator = HalleySignumLocalCoordinator(helperURL: missing, storageRoot: root,
            defaults: UserDefaults(suiteName: "HalleyMacTests." + UUID().uuidString)!, notifySuccess: {})
        XCTAssertFalse(coordinator.isBusy)
        XCTAssertFalse(coordinator.componentAvailable, "Helper assente: niente annuncio a Halley")
        XCTAssertTrue(coordinator.reserve())
        XCTAssertTrue(coordinator.isBusy)
        XCTAssertFalse(coordinator.reserve(), "Una sola firma alla volta")
        coordinator.releaseReservation()
        XCTAssertFalse(coordinator.isBusy)
    }
}
