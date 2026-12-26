import OracleCore
import OracleKit
import SwiftUI

/// one heading of the list and the chats under it
struct ListSection: Identifiable {
  enum Kind { case oracles, team, groups, fleet }
  /// also the name `Nav` remembers it by
  let id: String
  let kind: Kind, title: String, rows: [Chat]
  let folded: Bool
  /// a section counts as large when it should start closed
  let weight: Int
}

/// What the list shows, top to bottom: the pinned faces with their topics, one's own oracles, the teams, groups, and what
/// else runs. An oracle that is pinned or one's own is not shown again under its team.
@MainActor struct ListModel {
  private(set) var pinned: [Chat] = []
  private(set) var sections: [ListSection] = []
  private var topics: [ChatID: [Chat]] = [:]
  private let nav: Nav
  /// the topics of the pinned ones stand together under the faces
  static let pins = "pinned"
  /// more topics than this are behind a "more" line
  static let few = 3
  var isEmpty: Bool { pinned.isEmpty && sections.isEmpty }

  init(_ nav: Nav) {
    self.nav = nav
    let s = nav.store
    // pins keep the order they were pinned in: a place one knows by heart
    pinned = s.files.state.pinned.compactMap { s.chat($0) }.filter(\.pinned)
    topics = Dictionary(grouping: s.chats.values.filter { $0.kind == .topic && !$0.pinned }) { $0.parent ?? "" }.mapValues { $0.sorted(by: Self.newest) }
    topics[Self.pins] = pinned.flatMap { topics[$0.id] ?? [] }.sorted { a, b in a.unread == b.unread ? Self.newest(a, b) : a.unread }

    let own = s.oracles.filter { !$0.pinned }
    if !own.isEmpty { add("oracles", .oracles, L("Oracle ของคุณ", "Your oracles"), own, weight: 0) }
    // many teams: each is one line with its faces until somebody opens it
    let many = s.teams.count > 4
    for t in s.teams {
      let bots = s.bots(of: t.id).filter { !$0.pinned && $0.team == t.id && $0.kind == .bot }
      // whom nobody has written to yet keeps the team's own order
      let rows = bots.filter { $0.at != nil }.sorted(by: Self.newest) + bots.filter { $0.at == nil }
      if !rows.isEmpty { add("team:" + t.id, .team, t.name, rows, weight: many ? 9 : rows.count) }
    }
    let groups = s.groups.filter { !$0.pinned }
    if !groups.isEmpty { add("groups", .groups, L("กลุ่ม", "Groups"), groups, weight: groups.count) }
    if !s.fleet.isEmpty { add("fleet", .fleet, Say.runningHere, s.fleet, weight: s.fleet.count) }
  }
  private mutating func add(_ id: String, _ kind: ListSection.Kind, _ title: String, _ rows: [Chat], weight: Int) {
    sections.append(ListSection(id: id, kind: kind, title: title, rows: rows, folded: nav.isFolded(id, count: weight), weight: weight))
  }

  /// the topics to show under this one, and how many more there are
  func shown(under id: ChatID) -> (rows: [Chat], more: Int) {
    let all = topics[id] ?? []
    guard all.count > Self.few, nav.isFolded("topics:" + id, count: 9) else { return (all, 0) }
    return (Array(all.prefix(Self.few)), all.count - Self.few)
  }
  func hasMany(_ id: ChatID) -> Bool { (topics[id]?.count ?? 0) > Self.few }
  static func newest(_ a: Chat, _ b: Chat) -> Bool { let x = a.at ?? .distantPast, y = b.at ?? .distantPast; return x == y ? a.id < b.id : x > y }

  /// the chats in the order one sees them (⌘1 to ⌘9 and ⌥⌘↑↓ on an iPad follow it)
  static func ids(_ nav: Nav) -> [ChatID] {
    if nav.isSearching { return nav.store.find(nav.words).map(\.id) }
    let m = ListModel(nav)
    return m.pinned.map(\.id) + m.shown(under: pins).rows.map(\.id) + m.sections.filter { !$0.folded }.flatMap { $0.rows.flatMap { [$0.id] + m.shown(under: $0.id).rows.map(\.id) } }
  }
}

extension Nav {
  var isSearching: Bool { !words.trimmingCharacters(in: .whitespaces).isEmpty }
  /// a row's second line. The open chat hears its answer first hand, the list a moment later: here both say the same.
  func line(_ chat: Chat) -> (text: String, tone: Say.Tone) {
    if self.chat == chat.id, !chat.needsYou, let t = conversation?.turn { return (Say.doing(t.doing), .working) }
    return Say.line(chat)
  }
  /// who answers there. A topic is called by what it is about, a running session by its first words: the one who talks is their oracle
  func speaker(_ c: Chat) -> String { c.parent.flatMap { store.chat($0) }.map(\.name) ?? Say.speaker(c) }
  /// the team it belongs to, as one says it in a sentence
  func team(_ c: Chat) -> String? { store.teams.first { $0.id == c.team }.map { ($0.name.hasPrefix("ทีม") ? "" : L("ทีม ", "")) + $0.name } }
  /// "Group of 2 · ทีมบ้าน"
  func size(group c: Chat) -> String { [L("กลุ่ม \(c.members.count) oracle", "Group of \(c.members.count)"), team(c)].compactMap { $0 }.joined(separator: " · ") }
  /// The line under a group's name: who is in it. One that nobody named is called by its members already, so there it says how many.
  func about(group c: Chat) -> String {
    let names = c.members.map(\.name)
    return Set(c.name.components(separatedBy: ", ")).isSubset(of: names) ? size(group: c) : names.joined(separator: ", ")
  }
  /// this chat stands beside the list; a sheet over both changes nothing about it
  func isOpen(_ id: ChatID) -> Bool { isSplit && chat == id }
}

/// hiding a topic or a group is one tap, so taking it back is one tap too, for a few seconds
@MainActor @Observable final class ListUndo {
  struct Hidden: Equatable { var id: ChatID, name: String }
  static let shared = ListUndo()
  private(set) var hidden: Hidden?
  func hide(_ c: Chat, _ nav: Nav) {
    let was = nav.chat == c.id
    nav.store.hide(c.id)
    if was { nav.go(c.parent ?? nav.store.recent.first?.id, inFront: nav.isSplit) }
    if was, !nav.isSplit { nav.isInChat = false }
    let h = Hidden(id: c.id, name: Say.name(c))
    hidden = h
    Task { try? await Task.sleep(for: .seconds(12)); if hidden == h { hidden = nil } }
  }
  func undo(_ nav: Nav) { if let h = hidden { nav.store.unhide(h.id) }; hidden = nil }
}
