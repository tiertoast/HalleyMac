import Foundation

@main struct SessionStatusTests {
    static func main() throws {
        let host = "enteprova.halleyas.com"
        func invocation(_ name: String) -> HalleyInvocation {
            HalleyInvocation(host: host,
                instructionsURL: URL(string: "https://\(host)/halley//ht1/test/\(name).tmp")!)
        }
        func instruction(_ number: String) -> HalleyInstruction {
            HalleyInstruction(host: host, recordID: number,
                documentURL: URL(string: "https://\(host)/halley//ht1/test/\(number).rtf")!,
                destinationPath: "/ht1/test/\(number).rtf")
        }
        func summary(_ registry: HalleySessionRegistry,
                     recovered: Int = 0) -> HalleySessionStatusSummary {
            HalleySessionStatusSummary(sessions: registry.sessionsInAdmissionOrder,
                                       recoveredUploads: recovered)
        }
        var registry = HalleySessionRegistry()
        assert(summary(registry).lines == ["Stato: Pronto"])

        let first = try registry.admit(invocation("first"))
        try registry.bind(instruction("100"), to: first)
        try registry.beginEditing(first,
            localDocumentURL: URL(fileURLWithPath: "/tmp/halley-test-first.rtf"))
        assert(summary(registry).lines == ["In modifica: 1 documento"])

        let second = try registry.admit(invocation("second"))
        try registry.bind(instruction("101"), to: second)
        try registry.beginEditing(second,
            localDocumentURL: URL(fileURLWithPath: "/tmp/halley-test-second.rtf"))
        assert(summary(registry).lines == ["In modifica: 2 documenti"])
        try registry.beginUpload(second)
        assert(summary(registry).lines == [
            "In modifica: 1 documento",
            "Invio in corso: 1 documento"
        ])
        try registry.markUncertain(second)
        let mixed = summary(registry)
        assert(mixed.editing == 1 && mixed.needsReview == 1)
        assert(mixed.lines == [
            "In modifica: 1 documento",
            "Da verificare: 1 documento"
        ])
        assert(registry.activeCount == 2) // lo slot rimane occupato

        let third = try registry.admit(invocation("third"))
        assert(summary(registry).lines == [
            "In modifica: 1 documento",
            "Da verificare: 1 documento",
            "In apertura: 1 documento"
        ])
        try registry.markNeedsAttention(third)
        assert(summary(registry).lines == [
            "In modifica: 1 documento",
            "Da verificare: 2 documenti"
        ])
        assert(summary(registry, recovered: 1).lines.last == "Recupero in corso: 1 documento")

        try registry.releaseAfterManualReview(second)
        assert(summary(registry).lines == [
            "In modifica: 1 documento",
            "Da verificare: 1 documento"
        ])
        try registry.releaseAfterManualReview(third)
        assert(summary(registry).lines == ["In modifica: 1 documento"])
        print("OK: menu distinguishes editing, review, uploading, opening and recovered operations.")
    }
}
