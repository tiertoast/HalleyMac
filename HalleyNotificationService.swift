import Foundation
import UserNotifications

/// Gestisce le conferme HTTP e l'avviso locale delle 23:50.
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

    func requestPermissionForMidnightReminderIfNeeded() {
        guard HalleySettings.midnightReminderEnabled else { return }
        center.getNotificationSettings { [weak self] settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            self?.center.requestAuthorization(options: [.alert]) { _, _ in
                // Rispettare le preferenze macOS e non forzare notifiche.
            }
        }
    }

    // Il chiamante controlla che esista una sessione Word ancora da inviare,
    // e persiste l'avviso una volta per giorno. Ricontrolliamo l'eleggibilità
    // appena prima di presentare il banner, dopo gli eventuali callback macOS.
    func notifyPendingWordAtMidnight(shouldStillNotify: @escaping () -> Bool) {
        guard HalleySettings.midnightReminderEnabled else { return }
        center.getNotificationSettings { [weak self] settings in
            guard let self = self else { return }
            switch settings.authorizationStatus {
            case .authorized, .provisional:
                self.postMidnightReminder(shouldStillNotify: shouldStillNotify)
            case .notDetermined:
                self.center.requestAuthorization(options: [.alert]) { [weak self] granted, _ in
                    guard granted else { return }
                    self?.postMidnightReminder(shouldStillNotify: shouldStillNotify)
                }
            default:
                break // Autorizzazione negata o limitata: niente popup intrusivi.
            }
        }
    }

    private func postMidnightReminder(shouldStillNotify: @escaping () -> Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self,
                  HalleySettings.midnightReminderEnabled,
                  shouldStillNotify() else { return }

            let content = UNMutableNotificationContent()
            content.title = "HalleyMac · Sessioni in scadenza"
            content.body = "Halley potrebbe chiudere le sessioni a mezzanotte. Salva e chiudi i documenti Word ancora in lavorazione per completare gli invii."
            // Solo informativa: niente suono e, soprattutto, nessuna POST.
            let request = UNNotificationRequest(
                identifier: "io.github.tiertoast.halleymac.midnight.\(UUID().uuidString)",
                content: content, trigger: nil
            )
            self.center.add(request) { _ in }
        }
    }

    func notifyAcknowledgedUpload(cades: Bool = false) {
        guard HalleySettings.uploadNotificationsEnabled else { return }
        center.getNotificationSettings { [weak self] settings in
            guard let self = self else { return }
            switch settings.authorizationStatus {
            case .authorized, .provisional:
                self.postAcknowledgment(cades: cades)
            case .notDetermined:
                self.center.requestAuthorization(options: [.alert]) { [weak self] granted, _ in
                    guard granted, HalleySettings.uploadNotificationsEnabled else { return }
                    self?.postAcknowledgment(cades: cades)
                }
            default:
                break // Autorizzazione negata: rispettare le preferenze macOS.
            }
        }
    }

    private func postAcknowledgment(cades: Bool) {
        guard HalleySettings.uploadNotificationsEnabled else { return }
        let content = UNMutableNotificationContent()
        content.title = "HalleyMac"
        // CAdES: HTTP 200 senza errori dichiarati, ma il formato della ricevuta
        // Halley non è noto: non affermare un'acquisizione verificata.
        content.body = cades ? "Documento firmato e inviato a Halley. Verifica l'acquisizione nel portale."
                             : "Il server Halley ha confermato la ricezione del documento."
        // Nessuna opzione .sound e nessun contenuto sensibile.
        let request = UNNotificationRequest(
            identifier: "io.github.tiertoast.halleymac.upload.\(UUID().uuidString)",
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
        let isMidnightReminder = notification.request.identifier.hasPrefix(
            "io.github.tiertoast.halleymac.midnight."
        )
        let enabled = isMidnightReminder
            ? HalleySettings.midnightReminderEnabled
            : HalleySettings.uploadNotificationsEnabled
        completionHandler(enabled ? [.banner] : [])
    }
}
