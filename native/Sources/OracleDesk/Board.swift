import OracleCore
import OracleKit
import SwiftUI

// The board: the same notes and issues as in the list of the level Tasks, in five columns. In which one a card stands follows from what is true (Column in Notes.swift): a label,
// an open pull request, whoever it was given to. So a card is not taken from column to column with the hand. How it looks is in BoardPage.swift, the still page in BoardFile.swift

extension Column {
  @MainActor var words: String { switch self { case .waiting: L("รอคุณ", "Waits for you"); case .todo: L("ยังไม่มีคนทำ", "To do"); case .doing: L("กำลังทำ", "Doing"); case .review: L("รอตรวจ", "Review"); case .done: L("เสร็จใน 7 วัน", "Done in 7 days") } }
  @MainActor var empty: String { switch self { case .waiting: L("ไม่มีอะไรรอคุณ", "Nothing waits for you"); case .todo: L("ไม่มีงานค้าง", "Nothing is left to do"); case .doing: L("ยังไม่มีใครรับไปทำ", "Nobody has taken a card"); case .review: L("ไม่มีงานรอตรวจ", "No pull request is open"); case .done: L("ยังไม่มี", "Nothing yet") } }
  var ink: Color { switch self { case .waiting: T.needs; case .todo: T.free; case .doing: T.works; case .review: T.accent; case .done: T.done } }
}

struct BoardCard: Identifiable {
  let job: Job, column: Column
  /// whose it is, in Board.of; when something happened to it last; and who does it
  let owner: String, at: Double, who: String?
  var id: String { job.id }
  /// it can be given to somebody: not what the reader is not through with, and not what somebody of ours has or what is done
  let isFree: Bool
}
/// an oracle on the board, by its repository. "": what the person wrote down for themselves
struct BoardOwner: Identifiable { let id: String, name: String, face: Face; var counts: [Column: Int] = [:]; var open: Int { counts.reduce(0) { $0 + ($1.key == .done ? 0 : $1.value) } } }

struct Board {
  var cards: [BoardCard] = [], owners: [BoardOwner] = [], of: [String: BoardOwner] = [:]
  func owner(called word: String) -> BoardOwner? {
    func plain(_ s: String) -> String { let t = s.lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator: "-"); return t.hasSuffix("-oracle") ? String(t.dropLast(7)) : t }
    return of[word.lowercased()] ?? owners.first { [$0.name, ($0.id as NSString).lastPathComponent].contains { plain($0) == plain(word) } }
  }
}

extension Desk {
  var board: Board {
    let week = Note.now - 7 * 86_400_000, names = names, souls = Dictionary(reach.board.souls.map { ($0.id.lowercased(), $0) }, uniquingKeysWith: { a, _ in a })
    let notes = files.notes.values.filter { $0.isOpen || $0.state == .done && $0.changed > week }.sorted { ($1.at, $0.id) < ($0.at, $1.id) }, of = Dictionary(grouping: notes.filter { $0.issue != nil }) { $0.issue!.lowercased() }
    // An issue with whatever notes led to it is one card, open or closed; one that GitHub has not told yet is there, too
    var jobs: [(Job, isDone: Bool)] = [], known: Set<String> = []
    for i in files.issues.issues + (files.issues.closed ?? []).filter({ $0.closed ?? 0 > week }) {
      let k = i.id.lowercased()
      if known.insert(k).inserted { jobs.append((Job(id: k, issue: i, notes: (of[k] ?? []).filter { i.closed != nil || $0.isOpen }, name: i.id), i.closed != nil)) }
    }
    for (k, n) in of where !known.contains(k) { jobs.append((Job(id: k, issue: nil, notes: n, name: n[0].issue), !n.contains(where: \.isOpen))) }
    jobs += notes.filter { $0.issue == nil }.map { (Job(id: $0.id, issue: nil, notes: [$0], name: nil), $0.state == .done) }

    var b = Board()
    for (j, isDone) in jobs {
      let holder = isDone ? nil : holder(j), i = j.issue, asks = j.notes.contains { ($0.state == .asking || $0.state == .proposed) && $0.wish == nil }, by = i?.column ?? .todo
      let column: Column = isDone ? .done : asks ? .waiting : by == .todo && holder != nil ? .doing : by
      let whose = j.repo ?? holder.flatMap { reach.board.soul(of: $0.chat)?.id } ?? j.note?.by ?? "", owner = whose.lowercased()
      if b.of[owner] == nil { let s = souls[owner] ?? soul(called: whose); b.of[owner] = BoardOwner(id: owner, name: owner.isEmpty ? L("คุณ", "You") : s.name, face: s.face(reach.board)) }
      b.of[owner]!.counts[column, default: 0] += 1
      let who = holder.map { names[$0.id] ?? $0.soul } ?? (by == .todo ? nil : i?.taker) ?? i?.who?.joined(separator: ", ")
      b.cards.append(BoardCard(job: j, column: column, owner: owner, at: i?.closed ?? max(i?.changed ?? j.at, i == nil ? j.note?.changed ?? 0 : 0), who: who, isFree: !isDone && holder == nil && (j.isIssue || j.note?.isNew == false)))
    }
    b.cards.sort { ($1.at, $0.id) < ($0.at, $1.id) }
    b.owners = b.of.values.sorted { ($1.open, $0.name, $0.id) < ($0.open, $1.name, $1.id) }
    return b
  }
  /// a card let go over an oracle: the same as "Give it to…". One that is on several computers is asked for
  func drop(_ word: String?, on owner: BoardOwner) -> Bool {
    guard let word, word.hasPrefix(Self.carried), let c = board.cards.first(where: { $0.id == word.dropFirst(Self.carried.count) }), c.isFree, pad.givings[c.id] == nil else { return false }
    guard let s = oracles.first(where: { $0.id.lowercased() == owner.id }) else { return false }
    let homes = homes(s)
    pad.look(c.id)
    if homes.count == 1 { give(c.job, to: homes[0]) } else { pad.wants = s }
    return !homes.isEmpty
  }
  static let carried = "oracle-desk-card:"
}
