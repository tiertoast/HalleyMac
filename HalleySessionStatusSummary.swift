import Foundation

// Stato della barra dei menu: ogni fase e' contata separatamente.
// Una sessione con POST dall'esito incerto NON diventa un documento in modifica.
// La capacità totale include tutti i record finché non vengono esaminati.
struct HalleySessionStatusSummary: Equatable {
    let editing: Int
    let needsReview: Int
    let uploading: Int
    let preparing: Int
    let recoveredUploads: Int

    init(sessions: [HalleyEditingSession], recoveredUploads: Int = 0) {
        editing = sessions.filter { $0.phase == .editing }.count
        needsReview = sessions.filter {
            $0.phase == .uncertain || $0.phase == .needsAttention
        }.count
        uploading = sessions.filter { $0.phase == .uploading }.count
        preparing = sessions.filter { $0.phase == .preparing }.count
        self.recoveredUploads = recoveredUploads
    }

    private static func count(_ n: Int, singular: String, plural: String) -> String {
        "\(n) \(n == 1 ? singular : plural)"
    }

    var lines: [String] {
        var lines: [String] = []
        if editing > 0 {
            lines.append("In modifica: " + Self.count(editing, singular: "documento", plural: "documenti"))
        }
        if needsReview > 0 {
            lines.append("Da verificare: " + Self.count(needsReview, singular: "documento", plural: "documenti"))
        }
        if uploading > 0 {
            lines.append("Invio in corso: " + Self.count(uploading, singular: "documento", plural: "documenti"))
        }
        if preparing > 0 {
            lines.append("In apertura: " + Self.count(preparing, singular: "documento", plural: "documenti"))
        }
        if recoveredUploads > 0 {
            lines.append("Recupero in corso: " + Self.count(recoveredUploads, singular: "documento", plural: "documenti"))
        }
        return lines.isEmpty ? ["Stato: Pronto"] : lines
    }
}
