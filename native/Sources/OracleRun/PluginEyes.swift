import Foundation
import OracleCore

/// everything the app knows that a plugin could be told, and whose chat each oracle is. key: names the oracle's place for good
public struct PluginSight: Sendable {
  /// soul: whose place it is; team, about: for the one whose menu is open
  public struct Oracle: Sendable { public var key: String, chat: ChatID, agent: PluginAgent, soul = "", team = "", about: String? = nil }
  public var oracles: [Oracle] = [], tasks: [PluginTask] = []
  public init() {}
  /// The same as one plugin sees it, and of it only what it was granted: what nobody reads is not made. own: its name for a key (PluginHost.own)
  func world(_ granted: Set<Want>, lang: String, _ own: (_ letter: String, _ key: String) -> String) -> (world: PluginWorld, who: [String: PluginWho]) {
    var who: [String: PluginWho] = [:]
    let agents: [PluginAgent] = !granted.contains(.agents) ? [] : oracles.map { o -> PluginAgent in
      var a = o.agent
      a.id = own("a", o.key)
      who[a.id] = PluginWho(id: a.id, chat: o.chat, name: a.name, computer: a.computer)
      return a
    }
    // (nobody's menu is open here: HostCalls.menu)
    return (PluginWorld(lang: lang, agents: agents, tasks: !granted.contains(.tasks) ? [] : tasks.map { t -> PluginTask in var t = t; t.id = own("t", t.id); return t }), who)
  }
}

/// Looks at the oracles and the notes for the plugins. It also remembers when each oracle began what it does now, for as long as it keeps looking
@MainActor public final class PluginEyes {
  private let store: OracleStore, board: ReachBoard
  private var began: [String: (state: PluginAgent.State, since: Int?)] = [:], looked = Date.distantPast
  public init(_ store: OracleStore, _ board: ReachBoard) { (self.store, self.board) = (store, board) }
  /// (with a longer pause than this nobody can say when something changed in between)
  static let pause = 20.0
  static let mostTasks = 200

  public func look() -> PluginSight {
    // (Oracle Desk writes into the same file)
    store.files.note([], told: true)
    var out = PluginSight(), now: [String: (state: PluginAgent.State, since: Int?)] = [:], seen: Set<String> = []
    let time = Date.now, isWatching = time.timeIntervalSince(looked) < Self.pause, silent = Set(board.accounts.filter { $0.quiet != nil }.map(\.account))
    for s in board.souls {
      // (one conversation in two panes is one)
      for b in s.bodies where !b.pane.isEmpty && seen.insert(b.session).inserted {
        let chat = store.chat(b.chat), state = Self.state(b, chat, isSilent: silent.contains(b.account)), key = "\(b.spot) \(b.pane)"
        let since: Int? = if let was = began[key], isWatching { was.state == state ? was.since : Int(time.timeIntervalSince1970) } else { Self.since(state, board.sizes[b.id]?.changed ?? b.changed, chat) }
        now[key] = (state, since)
        out.oracles.append(PluginSight.Oracle(key: key, chat: b.chat, agent: PluginAgent(id: "", name: s.name, state: state, computer: b.host, since: since), soul: s.id, team: b.hsession, about: Self.about(b)))
      }
    }
    (began, looked) = (now, time)
    out.tasks = store.files.notes.values.filter(\.isOpen).sorted { ($1.at, $0.id) < ($0.at, $1.id) }.prefix(Self.mostTasks).map { PluginTask(id: $0.id, text: $0.title ?? $0.text, state: $0.state.rawValue) }
    return out
  }
  /// what its terminal says it is about, where that is more than a name: the same words as under its face. No folder, no worktree, and no line of a chat
  private static func about(_ b: Body) -> String? { b.title.contains(" ") || b.title.unicodeScalars.contains { (0x0E00...0x0E7F).contains($0.value) } ? PluginText.short(b.title, most: 80) : nil }
  private static func state(_ b: Body, _ c: Chat?, isSilent: Bool) -> PluginAgent.State {
    if c?.needsYou == true || b.status == "blocked" { return .waiting }
    // (nobody knows whether somebody works on a computer that is silent)
    return b.status == "working" && !isSilent ? .working : b.status == "done" ? .finished : .free
  }
  /// When nobody has watched: what is written somewhere. A question on a terminal's screen has no time, and none is made up for it
  private static func since(_ s: PluginAgent.State, _ changed: Double, _ c: Chat?) -> Int? {
    switch s {
    case .waiting: c?.asks.first { if case .approval = $0.kind { true } else { false } }.map { Int($0.at.timeIntervalSince1970) }
    case .working: if case .working(_, let t)? = c?.state, t.timeIntervalSince1970 > 0 { Int(t.timeIntervalSince1970) } else { nil }
    case .finished, .free: changed > 0 ? Int(changed / 1000) : nil
    }
  }
}

extension ReachBoard {
  /// The oracle whose folder this is, by its id. Only what somebody says of itself: whoever asks could stand in any folder. (A worktree of herdr says only "solis-oracle": it is
  /// the one oracle of that name.) "" for a folder of no oracle that we know, and for one where everybody may stand: whoever runs in the home folder would else have the person's own name, and two
  /// of them would be one
  public func maker(_ folder: String?) -> String {
    guard let folder, !folder.isEmpty, !["/", "/Users", "/tmp", "/private/tmp", "/var/tmp", "/private/var/tmp"].contains(folder), !RealFolder.same(folder, RealFolder.home) else { return "" }
    let key = Soul.key(folder), like = souls.filter { $0.id.hasSuffix("/" + key) }
    return PluginText.short(souls.contains { $0.id == key } ? key : like.count == 1 ? like[0].id : "", most: 100)
  }
}
