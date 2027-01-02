// swift-tools-version: 6.2
import PackageDescription

// One core and one kit, five apps, on the Mac (here) and on iPhone and iPad (ios/). OracleCore talks to purrbot and keeps the state; OracleKit holds the parts that
// have behaviour but no style (Markdown, the text field, the chat scroll, notifications). Each app is only its own look.
let settings: [SwiftSetting] = [.swiftLanguageMode(.v5), .enableUpcomingFeature("BareSlashRegexLiterals")]
let package = Package(
  name: "OracleChatNative",
  defaultLocalization: "th",
  platforms: [.macOS(.v26), .iOS(.v26)],
  products: [
    // for the iPhone and iPad apps: ios/OracleChat.xcodeproj
    .library(name: "OracleCore", targets: ["OracleCore"]),
    .library(name: "OracleKit", targets: ["OracleKit"]),
    .library(name: "OracleShare", targets: ["OracleShare"]),
    .library(name: "OracleGlance", targets: ["OracleGlance"]),
    .executable(name: "OracleWidget", targets: ["OracleWidget"]),
    .executable(name: "OracleMaus", targets: ["OracleMaus"]),
    .executable(name: "OracleGrok", targets: ["OracleGrok"]),
    .executable(name: "OracleOpen", targets: ["OracleOpen"]),
    .executable(name: "OracleOne", targets: ["OracleOne"]),
    .executable(name: "OracleDesk", targets: ["OracleDesk"]),
    .executable(name: "OracleDiscord", targets: ["OracleDiscord"]),
  ],
  // the engine for plugins. This version exactly: OracleRun needs a part of it that is not promised to stay (its limit for memory)
  dependencies: [.package(url: "https://github.com/swiftwasm/WasmKit.git", exact: "0.5.1")],
  targets: [
    // What talks to a friend in a shared chat. It is given no other module, and that is its wall: it cannot name a session, a file or a computer of the person's
    .target(name: "OracleShare", swiftSettings: settings),
    // its checks (scripts/share.sh), in no app
    .executableTarget(name: "ShareTry", dependencies: ["OracleCore", "OracleKit", "OracleShare"], swiftSettings: settings),
    .target(name: "OracleCore", dependencies: ["OracleShare"], swiftSettings: settings),
    .target(name: "OracleKit", dependencies: ["OracleCore", "OracleShare"], swiftSettings: settings),
    // runs plugins, on the Mac alone. The iPad only draws what comes out
    .target(name: "OracleRun", dependencies: ["OracleCore", .product(name: "WasmKit", package: "WasmKit")], swiftSettings: settings),
    // a guest.swift of a plugin, compiled and shown from a process of its own. On the Mac alone, too
    .target(name: "OracleGuest", dependencies: ["OracleCore", "OracleKit"], swiftSettings: settings),
    .executableTarget(name: "OracleMaus", dependencies: ["OracleCore", "OracleKit"], swiftSettings: settings),
    .executableTarget(name: "OracleGrok", dependencies: ["OracleCore", "OracleKit"], swiftSettings: settings),
    .executableTarget(name: "OracleOpen", dependencies: ["OracleCore", "OracleKit"], swiftSettings: settings),
    .executableTarget(name: "OracleOne", dependencies: ["OracleCore", "OracleKit", "OracleRun"], swiftSettings: settings),
    .executableTarget(name: "OracleDesk", dependencies: ["OracleCore", "OracleKit", "OracleRun", "OracleGuest", "OracleShare", "OracleGlance"], swiftSettings: settings),
    // the widget in the app of one oracle, on the Mac: a program of its own, which the system starts by another door than main
    .target(name: "OracleGlance", swiftSettings: settings),
    .executableTarget(name: "OracleWidget", dependencies: ["OracleGlance"], swiftSettings: settings, linkerSettings: [.unsafeFlags(["-Xlinker", "-e", "-Xlinker", "_NSExtensionMain"])]),
    // the bots of the oracles, over channel/gateway (channel/APP.md)
    .executableTarget(name: "OracleDiscord", dependencies: ["OracleCore", "OracleKit"], swiftSettings: settings),
  ]
)
