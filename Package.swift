// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DynamicNotchClock",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "DynamicNotchClock",
            targets: ["DynamicNotchClock"]
        )
    ],
    targets: [
        .executableTarget(
            name: "DynamicNotchClock",
            path: "Sources/DynamicNotchClock",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("IOKit"),
                .linkedFramework("IOBluetooth")
            ]
        )
    ]
)
