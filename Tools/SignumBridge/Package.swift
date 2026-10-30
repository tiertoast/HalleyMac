// swift-tools-version: 5.9
import PackageDescription
import Foundation

let source = ProcessInfo.processInfo.environment["SIGNUM_SOURCE_DIR"] ??
    URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("../../../Signum-0.7-beta").standardizedFileURL.path
let package = Package(name: "HalleySignumBridge", platforms: [.macOS(.v13)],
    products: [.executable(name: "HalleySignumBridge", targets: ["HalleySignumBridge"]),
               .executable(name: "HalleySignumProbe", targets: ["HalleySignumProbe"])],
    dependencies: [.package(name: "Signum", path: source)],
    targets: [
        .target(name: "HalleySignumBridgeCore", dependencies: [.product(name: "SignumCore", package: "Signum")], path: "Core"),
        .executableTarget(name: "HalleySignumBridge", dependencies: ["HalleySignumBridgeCore"],
                          path: ".", exclude: ["Core", "Tests", "Probe", "Package.swift"], sources: ["main.swift"],
                          linkerSettings: [.linkedFramework("AppKit")]),
        .executableTarget(name: "HalleySignumProbe", dependencies: ["HalleySignumBridgeCore", .product(name: "SignumCore", package: "Signum")], path: "Probe"),
        .testTarget(name: "HalleySignumBridgeTests", dependencies: ["HalleySignumBridgeCore", .product(name: "SignumCore", package: "Signum")], path: "Tests")
    ])
