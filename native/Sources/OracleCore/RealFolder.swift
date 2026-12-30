#if os(macOS)
import Foundation

/// The folder that counts on this Mac: ~/.config/oc-next of this account, with the notes, the key of the door and what the person has said yes to. A run for a check or a picture lives in one
/// of its own, always (Boot). Whose home it is stands in the system's own list of accounts: HOME and CFFIXED_USER_HOME are only words of whoever starts a program
public enum RealFolder {
  public static let home = getpwuid(getuid()).map { String(cString: $0.pointee.pw_dir) } ?? NSHomeDirectory()
  public static let path = home + "/.config/oc-next"
  /// (and the ones that would be it if those words were true: a check stays out of them, too)
  private static let all: [String] = {
    let env = ProcessInfo.processInfo.environment
    return [home, env["HOME"], env["CFFIXED_USER_HOME"]].compactMap { $0 }.map { $0 + "/.config/oc-next" }
  }()

  /// Two names for one place. By what lies there and not by how it is written: there are links, and a disk for which capitals are small letters
  public static func same(_ a: String, _ b: String) -> Bool { a == b || mark(a) != nil && mark(a) == mark(b) }
  /// Is this place that folder, or in it, or does something that lies in it lead there?
  public static func holds(_ place: String) -> Bool {
    let inside = [place, place + "/plugins"].flatMap { d in [d] + ((try? FileManager.default.contentsOfDirectory(atPath: d)) ?? []).map { d + "/" + $0 }.filter { target($0) != nil } }
    // (a link may lead to something that is not there yet)
    return (inside + inside.compactMap(target)).contains(where: lies)
  }
  private static func mark(_ p: String) -> [Int64]? { var s = stat(); return stat(p, &s) == 0 ? [Int64(s.st_dev), Int64(s.st_ino)] : nil }
  private static func target(_ p: String) -> String? { (try? FileManager.default.destinationOfSymbolicLink(atPath: p)).map { $0.hasPrefix("/") ? $0 : (p as NSString).deletingLastPathComponent + "/" + $0 } }
  private static func lies(_ p: String) -> Bool {
    var at = (p as NSString).resolvingSymlinksInPath
    while true {
      if all.contains(where: { same($0, at) }) { return true }
      let up = (at as NSString).deletingLastPathComponent
      if up.isEmpty || up == at { return false }
      at = up
    }
  }
}

/// What the words on the command line make of a start. stage: it does steps by itself (`--do`, `--scene`), and nobody sits in front of it. made up: on computers that do not exist
public enum StartWords {
  public static func isStage(_ a: [String]) -> Bool { a.contains("--do") || a.firstIndex(of: "--scene").map { $0 + 1 < a.count } == true }
  public static func isMadeUp(_ a: [String]) -> Bool { (isStage(a) || a.contains("--demo")) && !a.contains("--live") }
}
#endif
