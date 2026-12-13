// swift-tools-version: 6.2
import PackageDescription

/// A warning fails the build, here as in CI: fix it where it shows up (AGENTS.md).
let strict: [SwiftSetting] = [.treatAllWarnings(as: .error)]

let package = Package(
    name: "ytms",
    platforms: [
        .macOS(.v15),
        // YTMKit only: the iPhone app in iOS/ builds it as a package product.
        .iOS(.v18)
    ],
    products: [
        .library(name: "YTMKit", targets: ["YTMKit"])
    ],
    targets: [
        // Everything that talks to YouTube Music. No UI, so `swift test` runs without the app.
        .target(name: "YTMKit", resources: [.copy("Resources/ejs")], swiftSettings: strict),
        // What the app and its desktop widgets share: the snapshot it writes for them, their buttons' intents.
        .target(name: "WidgetShared", swiftSettings: strict),
        .executableTarget(
            name: "ytms",
            dependencies: ["YTMKit", "WidgetShared"],
            swiftSettings: strict
        ),
        // The desktop widgets: package.sh wraps the binary as Contents/PlugIns/ytmsWidgets.appex. An app
        // extension starts in Foundation's NSExtensionMain, as Xcode links one (its LD_ENTRY_POINT).
        .executableTarget(
            name: "ytmsWidgets",
            dependencies: ["WidgetShared"],
            swiftSettings: strict,
            linkerSettings: [.unsafeFlags(["-Xlinker", "-e", "-Xlinker", "_NSExtensionMain"])]
        ),
        .testTarget(
            name: "ytmsTests",
            dependencies: ["ytms", "YTMKit", "WidgetShared"],
            swiftSettings: strict
        ),
        .testTarget(
            name: "YTMKitTests",
            dependencies: ["YTMKit"],
            resources: [.copy("Fixtures")],
            swiftSettings: strict
        )
    ]
)
