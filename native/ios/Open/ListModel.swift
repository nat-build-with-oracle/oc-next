import Foundation
import OracleCore
import OracleKit

/// one line of the list
struct ListRow: Identifiable, Equatable {
  /// needs: with an answer button. topic(marker): under the pinned faces, so it shows whose it is
  enum Shape: Equatable { case chat, needs, topic(marker: Bool), more(Int, open: Bool), fleet }
  var id: String, chat: Chat, shape: Shape
  init(_ chat: Chat, _ shape: Shape) { self.chat = chat; self.shape = shape; if case .more = shape { id = "more:" + chat.id } else { id = chat.id } }
}

struct ListSection: Identifiable, Equatable {
  enum Kind { case needs, pins, folder, plain, found }
  /// also the name Nav remembers it by
  var id: String, kind: Kind, title: String
  var rows: [ListRow] = [], pins: [Chat] = [], faces: [Face] = []
  var total = 0, unread = 0, needs = false, working = false, open = true
  /// what Nav goes by when nobody has folded it yet
  var weight = 0
}

/// the list, top to bottom. The view draws it and ⌘1…⌘9 count it, so both always agree
@MainActor enum ListModel {
  private static func home(_ c: Chat, all: Bool) -> String {
    if c.needsYou || JustAnswered.shared.held[c.id] != nil { return "needs" }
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
  /// newest first; the ones never used last, a team's lead before the others
  private static func newest(_ a: Chat, _ b: Chat) -> Bool {
    func when(_ c: Chat) -> Date { c.last == nil && c.kind != .topic && c.state == .asleep ? .distantPast : c.at ?? .distantPast }
    let x = when(a), y = when(b)
    return x != y ? x > y : a.leads != b.leads ? a.leads : a.name.localizedStandardCompare(b.name) == .orderedAscending
  }

  static func sections(_ nav: Nav) -> [ListSection] {
    let store = nav.store
    let every = store.chats.values.filter { $0.kind != .bot || $0.team != nil }
    let by = Dictionary(grouping: every) { home($0, all: nav.team == nil) }
    let topics = by["topics"] ?? []

    func rows(_ chats: [Chat], _ shape: ListRow.Shape) -> [ListRow] { chats.flatMap { [ListRow($0, shape)] + under($0, nav, topics, marker: false) } }
    func folder(_ id: String, _ title: String, _ chats: [Chat], faces: [Face] = [], weight: Int? = nil, shape: ListRow.Shape = .chat) -> ListSection? {
      guard !chats.isEmpty else { return nil }
      let w = weight ?? chats.count, names = Set(chats.map(\.id))
      let all = chats + topics.filter { $0.parent.map(names.contains) ?? false }
      var s = ListSection(id: id, kind: .folder, title: title, faces: faces, total: chats.count, weight: w)
      s.unread = all.filter { $0.unread && !$0.muted }.count
      s.needs = all.contains(where: \.needsYou)
      s.working = all.contains(where: \.state.isWorking)
      s.open = !nav.isFolded(id, count: w)
      if s.open { s.rows = rows(chats.sorted(by: newest), shape) }
      return s
    }

    var out: [ListSection] = []
    let mine = nav.team.map { Set(store.bots(of: $0).map(\.id)) }
    func isHere(_ c: Chat) -> Bool {
      guard let mine else { return true }
      return nav.team == Scope.fleet ? c.kind == .session : mine.contains(c.id) || c.parent.map(mine.contains) == true || c.kind == .group && c.team == nav.team
    }
    let waits = (by["needs"] ?? []).filter(isHere)
    if !waits.isEmpty { out.append(ListSection(id: "needs", kind: .needs, title: L("รอคุณอยู่", "Waiting for you"), rows: JustAnswered.shared.order(waits).map { ListRow($0, .needs) }, total: waits.filter(\.needsYou).count)) }
    if let id = nav.team, let mine {
      if id == Scope.fleet {
        out.append(ListSection(id: "fleet", kind: .plain, title: Say.runningHere, rows: rows((by["fleet"] ?? []).sorted(by: newest), .fleet)))
        return out
      }
      out.append(ListSection(id: "team", kind: .plain, title: "", rows: rows(every.filter { mine.contains($0.id) && home($0, all: false) != "needs" }.sorted(by: newest), .chat)))
      if let g = folder("groups", L("กลุ่ม", "Groups"), (by["groups"] ?? []).filter { $0.team == id }) { out.append(g) }
      return out
    }
    if let p = by["pins"] {
      let place = Dictionary(store.files.state.pinned.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
      let pins = p.sorted { (place[$0.id] ?? .max, $0.id) < (place[$1.id] ?? .max, $1.id) }
      out.append(ListSection(id: "pins", kind: .pins, title: "", rows: pins.flatMap { under($0, nav, topics, marker: true) }, pins: pins))
    }
    // the person's own oracles first, then the teams somebody works with. Teams nobody has written to yet come closed, near
    // the end: there can be many of them. On a computer connected a moment ago they are all there is, and stand open
    if let f = folder("oracles", L("Oracle", "Oracles"), by["oracles"] ?? [], weight: 1) { out.append(f) }
    let teams = store.teams.compactMap { t in (by["team:" + t.id]).map { (t, $0) } }
    func faces(_ t: Team) -> [Face] { t.bots.prefix(4).compactMap { store.chat($0)?.face } }
    func used(_ c: [Chat]) -> Bool { c.contains { $0.last != nil || $0.state != .asleep } }
    for (t, c) in teams where used(c) { if let f = folder("team:" + t.id, t.name, c, faces: faces(t)) { out.append(f) } }
    if let f = folder("groups", L("กลุ่ม", "Groups"), by["groups"] ?? []) { out.append(f) }
    let isFirst = out.isEmpty
    for (t, c) in teams where !used(c) { if let f = folder("team:" + t.id, t.name, c, faces: faces(t), weight: isFirst ? 1 : 99) { out.append(f) } }
    if let f = folder("fleet", "Fleet", by["fleet"] ?? [], shape: .fleet) { out.append(f) }
    return out
  }

  /// under the open chat's oracle, and under any oracle whose topics have news or work: at most four until asked
  private static func under(_ c: Chat, _ nav: Nav, _ every: [Chat], marker: Bool) -> [ListRow] {
    guard c.kind == .oracle else { return [] }
    let mine = every.filter { $0.parent == c.id }
    guard !mine.isEmpty, nav.chat == c.id || nav.current?.parent == c.id || mine.contains(where: { $0.unread || $0.state.isWorking }) else { return [] }
    let sorted = mine.sorted(by: newest), all = !nav.isFolded("topics:" + c.id, count: 9)
    var shown = sorted.count <= 5 || all ? sorted : Array(sorted.prefix(4))
    if let on = nav.chat, !shown.contains(where: { $0.id == on }), let t = sorted.first(where: { $0.id == on }) { shown[shown.count - 1] = t }
    return shown.map { ListRow($0, .topic(marker: marker)) } + (sorted.count > 5 ? [ListRow(c, .more(sorted.count - 4, open: all))] : [])
  }

  // ── search ──
  static func found(_ nav: Nav) -> ListSection {
    let words = nav.words.trimmingCharacters(in: .whitespaces), store = nav.store
    let all = store.find(words)
    return ListSection(id: "found", kind: .found, title: words.isEmpty ? L("ล่าสุด", "Recent") : L("พบ \(all.count) แชท", all.count == 1 ? "1 chat" : "\(all.count) chats"), rows: all.prefix(60).map { ListRow($0, $0.kind == .session ? .fleet : .chat) }, total: all.count)
  }
}

/// the chats as the list shows them, top to bottom (⌘1…⌘9 and ⌥⌘↑↓ follow it)
@MainActor enum ListOrder {
  static func ids(_ nav: Nav) -> [ChatID] {
    var seen: Set<ChatID> = []
    let all = nav.words.isEmpty ? ListModel.sections(nav) : [ListModel.found(nav)]
    return all.flatMap { $0.pins + $0.rows.filter { if case .more = $0.shape { false } else { true } }.map(\.chat) }.map(\.id).filter { seen.insert($0).inserted }
  }
}
