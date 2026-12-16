import Foundation
import CryptoKit
import XCTest
@testable import HalleyMacCore

final class CAdESStorageTests: XCTestCase {
    private let fm = FileManager.default
    private let day: TimeInterval = 86_400

    private func temp() throws -> URL {
        let url = fm.temporaryDirectory.appendingPathComponent("cades-storage-" + UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    /// Crea una cartella firma; restituisce id, cartella e digest del .p7m.
    private func make(_ root: URL, coSign: Bool = false, signed: Bool = true,
                      age: TimeInterval = 0) throws -> (UUID, URL, String) {
        let id = UUID(); let folder = root.appendingPathComponent(id.uuidString, isDirectory: true)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let p7m = Data([0x30] + Array("firma-sintetica-\(id)".utf8))
        if coSign {
            let original = folder.appendingPathComponent("Originale", isDirectory: true)
            try fm.createDirectory(at: original, withIntermediateDirectories: true)
            try Data([0x30, 1, 2]).write(to: original.appendingPathComponent("Delibera.pdf.p7m"))
            if signed { try p7m.write(to: folder.appendingPathComponent("Delibera.pdf.p7m")) }
        } else {
            try Data("%PDF-1.7".utf8).write(to: folder.appendingPathComponent("Determina.pdf"))
            if signed { try p7m.write(to: folder.appendingPathComponent("Determina.pdf.p7m")) }
        }
        try fm.setAttributes([.creationDate: Date().addingTimeInterval(-age)], ofItemAtPath: folder.path)
        return (id, folder, SHA256.hash(data: p7m).map { String(format: "%02x", $0) }.joined())
    }

    private func record(_ id: UUID, digest: String, phase: HalleyCAdESUploadPhase, ageDays: Double, receipt: Bool = false) -> HalleyCAdESUploadRecord {
        let created = Date().addingTimeInterval(-ageDays * day)
        var r = HalleyCAdESUploadRecord(sessionID: id, host: "test.halleyas.com", recordID: "42",
                                        signedSHA256: digest, signedBytes: 40, createdAt: created)!
        if phase != .signedLocally { try! r.markAttempted(at: created) }
        if phase == .httpAcceptedUnverified { try! r.observeHTTP(status: 200, trustedEndpoint: true, confirmed: receipt) }
        if phase == .uncertain { try! r.transportFailedOrTimedOut() }
        XCTAssertEqual(r.phase, phase)
        return r
    }

    func testEntriesListPDFAndCoSignNewestFirst() throws {
        let root = try temp()
        let (pdfID, _, _) = try make(root, age: 3 * day)
        let (coID, _, _) = try make(root, coSign: true, age: day)
        let (pendingID, _, _) = try make(root, signed: false)
        try fm.createDirectory(at: root.appendingPathComponent("non-uuid"), withIntermediateDirectories: true)
        let entries = HalleyCAdESStorage.entries(root: root)
        XCTAssertEqual(entries.map(\.id), [pendingID, coID, pdfID])
        XCTAssertEqual(entries[1].displayName, "Delibera.pdf.p7m")
        XCTAssert(entries[1].isCoSign && entries[1].signed?.lastPathComponent == "Delibera.pdf.p7m")
        XCTAssert(!entries[2].isCoSign && entries[2].signed?.lastPathComponent == "Determina.pdf.p7m")
        XCTAssertNil(entries[0].signed)
    }

    func testCleanupRemovesOnlyConfirmedOldOrAbandoned() throws {
        let root = try temp()
        var records: [UUID: HalleyCAdESUploadRecord] = [:]
        // Eliminabili: inviata con risposta 10 giorni fa (PDF e cofirma), mai completata vecchia.
        let (oldSent, _, d1) = try make(root, age: 10 * day); records[oldSent] = record(oldSent, digest: d1, phase: .httpAcceptedUnverified, ageDays: 10)
        let (oldCo, _, d2) = try make(root, coSign: true, age: 10 * day); records[oldCo] = record(oldCo, digest: d2, phase: .httpAcceptedUnverified, ageDays: 10)
        let (abandoned, _, _) = try make(root, signed: false, age: 10 * day)
        // Da conservare.
        let (recent, _, d3) = try make(root, age: day); records[recent] = record(recent, digest: d3, phase: .httpAcceptedUnverified, ageDays: 1)
        let (uncertain, _, d4) = try make(root, age: 10 * day); records[uncertain] = record(uncertain, digest: d4, phase: .uncertain, ageDays: 10)
        let (attempted, _, d5) = try make(root, age: 10 * day); records[attempted] = record(attempted, digest: d5, phase: .attempted, ageDays: 10)
        let (notSent, _, d6) = try make(root, age: 10 * day); records[notSent] = record(notSent, digest: d6, phase: .signedLocally, ageDays: 10)
        let (changed, changedFolder, d7) = try make(root, age: 10 * day); records[changed] = record(changed, digest: d7, phase: .httpAcceptedUnverified, ageDays: 10)
        try Data([0x30, 9, 9]).write(to: changedFolder.appendingPathComponent("Determina.pdf.p7m"))
        let (extra, extraFolder, d8) = try make(root, age: 10 * day); records[extra] = record(extra, digest: d8, phase: .httpAcceptedUnverified, ageDays: 10)
        try Data("nota".utf8).write(to: extraFolder.appendingPathComponent("nota.txt"))
        let (signedNoRecord, _, _) = try make(root, age: 10 * day)
        let (unreadable, _, d9) = try make(root, age: 10 * day); records[unreadable] = record(unreadable, digest: d9, phase: .httpAcceptedUnverified, ageDays: 10)
        let (recentAbandoned, _, _) = try make(root, signed: false, age: day)
        // Ricevuta «ok» di Halley: stesse regole di una risposta HTTP.
        let (oldOk, _, d10) = try make(root, age: 10 * day); records[oldOk] = record(oldOk, digest: d10, phase: .httpAcceptedUnverified, ageDays: 10, receipt: true)
        let (recentOk, _, d11) = try make(root, age: day); records[recentOk] = record(recentOk, digest: d11, phase: .httpAcceptedUnverified, ageDays: 1, receipt: true)

        let result = HalleyCAdESStorage.cleanup(root: root, olderThanDays: 7, record: { id in
            if id == unreadable { throw NSError(domain: "keychain", code: 1) }
            return records[id]
        })
        let left = Set(HalleyCAdESStorage.entries(root: root).map(\.id))
        XCTAssertEqual(result.removed, 4); XCTAssertEqual(result.failed, 0)
        XCTAssertEqual(left, [recent, uncertain, attempted, notSent, changed, extra, signedNoRecord, unreadable, recentAbandoned, recentOk])
        XCTAssert(!left.contains(oldSent) && !left.contains(oldCo) && !left.contains(abandoned) && !left.contains(oldOk))
        // "Mai": nessuna eliminazione.
        XCTAssertEqual(HalleyCAdESStorage.cleanup(root: root, olderThanDays: 0, record: { records[$0] }).removed, 0)
    }

    func testLegacyFolderMigrationKeepsUUIDFolders() throws {
        let support = try temp()
        let legacy = support.appendingPathComponent("HalleyMac/Firme-CAdES-Test", isDirectory: true)
        try fm.createDirectory(at: legacy, withIntermediateDirectories: true)
        let (a, _, _) = try make(legacy)
        XCTAssertEqual(HalleyCAdESStorage.migrateLegacyFolder(support: support), 1)
        let root = HalleyCAdESStorage.root(support: support)!
        XCTAssertEqual(root.lastPathComponent, "Firme-CAdES")
        XCTAssertEqual(HalleyCAdESStorage.entries(root: root).map(\.id), [a])
        XCTAssert(!fm.fileExists(atPath: legacy.path))
        // Entrambe presenti: unisce le cartelle UUID e rimuove quella vecchia se vuota.
        try fm.createDirectory(at: legacy, withIntermediateDirectories: true)
        let (b, _, _) = try make(legacy)
        XCTAssertEqual(HalleyCAdESStorage.migrateLegacyFolder(support: support), 1)
        XCTAssertEqual(Set(HalleyCAdESStorage.entries(root: root).map(\.id)), [a, b])
        XCTAssert(!fm.fileExists(atPath: legacy.path))
        XCTAssertEqual(HalleyCAdESStorage.migrateLegacyFolder(support: support), 0)
    }
}

final class CAdESOutcomeLabelTests: XCTestCase {
    func testOutcomeLabels() throws {
        let folder = URL(fileURLWithPath: "/tmp/x")
        let pending = HalleyCAdESStorage.Entry(id: UUID(), folder: folder, original: folder.appendingPathComponent("a.pdf"),
                                               signed: nil, isCoSign: false, createdAt: Date())
        let signed = HalleyCAdESStorage.Entry(id: pending.id, folder: folder, original: pending.original,
                                              signed: folder.appendingPathComponent("a.pdf.p7m"), isCoSign: false, createdAt: Date())
        var r = HalleyCAdESUploadRecord(sessionID: pending.id, host: "test.halleyas.com", recordID: "7",
                                        signedSHA256: String(repeating: "a", count: 64), signedBytes: 40)!
        XCTAssertEqual(HalleyCAdESStorage.outcomeLabel(pending, record: nil), "Firma non completata")
        XCTAssertEqual(HalleyCAdESStorage.outcomeLabel(signed, record: nil), "Firmato, non inviato a Halley")
        XCTAssertEqual(HalleyCAdESStorage.outcomeLabel(signed, record: nil, readable: false), "Esito dell'invio non disponibile")
        try r.markAttempted()
        XCTAssertEqual(HalleyCAdESStorage.outcomeLabel(signed, record: r), "Invio incerto: verifica in Halley")
        try r.observeHTTP(status: 200, trustedEndpoint: true)
        XCTAssertEqual(HalleyCAdESStorage.outcomeLabel(signed, record: r), "Inviato a Halley (risposta ricevuta)")
        var ok = HalleyCAdESUploadRecord(sessionID: pending.id, host: "test.halleyas.com", recordID: "7",
                                         signedSHA256: String(repeating: "a", count: 64), signedBytes: 40)!
        try ok.markAttempted()
        try ok.observeHTTP(status: 200, trustedEndpoint: true, confirmed: true)
        XCTAssertEqual(ok.phase, .httpAcceptedUnverified); XCTAssertTrue(ok.isConfirmedByHalley)
        XCTAssertEqual(HalleyCAdESStorage.outcomeLabel(signed, record: ok), "Ricevuto da Halley")
        XCTAssertFalse(ok.canStartNewUpload, "Una ricevuta non sblocca un nuovo invio")
    }

    /// La Build 34 deve poter leggere i record della 35: stessa fase, campo in più ignorato.
    func testReceiptRecordReadableByBuild34() throws {
        struct Build34Record: Decodable {
            enum Phase: String, Decodable { case signedLocally, attempted, httpAcceptedUnverified, uncertain }
            let schemaVersion: Int; let phase: Phase; let attemptedAt: Date?
        }
        var r = HalleyCAdESUploadRecord(sessionID: UUID(), host: "test.halleyas.com", recordID: "7",
                                        signedSHA256: String(repeating: "a", count: 64), signedBytes: 40)!
        try r.markAttempted()
        try r.observeHTTP(status: 200, trustedEndpoint: true, confirmed: true)
        let data = try JSONEncoder().encode(r)
        let old = try JSONDecoder().decode(Build34Record.self, from: data)
        XCTAssertEqual(old.phase, .httpAcceptedUnverified)
        // E un record della 34 (senza il campo) si legge nella 35 come non confermato.
        var plain = r
        let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let stripped = try JSONSerialization.data(withJSONObject: json.filter { $0.key != "receiptConfirmed" })
        plain = try JSONDecoder().decode(HalleyCAdESUploadRecord.self, from: stripped)
        XCTAssertTrue(plain.isValid); XCTAssertFalse(plain.isConfirmedByHalley)
    }
}
