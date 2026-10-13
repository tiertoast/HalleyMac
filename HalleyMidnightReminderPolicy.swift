import Foundation

// Avviso informativo, mai una richiesta di rete o un'autorizzazione al POST.
// Il calendario usa il fuso orario LOCALE: 23:50 fino alle 23:59 incluse.
enum HalleyMidnightReminderPolicy {
    static func dayIdentifier(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d",
                      parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func isReminderWindow(_ date: Date, calendar: Calendar = .current) -> Bool {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return parts.hour == 23 && (parts.minute ?? 0) >= 50
    }

    static func shouldNotify(at date: Date, calendar: Calendar = .current,
                             enabled: Bool, hasWordDocumentAwaitingUpload: Bool,
                             lastNotificationDay: String?) -> Bool {
        enabled && hasWordDocumentAwaitingUpload &&
        isReminderWindow(date, calendar: calendar) &&
        lastNotificationDay != dayIdentifier(for: date, calendar: calendar)
    }

    // Le sessioni in preparazione, gia' in POST o con esito incerto NON
    // sono documenti Word ancora in modifica e da inviare.
    // È necessario aver effettivamente avviato il monitor del documento Word.
    static func hasWordDocumentAwaitingUpload(_ registry: HalleySessionRegistry,
                                               wordMonitorIDs: Set<UUID>) -> Bool {
        registry.sessionsInAdmissionOrder.contains {
            $0.phase == .editing && $0.localDocumentURL != nil &&
            wordMonitorIDs.contains($0.id)
        }
    }
}
