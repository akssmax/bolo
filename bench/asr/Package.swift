// swift-tools-version: 6.0
import PackageDescription

// Bolo model benchmark: runs speech and cleanup models through the same on-device runtimes
// the shipping app uses (FluidAudio / Core ML, Apple Speech, WhisperKit, FoundationModels).
let package = Package(
    name: "BoloBench",
    platforms: [.macOS("26.0")],
    dependencies: [
        // Same version the app pins in app/project.yml.
        .package(url: "https://github.com/FluidInference/FluidAudio.git", exact: "0.18.7"),
        .package(url: "https://github.com/argmaxinc/WhisperKit.git", from: "1.0.0"),
    ],
    targets: [
        .executableTarget(
            name: "asrbench",
            dependencies: [
                .product(name: "FluidAudio", package: "FluidAudio"),
                .product(name: "WhisperKit", package: "WhisperKit"),
            ]
        ),
        .executableTarget(name: "cleanbench"),
    ]
)
