import AppKit
import CoreServices

// Non apre URL e non avvia HalleyMac: configura/verifica soltanto LaunchServices.
let target = URL(fileURLWithPath: "/Applications/HalleyMac.app").standardizedFileURL
let probe = URL(string: "halley://")!
if CommandLine.arguments.contains("--set-default") {
    var completed = false
    var failed = false
    NSWorkspace.shared.setDefaultApplication(at: target, toOpenURLsWithScheme: "halley") { error in
        failed = error != nil
        completed = true
    }
    let deadline = Date().addingTimeInterval(30)
    while !completed && Date() < deadline {
        _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
    }
    guard completed && !failed else {
        fputs("ERRORE: associazione halley:// non completata.\n", stderr)
        exit(1)
    }
}
guard let resolved = NSWorkspace.shared.urlForApplication(toOpen: probe)?.standardizedFileURL,
      resolved == target else {
    fputs("ERRORE: halley:// non risolve /Applications/HalleyMac.app.\n", stderr)
    exit(1)
}
print("OK: halley:// -> /Applications/HalleyMac.app; nessun URL aperto.")
