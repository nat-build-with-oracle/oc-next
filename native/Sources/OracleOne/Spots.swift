import OracleCore
import OracleKit
import SwiftUI

// Where the oracles are, for every view of Oracle One. The iPad app (ios/One) has this file, too.

/// where an oracle is, on one computer in one account: the chat in its own folder, and its side jobs there
@MainActor struct Spot: Identifiable {
  let id: String
  /// "garden", "garden ada"
  let name: String
  let host: String
  let session: String
  /// the chat in the oracle's own folder; nil where there are side jobs only
  var main: ChatRow?
  var jobs: [ChatRow] = []
  var rows: [ChatRow] { (main.map { [$0] } ?? []) + jobs }
  /// the one that speaks for this place where side jobs are not told: the main chat, else the one that was talked to last
  var front: ChatRow? { main ?? jobs.max { $0.talked < $1.talked } }
  /// its side jobs show in the tree: this one's alone (Nav.fold)
  var key: String { "jobs:\(rows.first?.soul.id ?? ""):\(id)" }
  /// They show in any case: where all of them are told, where no chat stands over them, and while one of them is the open one
  func mustShow(_ nav: Nav) -> Bool { nav.showsJobs || main == nil || (nav.page != .all && jobs.contains { $0.id == nav.chat }) }
  func shows(_ nav: Nav) -> Bool { mustShow(nav) || nav.isFolded(key) }
  /// the rows it has in the tree now
  func told(_ nav: Nav) -> [ChatRow] { shows(nav) ? rows : [front].compactMap { $0 } }
  /// where this chat is
  static func all(soul id: ChatID, _ nav: Nav) -> Spot? { Here.board.soul(of: id).flatMap { all($0, nav).first { $0.rows.contains { $0.id == id } } } }

  /// this computer first, then the others by name; on each one's own account first
  static func all(_ s: Soul, _ nav: Nav, on host: String? = nil) -> [Spot] {
    var out: [Spot] = []
    for b in s.bodies where host == nil || b.host == host {
      let r = ChatRow(s, b, nav), key = b.pane.isEmpty ? "\(b.host)/asleep" : b.place, own = b.worktree == nil
      let i = out.firstIndex { $0.id == key } ?? { out.append(Spot(id: key, name: Here.home(b), host: b.host, session: b.hsession)); return out.count - 1 }()
      if own, out[i].main == nil { out[i].main = r } else { out[i].jobs.append(r) }
    }
    let here = Here.board.accounts.first { $0.account.isHere }?.host
    return out.enumerated().sorted { ($0.element.host == here ? 0 : 1, $0.element.host, $0.offset) < ($1.element.host == here ? 0 : 1, $1.element.host, $1.offset) }.map(\.element)
  }
  /// what a chat is called under its computer. Two in one folder: by what the terminal says it is about, and the pane only where nothing
  /// else tells them apart
  func title(_ r: ChatRow) -> String {
    func own(_ x: ChatRow) -> String { Here.job(x.body) ?? L("แชทหลัก", "Main chat") }
    func called(_ x: ChatRow) -> String { rows.contains { $0.id != x.id && own($0) == own(x) } && x.body.title.contains(" ") ? x.body.title : own(x) }
    // the very same talk, open a second time
    if r.body.isTwin, r.id != main?.id { return L("แชทเดียวกัน · \(r.body.pane)", "Same chat · \(r.body.pane)") }
    let mine = called(r)
    return rows.contains { $0.id != r.id && called($0) == mine } ? "\(mine) · \(r.body.name ?? r.body.pane)" : mine
  }
  /// newest talk first, then by name
  static func order(_ souls: [Soul], _ nav: Nav) -> [Soul] {
    var last: [String: Double] = [:]
    for s in souls { for b in s.bodies where nav.team == nil || b.host == nav.team { last[s.id] = max(last[s.id] ?? 0, Talked.time(b, nav.store.chat(b.chat), in: s)) } }
    return souls.sorted { a, b in
      let x = last[a.id] ?? 0, y = last[b.id] ?? 0
      return x != y ? x > y : a.name.localizedStandardCompare(b.name) == .orderedAscending
    }
  }
}

/// the side jobs under a place in the tree: how many there are, and whether they show. nil: there are none, or they show in any case
@MainActor struct TreeJobs {
  let count: Int, isOpen: Bool, fold: () -> Void
  init?(_ p: Spot, _ nav: Nav) {
    guard !p.jobs.isEmpty, !p.mustShow(nav) else { return nil }
    let key = p.key
    (count, isOpen, fold) = (p.jobs.count, nav.isFolded(key), { nav.fold(key) })
  }
  var words: String { isOpen ? L("ซ่อนงานแยก \(count)", count == 1 ? "Hide 1 side job" : "Hide \(count) side jobs") : L("แสดงงานแยก \(count)", count == 1 ? "Show 1 side job" : "Show \(count) side jobs") }
}

/// an oracle in the tree: the chats it is told with, and whether they show. Open where something goes on, until somebody says otherwise
@MainActor struct TreeNode {
  let spots: [Spot], rows: [ChatRow], isOpen: Bool, key: String
  init(_ s: Soul, _ nav: Nav) {
    spots = Spot.all(s, nav, on: nav.team)
    rows = spots.flatMap { $0.told(nav) }
    let since = (Date.now.timeIntervalSince1970 - 2 * 86_400) * 1000, lately = rows.contains { $0.needs || $0.works || $0.talked > since }
    key = "tree:\(s.id):\(lately)"
    isOpen = rows.count > 1 && lately != nav.isFolded(key)
  }
  /// the most pressing chat: it still shows when the oracle is folded
  var pressing: ChatRow? { rows.first(where: \.needs) ?? rows.first(where: \.works) ?? rows.first(where: \.unread) }
}

/// a computer with all its accounts
@MainActor struct PlaceHost: Identifiable {
  let id: String
  let accounts: [AccountState]
  let bodies: [OracleCore.Body]
  var needs: Bool { bodies.contains { $0.status == "blocked" } }
  /// no account there answers
  var lost: Bool { !accounts.isEmpty && accounts.allSatisfy { if case .failed = $0.answer { true } else { false } } }
  static func all() -> [PlaceHost] {
    let b = Here.board, bodies = Dictionary(grouping: b.souls.flatMap(\.bodies), by: \.host)
    var seen: Set<String> = []
    // this computer stands first (the board has it so), then the others by name
    let names = (b.accounts.map(\.host) + bodies.keys.sorted()).filter { !$0.isEmpty && seen.insert($0).inserted }
    return names.map { h in PlaceHost(id: h, accounts: b.accounts.filter { $0.host == h }, bodies: bodies[h] ?? []) }
  }
  var words: String {
    ([id] + accounts.map { a in
      if case .failed(let why) = a.answer { return L("\(a.user): ติดต่อไม่ได้ (\(Say.silence(why)))", "\(a.user): no answer (\(Say.silence(why)))") }
      if let q = Say.quiet(a) { return "\(a.user): \(q)" }
      return L("\(a.user): \(a.bodies) แชท", a.bodies == 1 ? "\(a.user): 1 chat" : "\(a.user): \(a.bodies) chats")
    }).joined(separator: "\n")
  }
}
