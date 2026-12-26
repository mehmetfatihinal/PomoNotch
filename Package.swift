// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "PomoNotch",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .library(
            name: "PomoNotchCore",
            targets: ["PomoNotchCore"]
        ),
        .executable(
            name: "PomoNotch",
            targets: ["PomoNotch"]
        )
    ],
    targets: [
        .target(
            name: "PomoNotchCore",
            path: "Sources/PomoNotchCore",
            linkerSettings: [
                .linkedFramework("Foundation")
            ]
        ),
        .executableTarget(
            name: "PomoNotch",
            dependencies: ["PomoNotchCore"],
            path: "Sources/PomoNotch",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("UserNotifications")
            ]
        ),
        .executableTarget(
            name: "PomoNotchSelfTests",
            dependencies: ["PomoNotchCore"],
            path: "Sources/PomoNotchSelfTests"
        )
    ]
)
