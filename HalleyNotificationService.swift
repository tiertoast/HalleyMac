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
        // Non chiedere permessi all'avvio: il primo invio confermato
        // o la riattivazione da Impostazioni costituiscono il momento opportuno.
        center.delegate = self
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
            guard let self = self else { return }
            switch settings.authorizationStatus {
            case .authorized, .provisional:
                self.postAcknowledgment()
            case .notDetermined:
                self.center.requestAuthorization(options: [.alert]) { [weak self] granted, _ in
                    guard granted, HalleySettings.uploadNotificationsEnabled else { return }
                    self?.postAcknowledgment()
                }
            default:
                break // Autorizzazione negata: rispettare le preferenze macOS.
            }
        }
    }

    private func postAcknowledgment() {
        guard HalleySettings.uploadNotificationsEnabled else { return }
        let content = UNMutableNotificationContent()
            content.title = "HalleyMac"
            content.body = "Il server Halley ha confermato la ricezione del documento."
            // Nessuna opzione .sound e nessun contenuto sensibile.
            let request = UNNotificationRequest(
                identifier: "it.local.halleymac.upload.\(UUID().uuidString)",
                content: content,
                trigger: nil
            )
        center.add(request) { _ in }
    }

    // Consente il banner anche se la finestra/menu di HalleyMac è attiva.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler:
                                @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler(HalleySettings.uploadNotificationsEnabled ? [.banner] : [])
    }
}
