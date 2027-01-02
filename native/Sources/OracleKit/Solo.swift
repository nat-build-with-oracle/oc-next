import Foundation
import OracleCore

/// An app for one oracle alone: Oracle Desk once more, with a bundle id, a name and a face of its own (scripts/solo.sh). Its window is that oracle, wherever it lives, and nobody else. Whose it is stands in the bundle;
/// a check says it with `--solo demo-co/solis-oracle`
public enum Solo {
  /// what stands in the bundle. (On an iPad every app of ours has the word, and it is empty)
  private static let made = (Bundle.main.object(forInfoDictionaryKey: "OracleSolo") as? String).flatMap { $0.isEmpty ? nil : $0 }
  /// "demo-co/solis-oracle", or the repository alone: "solis-oracle"
  public static let id: String? = {
    let a = CommandLine.arguments, given = a.firstIndex(of: "--solo").flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil }
    return made ?? given.flatMap { $0.isEmpty ? nil : $0 }
  }()
  public static let isOn = id != nil
  /// as the app is called; nil in the other apps
  public static let name: String? = id.map { k in made.flatMap { _ in Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String } ?? OracleStore.title(last(k)) }
  /// Is this oracle the one? Without an owner in front it is known by its repository. (In every other app everybody is)
  public static func isMine(_ soul: String) -> Bool { id.map { matches(soul, $0) } ?? true }
  /// the same for a session before herdr's own worktrees, which say only the repository, were given to their oracle: rather one too many
  public static func mayBeMine(_ soul: String) -> Bool { id.map { matches(soul, $0) || !soul.contains("/") && same(soul, last($0)) } ?? true }
  private static func matches(_ soul: String, _ id: String) -> Bool { same(soul, id) || !id.contains("/") && same(last(soul), id) }
  private static func same(_ a: String, _ b: String) -> Bool { a.caseInsensitiveCompare(b) == .orderedSame }
  private static func last(_ k: String) -> String { (k as NSString).lastPathComponent }
}
