// swift-tools-version: 5.7
import PackageDescription

let package = Package(
    name: "MastermindCLI",
    platforms: [
        .macOS(.v12)
    ],
    products: [
        .executable(name: "mastermind", targets: ["MastermindCLI"]),
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "MastermindCLI",
            dependencies: [],
            path: "Sources/MastermindCLI"
        )
    ]
)