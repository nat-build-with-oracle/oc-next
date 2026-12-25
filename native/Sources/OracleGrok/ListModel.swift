import OracleCore
import OracleKit
import SwiftUI

/// one section of the list: whose rows, in which order. Folding is applied later, when it is drawn.
struct ListSection: Identifiable, Equatable {
  enum Kind { case needs, pinned, chats, team, fleet, found }
  let id: String, kind: Kind, title: String
  var ids: [ChatID]
  /// oracle -> its topics that are not somewhere else in the list
  var topics: [ChatID: [ChatID]] = [:]
  var folds: Bool { kind == .team || kind == .fleet }
}

/// one line of the list as it is drawn
enum ListLine: Identifiable {
  case head(ListSection, rows: [Chat], folded: Bool)
  case chat(Chat, in: ListSection.Kind, topics: [Chat], open: Bool)
  case topic(Chat)
  case session(Chat)
  var id: String {
    switch self { case .head(let s, _, _): "head " + s.id; case .chat(let c, _, _, _), .topic(let c), .session(let c): c.id }
  }
  var chat: Chat? { switch self { case .head: nil; case .chat(let c, _, _, _), .topic(let c), .session(let c): c } }
}

/// what the list shows, and in which order. While the pointer is over the list no row changes its place: it could move
/// away under a click. What a row says stays current all the time.
@MainActor @Observable final class ListModel {
  static let shared = ListModel()
  var over = false
  /// ↑ ↓ in the search field: the row that Return opens
  var picked = 0
  /// the rows that wait are scrolled out of sight; and: bring them back
  var past = false
  var top = 0
  /// just taken off the list, for "undo"; and whether it was the open chat
  private(set) var hidden: Chat?
  @ObservationIgnored private var wasOpen = false
  /// the pinned order was changed by hand
  private var moved = 0
  @ObservationIgnored private var kept: [ListSection] = []
  @ObservationIgnored private var keptWords = ""

  func lines(_ nav: Nav) -> [ListLine] {
    let store = nav.store, plan = sections(nav), titles = plan.count > 1
    var out: [ListLine] = []
    for s in plan {
      let rows = s.ids.compactMap { store.chat($0) }
      let folded = s.folds && nav.isFolded(s.id, count: rows.count)
      if titles || s.folds { out.append(.head(s, rows: rows, folded: folded)) }
      for c in rows {
        // a closed section still shows the chat one is in
        if folded, c.id != nav.chat { continue }
        if s.kind == .fleet || (s.kind == .found && c.kind == .session) { out.append(.session(c)); continue }
        let topics = (s.topics[c.id] ?? []).compactMap { store.chat($0) }
        let open = !topics.isEmpty && !nav.isFolded("topics:\(c.id)", count: topics.count)
        out.append(.chat(c, in: s.kind, topics: topics, open: open))
        for t in topics where open || t.id == nav.chat { out.append(.topic(t)) }
      }
    }
    return out
  }

  private func sections(_ nav: Nav) -> [ListSection] {
    _ = moved
    let words = nav.words.trimmingCharacters(in: .whitespaces)
    let fresh = words.isEmpty ? all(nav.store) : [ListSection(id: "found", kind: .found, title: "", ids: nav.store.find(words).prefix(60).map(\.id))]
    guard over, words == keptWords, !kept.isEmpty else { kept = fresh; keptWords = words; return fresh }
    kept = still(kept, fresh)
    return kept
  }

  private func all(_ store: OracleStore) -> [ListSection] {
    var used: Set<ChatID> = []
    func take(_ chats: [Chat]) -> [ChatID] { chats.filter { used.insert($0.id).inserted }.map(\.id) }
    let needs = take(store.needsYou)
    let pinned = take(store.files.state.pinned.compactMap { store.chat($0) })
    // your own oracles and groups always stand here, also when a team has them too: a closed team must never hide them
    let chats = take((store.oracles + store.groups).sorted { ($0.at ?? .distantPast, $1.name) > ($1.at ?? .distantPast, $0.name) })
    var out = [
      ListSection(id: "needs", kind: .needs, title: L("รอคุณ", "Needs you"), ids: needs),
      ListSection(id: "pinned", kind: .pinned, title: L("ปักหมุด", "Pinned"), ids: pinned),
      ListSection(id: "chats", kind: .chats, title: L("แชท", "Chats"), ids: chats),
    ]
    for t in store.teams { out.append(ListSection(id: "team:\(t.id)", kind: .team, title: t.name, ids: take(store.bots(of: t.id)))) }
    out.append(ListSection(id: "fleet", kind: .fleet, title: L("กำลังรันบนเครื่องนี้", "Running on this Mac"), ids: take(store.fleet)))
    for i in out.indices { for id in out[i].ids where store.chat(id)?.kind == .oracle {
      let t = take(store.topics(of: id))
      if !t.isEmpty { out[i].topics[id] = t }
    } }
    return out.filter { !$0.ids.isEmpty }
  }

  /// the old places with the new rows: what is gone leaves, what is new comes in where it belongs
  private func still(_ old: [ListSection], _ fresh: [ListSection]) -> [ListSection] {
    let every = Set(fresh.flatMap { $0.ids + $0.topics.values.flatMap { $0 } }), had = Set(old.flatMap { $0.ids + $0.topics.values.flatMap { $0 } })
    func merge(_ a: [ChatID], _ b: [ChatID]) -> [ChatID] {
      var out = a.filter(every.contains)
      for (i, id) in b.enumerated() where !had.contains(id) { out.insert(id, at: min(i, out.count)) }
      return out
    }
    var out = old.map { o in
      var s = o
      let f = fresh.first { $0.id == o.id }
      s.ids = merge(o.ids, f?.ids ?? [])
      for id in s.ids {
        let now = fresh.lazy.compactMap { $0.topics[id] }.first ?? []
        let t = merge(o.topics[id] ?? [], now)
        s.topics[id] = t.isEmpty ? nil : t
      }
      return s
    }
    for (i, f) in fresh.enumerated() where !old.contains(where: { $0.id == f.id }) {
      var s = f
      s.ids = f.ids.filter { !had.contains($0) }
      if !s.ids.isEmpty { out.insert(s, at: min(i, out.count)) }
    }
    return out.filter { !$0.ids.isEmpty }
  }

  // ── what a person does to the list ──
  func move(pin id: ChatID, by n: Int, _ store: OracleStore) {
    store.files.update { s in
      guard let i = s.pinned.firstIndex(of: id), s.pinned.indices.contains(i + n) else { return }
      s.pinned.swapAt(i, i + n)
    }
    kept = []
    moved += 1
  }
  func hide(_ c: Chat, _ nav: Nav) {
    wasOpen = nav.chat == c.id
    nav.store.hide(c.id)
    if wasOpen { nav.go(c.parent ?? nav.store.recent.first?.id) }
    hidden = c
    Task { try? await Task.sleep(for: .seconds(8)); if self.hidden?.id == c.id { self.hidden = nil } }
  }
  func unhide(_ nav: Nav) {
    guard let c = hidden else { return }
    nav.store.unhide(c.id)
    hidden = nil
    if wasOpen { nav.go(c.id) }
  }
  /// a key of the search field
  func key(_ k: KeyField.Key, _ nav: Nav) -> Bool {
    let ids = ListOrder.ids(nav)
    switch k {
    case .up, .down:
      guard !nav.words.isEmpty, !ids.isEmpty else { return false }
      picked = (min(picked, ids.count - 1) + (k == .up ? ids.count - 1 : 1)) % ids.count
      return true
    case .take:
      guard !nav.words.isEmpty, !ids.isEmpty else { return true }
      let id = ids[min(picked, ids.count - 1)]
      nav.words = ""
      nav.go(id)
      return true
    case .escape: nav.words = ""; nav.focus.take(); return true
    case .backspaceOnEmpty: return false
    }
  }
}
