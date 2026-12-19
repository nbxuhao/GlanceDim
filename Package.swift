// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "GlanceDim",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "GlanceDim", targets: ["GlanceDim"])
    ],
    targets: [
        .executableTarget(
            name: "GlanceDim",
            path: "Sources/GlanceDim",
            linkerSettings: [
                .linkedFramework("AVFoundation"),
                .linkedFramework("Vision"),
                .linkedFramework("IOKit"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("CoreMedia"),
                .linkedFramework("CoreVideo"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ServiceManagement")
            ]
        )
    ]
)
