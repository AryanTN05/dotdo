// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "dotdo",
    platforms: [.macOS(.v14)],
    targets: [
        // Log, state and store: no AppKit, fully unit-tested.
        .target(name: "DotdoCore"),
        // The floating widget. Swift 5 mode keeps AppKit callbacks free of actor-isolation noise.
        .executableTarget(
            name: "dotdo",
            dependencies: ["DotdoCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(name: "DotdoCoreTests", dependencies: ["DotdoCore"]),
    ]
)
