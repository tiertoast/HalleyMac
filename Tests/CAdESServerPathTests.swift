import Foundation
import XCTest
@testable import HalleyMacCore
final class CAdESServerPathTests: XCTestCase {
    func testCAdESServerPath() throws {
        let host = "prova.halleyas.com"
        let inv = "halley://\(host)/HPlugin_2?tipofunz=esegui&fileistr=https://\(host)/halley/ht1/env/file.tmp&prot=https"
        func make(_ dst: String, arg8: String = "0") throws -> HalleyCAdESReturnContext {
            let msg = "nrec=42&funz=firma&arg1=https://\(host)/halley//ht1/env/Documento.pdf&arg5=\(dst)&arg8=\(arg8)"
            return try HalleyCAdESReturnContext.resolve(instructions:msg,invocation:inv,signedFilename:"DocumentoHalley.pdf.p7m")
        }
        let normal = try make("/ht1/env/document.x")
        XCTAssert(normal.destination == "/ht1/env/DocumentoHalley.pdf.p7m")
        // Real diagnostic: absolute path without /ht1 root, env in middle, other extension.
        let alternate = try make("/server/share/env/outbox/filename.xyz")
        XCTAssert(alternate.destination == "/server/share/env/outbox/DocumentoHalley.pdf.p7m")
        let altPlain = try make("/server/share/env/outbox/filename.xyz",arg8:"1")
        XCTAssert(altPlain.destination == alternate.destination)
        for hostile in [
            "/server/share/other/outbox/filename.xyz",
            "/server/share/env/env/filename.xyz",
            "/server/share/env/../other/filename.xyz",
            "/server/share/env/outbox/filename%252Fxyz",
            "/server/share/env/outbox/filename?x=1",
            "relative/env/outbox/filename.xyz",
            "//server/share/env/outbox/filename.xyz",
            "/server/share/env/outbox/filename\\xyz",
            "/server/share/env/outbox/filename:xyz",
            "/server/share/env/outbox/filename.xyz#fragment"
        ] {
            do {
                _ = try make(hostile)
                fatalError("Destinazione non consentita accettata")
            } catch is HalleyCAdESReturnContext.Failure {}
        }
        print("PASS: server arg5 alternate root, env isolation, invalid paths, arg8 modes; no network")
    }
}
