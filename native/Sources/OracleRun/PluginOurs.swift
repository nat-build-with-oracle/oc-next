import Foundation
import OracleCore
import Security

/// The apps that come with Oracle One: folders in its own bundle, sealed with it by its signature. Their names are taken (Plugin.ours), so no `add` can stand in for one
public enum PluginOurs {
  /// where they lie in a real app
  public static var folder: URL? { Bundle.main.bundleURL.pathExtension == "app" ? Bundle.main.resourceURL?.appending(path: "apps") : nil }
  /// Read first and looked at then: what somebody has changed in the bundle is not taken. (A folder of a check has no seal.) It takes a moment, so not on the main thread
  static func read(_ f: URL) -> [String: Plugin] {
    let all = Plugin.ours.compactMap { try? Plugin.read(f.appending(path: $0)) }
    guard !all.isEmpty, f.path != folder?.path || isWhole else { return [:] }
    return Dictionary(all.map { ($0.id, $0) }) { a, _ in a }
  }
  private static var isWhole: Bool {
    var me: SecCode?, file: SecStaticCode?
    guard SecCodeCopySelf([], &me) == errSecSuccess, let me, SecCodeCopyStaticCode(me, [], &file) == errSecSuccess, let file else { return false }
    return SecStaticCodeCheckValidity(file, [], nil) == errSecSuccess
  }
}
