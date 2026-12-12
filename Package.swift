// swift-tools-version: 6.0
import PackageDescription

/// macOS only shows the Calendar/Reminders permission prompt if the binary carries a usage description.
func embedInfoPlist(_ tool: String) -> [LinkerSetting] {
    [.unsafeFlags([
        "-Xlinker", "-sectcreate", "-Xlinker", "__TEXT", "-Xlinker", "__info_plist",
        "-Xlinker", "Sources/\(tool)/Info.plist",
    ])]
}

// shortcut: Swift 5 mode because EKEvent/EKReminder aren't Sendable; move to Swift 6 when EventKit is annotated.
let swift5: [SwiftSetting] = [.swiftLanguageMode(.v5)]
let argumentParser: Target.Dependency = .product(name: "ArgumentParser", package: "swift-argument-parser")

let package = Package(
    name: "ekctl",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "calendarctl", targets: ["calendarctl"]),
        .executable(name: "reminderctl", targets: ["reminderctl"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.8.2"),
    ],
    targets: [
        .target(name: "EventKitCLI", dependencies: [argumentParser], swiftSettings: swift5),
        .executableTarget(
            name: "calendarctl",
            dependencies: ["EventKitCLI", argumentParser],
            exclude: ["Info.plist"],
            swiftSettings: swift5,
            linkerSettings: embedInfoPlist("calendarctl")
        ),
        .executableTarget(
            name: "reminderctl",
            dependencies: ["EventKitCLI", argumentParser],
            exclude: ["Info.plist"],
            swiftSettings: swift5,
            linkerSettings: embedInfoPlist("reminderctl")
        ),
        .testTarget(name: "EventKitCLITests", dependencies: ["EventKitCLI"], swiftSettings: swift5),
        .testTarget(name: "calendarctlTests", dependencies: ["calendarctl"], swiftSettings: swift5),
        .testTarget(name: "reminderctlTests", dependencies: ["reminderctl"], swiftSettings: swift5),
    ]
)
