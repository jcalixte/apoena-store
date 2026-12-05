// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ApoenaStore",
    platforms: [.macOS(.v14)],
    targets: [
        // SwiftPM cannot link an executable target into a test target, so everything tested
        // lives here.
        .target(
            name: "StoreCore",
            path: "Sources/StoreCore",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "ApoenaStore",
            dependencies: ["StoreCore"],
            path: "Sources/ApoenaStore",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "StoreCoreTests",
            dependencies: ["StoreCore"],
            path: "Tests/StoreCoreTests",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
