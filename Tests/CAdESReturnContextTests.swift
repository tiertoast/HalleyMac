import Foundation
import XCTest
@testable import HalleyMacCore

final class CAdESReturnContextTests: XCTestCase {
    func testCAdESReturnContext() throws {
        let host = "test.halleyas.com"
        let invocation = "halley://\(host)/HPlugin_2?tipofunz=all_exec&fileistr=https://\(host)/halley/test.tmp&prot=https&ap=node1"
        let raw = "nrec=17&funz=firma&arg1=https://\(host)/halley//ht1/test/input.pdf&arg5=/ht1/test/original.pdf&arg8=1&funz=fdele&arg1=ignored&arg5=wrong"
        let context = try HalleyCAdESReturnContext.resolve(instructions: raw, invocation: invocation,
                                                         signedFilename: "DocumentoHalley.pdf.p7m")
        XCTAssert(context.destination == "/ht1/test/DocumentoHalley.pdf.p7m")
        XCTAssert(context.recordID == "17" && context.serverUsed == "node1")
        func rejects(_ text: String, _ uri: String = invocation, _ filename: String = "signed.pdf.p7m") -> Bool {
            do { _ = try HalleyCAdESReturnContext.resolve(instructions: text, invocation: uri,
                                                         signedFilename: filename); return false }
            catch { return true }
        }
        for mode in ["0", "10", "a0b"] {
            let test = raw.replacingOccurrences(of: "arg8=1", with: "arg8=\(mode)")
            let resolved = try HalleyCAdESReturnContext.resolve(
                instructions: test, invocation: invocation,
                signedFilename: "signed.pdf.p7m")
            XCTAssert(resolved.destination == "/ht1/test/signed.pdf.p7m")
        }
        XCTAssert(rejects(raw.replacingOccurrences(of: "arg8=1", with: "arg8=")))
        for path in ["code", "/ht1/other/file.pdf", "/ht1/test/../file.pdf", "/ht1/test/", "/ht1/test/%252e/file.pdf"] {
            XCTAssert(rejects(raw.replacingOccurrences(of: "/ht1/test/original.pdf", with: path)))
        }
        XCTAssert(rejects(raw.replacingOccurrences(of: "&arg8=1", with: "")))
        XCTAssert(rejects(raw.replacingOccurrences(of: "&arg8=1", with: "&arg8=1&arg8=2")))
        XCTAssert(rejects(raw, invocation.replacingOccurrences(of: "prot=https", with: "prot=http")))
        XCTAssert(rejects(raw, invocation.replacingOccurrences(of: "ap=node1", with: "ap=node1%3Bsession=secret")))
        XCTAssert(rejects(raw, invocation, "../signed.p7m"))
        let noAP = try HalleyCAdESReturnContext.resolve(instructions: raw,
            invocation: invocation.replacingOccurrences(of: "&ap=node1", with: ""), signedFilename: "atto è.pdf.p7m")
        XCTAssert(noAP.serverUsed == nil && noAP.destination == "/ht1/test/atto è.pdf.p7m")
        print("OK: mapping arg5/arg8, isolamento tenant, cookie ap, campi mancanti/duplicati e modalità non provate bloccati.")
    }
}
