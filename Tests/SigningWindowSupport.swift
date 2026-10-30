// Offline UI harness must inject its notifier; never request real notifications.
final class HalleyNotificationService {
    static let shared = HalleyNotificationService()
    func notifyAcknowledgedUpload(cades: Bool = false) { preconditionFailure("Uninjected notification in offline test") }
}
