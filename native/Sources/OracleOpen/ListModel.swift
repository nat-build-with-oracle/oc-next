import Foundation
import OracleCore
import OracleKit

/// one line of the list
struct ListRow: Identifiable, Equatable {
  /// needs: with an answer button. marker: a topic under the pinned faces, so it shows whose it is
  enum Shape: Equatable { case chat, needs, tile, topic(marker: Bool), more(Int, open: Bool), fleet }
  var id: String, chat: Chat, shape: Shape
  init(_ chat: Chat, _ shape: Shape) { self.chat = chat; self.shape = shape; if case .more = shape { id = "more:" + chat.id } else { id = chat.id } }
}

struct ListSection: Identifiable, Equatable {
  enum Kind { case needs, pins, folder, plain, found }
  /// also the name Nav remembers it by
  var id: String, kind: Kind, title: String, symbol = "folder"
  var rows: [ListRow] = []
  var total = 0, unread = 0, needs = false, working = false, open = true
  /// what Nav goes by when nobody has folded it yet
  var weight = 0
}

/// the list, top to bottom. The view draws it and ⌘1…⌘9 count it, so both always agree.
/// While the pointer moves over the list no row changes its place: not its section, not its order, and an answered
/// request leaves only afterwards. Otherwise a second click would hit the next request.
@MainActor @Observable final class ListModel {
  static let shared = ListModel()
  /// the pointer is over the list and has moved lately
  private(set) var still = false
  /// faces only: then the search words do not filter
  var compact = false
  @ObservationIgnored private var moved = Date.distantPast
  @ObservationIgnored private var place: [ChatID: String] = [:]
  @ObservationIgnored private var steady: [String: Steady] = [:]
  @ObservationIgnored private var topicsOf: Set<ChatID> = []
  @ObservationIgnored private var scope: String?

  func pointer(_ here: Bool) {
    moved = here ? .now : .distantPast
    if !here { still = false; return }
    guard !still else { return }
    still = true
    // a pointer that only rests there must not hold the list for an hour
    Task { while still { try? await Task.sleep(for: .seconds(1)); if Date.now.timeIntervalSince(moved) > 4 { still = false } } }
  }

  private func home(_ c: Chat, all: Bool) -> String {
    if c.needsYou { return "needs" }
    if all, c.pinned, c.kind != .session { return "pins" }
    switch c.kind {
    case .topic: return "topics"
    case .group: return "groups"
    case .session: return "fleet"
    // one's own stay together, also those that are in a team: a large team comes closed and would hide them
    case .oracle: return "oracles"
    case .bot: return c.team.map { "team:" + $0 } ?? "oracles"
    }
  }
  private func order(_ key: String, _ chats: [Chat], _ hold: Bool) -> [Chat] {
    if steady[key] == nil { steady[key] = Steady() }
    return steady[key]!.order(chats, still: hold)
  }
  /// newest first; the ones never used last, a team's lead before the others
  private func newest(_ a: Chat, _ b: Chat) -> Bool {
    func when(_ c: Chat) -> Date { c.last == nil && c.kind != .topic && c.state == .asleep ? .distantPast : c.at ?? .distantPast }
    let x = when(a), y = when(b)
    return x != y ? x > y : a.leads != b.leads ? a.leads : a.name.localizedStandardCompare(b.name) == .orderedAscending
  }

  func sections(_ nav: Nav) -> [ListSection] {
    let store = nav.store
    let words = nav.words.trimmingCharacters(in: .whitespaces)
    if !words.isEmpty, !compact { return found(words, store) }
    let hold = still && scope == nav.team
    scope = nav.team
    let every = store.chats.values.filter { $0.kind != .bot || $0.team != nil }
    var now: [ChatID: String] = [:]
    for c in every { now[c.id] = (hold ? place[c.id] : nil) ?? home(c, all: nav.team == nil) }
    place = now
    let by = Dictionary(grouping: every) { now[$0.id]! }
    let had = hold ? topicsOf : []
    topicsOf = []

    func rows(_ key: String, _ chats: [Chat], _ shape: ListRow.Shape) -> [ListRow] {
      order(key, chats, hold).flatMap { [ListRow($0, shape)] + topics(of: $0, nav, by["topics"] ?? [], had, hold, marker: false) }
    }
    func folder(_ id: String, _ title: String, _ chats: [Chat], symbol: String = "folder", weight: Int? = nil, shape: ListRow.Shape = .chat) -> ListSection? {
      guard !chats.isEmpty else { return nil }
      let w = weight ?? chats.count, names = Set(chats.map(\.id))
      let under = chats + (by["topics"] ?? []).filter { $0.parent.map(names.contains) ?? false }
      var s = ListSection(id: id, kind: .folder, title: title, symbol: symbol, total: chats.count, weight: w)
      s.unread = under.filter { $0.unread && !$0.muted }.count
      s.needs = under.contains(where: \.needsYou)
      s.working = under.contains(where: \.state.isWorking)
      s.open = !nav.isFolded(id, count: w)
      if s.open { s.rows = rows(id, chats.sorted(by: newest), shape) }
      return s
    }

    var out: [ListSection] = []
    if let n = by["needs"] {
      let first = store.needsYou.map(\.id)
      let sorted = n.sorted { (first.firstIndex(of: $0.id) ?? .max, $0.id) < (first.firstIndex(of: $1.id) ?? .max, $1.id) }
      out.append(ListSection(id: "needs", kind: .needs, title: L("รอคุณอยู่", "Waiting for you"), rows: rows("needs", sorted, .needs), total: n.count))
    }
    if let id = nav.team {
      if id == Scope.fleet {
        out.append(ListSection(id: "fleet", kind: .plain, title: "", rows: rows("fleet", (by["fleet"] ?? []).sorted(by: newest), .fleet)))
        return out
      }
      let team = store.bots(of: id).filter { now[$0.id] != "needs" }
      out.append(ListSection(id: "team", kind: .plain, title: "", rows: rows("only:" + id, team.sorted(by: newest), .chat)))
      if let g = folder("groups", L("กลุ่ม", "Groups"), (by["groups"] ?? []).filter { $0.team == id }, symbol: "number") { out.append(g) }
      return out
    }
    if let p = by["pins"] {
      let place = Dictionary(store.files.state.pinned.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
      let pins = p.sorted { (place[$0.id] ?? .max, $0.id) < (place[$1.id] ?? .max, $1.id) }
      out.append(ListSection(id: "pins", kind: .pins, title: "", rows: pins.map { ListRow($0, .tile) } + pins.flatMap { topics(of: $0, nav, by["topics"] ?? [], had, hold, marker: true) }))
    }
    // the person's own oracles first, then the teams somebody works with. Teams nobody has written to yet come closed, near
    // the end: there can be many of them
    if let f = folder("oracles", L("Oracle", "Oracles"), by["oracles"] ?? [], symbol: "person.crop.square", weight: 1) { out.append(f) }
    let teams = store.teams.compactMap { t in (by["team:" + t.id]).map { (t, $0) } }
    func used(_ c: [Chat]) -> Bool { c.contains { $0.last != nil || $0.state != .asleep } }
    for (t, c) in teams where used(c) { if let f = folder("team:" + t.id, t.name, c) { out.append(f) } }
    if let f = folder("groups", L("กลุ่ม", "Groups"), by["groups"] ?? [], symbol: "number") { out.append(f) }
    for (t, c) in teams where !used(c) { if let f = folder("team:" + t.id, t.name, c, weight: 99) { out.append(f) } }
    if let f = folder("fleet", "Fleet", by["fleet"] ?? [], symbol: "terminal", shape: .fleet) { out.append(f) }
    return out
  }

  /// under the open chat's oracle, and under any oracle whose topics have news or work: at most four until asked
  private func topics(of c: Chat, _ nav: Nav, _ every: [Chat], _ had: Set<ChatID>, _ hold: Bool, marker: Bool) -> [ListRow] {
    guard c.kind == .oracle else { return [] }
    let mine = every.filter { $0.parent == c.id }
    guard !mine.isEmpty, nav.chat == c.id || nav.current?.parent == c.id || had.contains(c.id) || mine.contains(where: { $0.unread || $0.state.isWorking }) else { return [] }
    topicsOf.insert(c.id)
    let sorted = order("topics:" + c.id, mine.sorted(by: newest), hold)
    let all = !nav.isFolded("topics:" + c.id, count: 9)
    var shown = sorted.count <= 5 || all ? sorted : Array(sorted.prefix(4))
    if let on = nav.chat, !shown.contains(where: { $0.id == on }), let t = sorted.first(where: { $0.id == on }) { shown[shown.count - 1] = t }
    return shown.map { ListRow($0, .topic(marker: marker)) } + (sorted.count > 5 ? [ListRow(c, .more(sorted.count - 4, open: all))] : [])
  }

  /// "@name": whom to start a new topic with
  static func isNewTopic(_ words: String) -> Bool { words.trimmingCharacters(in: .whitespaces).hasPrefix("@") }
  private func found(_ words: String, _ store: OracleStore) -> [ListSection] {
    if Self.isNewTopic(words) {
      let w = String(words.dropFirst())
      let who = (w.isEmpty ? store.oracles : store.find(w)).filter { $0.kind == .oracle }
      return [ListSection(id: "found", kind: .found, title: L("เริ่มเรื่องใหม่กับ", "New topic with"), rows: who.prefix(30).map { ListRow($0, .chat) }, total: who.count)]
    }
    let all = store.find(words)
    return [ListSection(id: "found", kind: .found, title: L("พบ \(all.count) แชท", all.count == 1 ? "1 chat" : "\(all.count) chats"), rows: all.prefix(60).map { ListRow($0, $0.kind == .session ? .fleet : .chat) }, total: all.count)]
  }
}

/// the chats as the list shows them, top to bottom (⌘1…⌘9 and ⌥⌘↑↓ follow it)
@MainActor enum ListOrder {
  static func ids(_ nav: Nav) -> [ChatID] {
    var seen: Set<ChatID> = []
    return ListModel.shared.sections(nav).flatMap(\.rows).compactMap { r in
      if case .more = r.shape { return nil }
      return seen.insert(r.chat.id).inserted ? r.chat.id : nil
    }
  }
}
