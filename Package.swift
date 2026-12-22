// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "mini",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "MiniCore"),
        .executableTarget(
            name: "mini",
            dependencies: ["MiniCore"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Carbon"),
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement"),
            ]
        ),
        .testTarget(name: "MiniCoreTests", dependencies: ["MiniCore"]),
        .testTarget(name: "MiniTests", dependencies: ["mini", "MiniCore"]),
    ]
)
