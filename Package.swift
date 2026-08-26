// swift-tools-version: 6.1

import PackageDescription

let package = Package(
    name: "CodexNotch",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "CodexNotch", targets: ["CodexNotch"])
    ],
    targets: [
        .systemLibrary(
            name: "CSQLite",
            path: "Sources/CSQLite"
        ),
        .executableTarget(
            name: "CodexNotch",
            dependencies: ["CSQLite"],
            path: "Sources/CodexNotch"
        ),
        .testTarget(
            name: "CodexNotchTests",
            dependencies: ["CodexNotch"],
            path: "Tests/CodexNotchTests"
        )
    ]
)
