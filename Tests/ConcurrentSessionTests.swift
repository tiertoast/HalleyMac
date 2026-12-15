import Foundation
import XCTest
@testable import HalleyMacCore

final class ConcurrentSessionTests: XCTestCase {
    func testConcurrentSession() throws {
        func invocation(_ host: String, _ seed: String) -> HalleyInvocation {
            HalleyInvocation(host: host, instructionsURL:
                URL(string: "https://\(host)/halley//ht1/prova/\(seed).tmp")!)
        }
        func instruction(_ host: String, _ record: String) -> HalleyInstruction {
            HalleyInstruction(host: host, recordID: record,
                documentURL: URL(string: "https://\(host)/halley//ht1/prova/file\(record).rtf")!,
                destinationPath: "/ht1/prova/dest\(record).rtf")
        }
        func local(_ name: String) -> URL {
            URL(fileURLWithPath: "/tmp/Sessione-\(name)/DocumentoHalley.RTF")
        }
        func reject(_ expected: HalleySessionRegistryError, _ body: () throws -> Void) {
            do { try body(); fatalError("Operazione insicura accettata: \(expected)") }
            catch let error as HalleySessionRegistryError { XCTAssert(error == expected) }
            catch { fatalError("Errore inatteso: \(error)") }
        }

        let hostA = "comunealpha.halleyas.com", hostB = "comunebeta.halleyas.com"
        var registry = HalleySessionRegistry()
        let canceled = try registry.admit(invocation(hostA, "cancel-before-post"))
        try registry.cancelUnregistered(canceled)
        reject(.unknownSession) { try registry.cancelUnregistered(canceled) }
        XCTAssert(registry.isEmpty)
        let first = try registry.admit(invocation(hostA, "one"))
        reject(.duplicateInvocation) { _ = try registry.admit(invocation(hostA, "one")) }
        let second = try registry.admit(invocation(hostB, "two"))
        let third = try registry.admit(invocation(hostA, "three"))
        XCTAssert(registry.activeCount == 3)
        reject(.capacityReached) { _ = try registry.admit(invocation(hostB, "four")) }
        XCTAssert(registry.sessionsInAdmissionOrder.map(\.id) == [first, second, third])
        reject(.unknownSession) { try registry.bind(instruction(hostA, "41"), to: UUID()) }
        reject(.mismatchedHost) { try registry.bind(instruction(hostB, "41"), to: first) }
        reject(.invalidTransition) { try registry.beginEditing(first, localDocumentURL: local("first")) }

        try registry.bind(instruction(hostA, "41"), to: first)
        reject(.invalidTransition) { try registry.cancelUnregistered(first) }
        try registry.bind(instruction(hostB, "41"), to: second) // stesso nrec, ente diverso
        reject(.duplicateOperation) { try registry.bind(instruction(hostA, "41"), to: third) }
        try registry.bind(instruction(hostA, "42"), to: third)
        reject(.invalidTransition) { try registry.bind(instruction(hostA, "43"), to: first) }
        try registry.beginEditing(first, localDocumentURL: local("first"))
        try registry.beginEditing(second, localDocumentURL: local("second"))
        reject(.duplicateLocalDocument) { try registry.beginEditing(third, localDocumentURL: local("first")) }
        try registry.beginEditing(third, localDocumentURL: local("third"))
        XCTAssert(registry.sessionsInAdmissionOrder.allSatisfy { $0.phase == .editing })
        reject(.invalidTransition) { try registry.acknowledge(first) } // nessun POST

        try registry.beginUpload(second) // chiusura non in ordine di apertura
        reject(.invalidTransition) { try registry.beginUpload(second) } // no doppio POST
        try registry.markUncertain(second)
        reject(.invalidTransition) { try registry.beginUpload(second) } // no retry automatico
        reject(.invalidTransition) { try registry.acknowledge(second) } // no ACK per esito incerto
        reject(.capacityReached) { _ = try registry.admit(invocation(hostB, "four")) }
        try registry.beginUpload(third)
        try registry.acknowledge(third) // terzo completato prima del primo
        XCTAssert(registry.activeCount == 2)
        XCTAssert(registry.session(id: third) == nil)
        let fourth = try registry.admit(invocation(hostB, "four"))
        XCTAssert(registry.sessionsInAdmissionOrder.map(\.id) == [first, second, fourth])
        try registry.markNeedsAttention(fourth)
        reject(.invalidTransition) { try registry.beginUpload(fourth) }
        try registry.releaseAfterManualReview(fourth)
        try registry.releaseAfterManualReview(second)
        try registry.beginUpload(first)
        try registry.acknowledge(first)
        XCTAssert(registry.isEmpty)

        // Recupero manuale: consentito dopo monitoraggio fallito e chiusura
        // confermata dall'utente, mai dopo un invio senza ACK.
        var recovery = HalleySessionRegistry()
        let reviewed = try recovery.admit(invocation(hostA, "recover"))
        try recovery.bind(instruction(hostA, "88"), to: reviewed)
        try recovery.beginEditing(reviewed, localDocumentURL: local("reviewed"))
        try recovery.markNeedsAttention(reviewed)
        try recovery.beginManualUpload(reviewed)
        reject(.invalidTransition) { try recovery.beginManualUpload(reviewed) }
        try recovery.markUncertain(reviewed)
        reject(.invalidTransition) { try recovery.beginManualUpload(reviewed) }
        try recovery.releaseAfterManualReview(reviewed)
        XCTAssert(recovery.isEmpty)


        // Regressione: -1700 e -1712 sono temporanei SOLO per un numero limitato
        // di tentativi. Un errore di monitoraggio non autorizza mai la POST.
        XCTAssert(WordMonitorRetryPolicy.shouldRetry(code: -1700, consecutiveFailures: 1))
        XCTAssert(WordMonitorRetryPolicy.shouldRetry(code: -1700, consecutiveFailures: 4))
        XCTAssert(!WordMonitorRetryPolicy.shouldRetry(code: -1700, consecutiveFailures: 5))
        XCTAssert(WordMonitorRetryPolicy.shouldRetry(code: -1712, consecutiveFailures: 1))
        XCTAssert(!WordMonitorRetryPolicy.shouldRetry(code: -1712, consecutiveFailures: 5))
        XCTAssert(!WordMonitorRetryPolicy.shouldRetry(code: -1743, consecutiveFailures: 1))
        XCTAssert(!WordMonitorRetryPolicy.shouldRetry(code: -1728, consecutiveFailures: 1))
        XCTAssert(!WordMonitorRetryPolicy.shouldRetry(code: -1700, consecutiveFailures: 0))

        print("OK: 0.6.0 session registry (capacity, multi-host isolation, duplicates, transitions, manual recovery, uncertainty, out-of-order uploads)")
    }
}
