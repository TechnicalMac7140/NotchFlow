// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NotchFlow",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "NotchFlow",
            path: "Sources/NotchFlow",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("EventKit"),
                .linkedFramework("IOKit")
            ]
        ),
        .testTarget(
            name: "NotchFlowTests",
            dependencies: ["NotchFlow"],
            path: "Tests/NotchFlowTests"
        )
    ]
)
