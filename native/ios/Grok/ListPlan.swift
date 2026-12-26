import OracleCore
import OracleKit
import SwiftUI

/// one part of the list: whose rows, in which order
struct ListPart: Identifiable {
  enum Kind { case needs, pinned, chats, team, groups, fleet }
  let id: String, kind: Kind, title: String
  var chats: [Chat]
  /// nobody else is in the list: a team just paired, before anybody was written to
  var isAlone = false
  /// a team and the running sessions always carry their word
  var isNamed: Bool { kind == .team || kind == .fleet }
  /// and it opens and closes them, where that makes room for somebody
  var folds: Bool { isNamed && !isAlone }
}

/// one line of the list as it is drawn
enum ListLine: Identifiable {
  case word(ListPart, folded: Bool)
  case chat(Chat, ListPart.Kind)
  case topic(Chat)
  /// the other topics of an oracle: how many, and whether they are shown now
  case topics(of: ChatID, Int, open: Bool)
  case session(Chat)
  var id: String {
    switch self { case .word(let p, _): "word " + p.id; case .topics(let o, _, _): "topics " + o; case .chat(let c, _), .topic(let c), .session(let c): c.id }
  }
  var chat: Chat? { switch self { case .word, .topics: nil; case .chat(let c, _), .topic(let c), .session(let c): c } }
}

/// what the list shows, top to bottom
@MainActor enum ListPlan {
  /// nobody to write to
  static func isEmpty(_ store: OracleStore) -> Bool { store.recent.isEmpty && store.fleet.isEmpty && store.teams.allSatisfy(\.bots.isEmpty) }

  /// the same order for the shortcuts of a keyboard (⌘1 to ⌘9, ⌥⌘↑ ↓)
  static func order(_ nav: Nav) -> [ChatID] { lines(nav).compactMap { $0.chat?.id } }

  static func lines(_ nav: Nav) -> [ListLine] {
    let store = nav.store
    var used: Set<ChatID> = [], out: [ListLine] = []
    let parts = parts(store, &used)
    for p in parts {
      let folded = p.folds && nav.isFolded(p.id, count: p.chats.count)
      if parts.count > 1 || p.isNamed { out.append(.word(p, folded: folded)) }
      // a closed part still shows the chat one is in, and whoever waits stands on top anyway
      for c in p.chats where !folded || (nav.isSplit && c.id == nav.chat) {
        if p.kind == .fleet { out.append(.session(c)); continue }
        out.append(.chat(c, p.kind))
        if c.kind == .oracle { out += topics(store.topics(of: c.id).filter { !used.contains($0.id) }, of: c.id, nav) }
      }
    }
    return out
  }

  /// topics with something to tell are always there, and the last few of today: what one just talked about must not be gone.
  /// The rest is one quiet line that opens; a line that hides only one row would save nothing, so then the row itself stands there
  private static func topics(_ all: [Chat], of oracle: ChatID, _ nav: Nav) -> [ListLine] {
    let today = Set(all.filter { ($0.at ?? .distantPast) > .now - 86_400 }.prefix(3).map(\.id))
    let alive = all.filter { $0.unread || $0.state.isWorking || $0.state == .failed || $0.draft != nil || $0.id == nav.chat || today.contains($0.id) }
    let rest = all.count - alive.count
    guard rest > 1 else { return all.map { .topic($0) } }
    let open = !nav.isFolded("topics:\(oracle)", count: .max)
    return (open ? all : alive).map { .topic($0) } + [.topics(of: oracle, rest, open: open)]
  }

  private static func parts(_ store: OracleStore, _ used: inout Set<ChatID>) -> [ListPart] {
    var had: Set<ChatID> = []
    func take(_ c: [Chat]) -> [Chat] { c.filter { had.insert($0.id).inserted } }
    let needs = take(store.needsYou), pinned = take(store.files.state.pinned.compactMap { store.chat($0) })
    // your own oracles and groups are taken first: a closed team must never hide one of them
    let chats = take(store.oracles), groups = take(store.groups)
    var out = [
      ListPart(id: "needs", kind: .needs, title: L("รอคุณ", "Needs you"), chats: needs),
      ListPart(id: "pinned", kind: .pinned, title: L("ปักหมุด", "Pinned"), chats: pinned),
      ListPart(id: "chats", kind: .chats, title: L("แชท", "Chats"), chats: chats),
    ]
    for t in store.teams { out.append(ListPart(id: "team:\(t.id)", kind: .team, title: t.name, chats: take(store.bots(of: t.id)))) }
    out.append(ListPart(id: "groups", kind: .groups, title: L("กลุ่ม", "Groups"), chats: groups))
    out.append(ListPart(id: "fleet", kind: .fleet, title: Say.runningHere, chats: take(store.fleet)))
    used = had
    out.removeAll(where: \.chats.isEmpty)
    if out.count == 1 { out[0].isAlone = true }
    return out
  }

  /// the pins as one sees them: whoever waits stands on top of everybody instead
  static func pins(_ store: OracleStore) -> [ChatID] { store.files.state.pinned.filter { store.chat($0)?.needsYou == false } }
  /// a pinned chat goes to the other side of the one it is seen next to
  static func move(pin id: ChatID, past other: ChatID, _ store: OracleStore) {
    store.files.update { s in
      guard let from = s.pinned.firstIndex(of: id), let to = s.pinned.firstIndex(of: other) else { return }
      s.pinned.insert(s.pinned.remove(at: from), at: to)
    }
  }
}

/// a topic or a group that was just taken off the list: for a moment the list offers the way back
@MainActor @Observable final class Hidden {
  static let shared = Hidden()
  private(set) var chat: Chat?
  func hide(_ c: Chat, _ nav: Nav) {
    nav.closeLayers()
    let wasOpen = nav.chat == c.id
    nav.store.hide(c.id)
    // a phone shows the list, where the way back stands; beside the list the next chat opens
    if wasOpen { nav.go(c.parent ?? nav.store.recent.first?.id, inFront: nav.isSplit); nav.isInChat = nav.isSplit }
    withAnimation { chat = c }
    Task { try? await Task.sleep(for: .seconds(8)); if self.chat?.id == c.id { withAnimation { self.chat = nil } } }
  }
  func undo(_ nav: Nav) { if let c = chat { nav.store.unhide(c.id); withAnimation { chat = nil } } }
}
