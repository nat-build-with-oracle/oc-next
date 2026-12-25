// swift-tools-version: 6.2
import PackageDescription

// One core and one kit, three apps. OracleCore talks to purrbot and keeps the state; OracleKit holds the parts that
// have behaviour but no style (Markdown, the text field, the chat scroll, notifications). Each app is only its own look.
let settings: [SwiftSetting] = [.swiftLanguageMode(.v5), .enableUpcomingFeature("BareSlashRegexLiterals")]
let package = Package(
  name: "OracleChatNative",
  defaultLocalization: "th",
  platforms: [.macOS(.v26)],
  products: [
    .executable(name: "OracleMaus", targets: ["OracleMaus"]),
    .executable(name: "OracleGrok", targets: ["OracleGrok"]),
    .executable(name: "OracleOpen", targets: ["OracleOpen"]),
  ],
  targets: [
    .target(name: "OracleCore", swiftSettings: settings),
    .target(name: "OracleKit", dependencies: ["OracleCore"], swiftSettings: settings),
    .executableTarget(name: "OracleMaus", dependencies: ["OracleCore", "OracleKit"], swiftSettings: settings),
    .executableTarget(name: "OracleGrok", dependencies: ["OracleCore", "OracleKit"], swiftSettings: settings),
    .executableTarget(name: "OracleOpen", dependencies: ["OracleCore", "OracleKit"], swiftSettings: settings),
  ]
)
