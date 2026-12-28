import OracleCore
import SwiftUI

// Words for what runs in a pane somewhere, the same in every app that shows places.

/// herdr's words for a pane, in plain ones
@MainActor public enum BodyState {
  public static func words(_ status: String) -> String {
    switch status {
    case "blocked": L("รอคุณตอบ", "waiting for you")
    case "working": L("กำลังทำ", "working")
    case "done": L("เสร็จแล้ว", "finished")
    case "asleep": L("หลับ", "asleep")
    default: L("ว่าง", "free")
    }
  }
}

extension OracleCore.Body {
  /// what is done in a worktree: by its folder's name ("move-db-solis-issue7-26dec-sat2026" is "move db #7"), and where that
  /// is only a made-up one, by what the pane is called. nil: the oracle's own folder. me: the account one sits at
  @MainActor public func job(_ me: String) -> String? {
    guard let folder = worktree else { return nil }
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
