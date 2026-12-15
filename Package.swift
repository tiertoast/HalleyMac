// swift-tools-version: 5.9
// Solo per i test: l'app si compila con build.sh (swiftc), non con SwiftPM.
//   swift test            → tutte le suite offline (nessuna rete, token o Portachiavi reale)
//   bash scripts/test_all.sh  → lo stesso, più i controlli di coerenza con build.sh
import PackageDescription
import Foundation

// Tutti i sorgenti dell'app alla radice, tranne l'entry point (main.swift) e
// lo strumento icone, più il protocollo condiviso con l'helper di firma.
// Un nuovo file .swift alla radice entra nei test senza toccare questo manifest.
let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let appOnly: Set<String> = ["main.swift", "IconFactory.swift", "Package.swift"]
let appSources = ((try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? [])
    .filter { $0.hasSuffix(".swift") && !appOnly.contains($0) }
    .sorted() + ["Tools/SignumBridge/Core/BridgeSessionProtocol.swift"]

// Tutto il resto del repository (script, documenti, Tests, helper) va escluso
// esplicitamente, altrimenti SwiftPM lo segnala come file non gestiti.
func excluded(in folder: String) -> [String] {
    let path = folder.isEmpty ? root.path : root.appendingPathComponent(folder).path
    let names = ((try? FileManager.default.contentsOfDirectory(atPath: path)) ?? []).filter { !$0.hasPrefix(".") }
    return names.flatMap { name -> [String] in
        let relative = folder.isEmpty ? name : folder + "/" + name
        if appSources.contains(relative) { return [] }
        if appSources.contains(where: { $0.hasPrefix(relative + "/") }) { return excluded(in: relative) }
        return [relative]
    }
}

let package = Package(
    name: "HalleyMac",
    platforms: [.macOS(.v12)],  // come LSMinimumSystemVersion dell'app
    targets: [
        .target(
            name: "HalleyMacCore",
            path: ".",
            exclude: excluded(in: ""),
            sources: appSources,
            swiftSettings: [
                // Come la build quotidiana: tutte le parti sperimentali compilate e testate.
                .define("HALLEYMAC_SIGNUM_LOCAL_TEST"),
                .define("HALLEYMAC_CADES_RETURN_EXPERIMENTAL"),
            ]),
        .testTarget(
            name: "HalleyMacTests",
            dependencies: ["HalleyMacCore"],
            path: "Tests",
            exclude: ["test_saz_analysis.py"]),
    ]
)
