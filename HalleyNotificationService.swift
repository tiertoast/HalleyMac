import Foundation
import UserNotifications

/// Gestisce esclusivamente le notifiche di conferma della ricezione HTTP.
/// Nessun nome di file, indirizzo o identificativo amministrativo nei messaggi.
final class HalleyNotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = HalleyNotificationService()

    private let center = UNUserNotificationCenter.current()

    private override init() {
        super.init()
    }

    func start() {
        center.delegate = self
        requestPermissionIfNeeded()
    }

    func requestPermissionIfNeeded() {
        guard HalleySettings.uploadNotificationsEnabled else { return }
        center.getNotificationSettings { [weak self] settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            self?.center.requestAuthorization(options: [.alert]) { _, _ in
                // Le preferenze di sistema prevalgono sulla scelta interna all'app.
            }
        }
    }

    func notifyAcknowledgedUpload() {
        guard HalleySettings.uploadNotificationsEnabled else { return }
        center.getNotificationSettings { [weak self] settings in
            guard settings.authorizationStatus == .authorized ||
                  settings.authorizationStatus == .provisional else { return }

            let content = UNMutableNotificationContent()
            content.title = "HalleyMac"
            content.body = "Il server Halley ha confermato la ricezione del documento."
            // Nessuna opzione .sound e nessun contenuto sensibile.
            let request = UNNotificationRequest(
                identifier: "it.local.halleymac.upload.\(UUID().uuidString)",
                content: content,
                trigger: nil
            )
            self?.center.add(request) { _ in }
        }
    }

    // Consente il banner anche se la finestra/menu di HalleyMac è attiva.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler:
                                @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler(HalleySettings.uploadNotificationsEnabled ? [.banner] : [])
    }
}
