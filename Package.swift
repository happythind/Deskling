// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Deskling",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "DesklingCore",
            targets: ["DesklingCore"]
        ),
        .executable(
            name: "Deskling",
            targets: ["DesklingApp"]
        )
    ],
    targets: [
        .target(
            name: "DesklingCore",
            dependencies: [],
            path: "Sources/DesklingCore"
        ),
        .executableTarget(
            name: "DesklingApp",
            dependencies: ["DesklingCore"],
            path: "Sources/DesklingApp"
        ),
        .testTarget(
            name: "DesklingCoreTests",
            dependencies: ["DesklingCore"],
            path: "Tests/DesklingCoreTests"
        )
    ]
)
