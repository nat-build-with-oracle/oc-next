import OracleCore
import OracleKit
import SwiftUI

/// what the views ask about oracles and the places they live in
@MainActor enum Here {
  static var reach: Reach { Boot.shared.reach! }
  static var board: ReachBoard { reach.board }
  /// the look of a soul: the same letter and colour in every place
  static func face(_ s: Soul) -> Face { Face(emoji: String(s.name.prefix(1)), color: OracleStore.colour(s.name)) }
  static func label(_ b: Body) -> String { b.hsession.isEmpty ? b.host : "\(b.host) · \(b.hsession)" }
}

/// one line of the list: a soul, and the body that speaks for it now
@MainActor struct SoulRow: Identifiable {
  let soul: Soul
  /// the one that waits, else works, else said something last
  let body: OracleCore.Body
  let chat: Chat?
  let others: [Chat]
  let pinned: Bool
  nonisolated var id: String { soul.id }
  var needs: Bool { others.contains(where: \.needsYou) || soul.bodies.contains { $0.status == "blocked" } }
  var works: Bool { soul.bodies.contains { $0.status == "working" } }
  var unread: Int { others.filter(\.unread).reduce(0) { $0 + max(1, $1.news) } }
  init(_ s: Soul, _ nav: Nav) {
    soul = s
    let bodies = nav.team.map { h in s.bodies.filter { $0.host == h } } ?? s.bodies
    func rank(_ b: OracleCore.Body) -> Int { b.status == "blocked" ? 0 : b.status == "working" ? 1 : 2 }
    body = bodies.min { (rank($0), -$0.changed) < (rank($1), -$1.changed) } ?? s.bodies[0]
    chat = nav.store.chat(body.chat)
    others = s.bodies.compactMap { nav.store.chat($0.chat) }
    pinned = nav.store.files.state.pinned.contains("soul:" + s.id)
  }
}

/// which body a click on a soul opens: the one that waits, else the one that was open last, else the first
@MainActor @Observable final class SoulKeeper {
  static let shared = SoulKeeper()
  private var last: [String: String] = Boot.shared.isStage || Boot.shared.store.isDemo ? [:] : UserDefaults.standard.dictionary(forKey: "lastBody") as? [String: String] ?? [:]
  /// the pointer is over the list: nothing moves under it
  @ObservationIgnored var over = false
  @ObservationIgnored let steady = Steady()
  func opened(_ b: OracleCore.Body) {
    guard last[b.soul] != b.id else { return }
    last[b.soul] = b.id
    if !Boot.shared.isStage, !Boot.shared.store.isDemo { UserDefaults.standard.set(last, forKey: "lastBody") }
  }
  func front(_ r: SoulRow, _ host: String?) -> OracleCore.Body {
    if r.body.status == "blocked" { return r.body }
    let all = host.map { h in r.soul.bodies.filter { $0.host == h } } ?? r.soul.bodies
    return all.first { $0.id == last[r.soul.id] } ?? all.first { $0.worktree == nil } ?? r.body
  }
}

@MainActor enum SoulOrder {
  /// one part of the list, with its name
  struct Part: Identifiable { var id: String, title: String, rows: [SoulRow] }

  static func parts(_ nav: Nav) -> [Part] {
    let words = nav.words.trimmingCharacters(in: .whitespaces).lowercased()
    var rows = Here.board.souls.filter { s in nav.team == nil || s.bodies.contains { $0.host == nav.team } }.map { SoulRow($0, nav) }
    if !words.isEmpty {
      rows = rows.filter { r in
        r.soul.id.lowercased().contains(words) || r.soul.name.lowercased().contains(words) || r.soul.bodies.contains { $0.place.lowercased().contains(words) || $0.title.lowercased().contains(words) || $0.name?.lowercased().contains(words) == true }
      }
    }
    rows.sort { ($0.soul.bodies.map(\.changed).max() ?? 0, $0.id) > ($1.soul.bodies.map(\.changed).max() ?? 0, $1.id) }
    rows = SoulKeeper.shared.steady.order(rows, still: SoulKeeper.shared.over)
    if !words.isEmpty { return [Part(id: "found", title: "", rows: rows)] }
    let up = rows.filter { !$0.needs && !$0.pinned }
    return [
      Part(id: "needs", title: L("รอคุณตอบ", "Waiting for you"), rows: rows.filter(\.needs)),
      Part(id: "pinned", title: L("ปักหมุด", "Pinned"), rows: rows.filter { $0.pinned && !$0.needs }),
      Part(id: "many", title: L("อยู่หลายที่", "In many places"), rows: up.filter { $0.soul.bodies.count > 1 }),
      Part(id: "one", title: L("อยู่ที่เดียว", "In one place"), rows: up.filter { $0.soul.bodies.count == 1 }),
    ].filter { !$0.rows.isEmpty }
  }
  static func ids(_ nav: Nav) -> [ChatID] { parts(nav).flatMap(\.rows).map { SoulKeeper.shared.front($0, nav.team).chat } }
}

extension Nav {
  /// a row's second line. The open chat hears its answer first hand, the list a moment later: here both say the same.
  func line(_ chat: Chat) -> (text: String, tone: Say.Tone) {
    if self.chat == chat.id, !chat.needsYou, let t = conversation?.turn { return (Say.doing(t.doing), .working) }
    return Say.line(chat)
  }
}
