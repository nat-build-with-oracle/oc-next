import OracleCore
import OracleKit
import SwiftUI

/// one row and the topics open under it
struct ListEntry: Identifiable {
  var chat: Chat
  var topics: [Chat] = []
  /// its topics are shown
  var open = false
  var id: ChatID { chat.id }
}
struct ListSection: Identifiable {
  enum Kind { case oracles, team, groups, fleet }
  /// also the name Nav remembers it by
  var id: String
  var kind: Kind
  var title: String
  var entries: [ListEntry]
  var folded: Bool
  /// the chosen team stands alone: nothing to fold
  var fixed = false
}
struct ListContent {
  var pinned: [Chat] = []
  /// the topics of the pinned oracle that is open
  var pinnedTopics: [Chat] = []
  var sections: [ListSection] = []
  /// not nil: somebody searches
  var found: [Chat]?
  var isEmpty: Bool { pinned.isEmpty && sections.isEmpty }
}

/// what the list remembers between two drawings: where rows were while the pointer is over them
@MainActor final class ListKeeper {
  static let shared = ListKeeper()
  var over = false
  var compact = false
  private var steady: [String: Steady] = [:]
  /// the first seconds bring times and names one after another: the order settles before it may be held
  private let settled = Date.now.addingTimeInterval(6)
  func still(_ id: String, _ rows: [Chat]) -> [Chat] {
    let s = steady[id] ?? Steady()
    steady[id] = s
    return s.order(rows, still: over && Date.now > settled)
  }
}

extension Nav {
  /// a row's second line. The open chat hears its answer first hand, the list a moment later: here both say the same.
  func line(_ chat: Chat) -> (text: String, tone: Say.Tone) {
    if self.chat == chat.id, !chat.needsYou, let t = conversation?.turn { return (Say.doing(t.doing), .working) }
    return Say.line(chat)
  }
}

/// the chats as the list shows them, top to bottom (⌘1…⌘9 and ⌥⌘↑↓ follow it)
@MainActor enum ListOrder {
  static func ids(_ nav: Nav) -> [ChatID] {
    let c = make(nav)
    if let f = c.found { return f.map(\.id) }
    return c.pinned.map(\.id) + c.pinnedTopics.map(\.id) + c.sections.filter { !$0.folded }.flatMap { $0.entries.flatMap { e in [e.id] + (e.open && !ListKeeper.shared.compact ? e.topics.map(\.id) : []) } }
  }

  static func make(_ nav: Nav) -> ListContent {
    let store = nav.store, keep = ListKeeper.shared
    var out = ListContent()
    if !nav.words.trimmingCharacters(in: .whitespaces).isEmpty { out.found = Array(store.find(nav.words).prefix(40)); return out }

    let team = nav.team.flatMap { id in store.teams.first { $0.id == id } }
    func inTeam(_ c: Chat) -> Bool { team.map { t in t.bots.contains(c.id) || (c.kind == .group && c.team == t.id) || c.parent.map(t.bots.contains) == true } ?? true }
    let topics = Dictionary(grouping: store.chats.values.filter { $0.kind == .topic && !$0.pinned }, by: { $0.parent ?? "" })
    func topicsOf(_ id: ChatID) -> [Chat] { keep.still("topics:" + id, (topics[id] ?? []).sorted(by: newest)) }
    func entries(_ rows: [Chat]) -> [ListEntry] {
      rows.map { c in
        let t = c.kind == .oracle ? topicsOf(c.id) : []
        return ListEntry(chat: c, topics: t, open: !t.isEmpty && !nav.isFolded("topics:" + c.id, count: t.count))
      }
    }
    // pins keep the order they were pinned in: a place one knows by heart
    out.pinned = store.files.state.pinned.compactMap { store.chat($0) }.filter { $0.pinned && inTeam($0) }
    if let now = nav.current, let home = out.pinned.first(where: { $0.id == (now.kind == .topic ? now.parent : now.id) }) { out.pinnedTopics = topicsOf(home.id) }

    if team == nil {
      // one's own stay together, also those that are in a team: a large team comes closed and would hide them
      let own = store.oracles.filter { !$0.pinned }
      if !own.isEmpty { out.sections.append(section("oracles", .oracles, L("Oracle ของคุณ", "Your oracles"), entries(keep.still("oracles", own)), nav)) }
    }
    for t in store.teams where team == nil || team?.id == t.id {
      // an oracle in two teams stands in the first one, so every chat has one place
      let rows = t.bots.compactMap { store.chat($0) }.filter { !$0.pinned && (team != nil || ($0.team == t.id && $0.kind == .bot)) }.sorted { ($0.at ?? .distantPast) > ($1.at ?? .distantPast) }
      if rows.isEmpty { continue }
      var s = section("team:" + t.id, .team, t.name, entries(keep.still("team:" + t.id, rows)), nav)
      if team != nil { s.folded = false; s.fixed = true }
      out.sections.append(s)
    }
    let groups = store.groups.filter { !$0.pinned && inTeam($0) }
    if !groups.isEmpty { out.sections.append(section("groups", .groups, L("กลุ่ม", "Groups"), entries(keep.still("groups", groups)), nav)) }
    if team == nil, !store.fleet.isEmpty { out.sections.append(section("fleet", .fleet, L("กำลังรันบนเครื่องนี้", "Running on this Mac"), entries(keep.still("fleet", store.fleet)), nav)) }
    return out
  }
  private static func section(_ id: String, _ kind: ListSection.Kind, _ title: String, _ e: [ListEntry], _ nav: Nav) -> ListSection {
    ListSection(id: id, kind: kind, title: title, entries: e, folded: nav.isFolded(id, count: kind == .oracles ? 0 : e.count))
  }
  private static func newest(_ a: Chat, _ b: Chat) -> Bool { let x = a.at ?? .distantPast, y = b.at ?? .distantPast; return x == y ? a.id < b.id : x > y }
}
