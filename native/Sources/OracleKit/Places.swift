import OracleCore
import SwiftUI

// Words for what runs in a pane somewhere, the same in every app that shows places.

/// herdr's words for a pane, in plain ones
@MainActor public enum BodyState {
  public static func words(_ status: String) -> String {
    switch status {
    case "blocked": L("รอคุณตอบ", "waiting for you")
    case "working": L("กำลังทำ", "working")
    case "done": L("เสร็จ ยังไม่ได้อ่าน", "done, unread")
    case "asleep": L("หลับ", "asleep")
    case "waking": Resting.waking
    default: L("พร้อม", "ready")
    }
  }
}

extension Soul {
  /// the look the person gave it, else its letters on a colour: the same in every place
  @MainActor public func face(_ board: ReachBoard) -> Face {
    let f = board.faces[id]
    return Face(emoji: f?.image == nil ? letters : "", color: f?.color ?? OracleStore.colour(name), image: f?.image)
  }
  /// two letters tell more than one: "Homekeeper" Ho, "Night Watch" NW
  private var letters: String {
    let w = name.split(separator: " ")
    return w.count > 1 ? w.prefix(2).map { $0.prefix(1).uppercased() }.joined() : name.prefix(1).uppercased() + name.dropFirst().prefix(1).lowercased()
  }
}

extension AccountState.Kind {
  /// its sign
  public var symbol: String { switch self { case .laptop: "laptopcomputer"; case .mini: "macmini"; case .studio: "macstudio"; case .imac: "desktopcomputer"; case .macpro: "macpro.gen3"; case .pc: "pc"; case .server: "server.rack" } }
}

extension OracleCore.Body {
  /// what is done in a worktree: by its folder's name ("move-db-solis-issue7-26dec-sat2026" is "move db #7"), and where that
  /// is only a made-up one, by what the pane is called. nil: the oracle's own folder. me: the account one sits at
  @MainActor public func job(_ me: String) -> String? {
    guard let folder = worktree else { return nil }
    // (a list asks for it again and again, for each two of its rows)
    let k = "\(cwd)\n\(name ?? "")\n\(title)\n\(me)\n\(Prefs.shared.lang)"
    if let had = Self.jobs[k] { return had }
    if Self.jobs.count > 500 { Self.jobs = [:] }
    let n = job(me, folder)
    Self.jobs[k] = n
    return n
  }
  @MainActor private static var jobs: [String: String] = [:]
  @MainActor private func job(_ me: String, _ folder: String) -> String {
    let known = Set((soul as NSString).lastPathComponent.lowercased().split(separator: "-").map(String.init) + ["oracle", me])
    func words(_ s: String) -> String {
      s.replacing(/-\d{1,2}[a-z]{3}-[a-z]{3}\d{4}$/, with: "").split(separator: "-").map(String.init).filter { !known.contains($0.lowercased()) }
        .map { $0.replacing(/^issue(\d+)$/) { "#\($0.1)" } }.joined(separator: " ")
    }
    let own = folder.hasPrefix("worktree-") ? "" : words(folder)
    if !own.isEmpty { return own }
    if let n = name.map(words), !n.isEmpty { return n }
    let about = title.contains(" ") ? title : words(title)
    return about.isEmpty ? L("งานแยก", "Side job") : about
  }
}

extension Boot {
  /// the way back that an address names: only to an app of our own
  static func back(_ u: URL) -> URL? { URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "from" }?.value.flatMap { ["oracle-desk", "oracle-desk-lab"].contains($0) ? URL(string: $0 + "://") : nil } }
}
