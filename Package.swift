// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NotchTide",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "NotchTide",
            path: "Sources/NotchTide",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("EventKit"),
                .linkedFramework("IOKit")
            ]
        ),
        .testTarget(
            name: "NotchTideTests",
            dependencies: ["NotchTide"],
            path: "Tests/NotchTideTests"
        )
    ]
)
