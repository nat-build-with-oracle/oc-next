import Foundation

// What runs an oracle, and what these apps can do with it: the only place that knows an agent by its name. Everything else asks for what it needs (scripts/kinds.sh sees to that), so a new kind
// is one more entry here. What was tried with each of them, and what came out, stands in docs/plan-other-agents.md

public struct AgentKind: Identifiable, Equatable, Sendable {
  /// as herdr calls it
  public let id: String
  /// as people call it
  public let name: String
  /// the sign of its card, and the colour behind it
  public let sign: String, colour: PackColour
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
  /// it runs commands without asking, as it comes
  var asksNothing = false
  /// its program: how it is found, ended, and brought back to a conversation
  struct Program: Equatable, Sendable {
    /// as it stands in the list of processes, and who may have started it in its place. What a starter began is taken up again through it
    let name: String
    var starter: String?
    /// typed into its field: it ends
    let bye: String
    /// the word in front of a conversation's id: it goes on with that one
    let again: String
    /// With this switch it keeps its conversation itself. Without it Codex leaves that to a server beside it, and then nobody knows which one it has before something was said
    var alone: String?
    let switches: Switches
  }
  let program: Program
  /// What becomes of the switches of its command line when it is started once more. All others are kept as they stand
  struct Switches: Equatable, Sendable {
    /// Which conversation it was, or what was given to it at its start: that would be said once more. Alone, or with a word behind it
    let gone: Set<String>, goneWith: Set<String>
    /// kept, with one word behind it, or with all up to the next switch
    let one: Set<String>, many: Set<String>
  }

  static let claude = AgentKind(id: "claude", name: "Claude Code", sign: "asterisk", colour: .copper, can: Set(Can.allCases), field: .lines, program: Program(name: "claude", bye: "/exit", again: "--resume", switches: Switches(
    gone: ["--continue", "-c", "--fork-session", "--print", "-p"], goneWith: ["--resume", "-r", "--session-id", "--worktree", "-w", "--from-pr", "--prefill"],
    one: ["--model", "--permission-mode", "--effort", "--name", "-n", "--agent", "--agents", "--settings", "--setting-sources", "--system-prompt", "--system-prompt-file", "--append-system-prompt", "--append-system-prompt-file", "--fallback-model", "--autocompact", "--debug-file"],
    many: ["--add-dir", "--allowedTools", "--allowed-tools", "--disallowedTools", "--disallowed-tools", "--tools", "--mcp-config", "--plugin-dir", "--channels", "--dangerously-load-development-channels", "--betas"])))
  /// omx (oh-my-codex) is this one, too: it starts Codex, and herdr sees Codex. Its own switches stand here with those of Codex
  static let codex = AgentKind(id: "codex", name: "Codex", sign: "chevron.left.forwardslash.chevron.right", colour: .teal, can: [.sleeps, .hides], field: .arrow, program: Program(name: "codex", starter: "omx", bye: "/quit", again: "resume", alone: "--no-daemon", switches: Switches(
    gone: ["--last", "--all", "--include-non-interactive", "--direct", "--tmux", "--hotswap"], goneWith: ["--image", "-i", "--worktree", "-w"],
    one: ["--config", "-c", "--enable", "--disable", "--remote", "--remote-auth-token-env", "--env", "--model", "-m", "--local-provider", "--profile", "-p", "--sandbox", "-s", "--cd", "-C", "--add-dir", "--ask-for-approval", "-a", "--custom"], many: [])))
  /// oh-my-pi
  static let omp = AgentKind(id: "omp", name: "omp", sign: "pi", colour: .purple, can: [.sleeps, .hides], field: .corner, asksNothing: true, program: Program(name: "omp", bye: "/exit", again: "--resume", switches: Switches(
    gone: ["--continue", "-c", "--from-claude", "--from-codex", "--from-agy", "--print", "-p"], goneWith: ["--resume", "-r", "--session", "--restore", "--session-id", "--resume-prefix", "--fork", "--goal", "--export", "--alias"],
    one: ["--model", "--smol", "--slow", "--plan", "--provider", "--api-key", "--system-prompt", "--system-prompt-template", "--append-system-prompt", "--agent-name", "--provider-session-id", "--prompt-cache-key", "--session-dir", "--output-schema",
      "--output-schema-mode", "--config", "--add-dir", "--hook", "--skill", "--skills", "--extension", "-e", "--trusted-extension", "--plugin-dir", "--profile", "--cwd", "--mode", "--models", "--tools", "--only-mcp", "--thinking", "--approval-mode",
      "--service-tier", "--spinner-interval", "--max-fps", "--motion", "--prepaint", "--max-time", "--warn-cost", "--max-cost", "--preset", "--prewalk-into", "--plan-yolo-into"], many: [])))
  public static let all = [claude, codex, omp]
  /// one that nobody here knows is seen and read as far as that goes, and nothing more is offered
  public static func of(_ agent: String) -> AgentKind {
    all.first { $0.id == agent } ?? AgentKind(id: agent, name: agent, sign: "questionmark", colour: .slate, can: [], field: .unknown, program: Program(name: agent, bye: "", again: "", switches: Switches(gone: [], goneWith: [], one: [], many: [])))
  }

  /// One way to begin with somebody new: the program that is typed for it, and what runs then. (omx starts Codex)
  public struct Way: Identifiable, Equatable, Sendable {
    /// what that program is called on a computer: "claude", "omx", "codex", "omp"
    public let id: String
    public let kind: AgentKind
    /// what people call it
    public let name: String
    /// the program that starts it, when that is another one
    var by: String? { id == kind.program.name ? nil : id }
    /// what somebody has to know who begins with it
    public enum Trait: Sendable {
      /// a second one in the same folder does not come up
      case alone
      /// it runs whatever it wants to run without asking, unless it was told otherwise
      case asksNothing
    }
    public var traits: [Trait] { by != nil ? [.alone] : kind.asksNothing ? [.asksNothing] : [] }
  }
  public static let ways: [Way] = all.flatMap { k in [k.program.starter, k.program.name].compactMap { $0 }.map { Way(id: $0, kind: k, name: $0 == k.program.name ? k.name : $0) } }
  /// What was found on one account of a computer
  public struct Found: Codable, Equatable, Sendable {
    /// with what one can begin there (Way.id)
    public var ways: [String]
    /// Which kinds tell herdr themselves how they are, by the hook or the extension that herdr has for them. nil: nobody could say
    public var told: [String]?
    public init(ways: [String], told: [String]?) { (self.ways, self.told) = (ways, told) }
    /// the programs for this kind that are there, as people call them
    public func names(_ k: AgentKind) -> [String] { AgentKind.ways.filter { $0.kind == k && ways.contains($0.id) }.map(\.name) }
    /// the one line that helps there, in a terminal. nil: it is not needed
    public func helps(_ k: AgentKind) -> String? { told.flatMap { $0.contains(k.id) || names(k).isEmpty ? nil : "herdr integration install \(k.id)" } }
  }
  /// nil, and whatever nobody knows here: Claude Code, as it was before there was a choice
  public static func way(_ id: String?) -> Way { ways.first { $0.id == id } ?? ways[0] }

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

extension AgentKind {
  /// what it asks in the place of its field, before it takes words. nil: nothing that one can answer with one of several lines
  public func question(on screen: String) -> WireMenu? { Reading.menu(screen, field).flatMap { $0.wire.takesSeveral ? nil : $0.wire } }
}

extension Body {
  public var kind: AgentKind { .of(agent) }
  public func can(_ it: AgentKind.Can) -> Bool { kind.can.contains(it) }
  /// Which conversation, for a script: its id, and behind it where its file lies, when that was told ("id:path", the path in hex). omp tells it, and may keep it where nobody would look
  var talk: String { Scripts.talk(session, file) }
}
