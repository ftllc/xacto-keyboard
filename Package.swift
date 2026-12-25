// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "XactoKeyboard",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "XactoKeyboard", targets: ["XactoKeyboard"])],
    targets: [
        // Pure logic (rules engine, schedule, sun times, settings): no AppKit, fully unit-tested.
        .target(name: "XactoKit"),
        // The backlight driver, system monitors, hotkeys and SwiftUI views.
        .target(name: "XactoUI", dependencies: ["XactoKit"], linkerSettings: [.linkedFramework("Carbon"), .linkedFramework("IOKit"), .linkedFramework("ServiceManagement")]),
        .executableTarget(name: "XactoKeyboard", dependencies: ["XactoKit", "XactoUI"]),
        // Renders the menu and settings screens to PNG offscreen, for review on a Mac with no desktop session.
        .executableTarget(name: "XactoSnapshots", dependencies: ["XactoKit", "XactoUI"]),
        .testTarget(name: "XactoKitTests", dependencies: ["XactoKit"]),
    ]
)
