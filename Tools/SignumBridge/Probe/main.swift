import Foundation
import SignumCore
import HalleySignumBridgeCore

// Read-only hardware diagnostics. No login/signing/PIN input and no mutation.
let args = Array(CommandLine.arguments.dropFirst())
guard args.count == 1, args[0].hasPrefix("/") else { exit(1) }
let reportURL = URL(fileURLWithPath: args[0])
let executable = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
    .deletingLastPathComponent().appendingPathComponent("SignumPKCS11Worker")
let client = IsolatedPKCS11Client(executable: executable)
let observations = MiddlewareDiscovery(client: client).discover(registry: [BridgeEngine.providerDefinition], timeout: 30)
var rows: [[String: Any]] = []
for provider in observations {
    var tokens: [[String: Any]] = []
    for (index, item) in provider.tokens.enumerated() {
        var token: [String: Any] = ["index": index, "slot": item.token.slot, "reader": item.token.reader,
            "model": item.token.model, "certificateState": item.certificateState.rawValue]
        token["certificates"] = item.certificates.map { row -> [String: Any] in
            let a = CertificateEligibility.evaluate(certificateDER: row.der)
            return ["sha256": a.certificateSHA256, "status": a.status.rawValue, "reasons": a.reasons,
                    "rsaBits": a.publicKeyBits, "digitalSignature": a.digitalSignature, "contentCommitment": a.contentCommitment]
        }
        if let inspection = provider.inspection {
            let context = PINManagementContext(provider: inspection.canonicalPath, inspection: inspection,
                automatic: true, token: item.token, discoveryID: UUID())
            do {
                let status = try PINManagementCoordinator.readStatus(context: context)
                token["pinStatus"] = ["initialized": status.userPINInitialized, "countLow": status.userPINCountLow,
                    "finalTry": status.userPINFinalTry, "locked": status.userPINLocked, "mustChange": status.userPINMustChange,
                    "limitsConsistent": status.limitsConsistent, "minimumBytes": status.minimumBytes.map { $0 as Any } ?? NSNull(),
                    "maximumBytes": status.maximumBytes.map { $0 as Any } ?? NSNull(), "moduleVersion": status.moduleVersion ?? "unknown"]
            } catch { token["pinStatusReadFailed"] = true }
        }
        tokens.append(token)
    }
    rows.append(["provider": provider.candidatePath, "status": provider.status.rawValue,
                 "version": provider.version ?? "unknown", "tokens": tokens])
}
do {
    let object: [String: Any] = ["timestamp": ISO8601DateFormatter().string(from: Date()), "observations": rows,
        "loginAttempts": 0, "signatures": 0, "pinMutations": 0]
    let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
    try data.write(to: reportURL, options: .withoutOverwriting)
    try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: reportURL.path)
    let count = observations.reduce(0) { $0 + $1.tokens.count }
    let certificates = observations.flatMap(\.tokens).reduce(0) { $0 + $1.certificates.count }
    print("OpenSC: \(count) dispositivi, \(certificates) certificati pubblici; nessuna autenticazione.")
} catch { exit(1) }
