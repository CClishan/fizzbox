// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FizzBox",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "FizzBox", targets: ["FizzBoxApp"])
    ],
    targets: [
        .target(
            name: "FizzBoxCore",
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .target(
            name: "FizzBoxUI",
            dependencies: ["FizzBoxCore"],
            resources: [.process("Resources")]
        ),
        .executableTarget(
            name: "FizzBoxApp",
            dependencies: ["FizzBoxCore", "FizzBoxUI"]
        ),
        .testTarget(
            name: "FizzBoxCoreTests",
            dependencies: ["FizzBoxCore"]
        ),
        .testTarget(
            name: "FizzBoxUITests",
            dependencies: ["FizzBoxCore", "FizzBoxUI"]
        )
    ]
)
