// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "ClipNest",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ClipNestCore", targets: ["ClipNestCore"]),
        .executable(name: "ClipNest", targets: ["ClipNest"]),
    ],
    targets: [
        .target(
            name: "ClipNestCore",
            linkerSettings: [.linkedLibrary("sqlite3")]
        ),
        .executableTarget(
            name: "ClipNest",
            dependencies: ["ClipNestCore"],
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("ApplicationServices"),
            ]
        ),
        .testTarget(
            name: "ClipNestCoreTests",
            dependencies: ["ClipNestCore"]
        ),
    ]
)
