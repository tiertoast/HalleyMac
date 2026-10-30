import AppKit
import CryptoKit
import Foundation

// No URL is opened. Default handler changes are verified against exact paths.
let args = Array(CommandLine.arguments.dropFirst())
guard args.count >= 2 else { fatalError("Usage: capture|activate|restore|verify state.json [target.app|target|previous]") }
let action = args[0], stateURL = URL(fileURLWithPath: args[1])
let scheme = "halley", probe = URL(string: "halley://")!
func current() throws -> URL {
    guard let url = NSWorkspace.shared.urlForApplication(toOpen: probe) else { throw CocoaError(.fileNoSuchFile) }
    return url.standardizedFileURL
}
func inventory(_ app: URL) throws -> [String: String] {
    guard FileManager.default.fileExists(atPath: app.appendingPathComponent("Contents/MacOS/HalleyMac").path) else { throw CocoaError(.fileNoSuchFile) }
    var result: [String: String] = [:]
    guard let items = FileManager.default.enumerator(at: app, includingPropertiesForKeys: [.isRegularFileKey]) else { throw CocoaError(.fileReadUnknown) }
    for case let file as URL in items where try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true {
        result[String(file.path.dropFirst(app.path.count + 1))] = SHA256.hash(data: try Data(contentsOf: file)).map { String(format: "%02x", $0) }.joined()
    }
    return result
}
func write(_ object: [String: Any], to url: URL) throws {
    try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .prettyPrinted]).write(to: url, options: .withoutOverwriting)
    try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
}
do {
    if action == "capture" {
        guard args.count == 3 else { throw CocoaError(.fileReadUnknown) }
        let previous = try current(), target = URL(fileURLWithPath: args[2]).standardizedFileURL
        guard previous.path == "/Applications/HalleyMac.app", target.path == "/Applications/HalleyMac-0.8-OpenSC.app", previous != target else {
            throw CocoaError(.fileReadUnknown)
        }
        try write(["previous": previous.path, "target": target.path, "previousFiles": inventory(previous),
                   "capturedAt": ISO8601DateFormatter().string(from: Date())], to: stateURL)
        print("Captured previous handler: \(previous.path)")
    } else {
        let state = try JSONSerialization.jsonObject(with: Data(contentsOf: stateURL)) as! [String: Any]
        let previous = URL(fileURLWithPath: state["previous"] as! String), target = URL(fileURLWithPath: state["target"] as! String)
        guard try inventory(previous) == state["previousFiles"] as? [String: String] else { throw CocoaError(.fileReadCorruptFile) }
        if action == "activate" || action == "restore" {
            let chosen = action == "activate" ? target : previous
            if action == "activate" {
                let info = try PropertyListSerialization.propertyList(from: Data(contentsOf: chosen.appendingPathComponent("Contents/Info.plist")), format: nil) as! [String: Any]
                guard info["CFBundleIdentifier"] as? String == "it.local.halleymac.signum08",
                      info["HalleyHardwareLocalOnly"] as? Bool == true,
                      info["HalleyCloudRequestsEnabled"] as? Bool == false else { throw CocoaError(.fileReadCorruptFile) }
            }
            var completed = false, failure: Error?
            NSWorkspace.shared.setDefaultApplication(at: chosen, toOpenURLsWithScheme: scheme) { error in failure = error; completed = true }
            let deadline = Date().addingTimeInterval(30)
            while !completed && Date() < deadline { RunLoop.current.run(until: Date().addingTimeInterval(0.05)) }
            guard completed else { throw CocoaError(.executableLoad) }
            if let failure { throw failure }
            guard try current() == chosen else { throw CocoaError(.fileReadUnknown) }
            try write(["action": action, "resolved": current().path, "previousFilesUnchanged": true,
                       "timestamp": ISO8601DateFormatter().string(from: Date())],
                      to: stateURL.deletingLastPathComponent().appendingPathComponent("protocol-" + action + "-" + UUID().uuidString + ".json"))
            print("Verified halley:// -> \(chosen.path)")
        } else if action == "verify" {
            let expected = args.count == 3 && args[2] == "previous" ? previous : target
            guard try current() == expected else { throw CocoaError(.fileReadUnknown) }
            print("Verified halley:// -> \(expected.path); previous app unchanged")
        } else { throw CocoaError(.fileReadUnknown) }
    }
} catch {
    fputs("Protocol switch failed: \(error.localizedDescription)\n", stderr)
    exit(1)
}
