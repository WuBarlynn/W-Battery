// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WBatteryShared",
    platforms: [
        .iOS("26.0"),
        .macOS("15.0")
    ],
    products: [
        .library(name: "WBatteryShared", targets: ["WBatteryShared"])
    ],
    targets: [
        .target(
            name: "WBatteryShared",
            path: "Sources/WBatteryShared"
        ),
        .testTarget(
            name: "WBatterySharedTests",
            dependencies: ["WBatteryShared"],
            path: "Tests/WBatterySharedTests"
        )
    ]
)
