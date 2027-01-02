import Foundation

// An oracle that sleeps: its Claude Code has ended and its pane is closed, and the conversation lies on the disk. What brings back the very same one is
// written down here, beside the other notes of the apps. A word to it wakes it. (Codex, omx and omp end and come back in their own way: SleepingOthers.swift)

/// what is known of one that sleeps
public struct Nap: Codable, Equatable, Sendable {
  public var account: Account
  public var user: String
  public var host: String
  /// Claude Code's own id of the conversation
  public var session: String
  /// the folder its pane was in, by which one knows whose it is; and where Claude Code was started
  public var cwd: String
  public var folder: String
  public var hsession: String
  /// its workspace in herdr: which one, what it is called, and where it stood in the list
  public var space: String
  public var label: String
  public var number: Int?
  /// that workspace was a worktree's
  public var isTree: Bool?
  /// what herdr called the agent
  public var name: String?
  /// how Claude Code was started. Never a key: what may hold one is left out, and named in `without`
  public var flags: [String]
  public var without: [String]?
  /// typed into its field, and not sent
  public var draft: String?
  /// the last lines of an empty shell beside it that went with it (Beside.swift)
  public var stood: [String]?
  public var title: String
  /// what runs it, as herdr calls it. nil: Claude Code, as it was with all of them once; and where its conversation lies, when that was told
  var agent: String?
  var file: String?
  /// what had started it, when that is another program: omx, for Codex. It comes up again through that one
  var by: String?
  /// since when, ms
  public var at: Double
  public var size = 0.0, changed = 0.0
  /// nothing was said in it yet: there is no conversation to go back to
  public var isBlank: Bool?
  /// a purrbot kept it as a long run (minutes until it lets it sleep by itself; 0: never), and gets it back so
  public var keeps: Int?
  /// who sat with it in its space, and where: so they come back together (Dens.swift)
  var den: Den?
  /// conversations in the same folder that were awake beside it. A new one of its name there is itself, woken by somebody else
  var beside: [String] = []
  /// until then nobody looks for that: we are opening one in this folder ourselves, ms
  var quiet: Double?
  /// it is on its way to sleep: it may still be seen awake
  var isGoing: Bool?
  /// the terminal it is coming up in, while something there waits for the person
  var opened: NewPane?

  var kind: AgentKind { agent.map(AgentKind.of) ?? .claude }
  /// what a list shows of it
  var body: Body {
    var b = Body(id: session, session: session, account: account, user: user, host: host, hsession: hsession, pane: "", name: name, title: title, agent: kind.id, status: "asleep", cwd: cwd)
    (b.size, b.changed, b.slept, b.file) = (size, changed, at, file)
    b.den = den.map { d in DenMark(id: "\(b.place) \(d.space)", name: d.label, seat: d.seats.firstIndex { $0.session == session } ?? 0) }
    return b
  }
}

/// what would stop with it and does not come back by itself
public enum Stir: String, Codable, Sendable, CaseIterable {
  /// it asks the person something; it works, or something of it runs in the background; it carries a bot
  case asks, works, bot
  /// in the answer to "let it sleep": it was not done, and why
  static let mark = "it stirs: "
  static func words(_ all: [Stir]) -> String { mark + all.map(\.rawValue).joined(separator: " ") }
  /// nil: the trouble is another one
  public static func read(_ e: Error) -> [Stir]? {
    guard let m = (e as? PurrError)?.message, m.hasPrefix(mark) else { return nil }
    return m.dropFirst(mark.count).split(separator: " ").compactMap { Stir(rawValue: String($0)) }
  }
}

/// what became of one that was woken. pane: where it comes up, for what only a person may answer there
public struct Woken: Codable, Sendable { public var opened: Opened; public var pane: NewPane? }

extension PurrError {
  static let taken = "somebody else has taken it up", lost = "its conversation is not there any more", noTeam = "its herdr session does not run"
  static let stays = "it did not end"
  /// one of a kind that cannot do this, in the answer: "codex cannot: tokens"
  static func cannot(_ k: AgentKind, _ it: AgentKind.Can) -> String { "\(k.id) cannot: \(it.rawValue)" }
  /// nil: the trouble is another one
  public static func cannot(_ message: String) -> (AgentKind, AgentKind.Can)? {
    let w = message.components(separatedBy: " cannot: ")
    return w.count == 2 ? AgentKind.Can(rawValue: w[1]).map { (.of(w[0]), $0) } : nil
  }
  public static let notReady = "it did not wake"
  /// it came up and was gone again, with what it said itself on the way ("…: no rollout found")
  public static let wentAgain = "its program ended again"
  /// what was typed into its field cannot be kept; something else stands in the place of the field
  public static let wordsStand = "half-written words stand in its field, it stays awake", listStands = "its field is not there, it stays awake"
  /// An omx that was set up for its project only keeps its conversations in there, and cannot take up one of them again itself: Codex looks for it where omx has cleared away by then (0.20.5, 2 Jan 2027)
  public static let noWayBack = "omx could not take up this conversation again"
  /// (it sleeps all the same)
  public static let paneStays = "it sleeps, and its pane stays"
}

/// What is known of each conversation, in the folder of the apps: every app of this Mac reads and writes the same. nil: a run on made-up computers, which keeps it to itself
final class Booklet<V: Codable & Equatable & Sendable>: @unchecked Sendable {
  private let file: URL?
  private let lock = NSLock()
  private var kept: [String: V] = [:]
  private var seen: Date?
  init(_ folder: URL?, _ name: String) { file = folder?.appending(path: name) }
  var all: [String: V] { lock.withLock { read(); return kept } }
  private func read() {
    guard let file else { return }
    let now = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date
    guard now != seen else { return }
    seen = now
    if let d = try? Data(contentsOf: file), let a = try? JSONDecoder().decode([String: V].self, from: d) { kept = a } else if now == nil { kept = [:] }
  }
  /// read, changed and written back, with the other apps kept out meanwhile (as Files does it)
  func change(_ then: (inout [String: V]) -> Void) {
    lock.withLock {
      let hold = file.map { open($0.deletingLastPathComponent().appending(path: "state.lock").path, O_CREAT | O_RDWR, 0o600) } ?? -1
      if hold >= 0 { flock(hold, LOCK_EX) }
      defer { if hold >= 0 { flock(hold, LOCK_UN); close(hold) } }
      read()
      let was = kept
      then(&kept)
      guard kept != was, let file else { return }
      let e = JSONEncoder()
      e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
      try? e.encode(kept).write(to: file, options: .atomic)
      try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
      seen = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date
    }
  }
}
/// those who sleep
typealias NapBook = Booklet<Nap>
extension Booklet where V == Nap { var naps: [String: Nap] { all } }

extension Reach {
  private static var now: Double { Date.now.timeIntervalSince1970 * 1000 }

  // ── to sleep ──
  /// What would stop with each of these. One that cannot sleep, or does not answer, is not in it
  public func stirs(_ all: [String]) async throws -> [String: [Stir]] {
    let out = Shelf<String, [Stir]>()
    await inTurn(all, most: 4) { s in
      if let b = try? self.pane(s), b.can(.sleeps), let l = try? await self.peep(b) { out.put(s, l.stirs) }
      return true
    }
    return out.now
  }
  private func peep(_ b: Body) async throws -> Reading.Peep {
    guard let l = Reading.peep(try await shell.run(Scripts.peep(b), in: b.account, wait: 15), b) else { throw PurrError(status: 502, message: "no answer") }
    return l
  }
  /// Its Claude Code ends as a person would end it, and its pane goes, and nothing else. anyway: the person knows what stops with it
  public func sleep(_ s: String, anyway: Bool) async throws {
    // (one that a purrbot alone knows about)
    guard let b = try? pane(s) else { let b = try pane(s); return try await helper(b).sleep(b.session) }
    guard b.can(.sleeps) else { throw PurrError(status: 422, message: PurrError.cannot(b.kind, .sleeps)) }
    let l = try await peep(b)
    if l.by != nil, b.file?.hasPrefix(b.cwd + "/.codex/") == true { throw PurrError(status: 422, message: PurrError.noWayBack) }
    if !anyway, !l.stirs.isEmpty { throw PurrError(status: 409, message: Stir.words(l.stirs)) }
    var nap = Nap(account: b.account, user: b.user, host: b.host, session: b.session, cwd: b.cwd, folder: l.folder, hsession: b.hsession, space: l.space, label: l.label, number: l.number, isTree: l.isTree ? true : nil, name: b.name, flags: l.flags, without: l.without.isEmpty ? nil : l.without, title: b.title, at: Self.now)
    (nap.size, nap.changed, nap.isBlank, nap.keeps, nap.isGoing) = (b.size, b.changed, l.hasTalk ? nil : true, l.keeps, true)
    (nap.agent, nap.file, nap.by) = (b.kind == .claude ? nil : b.agent, b.file, l.by)
    nap.den = den(of: b, l)
    nap.beside = awake(b.account).filter { $0.cwd == b.cwd && $0.session != b.session }.map(\.session)
    // (first of all it is written down: whatever happens to this app on the way, its conversation is found again)
    book.change { $0[b.session] = nap }
    let d: Data
    do { d = try await shell.run(Scripts.doze(b, l.pid, l.space, anyway: anyway), in: b.account, wait: 60) } catch let e as PurrError {
      // (it is as it was. Any other end, a line that broke among them: the next looks tell whether it sleeps)
      if [7, 8, 9].contains(e.status) { book.change { $0[b.session] = nil } }
      throw e
    }
    let draft = Reading.draft(d), beside = Reading.beside(d)
    book.change { $0[b.session]?.draft = draft; $0[b.session]?.stood = beside.stood; $0[b.session]?.isGoing = nil; $0[b.session]?.at = Self.now }
    forget(b)
    publish()
    Task { await look(b.account) }
    if Reading.leavesPane(d) { throw PurrError(status: 5, message: PurrError.paneStays) }
    if let names = beside.stays { throw PurrError(status: 5, message: PurrError.beside(names)) }
  }

  // ── awake again ──
  /// Its own conversation comes up in a terminal like the one it had. What only a person may answer there is brought back to them, as with a new session
  public func rouse(_ s: String) async throws -> Woken {
    guard let nap = book.naps[s] else {
      guard let b = body(s) else { throw PurrError.late }
      if !b.pane.isEmpty { return Woken(opened: .ready(b)) }
      try await helper(b).wake(b.session)
      await look(b.account)
      return Woken(opened: body(s).map { .ready($0) } ?? .asks(""))
    }
    // two presses, or a press and a word: it wakes once
    let t = lock.withLock { () -> Task<Woken, Error> in
      if let t = rising[s] { return t }
      let t = Task { defer { _ = lock.withLock { rising.removeValue(forKey: s) }; publish() }; do { return try await rise(nap) } catch { hush(nap.cwd, of: nap.account, seconds: 0); throw error } }
      rising[s] = t
      return t
    }
    publish()
    return try await t.value
  }
  private func rise(_ nap: Nap) async throws -> Woken {
    let a = nap.account
    guard accounts().contains(a) else { throw PurrError(status: 404, message: PurrError.noPlace) }
    hush(nap.cwd, of: a)
    var r: NewPane
    // (it was woken a moment ago, and something there waited for the person)
    if let p = nap.opened, (try? await shell.run(Scripts.glance(p), in: a, wait: 10)) != nil { r = p; if !holds(p) { remember(p) } } else {
      let d = try await shell.run(Scripts.rise(nap, nap.name ?? Self.name(Folder(path: nap.folder, used: 0))), in: a, wait: 110)
      if Reading.isAwake(d) { await look(a); return Woken(opened: awake(a).first { $0.session == nap.session }.map { .ready($0) } ?? .asks("")) }
      guard let p = Reading.pane(d, a, nap.hsession) else { throw PurrError(status: 502, message: "no answer") }
      r = p
      remember(p)
    }
    var picked = 0, pressed = 0, calm = 0, asks = 0, gone = 0, ran = false
    for n in 0..<200 {
      await look(a)
      let s = String(decoding: try await shell.run(nap.kind.holds ? Scripts.glanceOrGone(r) : Scripts.glance(r), in: a, wait: 10), as: UTF8.self)
      // (it could not take up its conversation, and has ended again: its terminal goes, and it sleeps on)
      if s.hasSuffix(Scripts.gone + "\n") { gone += 1 } else { (ran, gone) = (true, 0) }
      if gone > 2, ran || n > 12 { book.change { $0[nap.session]?.opened = nil }; _ = try await shell.run(Scripts.ended(r), in: a, wait: 15); gone = 0 }
      // (Codex draws its field first, and then what it has to ask over it. There it has to stand for a moment)
      calm = Reading.hasField(s, nap.kind.field) ? calm + 1 : 0
      // (or it asks something before it takes words, as Codex does about its hooks after an update. It is awake then, and the question stands in its chat like any other)
      asks = nap.kind.holds && !Reading.asksForTrust(s) && Reading.menu(s, nap.kind.field) != nil ? asks + 1 : 0
      if let b = awake(a).first(where: { $0.hsession == r.session && $0.pane == r.pane }), calm > (nap.kind.holds ? 2 : 0) || asks > 2 || Reading.isSignedOut(s) {
        // (its launch script may have taken up another conversation)
        guard b.session == nap.session || nap.isBlank == true else { book.change { $0[nap.session]?.opened = nil }; throw PurrError(status: 409, message: PurrError.taken) }
        // (words that are sent go in before what stood in its field, and herdr takes them some seconds later than a person could type them)
        // (one that was typed in, as omx is, herdr never calls ready)
        if nap.by == nil, lock.withLock({ words[nap.session] ?? 0 > 0 }) { _ = try? await shell.run(Scripts.ready(r), in: a, wait: 60) }
        if lock.withLock({ let waits = words[nap.session] ?? 0 > 0; if waits { due[nap.session] = nap.draft }; return !waits }) { await writes(nap.draft, b) }
        settles(nap, b)
        if asks > 2 { asksFirst(b.session) }
        return Woken(opened: Reading.isSignedOut(s) ? .signedOut(b) : .ready(b), pane: r)
      }
      // a long talk of some days ago: Claude Code offers a summary in its place. It is the same talk or none
      if s.contains(Scripts.whole), picked < 3 { picked += 1; _ = try? await shell.run(Scripts.take(r, Scripts.whole), in: a, wait: 15); continue }
      // (at every start Claude Code asks about a channel that is not on Anthropic's list. For the one of our gateway the person has said yes, once; for any other it is theirs)
      if nap.flags.contains(Reading.ourChannel), Reading.asksForOurChannel(s), pressed < 3 { pressed += 1; _ = try? await shell.run(Scripts.take(r, Reading.channelYes), in: a, wait: 15); continue }
      if Reading.asksForTrust(s) { return stands(nap, r, .trust) }
      if n > 12, Reading.waits(s) { return stands(nap, r, .asks(s)) }
      try await Task.sleep(for: .milliseconds(n < 20 ? 250 : 600))
    }
    return stands(nap, r, .asks(String(decoding: try await shell.run(Scripts.glance(r), in: a, wait: 10), as: UTF8.self)))
  }
  private func stands(_ nap: Nap, _ r: NewPane, _ o: Opened) -> Woken { book.change { $0[nap.session]?.opened = r }; return Woken(opened: o, pane: r) }
  /// what stood in its field, without a Return after it
  func writes(_ draft: String?, _ b: Body) async {
    guard let d = draft, !d.isEmpty else { return }
    guard b.kind.holds else { _ = try? await shell.run(Scripts.type(b, d), in: b.account, wait: 15); return }
    if (try? await shell.run(Scripts.puts(b, d), in: b.account, wait: 20)) != nil { return }
    // (something is asked there first, about its hooks after an update: it goes in when the person has answered)
    Task { for _ in 0..<60 { try? await Task.sleep(for: .seconds(10)); if (try? await shell.run(Scripts.puts(b, d), in: b.account, wait: 20)) != nil { return } } }
  }
  private func settles(_ nap: Nap, _ b: Body) {
    book.change { all in all[nap.session] = nil; for k in all.keys where all[k]!.account == b.account && all[k]!.cwd == nap.cwd { all[k]!.beside.append(b.session) } }
    if let m = nap.keeps { Task { _ = try? await shell.run(Scripts.keeps(b, minutes: m), in: b.account, wait: 20) } }
  }
  /// We open one in this folder ourselves: nobody who sleeps there takes it for itself
  func hush(_ folder: String, of a: Account, seconds: Double = 120) { book.change { all in for k in all.keys where all[k]!.account == a && all[k]!.cwd == folder { all[k]!.quiet = Self.now + seconds * 1000 } } }
  func greets(_ b: Body) { book.change { all in for k in all.keys where all[k]!.account == b.account && all[k]!.cwd == b.cwd { all[k]!.beside.append(b.session) } } }

  /// An account has said who is awake there. Whoever sleeps in the notes and is among them was woken by somebody else (maw, a hand): its note goes. `maw herdr wake`
  /// begins a new conversation in the folder, under the old name: that is it, too
  func meets(_ a: Account, _ here: [Body]) {
    // (the conversation of one that sleeps elsewhere is awake here: it has moved, and woken there it would be a second one of the same)
    let awake = Set(here.filter { !$0.pane.isEmpty }.map(\.session)), moved = book.naps.values.filter { $0.account != a && $0.isGoing != true && awake.contains($0.session) }.map(\.session)
    if !moved.isEmpty { book.change { all in for s in moved { all[s] = nil } } }
    let naps = book.naps.values.filter { $0.account == a }
    guard !naps.isEmpty else { return }
    let own = Set(naps.map(\.session)), up = Set(here.map(\.session)), now = Self.now
    var gone: Set<String> = []
    for n in naps {
      // (it is on its way to sleep, by us or by another app: a moment is given)
      if n.isGoing == true, now - n.at < 60_000 { continue }
      if up.contains(n.session) { gone.insert(n.session); continue }
      guard n.isGoing != true, n.quiet ?? 0 < now else { continue }
      let name = n.name ?? Self.name(Folder(path: n.folder, used: 0))
      if here.contains(where: { $0.cwd == n.cwd && $0.name == name && !own.contains($0.session) && !n.beside.contains($0.session) }) { gone.insert(n.session) }
    }
    // (one that we wake ourselves is not done yet)
    gone.subtract(lock.withLock { Set(rising.keys) })
    guard !gone.isEmpty || naps.contains(where: { $0.isGoing == true && now - $0.at >= 60_000 }) else { return }
    book.change { all in
      for n in naps where gone.contains(n.session) { for k in all.keys where all[k]!.account == a && all[k]!.cwd == n.cwd { all[k]!.beside.append(n.session) } }
      for s in gone { all[s] = nil }
      for n in naps where !gone.contains(n.session) && n.isGoing == true && now - n.at >= 60_000 { all[n.session]?.isGoing = nil }
    }
  }
}

extension Scripts {
  static let whole = "Resume full session as-is"
  private static func herdr(_ b: Body) -> String { "herdr --session \(b.hsession)" }
  /// Looks, and changes nothing: what runs in the pane and how it was started, its workspace, whether something was said, whether a purrbot keeps it, and its screen
  static func peep(_ b: Body) -> String {
    still(b) + #"""
    g=$(\#(herdr(b)) agent get \#(b.pane) </dev/null); echo "@@AGENT $g"
    echo "@@PROC $(\#(herdr(b)) pane process-info --pane \#(b.pane) </dev/null)"
    W=$(printf '%s' "$g" | grep -oE '"workspace_id":"[^"]+"' | head -n 1 | cut -d'"' -f4)
    echo "@@SPACE $(\#(herdr(b)) workspace get "$W" </dev/null)"
    echo "@@LAYOUT $(\#(herdr(b)) pane layout --pane \#(b.pane) </dev/null 2>/dev/null)"
    d=$(cd \#(quoted(b.cwd)) 2>/dev/null && pwd -P); echo "@@REAL $d"
    \#(b.kind.holds ? "perl -e '\(talks) my ($f) = talk($ARGV[0]); print qq{\\@\\@TALK\\n} if $f' \(b.talk)" : #"for f in "$HOME"/.claude/projects/*/\#(b.session).jsonl; do [ -f "$f" ] && echo '@@TALK'; done"#)
    perl -0777 -ne 'if (/"\#(b.session)"\s*:\s*\{([^{}]*)/) { my $k = $1; if ($k =~ /"sleep"\s*:\s*"longrun"/) { print "\@\@KEEP ", $k =~ /"quietMin"\s*:\s*(\d+)/ ? $1 : 0, "\n" } }' "$HOME/.config/purrbot/keep.json" 2>/dev/null
    echo '@@SCREEN'; \#(herdr(b)) pane read \#(b.pane) --source visible </dev/null
    """# + "\n"
  }
  /// Esc until it stands still, what was typed is told and its field emptied, "/exit" as a person would type it, and when its process is gone its pane is closed. What it
  /// asks on the way out is answered only when the person knows of it (anyway); else it stays as it was
  static func doze(_ b: Body, _ pid: Int, _ space: String, anyway: Bool) -> String {
    still(b) + "h() { \(herdr(b)) \"$@\" </dev/null; }\nsee() { h pane read \(b.pane) --source visible; }\n" + (b.kind.holds ? ends(b, pid, anyway: anyway) : exits(b, pid, anyway: anyway)) + closes(b) + beside(space) + "printf '@@SLEPT\\n%s\\n' \"$T\"\n"
  }
  /// Claude Code. T: what stood in its field, and how wide that is
  private static func exits(_ b: Body, _ pid: Int, anyway: Bool) -> String {
    let p = b.pane
    return #"""
    does() { h agent get \#(p) | grep -oE '"agent_status":"[a-z]+"' | cut -d'"' -f4; }
    # the rows of its field, between the last two rules, without the grey words that stand in an empty one
    rows() { h pane read \#(p) --source visible --format ansi | perl -CS -0777 -ne '
      my @l = map { s/\r//gr } split /\n/; my @at = grep { (my $x = $l[$_]) =~ s/\e\[[0-9;]*m//g; $x =~ /^\x{2500}{10,}/ } 0 .. $#l; exit if @at < 2;
      (my $rule = $l[$at[-1]]) =~ s/\e\[[0-9;]*m//g; my $w = () = $rule =~ /\x{2500}/g; my @r = @l[$at[-2] + 1 .. $at[-1] - 1];
      for (@r) { s/\e\[7m.\e\[0m(?=\e\[2m)//; s/\e\[2m.*?(?=\e\[0m)//g; s/\e\[[0-9;]*m//g; s/\x{a0}/ /g; s/\s+$//; s/^(?:\x{276f}| ) ?// }
      print "$w\n", join "\n", @r' | perl -pe 's/\s+\z/\n/ if eof'; }
    i=0; [ \#(anyway ? 1 : 0) = 1 ] && while [ $i -lt 8 ]; do
      st=$(does); f=$(see | tail -n 4); i=$((i + 1))
      # (where only something in the background runs, Esc ends nothing, and twice it opens a list)
      case "$st $f" in blocked*|"working"*"esc to interrupt"*) ;; "working"*"to manage"*) break;; working*) [ $i -gt 1 ] && { sleep 0.5; continue; };; *) break;; esac
      h pane send-keys \#(p) Escape >/dev/null; sleep 0.7
    done
    T=$(rows); D=$(printf '%s\n' "$T" | tail -n +2)
    if [ -n "$D" ]; then
      h pane send-keys \#(p) ctrl+c >/dev/null; sleep 0.4
      printf '%s\n' "$(rows | tail -n +2)" | grep -q . && { echo '\#(PurrError.stays)' >&2; exit 7; }
    fi
    back() { [ -n "$D" ] && h pane send-text \#(p) "$D" >/dev/null; }
    h pane send-text \#(p) /exit >/dev/null; sleep 0.4
    # (nothing is sent but these five letters: where something else stands beside them, or its field cannot be read, they go again)
    [ "$(rows | tail -n +2)" = /exit ] || { sleep 0.6; [ "$(rows | tail -n +2)" = /exit ]; } || { i=0; while [ $i -lt 5 ]; do i=$((i + 1)); h pane send-keys \#(p) Backspace >/dev/null; done; back; echo '\#(PurrError.stays)' >&2; exit 7; }
    h pane send-keys \#(p) Enter >/dev/null
    i=0
    while kill -0 \#(pid) 2>/dev/null; do
      i=$((i + 1)); s=$(see)
      if printf '%s' "$s" | grep -q 'following will stop when you exit'; then
        [ \#(anyway ? 1 : 0) = 1 ] || { h pane send-keys \#(p) Escape >/dev/null; sleep 0.3; back; echo '\#(Stir.words([.works]))' >&2; exit 8; }
        printf '%s' "$s" | grep -F 'Exit and stop' | grep -qF '❯' && h pane send-keys \#(p) Enter >/dev/null
      elif [ $((i % 12)) -eq 0 ] && printf '%s' "$s" | grep -qE '^❯.?/exit'; then h pane send-keys \#(p) Enter >/dev/null; fi
      # (by the clock, too: on a busy computer each look takes long, and the app waits a minute. Without an answer it would take one that is awake for asleep)
      { [ $i -gt 120 ] || [ $SECONDS -gt 40 ]; } && { printf '%s' "$s" | grep -q 'esc to cancel' && h pane send-keys \#(p) Escape >/dev/null; h pane send-keys \#(p) ctrl+u >/dev/null; back; echo '\#(PurrError.stays)' >&2; exit 7; }
      sleep 0.2
    done
    \#(tell(b.session, #"{"sleep":"adhoc"}"#, only: true))

    """#
  }
  private static func closes(_ b: Body) -> String {
    #"""
    # Its pane goes, and it is looked at until it is gone. herdr takes a moment to see that the program has ended, on a busy computer a long one: so each look is one answer, and what it says
    # is held against itself. (It was asked twice once, "is somebody there" and "is it still this one": between the two it had seen the end, that read as somebody else, and an empty pane stayed.)
    # Whoever has started something else in it meanwhile keeps it, and where herdr gives no answer nothing is closed unseen
    i=0; X=
    while :; do
      i=$((i + 1)); g=$(h agent get \#(b.pane) 2>&1)
      case "$g" in
        *'"agent_session":{'*) case "$g" in \#(cases(b.session))) ;; *) break;; esac;;
        *'"result"'*|*agent_not_found*) ;;
        *) [ $i -gt 25 ] && { X=1; break; }; sleep 0.3; continue;;
      esac
      h pane close \#(b.pane) >/dev/null 2>&1
      case "$(h pane get \#(b.pane) 2>&1)" in *pane_not_found*) break;; esac
      [ $i -gt 25 ] && { X=1; break; }
      sleep 0.3
    done
    [ -z "$X" ] || echo '@@PANE stays'

    """#
  }
  /// A purrbot of that computer that keeps this one as a long run hears of it. Only now, when Claude Code has ended: its own answer to this word is to close the pane at once
  private static func tell(_ s: String, _ words: String, only long: Bool) -> String {
    (long ? #"perl -0777 -ne 'exit !(/"\#(s)"\s*:\s*\{([^{}]*)/ && $1 =~ /"sleep"\s*:\s*"longrun"/)' "$HOME/.config/purrbot/keep.json" 2>/dev/null && "# : "")
      + #"curl -s -m 8 -o /dev/null -X POST -H 'content-type: application/json' -d '\#(words)' "${PURRBOT_URL:-http://127.0.0.1:4747}/api/sessions/\#(s)/keep""#
  }
  static func keeps(_ b: Body, minutes: Int) -> String { path + tell(b.session, #"{"sleep":"longrun","hsession":"\#(b.hsession)"\#(minutes > 0 ? ",\"quietMin\":\(minutes)" : "")}"#, only: false) + "\n" }

  static func quoted(_ s: String) -> String { "\"$(printf %s '\(Data(s.utf8).base64EncodedString())' | base64 --decode)\"" }
  /// waits until herdr takes words for it
  static func ready(_ r: NewPane) -> String { path + "i=0; while [ $i -lt 200 ]; do i=$((i + 1)); herdr --session \(r.session) agent get \(r.pane) </dev/null | grep -q '\"interactive_ready\":true' && exit 0; sleep 0.25; done\n" }
  /// The same conversation in the same herdr session: beside the others of its workspace when that is still there, else in one of the old name at the old place. Nobody's focus moves.
  /// Nothing is opened when its folder or its conversation is gone, or when somebody has it already
  static func rise(_ n: Nap, _ name: String) -> String {
    path + #"""
    S='\#(n.session)'; N='\#(name)'; D=\#(quoted(n.folder)); L=\#(quoted(n.label.isEmpty ? name : n.label))
    h() { herdr --session \#(n.hsession) "$@" </dev/null; }
    why() { m=$(printf '%s' "$1" | sed -nE 's/.*"message":"([^"]*)".*/\1/p' | head -n 1); printf '%s\n' "${m:-$1}" >&2; }
    run=$(herdr session list </dev/null | awk '$2=="running"{print $1}')
    for s in $run; do case "$(herdr --session "$s" agent list </dev/null)" in \#(cases(n.session))) echo '@@AWAKE'; exit 0;; esac; done
    [ -d "$D" ] || { echo 'its folder is not there any more' >&2; exit 6; }
    \#(n.kind.holds ? alone(n) : untaken(n))
    printf '%s\n' "$run" | grep -qx '\#(n.hsession)' || { echo '\#(PurrError.noTeam)' >&2; exit 5; }
    first() { printf '%s' "$1" | grep -oE "\"$2\":\"[^\"]+\"" | head -n 1 | cut -d'"' -f4; }
    old=$(h workspace get '\#(isWord(n.space) ? n.space : "none")' 2>/dev/null)
    if [ -n "$old" ] && printf '%s' "$old" | grep -qF "\"label\":\"$L\""; then
      w=$(h tab create --workspace '\#(isWord(n.space) ? n.space : "none")' --cwd "$D" --no-focus 2>&1) || { why "$w"; exit 5; }
    else
      w=; G=$(git -C "$D" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
      \#(n.isTree == true ? #"[ -n "$G" ] && w=$(h worktree open --cwd "${G%/.git}" --path "$D" --label "$L" --no-focus 2>/dev/null)"# : "")
      [ -n "$(first "$w" pane_id)" ] || w=$(h workspace create --cwd "$D" --label "$L" --no-focus 2>&1) || { why "$w"; exit 5; }
      \#(n.number.map { "h workspace move \"$(first \"$w\" workspace_id)\" --index \(max(0, $0 - 1)) >/dev/null 2>&1" } ?? "")
    fi
    W=$(first "$w" workspace_id); P=$(first "$w" pane_id)
    [ -n "$W" ] && [ -n "$P" ] || { why "$w"; exit 5; }

    """# + (n.kind.holds ? comes(n) : starts(n))
  }
  /// Claude Code: whether its conversation is there, and whether a program has it already
  private static func untaken(_ n: Nap) -> String {
    #"""
    \#(n.isBlank == true ? "" : #"t=; for f in "$HOME"/.claude/projects/*/"$S".jsonl; do [ -f "$f" ] && t=1; done; [ -n "$t" ] || { echo '\#(PurrError.lost)' >&2; exit 4; }"#)
    for f in $(grep -lF "\"$S\"" "$HOME"/.claude/sessions/*.json 2>/dev/null); do p=${f##*/}; p=${p%.json}; ps -p "$p" -o args= 2>/dev/null | grep -q claude && { echo '\#(PurrError.taken)' >&2; exit 9; }; done
    ps -axo args= 2>/dev/null | grep -F -- "$S" | grep -E '(^|/)claude ' | grep -q . && { echo '\#(PurrError.taken)' >&2; exit 9; }
    """#
  }
  /// Claude Code comes up in the terminal P, under the name N
  private static func starts(_ n: Nap) -> String {
    #"""
    F=(\#((n.flags + (n.isBlank == true ? [] : ["--resume", n.session])).map(quoted).joined(separator: " ")))
    # (a bot comes up with its own launch script: that one has its key. As maw does it)
    \#(n.flags.contains { $0.hasPrefix("--channels") } ? #"for f in "$D/.discord/launch.sh" "$D/discord/launch.sh"; do [ -f "$f" ] && { sleep 1; h pane run "$P" "RESUME=1 '$f'" >/dev/null && echo "@@PANE $W $P $N"; exit; }; done"# : "")
    # (herdr waits some seconds until it calls an agent ready; its conversation is there in one, and that is enough to go on)
    A=$N; n=1; i=0; O=$(mktemp); trap 'rm "$O" 2>/dev/null' EXIT
    while [ $i -lt 100 ]; do
      i=$((i + 1)); : > "$O"
      (nohup herdr --session \#(n.hsession) agent start "$A" --kind \#(n.kind.id) --pane "$P" --timeout 45000 -- "${F[@]}" </dev/null >"$O" 2>&1; echo ended >> "$O") </dev/null >/dev/null 2>&1 &
      j=0; o=
      while [ $j -lt 460 ]; do
        j=$((j + 1)); sleep 0.1; o=$(cat "$O")
        case "$o" in *ended*) break;; esac
        h agent get "$P" 2>/dev/null | grep -q '"agent_session":{' && { echo "@@PANE $W $P $A"; exit 0; }
        s=$(h pane read "$P" --source visible)
        # (something there waits for an answer: herdr would find that out later)
        printf '%s' "$s" | grep -qE 'I trust this folder|\#(whole)' && { echo "@@PANE $W $P $A"; exit 0; }
        printf '%s' "$s" | grep -q 'No conversation found' && { h pane close "$P" >/dev/null; echo '\#(PurrError.lost)' >&2; exit 4; }
      done
      case "$o" in
        *agent_started*|*agent_not_ready*) echo "@@PANE $W $P $A"; exit 0;;
        *agent_name_taken*) n=$((n + 1)); A="$N-$n";;
        *agent_pane_busy*) sleep 0.2;;
        *) break;;
      esac
    done
    h pane close "$P" >/dev/null 2>&1
    why "$o"; exit 5
    """# + "\n"
  }
}

extension Reading {
  /// by: what has started it, when that is another program than itself (omx)
  struct Peep { var stirs: [Stir], by: String?, pid: Int, folder: String, space: String, label: String, number: Int?, isTree: Bool, flags: [String], without: [String], hasTalk: Bool, keeps: Int?, lies: [(pane: String, x: Int, y: Int, width: Int, height: Int)] = [] }
  private struct Agent: Decodable { var result: R; struct R: Decodable { var agent: A }; struct A: Decodable { var agent_status: String?; var workspace_id: String?; var terminal_title: String?; var terminal_title_stripped: String? } }
  private struct Procs: Decodable { var result: R; struct R: Decodable { var process_info: I }; struct I: Decodable { var foreground_process_group_id: Int?; var foreground_processes: [P] }; struct P: Decodable { var argv: [String]?; var argv0: String?; var name: String?; var cwd: String?; var pid: Int } }
  private struct Space: Decodable { var result: R; struct R: Decodable { var workspace: W }; struct W: Decodable { var label: String?; var number: Int?; var worktree: T? }; struct T: Decodable { var is_linked_worktree: Bool? } }

  static func peep(_ d: Data, _ b: Body) -> Peep? {
    let parts = String(decoding: d, as: UTF8.self).components(separatedBy: "@@SCREEN\n"), head = parts[0].split(separator: "\n").map(String.init), screen = parts.dropFirst().joined()
    func read<T: Decodable>(_ mark: String) -> T? { head.first { $0.hasPrefix(mark) }.flatMap { try? JSONDecoder().decode(T.self, from: Data($0.dropFirst(mark.count).utf8)) } }
    guard let a: Agent = read("@@AGENT "), let p: Procs = read("@@PROC ") else { return nil }
    let s: Space? = read("@@SPACE ")
    func base(_ s: String?) -> String { ((s ?? "") as NSString).lastPathComponent }
    // (the one that has the terminal, and not one that it has started)
    let info = p.result.process_info, procs = info.foreground_processes.filter { $0.pid == info.foreground_process_group_id } + info.foreground_processes
    let k = b.kind, called = [k.program.starter, k.program.name].compactMap { $0 }
    guard let by = called.first(where: { n in procs.contains { x in base(x.argv0) == n || (x.argv ?? []).prefix(3).contains { base($0) == n } } }),
      let me = procs.first(where: { x in base(x.argv0) == by || (x.argv ?? []).prefix(3).contains { base($0) == by } }), me.pid > 1 else { return nil }
    let args = me.argv ?? [], from = args.prefix(3).firstIndex { base($0) == by } ?? 0, how = flags(Array(args.dropFirst(from + 1)), k.program.switches)
    var stirs: [Stir] = []
    let now = a.result.agent, told = k.status(now.agent_status ?? "", now.terminal_title_stripped ?? now.terminal_title ?? "")
    if told == "blocked" || menu(screen, k.field) != nil { stirs.append(.asks) } else if k.holds ? isAtWork(screen, k, told) : told == "working" || runsBehind(screen) { stirs.append(.works) }
    if how.kept.contains(where: { $0.hasPrefix("--channels") || $0.hasPrefix("--dangerously-load-development-channels") }) { stirs.append(.bot) }
    return Peep(stirs: stirs, by: by == k.program.name ? nil : by, pid: me.pid, folder: me.cwd.flatMap { c in head.contains("@@REAL " + c) ? nil : c } ?? b.cwd, space: a.result.agent.workspace_id ?? "", label: s?.result.workspace.label ?? "", number: s?.result.workspace.number, isTree: s?.result.workspace.worktree?.is_linked_worktree == true,
      flags: how.kept, without: how.without, hasTalk: head.contains("@@TALK"), keeps: head.first { $0.hasPrefix("@@KEEP ") }.flatMap { Int($0.dropFirst(7)) }, lies: lies(head))
  }
  /// under its field stands how many things of it run in the background: "1 shell · ↓ to manage"
  static func runsBehind(_ screen: String) -> Bool { screen.split(separator: "\n").suffix(4).contains { $0.contains("↓ to manage") } }
  /// its field stands there, and nothing is asked in its place
  static func hasField(_ screen: String) -> Bool {
    let l = screen.split(separator: "\n", omittingEmptySubsequences: true).map { $0.trimmingCharacters(in: .whitespaces) }, rules = l.indices.filter { l[$0].hasPrefix(String(repeating: "─", count: 20)) }
    guard rules.count > 1, menu(screen) == nil else { return false }
    return l[(rules[rules.count - 2] + 1)..<rules[rules.count - 1]].contains { $0.hasPrefix("❯") || $0.hasPrefix("!") }
  }
  /// The channel of channel/gateway, and the question about it: that one and no other stands in its list
  static let ourChannel = "plugin:gateway@oc-next", channelYes = "I am using this for local development"
  static func asksForOurChannel(_ screen: String) -> Bool {
    let l = screen.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }, at = l.indices.filter { l[$0].hasPrefix("Channels:") }
    // (right under it stand the choices: a list that goes on in a second line holds more than this one)
    guard at.count == 1, l[at[0]] == "Channels: " + ourChannel, at[0] + 1 < l.count else { return false }
    return l[at[0] + 1].hasSuffix(channelYes)
  }
  static func isAwake(_ d: Data) -> Bool { String(decoding: d, as: UTF8.self).split(separator: "\n").contains("@@AWAKE") }

  /// How it is started again. Which conversation it was, and words that were given at its start, are left out: they would be said once more. So is whatever may hold a key
  static func flags(_ args: [String], _ k: AgentKind.Switches) -> (kept: [String], without: [String]) {
    var kept: [String] = [], without: [String] = [], seen: Set<String> = [], i = 0
    while i < args.count {
      let a = args[i], name = String(a.prefix { $0 != "=" }), isJoined = a.contains("=")
      i += 1
      // (its first words)
      guard a.hasPrefix("-"), a != "-", a != "--" else { continue }
      var values: [String] = []
      if !isJoined {
        if k.many.contains(name) { while i < args.count, !args[i].hasPrefix("-") { values.append(args[i]); i += 1 } }
        else if k.one.contains(name) || k.goneWith.contains(name), i < args.count, !args[i].hasPrefix("-") || k.one.contains(name) { values.append(args[i]); i += 1 }
      }
      if k.gone.contains(name) || k.goneWith.contains(name) { continue }
      let all = ([a] + values).joined(separator: " ")
      guard !hasKey(name, all) else { without.append(name); continue }
      // (an alias of the shell adds its own each time)
      guard seen.insert(all).inserted else { continue }
      kept += [a] + values.map { v in String(v.unicodeScalars.map { $0.value < 32 || $0.value == 127 ? " " : Character($0) }) }
    }
    return (kept, without)
  }
  static func hasKey(_ name: String, _ all: String) -> Bool {
    if name.range(of: "token|secret|password|api-?key|credential", options: [.regularExpression, .caseInsensitive]) != nil { return true }
    return all.range(of: #"\bsk-|\bghp_|\bxox|bearer |(token|secret|password|api[-_]?key|authorization|credential)[A-Za-z0-9_-]*["']?\s*[:=]"#, options: [.regularExpression, .caseInsensitive]) != nil
  }

  /// it ended, and its pane could not be closed
  static func leavesPane(_ d: Data) -> Bool { String(decoding: d, as: UTF8.self).components(separatedBy: "@@SLEPT\n")[0].split(separator: "\n").contains("@@PANE stays") }
  /// What stood in its field: the first line says how wide it is, and a row that went on in the next one because it was full is one with it
  static func draft(_ d: Data) -> String? {
    let l = String(decoding: d, as: UTF8.self).components(separatedBy: "@@SLEPT\n").dropFirst().joined().components(separatedBy: "\n")
    // (of Codex and omp it was put together there already)
    if l.first == "=" { let t = l.dropFirst().joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines); return t.isEmpty ? nil : t }
    guard let wide = l.first.flatMap({ Int($0) }), l.count > 1 else { return nil }
    return joined(Array(l.dropFirst()), wide: wide - 3)
  }
  static func joined(_ rows: [String], wide: Int) -> String? {
    var out = ""
    for (i, r) in rows.enumerated() {
      guard i > 0 else { out = r; continue }
      let next = r.prefix { $0 != " " }.description, before = rows[i - 1]
      if before.isEmpty || r.isEmpty || r.hasPrefix(" ") { out += "\n" + r } else if width(before) >= wide - 1 { out += r } else if width(before) + 1 + width(next) > wide { out += " " + r } else { out += "\n" + r }
    }
    out = out.trimmingCharacters(in: .whitespacesAndNewlines)
    return out.isEmpty ? nil : out
  }
  /// in columns of a terminal: a mark over or under a letter has none, and a wide one has two
  private static func width(_ s: String) -> Int {
    s.unicodeScalars.reduce(0) { n, c in
      if [.nonspacingMark, .enclosingMark, .format].contains(c.properties.generalCategory) { return n }
      return n + ((0x1100...0x115F).contains(c.value) || (0x2E80...0xA4CF).contains(c.value) || (0xAC00...0xD7A3).contains(c.value) || (0xF900...0xFAFF).contains(c.value) || (0xFE30...0xFE6F).contains(c.value) || (0xFF00...0xFF60).contains(c.value) || (0x1F300...0x1FAFF).contains(c.value) ? 2 : 1)
    }
  }
}
