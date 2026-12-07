// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "dotdo",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        // The log, store and sync, for any app that shares the task log (such as an iPhone app).
        .library(name: "DotdoCore", targets: ["DotdoCore"])
    ],
    targets: [
        // Log, state, store and sync: no UI, fully unit-tested, shared by the Mac and iPhone apps.
        .target(name: "DotdoCore"),
        // The Mac menu bar app. It also compiles Sources/Shared: the platform-neutral SwiftUI design
        // (colours, logo, controls, charts, Insights), kept apart so another app can reuse it.
        // Swift 5 mode keeps AppKit callbacks free of actor-isolation noise.
        .executableTarget(
            name: "dotdo",
            dependencies: ["DotdoCore"],
            path: "Sources",
            exclude: ["DotdoCore"],
            sources: ["dotdo", "Shared"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(name: "DotdoCoreTests", dependencies: ["DotdoCore"]),
    ]
)
