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
    .executable(name: "OracleMaus", targets: ["OracleMaus"]),
    .executable(name: "OracleGrok", targets: ["OracleGrok"]),
    .executable(name: "OracleOpen", targets: ["OracleOpen"]),
    .executable(name: "OracleOne", targets: ["OracleOne"]),
    .executable(name: "OracleDesk", targets: ["OracleDesk"]),
  ],
  targets: [
    .target(name: "OracleCore", swiftSettings: settings),
    .target(name: "OracleKit", dependencies: ["OracleCore"], swiftSettings: settings),
    .executableTarget(name: "OracleMaus", dependencies: ["OracleCore", "OracleKit"], swiftSettings: settings),
    .executableTarget(name: "OracleGrok", dependencies: ["OracleCore", "OracleKit"], swiftSettings: settings),
    .executableTarget(name: "OracleOpen", dependencies: ["OracleCore", "OracleKit"], swiftSettings: settings),
    .executableTarget(name: "OracleOne", dependencies: ["OracleCore", "OracleKit"], swiftSettings: settings),
    .executableTarget(name: "OracleDesk", dependencies: ["OracleCore", "OracleKit"], swiftSettings: settings),
  ]
)
