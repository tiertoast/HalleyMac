import Foundation
import XCTest
@testable import HalleyMacCore

final class MidnightReminderTests: XCTestCase {
    func testMidnightReminder() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        func date(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 10, day: day,
                                              hour: hour, minute: minute))!
        }
        let pre = date(13, 23, 49)
        let first = date(13, 23, 50)
        let last = date(13, 23, 59)
        let midnight = date(14, 0, 0)
        func eligible(_ date: Date, _ hasDocument: Bool = true,
                      _ enabled: Bool = true, _ sentDay: String? = nil) -> Bool {
            HalleyMidnightReminderPolicy.shouldNotify(
                at: date, calendar: calendar, enabled: enabled,
                hasWordDocumentAwaitingUpload: hasDocument,
                lastNotificationDay: sentDay)
        }
        XCTAssert(!eligible(pre))
        XCTAssert(eligible(first))
        XCTAssert(eligible(last))
        XCTAssert(!eligible(midnight))
        XCTAssert(!eligible(first, false))  // nessun Word in attesa
        XCTAssert(!eligible(first, true, false)) // disattivata in Impostazioni
        let day = HalleyMidnightReminderPolicy.dayIdentifier(for: first, calendar: calendar)
        XCTAssert(day == "2026-10-13")
        XCTAssert(!eligible(last, true, true, day)) // mai due avvisi al giorno
        XCTAssert(eligible(date(14, 23, 50), true, true, day)) // giorno successivo

        let host = "enteprova.halleyas.com"
        func invocation(_ name: String) -> HalleyInvocation {
            HalleyInvocation(host: host, instructionsURL:
                URL(string: "https://\(host)/halley//ht1/test/\(name).tmp")!)
        }
        func instruction(_ num: String) -> HalleyInstruction {
            HalleyInstruction(host: host, recordID: num,
                documentURL: URL(string: "https://\(host)/halley//ht1/test/\(num).rtf")!,
                destinationPath: "/ht1/test/\(num).rtf")
        }
        var registry = HalleySessionRegistry()
        let firstID = try registry.admit(invocation("first"))
        XCTAssert(!HalleyMidnightReminderPolicy.hasWordDocumentAwaitingUpload(
            registry, wordMonitorIDs: [firstID])) // preparing
        try registry.bind(instruction("100"), to: firstID)
        try registry.beginEditing(firstID, localDocumentURL:
            URL(fileURLWithPath: "/tmp/halley-100.rtf"))
        XCTAssert(!HalleyMidnightReminderPolicy.hasWordDocumentAwaitingUpload(
            registry, wordMonitorIDs: [])) // Word non ancora avviato
        XCTAssert(HalleyMidnightReminderPolicy.hasWordDocumentAwaitingUpload(
            registry, wordMonitorIDs: [firstID]))
        try registry.beginUpload(firstID)
        XCTAssert(!HalleyMidnightReminderPolicy.hasWordDocumentAwaitingUpload(
            registry, wordMonitorIDs: [firstID])) // la POST e' iniziata
        try registry.markUncertain(firstID)
        XCTAssert(!HalleyMidnightReminderPolicy.hasWordDocumentAwaitingUpload(
            registry, wordMonitorIDs: [firstID])) // non chiedere nuovo invio
        let secondID = try registry.admit(invocation("second"))
        try registry.bind(instruction("101"), to: secondID)
        try registry.beginEditing(secondID, localDocumentURL:
            URL(fileURLWithPath: "/tmp/halley-101.rtf"))
        try registry.markNeedsAttention(secondID)
        XCTAssert(!HalleyMidnightReminderPolicy.hasWordDocumentAwaitingUpload(
            registry, wordMonitorIDs: [secondID])) // errori di Word da trattare separatamente
        print("OK: midnight reminder only 23:50-23:59, once/day and only active Word edits not yet uploaded.")
    }
}
