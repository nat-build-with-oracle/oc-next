import OracleCore
import OracleKit
import SwiftUI

/// what the views ask about oracles and the places they live in
@MainActor enum Here {
  static var reach: Reach { Boot.shared.reach! }
  static var board: ReachBoard { reach.board }
  /// the account one sits at. The same name on another computer is the same person; only other names are told
  static var me: String { board.accounts.first { $0.account.isHere }?.user ?? "" }
  /// the look the person gave it, else its letters on a colour: the same in every place
  static func face(_ s: Soul) -> Face {
    let f = board.faces[s.id]
    return Face(emoji: f?.image == nil ? letters(s.name) : "", color: f?.color ?? OracleStore.colour(s.name), image: f?.image)
  }
  static func face(_ c: Chat) -> Face { board.soul(of: c.id).map(face) ?? c.face }
  /// two letters tell more than one: "Homekeeper" Ho, "Night Watch" NW
  private static func letters(_ name: String) -> String {
    let w = name.split(separator: " ")
    return w.count > 1 ? w.prefix(2).map { $0.prefix(1).uppercased() }.joined() : name.prefix(1).uppercased() + name.dropFirst().prefix(1).lowercased()
  }
  /// "attic" · "garden ada": the computer, and the account when it is somebody else's
  static func home(_ b: OracleCore.Body) -> String { b.pane.isEmpty || b.user == me ? b.host : "\(b.host) \(b.user)" }
  /// what is done in a worktree: by its folder's name ("move-db-solis-issue7-26dec-sat2026" is "move db #7"), and where that
  /// is only a made-up one, by what the pane is called. nil: the oracle's own folder
  static func job(_ b: OracleCore.Body) -> String? {
    guard let folder = b.worktree else { return nil }
    let known = Set((b.soul as NSString).lastPathComponent.lowercased().split(separator: "-").map(String.init) + ["oracle", me])
    func words(_ s: String) -> String {
      s.replacing(/-\d{1,2}[a-z]{3}-[a-z]{3}\d{4}$/, with: "").split(separator: "-").map(String.init).filter { !known.contains($0.lowercased()) }
        .map { $0.replacing(/^issue(\d+)$/) { "#\($0.1)" } }.joined(separator: " ")
    }
    let own = folder.hasPrefix("worktree-") ? "" : words(folder)
    if !own.isEmpty { return own }
    if let n = b.name.map(words), !n.isEmpty { return n }
    let title = b.title.contains(" ") ? b.title : words(b.title)
    return title.isEmpty ? L("งานแยก", "Side job") : title
  }
  /// the few words behind an oracle's name that tell this chat from its other ones: "attic", "garden · move db #7"
  static func spot(_ b: OracleCore.Body, _ s: Soul) -> String {
    func base(_ x: OracleCore.Body) -> String { [home(x), job(x)].compactMap { $0 }.joined(separator: " · ") }
    let mine = base(b), same = s.bodies.filter { $0.id != b.id && base($0) == mine }
    if same.isEmpty { return mine }
    // two in one place: by the herdr session, and in the same one by the pane
    let told = same.contains { $0.hsession == b.hsession } ? b.pane : b.hsession
    return told.isEmpty ? mine : "\(mine) · \(told)"
  }
  static func spot(_ c: ChatID?) -> String? { board.body(c).flatMap { b in board.soul(of: c).map { spot(b, $0) } } }
  /// an oracle's name for a chat, wherever a kit part would show the terminal's title
  static func name(_ c: Chat) -> String { board.soul(of: c.id)?.name ?? c.about ?? Say.name(c) }
}

/// one line of the list: one chat, that is an oracle in one place. What the line says is what a click opens
@MainActor struct ChatRow: Identifiable {
  let soul: Soul
  let body: OracleCore.Body
  let chat: Chat?
  let pinned: Bool
  /// when one talked here last, ms; 0: never
  let talked: Double
  nonisolated let id: String
  var needs: Bool { chat?.needsYou == true || body.status == "blocked" }
  var works: Bool { body.status == "working" }
  var unread: Bool { chat?.unread == true }
  init(_ s: Soul, _ b: OracleCore.Body, _ nav: Nav) {
    (soul, body, id) = (s, b, b.chat)
    chat = nav.store.chat(b.chat)
    pinned = nav.store.files.state.pinned.contains(Talked.key(b))
    talked = Talked.shared.time(b, chat, in: s)
  }
}

/// When the person last wrote in a chat, or opened one that was not in the list of recent ones. Kept by place and not by session: after a
/// /clear another session goes on in the same pane, and to the person that is the same chat
@MainActor @Observable final class Talked {
  static let shared = Talked()
  private var at: [String: Double]
  @ObservationIgnored private let keeps: Bool
  private init() {
    keeps = !Boot.shared.isStage && !Boot.shared.store.isDemo
    at = keeps ? UserDefaults.standard.dictionary(forKey: "talked") as? [String: Double] ?? [:] : [:]
  }
  static func key(_ b: OracleCore.Body) -> String { "\(b.soul)@\(b.place)" + (b.worktree.map { "#\($0)" } ?? "") }
  func time(_ b: OracleCore.Body, _ c: Chat?, in s: Soul) -> Double {
    let said = (c?.direct?.timeIntervalSince1970 ?? 0) * 1000, key = Self.key(b)
    // of two panes in one place the memory belongs to the one that was written in
    guard said == 0 || !s.bodies.contains(where: { $0.id != b.id && Self.key($0) == key }) else { return said }
    return max(said, at[key] ?? 0)
  }
  func touch(_ b: OracleCore.Body, _ when: Date = .now) {
    at[Self.key(b)] = when.timeIntervalSince1970 * 1000
    // what lies months back is of no use here
    if at.count > 300 { let old = at.values.sorted()[at.count - 300]; at = at.filter { $0.value >= old } }
    if keeps { UserDefaults.standard.set(at, forKey: "talked") }
  }
}

/// the whole list: what waits, whom one talked with last, and everybody by name
@MainActor struct ListOrder {
  static let most = 8
  var needs: [ChatRow] = [], recent: [ChatRow] = [], all: [Soul] = []
  /// what fits the words of the search: single chats, wherever they are
  var found: [ChatRow]?

  init(_ nav: Nav) {
    let host = nav.team, souls = Here.board.souls.filter { s in host == nil || s.bodies.contains { $0.host == host } }
    let rows = souls.flatMap { s in s.bodies.filter { host == nil || $0.host == host }.map { ChatRow(s, $0, nav) } }
    // without the side jobs one chat speaks for each place; the open one stays in any case
    let shown = nav.showsJobs ? nil : Set(souls.flatMap { Spot.all($0, nav, on: host) }.compactMap { $0.front?.id })
    let words = nav.words.lowercased().split(separator: " ").map(String.init)
    if !words.isEmpty {
      // every word has to fit somewhere: "river attic" is River on attic
      func rank(_ r: ChatRow) -> Int? {
        let name = r.soul.name.lowercased(), about = [r.soul.name, r.soul.id, r.body.place, Here.spot(r.body, r.soul), r.body.title, r.body.name ?? ""].joined(separator: " ").lowercased()
        if words.allSatisfy({ about.contains($0) }) { return name.hasPrefix(words[0]) ? 0 : name.contains(words[0]) ? 1 : 2 }
        let said = about + " " + [r.chat?.answer?.text, r.chat?.last?.text].compactMap { $0 }.joined(separator: " ").lowercased()
        return words.allSatisfy { said.contains($0) } ? 3 : nil
      }
      found = rows.compactMap { r in rank(r).map { ($0, r) } }.sorted { ($0.0, -$0.1.talked, $0.1.soul.name, $0.1.id) < ($1.0, -$1.1.talked, $1.1.soul.name, $1.1.id) }.map(\.1)
      return
    }
    needs = rows.filter(\.needs).sorted { ($0.chat?.asks.first?.at ?? .distantFuture, $0.id) < ($1.chat?.asks.first?.at ?? .distantFuture, $1.id) }
    // one conversation that is open in two panes is one chat
    var seen: Set<String> = []
    let talked = rows.filter { !$0.needs && ($0.talked > 0 || $0.pinned || $0.id == nav.chat) && (shown?.contains($0.id) != false || $0.pinned || $0.id == nav.chat) }.sorted { ($0.pinned ? 0 : 1, -$0.talked, $0.id) < ($1.pinned ? 0 : 1, -$1.talked, $1.id) }
      .filter { $0.id == nav.chat || !$0.body.isTwin || ($0.body.session != Here.board.body(nav.chat)?.session && seen.insert($0.body.session).inserted) }
    // the open one stands there however long ago that talk was: one has to see where one is
    let top = max(Self.most, talked.count(where: \.pinned))
    recent = talked.enumerated().filter { $0.offset < top || $0.element.id == nav.chat }.map(\.element)
    all = souls.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
  }
  /// the chats from top to bottom, for ⌘1 to ⌘9 and the way up and down
  func ids(_ nav: Nav) -> [ChatID] {
    if let found { return found.map(\.id) }
    let top = (needs + (nav.asTree ? [] : recent)).map(\.id), there = Set(top)
    let rest = nav.asTree ? OracleTree.order(all, nav).flatMap { Spot.all($0, nav, on: nav.team).flatMap { nav.showsJobs ? $0.rows : [$0.front].compactMap { $0 } }.map(\.id) } : all.filter { $0.bodies.count == 1 }.map { $0.bodies[0].chat }
    return top + rest.filter { !there.contains($0) }
  }
}

extension Nav {
  /// a row's second line. The open chat hears its answer first hand, the list a moment later: here both say the same.
  func line(_ chat: Chat) -> (text: String, tone: Say.Tone) {
    if self.chat == chat.id, !chat.needsYou, let t = conversation?.turn { return (Say.doing(t.doing), .working) }
    var c = chat
    // what it told the person, not what agents said to each other since
    if let a = chat.answer, !chat.needsYou, chat.state != .failed { c.last = a }
    return Say.line(c)
  }
  /// an oracle that is in one place opens there; of one that is in many the person chooses which
  func open(_ s: Soul) {
    let here = s.bodies.filter { team == nil || $0.host == team }
    if here.count == 1 { go(here[0].chat) } else { about = s.id; page = .places }
  }
}
