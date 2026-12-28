// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MargoTintMacOS",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "MargoTintCore",
            targets: ["MargoTintCore"]
        ),
        .executable(
            name: "MargoTint",
            targets: ["MargoTintApp"]
        )
    ],
    targets: [
        .target(
            name: "MargoTintCore",
            path: "Sources/MargoTintCore"
        ),
        .executableTarget(
            name: "MargoTintApp",
            dependencies: ["MargoTintCore"],
            path: "Sources/MargoTintApp",
            resources: [
                .copy("Resources")
            ]
        ),
        .testTarget(
            name: "MargoTintCoreTests",
            dependencies: ["MargoTintCore"],
            path: "Tests/MargoTintCoreTests"
        )
    ]
)
