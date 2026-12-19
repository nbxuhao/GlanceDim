// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "GazeGuard",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "GazeGuard", targets: ["GazeGuard"])
    ],
    targets: [
        .executableTarget(
            name: "GazeGuard",
            path: "Sources/GazeGuard",
            linkerSettings: [
                .linkedFramework("AVFoundation"),
                .linkedFramework("Vision"),
                .linkedFramework("IOKit"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("CoreMedia"),
                .linkedFramework("CoreVideo"),
                .linkedFramework("ServiceManagement")
            ]
        )
    ]
)
