import Foundation

// A new session: an oracle's folder on some computer, opened in a herdr session there with Claude Code in it, or with another agent that is installed there (AgentKind.ways). A terminal of its own is made for it, so
// nobody who is at work there notices. Each step says what it found, and what only a person may answer is brought back to them.

/// a folder on a computer that an oracle can be opened in
public struct Folder: Codable, Identifiable, Equatable, Sendable {
  public var path: String
  /// when Claude Code was used there last, ms since epoch; 0: never
  public var used: Double
  /// what the person calls the oracle in it, else what its folder is called
  public var name = ""
  public var id: String { path }
  /// the same on every computer: "demo-co/solis-oracle"
  public var soul: String { Soul.key(path) }
  public var isOracle: Bool { soul.lowercased().hasSuffix("oracle") }
}

/// a terminal that was just made for a new session. Until Claude Code talks in it nobody else knows it
public struct NewPane: Codable, Equatable, Sendable {
  public var account: Account
  public var session: String
  public var workspace: String
  public var pane: String
  /// what herdr calls the agent in it
  public var name: String
  /// the folder of the worktree that was made for it (Worktrees.swift)
  public var made: String?
  /// with what it was opened (AgentKind.Way). nil: Claude Code
  public var way: String?
  public var kind: AgentKind { AgentKind.way(way).kind }
}

/// what became of it
public enum Opened: Codable, Equatable, Sendable {
  case ready(Body)
  /// its program was never in this folder and asks whether it may trust the files there
  case trust
  /// it runs, but nobody is signed in to it on that computer
  case signedOut(Body)
  /// it shows something else before it starts: what stands on its screen
  case asks(String)
}

extension Reach {
  // Whoever asks may sit at an iPad: only an account that is looked at, a herdr session that runs there, a folder that was told and a terminal that was
  // opened here are taken. No path and no pane of somebody else's gets through

  /// every folder that an oracle can be opened in there, the one used last on top
  public func folders(of a: Account) async throws -> [Folder] {
    guard accounts().contains(a) else { throw PurrError(status: 404, message: PurrError.noPlace) }
    let known = Reading.folders(try await shell.run(Scripts.folders, in: a, wait: 20)), have = Set(known.map(\.path))
    // an oracle may live somewhere else than among the repos: where one runs now is as good
    let more = Set(await board.souls.flatMap(\.bodies).filter { $0.account == a && $0.worktree == nil && !$0.cwd.isEmpty }.map(\.cwd)).subtracting(have)
    let names = told().herd.names
    let all = (known + more.map { Folder(path: $0, used: Date.now.timeIntervalSince1970 * 1000) }).sorted { ($1.used, $0.path) < ($0.used, $1.path) }.map { f in
      var f = f
      f.name = names[f.soul] ?? OracleStore.title((f.soul as NSString).lastPathComponent)
      return f
    }
    remember(Set(all.map(\.path)), of: a)
    return all
  }
  /// With what one can begin there, as AgentKind.ways calls them. Claude Code always: where it is not installed its terminal says so, as ever
  public func ways(of a: Account) async throws -> AgentKind.Found {
    guard accounts().contains(a) else { throw PurrError(status: 404, message: PurrError.noPlace) }
    let l = String(decoding: try await shell.run(Scripts.ways, in: a, wait: 12), as: UTF8.self).split(separator: "\n").map(String.init)
    return AgentKind.Found(ways: AgentKind.ways.map(\.id).filter { $0 == AgentKind.ways[0].id || l.contains($0) }, told: l.contains("@@ASKED") ? AgentKind.all.map(\.id).filter { l.contains("@@TOLD \($0)") } : nil)
  }
  /// a terminal for that folder, with its program on its way up in it
  public func open(_ f: Folder, in session: String, of a: Account, with way: String) async throws -> NewPane {
    guard Scripts.isWord(session), await board.accounts.contains(where: { $0.account == a && $0.sessions?.contains(session) == true }) else { throw PurrError(status: 404, message: PurrError.noPlace) }
    if !hasTold(f.path, of: a) { _ = try await folders(of: a) }
    guard hasTold(f.path, of: a) else { throw PurrError(status: 404, message: "there is no such folder") }
    hush(f.path, of: a)
    let w = AgentKind.way(way), d = try await shell.run(Scripts.open(session, f.path, Self.name(f), w), in: a, wait: 100)
    guard var r = Reading.pane(d, a, session) else { throw PurrError(status: 502, message: "no answer") }
    if w.kind != .claude { r.way = w.id }
    remember(r)
    return r
  }
  /// waits until the talk in it can begin, or something stands in the way
  public func settle(_ r: NewPane) async throws -> Opened {
    try isMine(r)
    let k = r.kind
    var calm = 0, asks = 0, gone = 0
    for n in 0..<(k.holds ? 70 : 40) {
      await look(r.account)
      var s = String(decoding: try await shell.run(k.holds ? Scripts.glanceOrGone(r) : Scripts.glance(r), in: r.account, wait: 10), as: UTF8.self)
      if k.holds {
        // (it has ended again already: what it said is the reason, and its terminal goes)
        if let end = s.range(of: "\n\(Scripts.gone)\n") { s.removeSubrange(end); gone += 1; if gone > 2 { _ = try await shell.run(Scripts.ended(r), in: r.account, wait: 15) } } else { gone = 0 }
        // (Codex draws its field first, and then what it has to ask over it: about its hooks, or whether it shall bring itself up to date. Each has to stand there for a moment)
        calm = Reading.hasField(s, k.field) ? calm + 1 : 0
        asks = !Reading.asksForTrust(s) && k.question(on: s) != nil ? asks + 1 : 0
        if asks > 2 { return .asks(s) }
      }
      if let b = body(in: r.pane, r.session, of: r.account), !k.holds || calm > 2 {
        greets(b)
        if r.made != nil, b.name == nil { _ = try? await shell.run(Scripts.call(r), in: r.account, wait: 10) }
        return Reading.isSignedOut(s) ? .signedOut(b) : .ready(b)
      }
      if Reading.asksForTrust(s) { return .trust }
      // (whatever else it may show at its first start: a few seconds are given to what goes away by itself)
      if n > 12, Reading.waits(s) { return .asks(s) }
      try await Task.sleep(for: .milliseconds(400))
    }
    return .asks(String(decoding: try await shell.run(Scripts.glance(r), in: r.account, wait: 10), as: UTF8.self))
  }
  /// the person said that the files there may be trusted
  public func trust(_ r: NewPane) async throws { try isMine(r); _ = try await shell.run(Scripts.trust(r), in: r.account, wait: 15) }
  /// One of the choices of what it asks before it takes words, as they stand on its screen
  public func take(_ r: NewPane, _ words: String) async throws {
    try isMine(r)
    let s = String(decoding: try await shell.run(Scripts.glance(r), in: r.account, wait: 10), as: UTF8.self)
    guard r.kind.question(on: s)?.options.contains(where: { $0.label == words }) == true else { throw PurrError(status: 409, message: "it does not ask any more") }
    _ = try await shell.run(Scripts.take(r, words), in: r.account, wait: 15)
  }
  /// the terminal goes again, as long as nobody has talked in it
  public func discard(_ r: NewPane) async throws { try isMine(r); _ = try await shell.run(Scripts.discard(r), in: r.account, wait: 15); await look(r.account) }

  /// what herdr shall call it: "solis" for solis-oracle. It takes small letters, digits and dashes, 32 of them, a letter first
  static func name(_ f: Folder) -> String {
    var s = String((f.soul as NSString).lastPathComponent.lowercased().map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "-" })
    if s.hasSuffix("-oracle") { s.removeLast(7) }
    s = s.split(separator: "-").joined(separator: "-")
    if s.first?.isLetter != true { s = "o-" + s }
    return s.prefix(28).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
  }
}

extension Scripts {
  /// every repo of the account under ghq's folder, and when Claude Code was used there last. Without ghq, or with nothing in its folder, the usual places are tried
  static let folders = path + #"""
  R=$(ghq root </dev/null 2>/dev/null); [ -d "$R/github.com" ] || for d in "$HOME/ghq" "$HOME/Code" /opt/Code; do [ -d "$d/github.com" ] && { R=$d; break; }; done
  [ -n "$R" ] || exit 0
  perl -e 'for my $d (glob("\Q$ARGV[0]\E/github.com/*/*")) { next unless -d $d; (my $k = $d) =~ s{[^A-Za-z0-9]}{-}g; print +((stat "$ENV{HOME}/.claude/projects/$k")[9] || 0), "\t$d\n" }' "$R"
  """# + "\n"
  /// Which programs one can begin with are on that computer. Looked for where people's shells find them: no shell of theirs is asked, for that one may ask something itself
  static let ways = path + #"""
  P="$PATH:$HOME/.bun/bin:$HOME/.npm-global/bin:$HOME/.volta/bin:$HOME/.asdf/shims:$HOME/.local/share/mise/shims"
  for d in "$HOME"/.nvm/versions/node/*/bin "$HOME"/.local/share/fnm/node-versions/*/installation/bin; do [ -d "$d" ] && P="$P:$d"; done
  for x in \#(AgentKind.ways.map(\.id).joined(separator: " ")); do (PATH=$P; command -v "$x" >/dev/null 2>&1) && echo "$x"; done
  # (which of them tell herdr themselves how they are: by a hook or an extension that it has put there, also an older one)
  s=$(herdr integration status 2>/dev/null </dev/null) && { echo @@ASKED; printf '%s\n' "$s" | grep -v 'not installed' | sed -nE 's/^(\#(AgentKind.all.map(\.id).joined(separator: "|"))): .*/@@TOLD \1/p'; }; true
  """# + "\n"
  /// A new workspace in that herdr session, without taking the focus, and its program in it. The shell in it needs a moment before herdr lets an agent
  /// start there, and a name may be taken: it is tried again for both. What did not start leaves nothing behind
  static func open(_ session: String, _ folder: String, _ name: String, _ way: AgentKind.Way) -> String {
    path + #"""
    # with \#(way.id)
    D=$(printf %s '\#(Data(folder.utf8).base64EncodedString())' | base64 --decode); N='\#(name)'
    [ -d "$D" ] || { echo 'there is no such folder' >&2; exit 6; }
    h() { herdr --session \#(session) "$@" </dev/null; }
    why() { m=$(printf '%s' "$1" | sed -nE 's/.*"message":"([^"]*)".*/\1/p' | head -n 1); printf '%s\n' "${m:-$1}" >&2; }
    w=$(h workspace create --cwd "$D" --label "$N" --no-focus 2>&1) || { why "$w"; exit 5; }
    W=$(printf '%s' "$w" | grep -oE '"workspace_id":"[^"]+"' | head -n 1 | cut -d'"' -f4); P=$(printf '%s' "$w" | grep -oE '"pane_id":"[^"]+"' | head -n 1 | cut -d'"' -f4)
    [ -n "$W" ] && [ -n "$P" ] || { why "$w"; exit 5; }

    """# + (way.kind.holds ? comes(way.kind, by: way.by, in: session, [], isNew: true) : #"""
    A=$N; n=1; i=0
    while [ $i -lt 100 ]; do
      i=$((i + 1))
      o=$(h agent start "$A" --kind \#(way.kind.id) --pane "$P" --timeout 45000 2>&1) && { echo "@@PANE $W $P $A"; exit 0; }
      case "$o" in
        *agent_not_ready*) echo "@@PANE $W $P $A"; exit 0;;
        *agent_name_taken*) n=$((n + 1)); A="$N-$n";;
        *agent_pane_busy*) sleep 0.3;;
        *) break;;
      esac
    done
    h workspace close "$W" >/dev/null 2>&1
    why "$o"; exit 5
    """# + "\n")
  }
  private static func herdr(_ r: NewPane) -> String { "herdr --session \(r.session)" }
  /// what stands on its screen
  static func glance(_ r: NewPane) -> String { path + "\(herdr(r)) pane read \(r.pane) --source visible </dev/null\n" }
  /// "Yes, I trust this folder" is looked for with the cursor, and taken only when the cursor stands on it: "No, exit" is the first one. (Codex has other words for it)
  static func trust(_ r: NewPane) -> String { take(r, Reading.trusts) }
  /// the choice with these words, or with one of these
  static func take(_ r: NewPane, _ words: String) -> String { take(r, [words]) }
  private static func take(_ r: NewPane, _ any: [String]) -> String {
    let words = any.map { "-e " + quoted($0) }.joined(separator: " ")
    return path + #"""
    i=0
    while [ $i -lt 8 ]; do
      i=$((i + 1)); s=$(\#(herdr(r)) pane read \#(r.pane) --source visible </dev/null)
      printf '%s' "$s" | grep -qF \#(words) || { echo 'it does not ask any more' >&2; exit 9; }
      printf '%s' "$s" | grep -F \#(words) | grep -qE '❯|›' && { \#(herdr(r)) pane send-keys \#(r.pane) Enter </dev/null; exit; }
      \#(herdr(r)) pane send-keys \#(r.pane) Down </dev/null; sleep 0.3
    done
    echo 'the question did not take the answer' >&2; exit 7
    """# + "\n"
  }
  /// Closes the pane that was made for it, and with it its workspace, unless others are in there; but never one in which there is a conversation. A worktree that was made for it goes, too: git keeps
  /// one in which anything was written, this one in which git ignores something (Ignored.swift), and git a branch that has something of its own
  static func discard(_ r: NewPane) -> String {
    path + left + "\(herdr(r)) agent get \(r.pane) </dev/null 2>/dev/null | grep -q '\"agent_session\":{' && { echo 'somebody talks there already' >&2; exit 9; }\n" + leaves(r.kind, in: r.pane, of: r.session) + (r.made.map { made in #"""
    w=$(\#(herdr(r)) workspace get \#(r.workspace) </dev/null); T=$(printf '%s' "$w" | grep -oE '"checkout_path":"[^"]+"' | head -n 1 | cut -d'"' -f4)
    case "$T" in */wt/\#(made))
      M=${T%/wt/*}
      if left "$T" "$M" 20 && [ "$N" -eq 0 ]; then git -C "$M" worktree unlock "$T" 2>/dev/null
      \#(herdr(r)) worktree remove --workspace \#(r.workspace) </dev/null && { git -C "$M" branch -d '\#(made)' >/dev/null 2>&1; exit 0; }; fi;;
    esac

    """# } ?? "") + "\(herdr(r)) pane close \(r.pane) </dev/null\n"
  }
}

extension Reading {
  static func folders(_ d: Data) -> [Folder] {
    String(decoding: d, as: UTF8.self).split(separator: "\n").compactMap { l in
      let f = l.split(separator: "\t", maxSplits: 1)
      return f.count == 2 && f[1].hasPrefix("/") ? Folder(path: String(f[1]), used: (Double(f[0]) ?? 0) * 1000) : nil
    }
  }
  static func pane(_ d: Data, _ a: Account, _ session: String) -> NewPane? {
    guard let l = String(decoding: d, as: UTF8.self).split(separator: "\n").first(where: { $0.hasPrefix("@@PANE ") }) else { return nil }
    let w = l.split(separator: " ").map(String.init)
    return w.count == 4 && w.dropFirst().allSatisfy(Scripts.isWord) ? NewPane(account: a, session: session, workspace: w[1], pane: w[2], name: w[3]) : nil
  }
  /// how Claude Code and Codex call the yes to "may I trust the files here"
  static let trusts = ["I trust this folder", "1. Trust and continue"]
  static func asksForTrust(_ screen: String) -> Bool { trusts.contains { screen.contains($0) } }
  static func isSignedOut(_ screen: String) -> Bool { screen.range(of: #"Not logged in|[Rr]un /login"#, options: .regularExpression) != nil }
  /// a list with a cursor in it stands there
  static func waits(_ screen: String) -> Bool { ["esc to cancel", "enter to confirm", "enter to continue"].contains { screen.localizedCaseInsensitiveContains($0) } }
}
