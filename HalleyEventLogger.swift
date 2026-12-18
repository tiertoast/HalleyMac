import Foundation

/// Registro diagnostico con eventi privi di URL, nomi di documenti e credenziali.
final class HalleyEventLogger {
    let fileURL: URL

    private static let allowedEvents: Set<String> = [
        "cades.http_diagnostic.saved", "cades.http_diagnostic.failed",
        "app.started", "operation.begin", "operation.reviewed", "operation.notice_dismissed", "instructions.valid", "instructions.failed",
        "instructions.encoding_error", "instructions.invalid", "initial_post.sent",
        "initial_post.failed", "initial_post.ok", "rtf.failed", "rtf.invalid",
        "rtf.write_failed", "word.not_found", "word.open_failed", "word.opened",
        "upload.sent", "upload.ok", "upload.uncertain", "upload.local_invalid",
        "upload.failure_transport", "upload.failure_endpoint",
        "upload.failure_status", "upload.failure_ack",
        "auto.enabled", "auto.disabled", "upload.auto_started", "upload.manual_started",
        "cache.cleanup.completed", "cache.cleanup.failed", "cache.state_save_failed",
        "cades.cleanup.completed", "cades.cleanup.failed",
        "signature.local.accepted", "signature.local.state_saved", "signature.local.state_not_saved",
        "signature.local.stopped", "signature.local.invalid", "signature.local.shape_saved", "signature.local.batch_accepted", "signature.local.batch_list_failed", "signature.local.batch_context_rejected", "signature.start_post.sent", "update.available", "update.check_failed", "preferences.migrated", "signature.local.busy", "signature.return.rejected_by_server", "signature.return.context_rejected", "signature.return.blocked", "signature.return.record_already_sent", "signature.start_post.ok", "signature.start_post.failed",
        "word.monitor_started", "word.monitor_seen_open", "word.monitor_closed_stable",
        "word.monitor_transient_retry",
        "word.monitor_no_open", "word.monitor_permission_or_error",
        "word.monitor_invalid_rtf", "word.monitor_read_failed",
        "word.monitor_unchanged_autosend", "word.monitor_modified_autosend"
    ]

    static let fileName = "halleymac.log"
    static let legacyFileName = "halley-0.5.0.log"

    init() {
        let folder = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/HalleyMac", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        fileURL = folder.appendingPathComponent(Self.fileName)
        // Build 35: il registro si chiamava ancora come nella 0.5.0. Lo si rinomina
        // una volta, così chi aggiorna non perde la cronologia degli eventi.
        let legacy = folder.appendingPathComponent(Self.legacyFileName)
        if !FileManager.default.fileExists(atPath: fileURL.path),
           FileManager.default.fileExists(atPath: legacy.path) {
            try? FileManager.default.moveItem(at: legacy, to: fileURL)
        }
    }

    func createFileIfNeeded() {
        if !FileManager.default.fileExists(atPath: fileURL.path) {
            _ = FileManager.default.createFile(atPath: fileURL.path, contents: Data())
        }
    }

    func append(_ event: String) {
        let errorPrefix = "word.monitor_osascript_error_code."
        let suffix = String(event.dropFirst(errorPrefix.count))
        let isErrorCode = event.hasPrefix(errorPrefix) &&
            suffix.count <= 7 && Int(suffix) != nil
        guard Self.allowedEvents.contains(event) || isErrorCode else { return }

        let message = "\(ISO8601DateFormatter().string(from: Date())) \(event)\n"
        guard let data = message.data(using: .utf8) else { return }
        createFileIfNeeded()
        guard let file = FileHandle(forWritingAtPath: fileURL.path) else { return }
        file.seekToEndOfFile()
        file.write(data)
        file.closeFile()
    }
}
