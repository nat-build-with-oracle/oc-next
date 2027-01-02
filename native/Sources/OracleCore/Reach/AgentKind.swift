import Foundation

// What runs an oracle, and what these apps can do with it: the only place that knows an agent by its name. Everything else asks for what it needs (scripts/kinds.sh sees to that), so a new kind
// is one more entry here. What was tried with each of them, and what came out, stands in docs/plan-other-agents.md

public struct AgentKind: Identifiable, Equatable, Sendable {
  /// as herdr calls it
  public let id: String
  /// as people call it
  public let name: String
  /// what a button, a menu or a script needs of it
  public enum Can: String, CaseIterable, Sendable {
    /// it ends and comes up again in the same conversation
    case sleeps
    /// its model, and how hard it thinks, can be changed for it alone
    case minds
    /// it can have another token than the others of its account
    case tokens
    /// what it weighs, and which servers it has left behind, is known
    case weighs, serves
    /// its chat can be shared with a friend
    case shares
    /// somebody new can be cut from it, in a worktree
    case sprouts
    /// what people write to its bot can be handed to it, and its answer is found
    case mail
    /// a picture goes along as a picture, and not as the path of one
    case pictures
    /// it may ask something while herdr calls it done: its screen is looked at
    case hides
  }
  public let can: Set<Can>
  /// how one sees whether somebody has half-written words in its field
  enum Field: Sendable {
    /// between two lines, and a key puts them aside until ours have gone
    case lines
    /// behind the last "›"; what is dim does not count. No key puts them aside
    case arrow
    /// behind the corner under its status line; what has the grey of its theme does not count. No key puts them aside
    case corner
    /// nobody knows, and it gets our words as ever
    case unknown
  }
  let field: Field

  static let claude = AgentKind(id: "claude", name: "Claude Code", can: Set(Can.allCases), field: .lines)
  /// omx (oh-my-codex) is this one, too: it starts Codex, and herdr sees Codex
  static let codex = AgentKind(id: "codex", name: "Codex", can: [], field: .arrow)
  /// oh-my-pi
  static let omp = AgentKind(id: "omp", name: "omp", can: [], field: .corner)
  public static let all = [claude, codex, omp]
  /// one that nobody here knows is seen and read as far as that goes, and nothing more is offered
  public static func of(_ agent: String) -> AgentKind { all.first { $0.id == agent } ?? AgentKind(id: agent, name: agent, can: [], field: .unknown) }

  /// Words as it wants them typed. In Codex and in omp a last word like "@notes.md", "$skill" or a path opens a list, and the list takes the Return: a space closes it, and the message goes out.
  /// (A command stays as it is: there the list is what runs it)
  func typed(_ words: String) -> String {
    switch field {
    case .arrow, .corner: words.first.map { "/!".contains($0) } == true || words.last?.isWhitespace != false ? words : words + " "
    case .lines, .unknown: words
    }
  }
  /// herdr does not always say which conversation it has: then the files tell that it holds open (Scripts.held)
  var holds: Bool { switch field { case .arrow, .corner: true; case .lines, .unknown: false } }
  /// How it is, where its title knows that better than herdr. omp writes it in front, "π > ...": a wheel at work, a "!" when it asks, and a herdr without its extension calls it idle, or unknown, all
  /// the time. Codex says only that it asks (that a turn of it is over stands in its file: "@@RESTS")
  func status(_ told: String, _ title: String) -> String {
    switch field {
    case .arrow: return title.hasPrefix(Self.asks) ? "blocked" : told
    case .corner:
      guard ["unknown", "idle", "done"].contains(told), let m = title.prefixMatch(of: /π\s+(\S)(\s|$)/) else { return told }
      return m.1 == "!" ? "blocked" : m.1 != ">" ? "working" : told == "unknown" ? "idle" : told
    case .lines, .unknown: return told
    }
  }
  private static let asks = "[ ! ] Action Required"
  /// What its terminal is called says what it is about. What every one of its kind says, and the name of its folder, which stands beside it anyway, say nothing
  func title(_ said: String, in folder: String) -> String {
    let here = (folder as NSString).lastPathComponent
    var t = said
    switch field {
    case .arrow:
      if t.hasPrefix(Self.asks + " | ") { t.removeFirst(Self.asks.count + 3) }
      if t == here { return "" }
      if t.hasSuffix(" | " + here) { t.removeLast(here.count + 3) }
    case .corner:
      // "π > what it is about", at work with a wheel in the place of the sign, and with a "!" when it asks
      if let m = t.prefixMatch(of: /π\s+\S\s+/) { t.removeSubrange(m.range) }
      if t == here { return "" }
    case .lines, .unknown: break
    }
    return t
  }
}

extension Body {
  public var kind: AgentKind { .of(agent) }
  public func can(_ it: AgentKind.Can) -> Bool { kind.can.contains(it) }
  /// Which conversation, for a script: its id, and behind it where its file lies, when that was told ("id:path", the path in hex). omp tells it, and may keep it where nobody would look
  var talk: String { Scripts.talk(session, file) }
}
