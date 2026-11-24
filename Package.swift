// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SnapAssist",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "SnapAssist", targets: ["SnapAssist"]),
    ],
    targets: [
        // Pure, UI-free logic: geometry, layouts, shortcuts, drag zones, groups.
        .target(name: "SnapAssistCore"),
        // The menu bar application.
        .executableTarget(
            name: "SnapAssist",
            dependencies: ["SnapAssistCore"],
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement"),
            ]
        ),
        // Assertion-based checks for SnapAssistCore (runs without XCTest/Xcode).
        .executableTarget(name: "CoreChecks", dependencies: ["SnapAssistCore"]),
    ]
)
