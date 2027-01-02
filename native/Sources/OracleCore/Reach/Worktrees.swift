import Foundation

// A worktree: for one piece of work an oracle gets a folder and a branch of its own beside the folder it lives in, and a session there. When the work is
// done its terminal is closed again. Whoever asks may sit at an iPad: they name a chat and a word or two, and the paths are made here.

/// what lies in a worktree and nowhere else yet
public struct Unsaved: Codable, Equatable, Sendable {
  public var branch: String
  /// files that are new or changed since the last commit
  public var files: Int
  /// commits that no other branch and no other computer has
  public var commits: Int
  /// other terminals in the same space. They stay when this one goes
  public var beside: Int
  /// what git ignores and would be lost with its folder (Ignored.swift). nil: that was not looked at, or not to the end
  public var ignored: Ignored?
  public var isClean: Bool { files == 0 && commits == 0 && ignored?.isNone == true }
  public init(branch: String, files: Int, commits: Int, beside: Int, ignored: Ignored? = nil) { (self.branch, self.files, self.commits, self.beside, self.ignored) = (branch, files, commits, beside, ignored) }
}

/// "fix-gate-solis-29dec-tue2026": the work, whose it is, and the day. Its folder and its branch are both called that
public enum Worktree {
  public static func folder(_ name: String, of cwd: String, on day: Date = .now) -> String { "\(slug(name))-\(owner(cwd))-\(stamp(day))" }
  /// "Fix the gate!" is "fix-the-gate". Empty where nothing in it can stand in the name of a branch
  public static func slug(_ s: String) -> String {
    let w = s.lowercased().map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "-" }
    return String(String(w).split(separator: "-").joined(separator: "-").prefix(40)).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
  }
  static func owner(_ cwd: String) -> String { Reach.name(Folder(path: cwd, used: 0)) }
  static func stamp(_ d: Date) -> String {
    let f = DateFormatter()
    (f.locale, f.calendar, f.dateFormat) = (Locale(identifier: "en_US_POSIX"), Calendar(identifier: .gregorian), "dMMM-EEEyyyy")
    return f.string(from: d).lowercased()
  }
  /// for a work without a name: "quiet-fern-3f1c"
  static func someName() -> String {
    "\(["amber", "brisk", "calm", "clear", "quiet", "silver"].randomElement()!)-\(["dune", "fern", "meadow", "reef", "river", "valley"].randomElement()!)-\(String(format: "%04x", Int.random(in: 0...0xffff)))"
  }
}

extension Reach {
  /// a new worktree of the repo this chat is in, and Claude Code on its way up there. What comes then is as with every new session (`settle`)
  public func branch(off s: String, called name: String) async throws -> NewPane {
    let b = try pane(s), work = Worktree.slug(name).isEmpty ? Worktree.someName() : Worktree.slug(name)
    // herdr takes a small letter first, and 32 of them
    let agent = String("\(work)-\(Worktree.owner(b.cwd))".drop { !$0.isLetter }.prefix(32)).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    let folder = Worktree.folder(work, of: b.cwd), d = try await shell.run(Scripts.branch(b, folder, agent.isEmpty ? "work" : agent), in: b.account, wait: 100)
    guard var r = Reading.pane(d, b.account, b.hsession) else { throw PurrError(status: 502, message: "no answer") }
    r.made = folder
    remember(r)
    return r
  }
  public func unsaved(in s: String) async throws -> Unsaved {
    let b = try job(s)
    guard let u = Reading.unsaved(try await shell.run(Scripts.unsaved(b), in: b.account, wait: 23)) else { throw PurrError(status: 502, message: "no answer") }
    return u
  }
  /// its terminal goes. Its folder, its branch and what was said stay where they are
  public func close(_ s: String) async throws {
    let b = try job(s)
    _ = try await shell.run(Scripts.close(b), in: b.account, wait: 20)
    await look(b.account)
  }
  /// only what runs in a worktree is closed from an app: an oracle's own chat is not
  private func job(_ s: String) throws -> Body {
    let b = try pane(s)
    guard b.worktree != nil else { throw PurrError(status: 403, message: "this is not a worktree") }
    return b
  }
}

extension Scripts {
  private static func h(_ b: Body) -> String { "h() { herdr --session \(b.hsession) \"$@\" </dev/null; }\n" }
  private static func there(_ b: Body) -> String { "D=$(printf %s '\(Data(b.cwd.utf8).base64EncodedString())' | base64 --decode)\n" }
  /// The folder is made beside the others of its repo, from what the oracle's own folder stands on, and locked: nothing that tidies up takes it away.
  /// Claude Code is started by the shell in it, as a person would: what their shell sets for it (an account, an alias) counts there, too. A shell
  /// loses what is typed before it is there, so it has to say something first
  /// on: a branch that is there already, and gets a folder again
  static func branch(_ b: Body, _ folder: String, _ agent: String, on: String? = nil) -> String {
    path + there(b) + h(b) + #"""
    N='\#(folder)'; A='\#(agent)'
    why() { m=$(printf '%s' "$1" | sed -nE 's/.*"message":"([^"]*)".*/\1/p' | head -n 1); printf '%s\n' "${m:-$1}" >&2; }
    G=$(git -C "$D" rev-parse --path-format=absolute --git-common-dir 2>/dev/null); M=${G%/.git}
    [ -n "$G" ] && [ "$M" != "$G" ] && [ -d "$M" ] || { echo 'there is no repository' >&2; exit 6; }
    T="$M/wt/$N"
    R='\#(on ?? "")'
    if [ -e "$T" ] || { [ -z "$R" ] && git -C "$M" show-ref --verify -q "refs/heads/$N"; }; then echo 'there is one of that name already' >&2; exit 8; fi
    git -C "$M" check-ignore -q wt/x || { mkdir -p "$G/info" && echo '/wt/' >> "$G/info/exclude"; }
    if [ -n "$R" ]; then
      # (what others pushed meanwhile comes along; what only this computer has is kept)
      git -C "$M" fetch -q origin "$R" 2>/dev/null
      git -C "$M" show-ref --verify -q "refs/heads/$R" || git -C "$M" branch -q --track "$R" "origin/$R" 2>/dev/null
      w=$(git -C "$M" worktree add "$T" "$R" 2>&1) || { printf '%s\n' "$w" | tail -n 1 >&2; exit 5; }
      git -C "$T" merge -q --ff-only "origin/$R" >/dev/null 2>&1
      w=$(h worktree open --cwd "$M" --path "$T" --label "$N" --no-focus 2>&1) || { why "$w"; exit 5; }
    else
      w=$(h worktree create --cwd "$M" --branch "$N" --base HEAD --path "$T" --label "$N" --no-focus 2>&1) || { why "$w"; exit 5; }
    fi
    W=$(printf '%s' "$w" | grep -oE '"workspace_id":"[^"]+"' | head -n 1 | cut -d'"' -f4); P=$(printf '%s' "$w" | grep -oE '"pane_id":"[^"]+"' | head -n 1 | cut -d'"' -f4)
    [ -n "$W" ] && [ -n "$P" ] || { why "$w"; exit 5; }
    git -C "$M" worktree lock --reason "oracle-one|$(whoami)@$(hostname -s)|$(date +%Y-%m-%dT%H:%M:%S%z)|$A" "$T" 2>/dev/null
    i=0
    while [ $i -lt 20 ]; do
      i=$((i + 1)); h pane run "$P" " printf 'it-is%s\n' -here" >/dev/null 2>&1
      h pane wait-output "$P" --match it-is-here --timeout 3000 >/dev/null 2>&1 && break
    done
    h pane run "$P" claude >/dev/null 2>&1 || { echo 'its shell did not start' >&2; exit 5; }
    echo "@@PANE $W $P $A"
    """# + "\n"
  }
  /// (Without a word that forces. But git says no only to what it knows of, so this asks for what it ignores as well. agreed: the mark of what the person said yes to. Something else is in it now: the
  /// folder stays, and it says what)
  static func tidy(_ b: Body, _ folder: String, agreed: String? = nil) -> String {
    path + left + there(b) + #"""
    A='\#(agreed.flatMap { $0.range(of: "^[0-9a-f]{40}$", options: .regularExpression) == nil ? nil : $0 } ?? "")'
    N='\#(folder)'; G=$(git -C "$D" rev-parse --path-format=absolute --git-common-dir 2>/dev/null); M=${G%/.git}; T="$M/wt/$N"
    [ -n "$G" ] && [ "$M" != "$G" ] || { echo 'there is no repository' >&2; exit 6; }
    [ -e "$T" ] || { git -C "$M" worktree prune; echo '@@TIDY'; exit 0; }
    # (a computer may be told to be silent about new files, and a status that fails has no lines either)
    F=$(git -C "$T" status --porcelain --untracked-files=normal --ignore-submodules=none 2>/dev/null) && [ -z "$F" ] || { echo 'files in it are not committed' >&2; exit 7; }
    [ "$(git -C "$T" rev-list --count HEAD --not --remotes 2>/dev/null || echo 1)" -eq 0 ] || { echo 'commits in it are not pushed' >&2; exit 7; }
    left "$T" "$M" 40 || exit 5
    [ "$N" -eq 0 ] || { [ "$K" = "$A" ] && [ "$N" -le \#(Ignored.most) ]; } || { printf '%s\n' "$O"; exit 0; }
    git -C "$M" worktree unlock "$T" 2>/dev/null
    w=$(git -C "$M" worktree remove "$T" 2>&1) || { git -C "$M" worktree lock --reason "oracle-one|stays" "$T" 2>/dev/null; printf '%s\n' "$w" | tail -n 1 >&2; exit 5; }
    echo '@@TIDY'
    """# + "\n"
  }
  /// what was started by a shell has no name in herdr yet
  static func call(_ r: NewPane) -> String { path + "herdr --session \(r.session) agent rename \(r.pane) \(r.name) </dev/null\n" }
  static func unsaved(_ b: Body) -> String {
    path + left + there(b) + h(b) + #"""
    cd "$D" 2>/dev/null || { echo 'its folder is not there any more' >&2; exit 6; }
    B=$(git branch --show-current); F=$(git status --porcelain --untracked-files=normal --ignore-submodules=none 2>/dev/null | wc -l)
    C=$(git rev-list --count HEAD --not --exclude="${B:-.}" --branches --remotes 2>/dev/null)
    W=\#(b.pane.split(separator: ":").first.map(String.init) ?? b.pane); O=$(h workspace get "$W" 2>/dev/null | grep -oE '"pane_count":[0-9]+' | head -n 1 | cut -d: -f2)
    echo "@@UNSAVED $((F)) $((C)) $((${O:-1} - 1)) $B"
    G=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null); M=${G%/.git}; [ "$M" != "$G" ] || M=
    left "$(git rev-parse --show-toplevel)" "$M" 14 && printf '%s\n' "$O"; exit 0
    """# + "\n"
  }
  /// (a space goes with its last pane)
  static func close(_ b: Body) -> String { still(b) + leaves(b.kind, in: b.pane, of: b.hsession) + "herdr --session \(b.hsession) pane close \(b.pane) </dev/null\n" }
}

extension Reading {
  static func unsaved(_ d: Data) -> Unsaved? {
    guard let l = String(decoding: d, as: UTF8.self).split(separator: "\n").first(where: { $0.hasPrefix("@@UNSAVED ") }) else { return nil }
    let w = l.split(separator: " ", maxSplits: 4, omittingEmptySubsequences: false).map(String.init)
    guard w.count == 5, let f = Int(w[1]), let c = Int(w[2]), let o = Int(w[3]) else { return nil }
    return Unsaved(branch: w[4], files: f, commits: c, beside: max(0, o), ignored: ignored(d))
  }
}
