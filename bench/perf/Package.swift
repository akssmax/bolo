// swift-tools-version: 6.0
import PackageDescription

// perfbench: times Bolo's dictation stages headlessly, with the app's own Engine code
// (symlinked from app/Bolo/Engine), so no app window or focus is needed. See docs/PERFORMANCE.md.
let package = Package(
    name: "BoloPerf",
    platforms: [.macOS("26.0")],
    dependencies: [
        // Same version the app pins in app/project.yml.
        .package(url: "https://github.com/FluidInference/FluidAudio.git", exact: "0.18.7"),
    ],
    targets: [
        .executableTarget(
            name: "perfbench",
            dependencies: [.product(name: "FluidAudio", package: "FluidAudio")],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
