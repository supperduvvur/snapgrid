// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Snapgrid",
    platforms: [.macOS(.v13)],
    targets: [
        // Pure geometry: where each action puts a window. No AppKit, so it is easy to test.
        .target(name: "SnapgridCore"),
        // The menu bar app: hotkeys, Accessibility API, drag-to-snap.
        .executableTarget(name: "Snapgrid", dependencies: ["SnapgridCore"]),
        .testTarget(name: "SnapgridCoreTests", dependencies: ["SnapgridCore"]),
    ]
)
