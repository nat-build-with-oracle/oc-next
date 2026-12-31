import Foundation
import OracleCore

/// What stands in one terminal at this very moment. The core looks round once in a while, and at everybody. Before words go in that is too old: the oracle may have begun to work since then, or
/// the person may have half a sentence in that field, and it would be sent along
struct Glance: Sendable {
  /// what stands in the field: nothing (the grey words of an empty one do not count), words of somebody, or there is no field
  enum Field: Equatable, Sendable { case empty, words(String), none }
  /// herdr's word: working, idle, done, blocked, unknown
  var status = "unknown"
  var field = Field.none
  /// something is asked there, or a list stands open
  var asks = false
  /// its turn goes on ("esc to interrupt" stands there. In a narrow terminal that is cut off, and herdr, which looks every 300 ms, does not know yet of a turn that has just begun: so the row over
  /// the field counts as well, "Warping…", which reads "Cooked for 3s" when the turn is over), and: the turn is over and only something in the background goes on, then it takes words
  var isBusy = false, isBehind = false
  /// when its conversation was written to last, seconds since 1970. 0: nothing was ever said
  var said = 0.0
  /// it has run into its usage limit, and that is the last thing that stands there: until when. isTold: Claude Code said so itself, else it is half an hour, and then one tries
  var limit: (until: Double, isTold: Bool)?
  /// nobody is signed in there: until when that is taken for true. (Under the field it stands as long as it is so; in the conversation it stays when somebody has signed in, and then one tries)
  var out: Double?

  func doing(_ now: Double) -> Doing {
    if status == "blocked" || asks { return .asks }
    if isBusy || status == "working" && !isBehind { return .works }
    if let out, out > now { return .signedOut }
    if let limit, limit.until > now { return .limit(until: limit.until, isTold: limit.isTold) }
    switch field { case .empty: return .free(since: said); case .words: return .typing; case .none: return .works }
  }

  /// what `Glance.script` printed. nil: another conversation is in that pane by now, or none
  static func read(_ d: Data, now: Double) -> Glance? {
    let all = String(decoding: d, as: UTF8.self).components(separatedBy: "@@FIELD\n"), head = all[0].split(separator: "\n").map(String.init)
    guard all.count == 2, let a = head.first(where: { $0.hasPrefix("@@AGENT ") }) else { return nil }
    let rest = all[1].components(separatedBy: "@@FOOT\n"), foot = rest.dropFirst().joined().lowercased()
    var g = Glance()
    if let m = a.firstMatch(of: /"agent_status"\s*:\s*"([a-z]+)"/) { g.status = String(m.1) }
    g.asks = ["esc to cancel", "enter to select", "enter to confirm", "space to toggle", "to navigate"].contains { foot.contains($0) }
    g.isBusy = foot.contains("esc to interrupt") || head.contains("@@TURN")
    g.isBehind = foot.contains("to manage") && !g.isBusy
    // (its first line says how wide the field is. No such line: there is none)
    let rows = rest[0].components(separatedBy: "\n")
    if Int(rows[0]) != nil { let w = rows.dropFirst().joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines); g.field = w.isEmpty ? .empty : .words(w) }
    g.said = head.first { $0.hasPrefix("@@SAID ") }.flatMap { Double($0.dropFirst(7)) } ?? 0
    if foot.range(of: "not logged in · (please )?run /login", options: .regularExpression) != nil { g.out = .infinity }
    if let l = head.first(where: { $0.hasPrefix("@@LAST ") }), l.contains("\"model\":\"<synthetic>\"") {
      // (when that line was written: the file itself is touched later as well, by what nobody said)
      let at = l.firstMatch(of: /"timestamp":"([^"]+)"/).flatMap { try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(String($0.1)) }?.timeIntervalSince1970 ?? g.said
      g.limit = Glance.limit(l, said: at, now: now)
      if g.out == nil, l.contains("/login") { g.out = at + 600 }
    }
    return g
  }
  /// "You've hit your weekly limit · resets Dec 28 at 6pm": until when. One that does not say so in words we know: half an hour after it was said, and then it is tried
  static func limit(_ s: String, said: Double, now: Double) -> (until: Double, isTold: Bool)? {
    guard s.range(of: "limit", options: .caseInsensitive) != nil, s.range(of: "hit|reached|exceeded", options: [.regularExpression, .caseInsensitive]) != nil else { return nil }
    let from = said > 0 ? min(said, now) : now, half = (until: from + 1800, isTold: false)
    guard let m = s.firstMatch(of: /resets?\s+(?:(?:on\s+)?([A-Z][a-z]{2})[a-z]*\s+(\d{1,2})(?:,)?\s+)?(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)/.ignoresCase()), let h = Int(m.3), (1...12).contains(h) else { return half }
    var want = DateComponents(hour: h % 12 + (m.5.lowercased() == "pm" ? 12 : 0), minute: m.4.flatMap { Int($0) } ?? 0)
    if let name = m.1, let day = m.2.flatMap({ Int($0) }) {
      guard let i = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"].firstIndex(of: name.lowercased()) else { return half }
      (want.month, want.day) = (i + 1, day)
    }
    // (counted from when it was said: read a day later, "6pm" was yesterday's. And said a moment after six it means the six that has just been, and one more try in a minute, not tomorrow)
    return Calendar.current.nextDate(after: Date(timeIntervalSince1970: from - 300), matching: want, matchingPolicy: .nextTime).map { (until: max($0.timeIntervalSince1970, from + 60), isTold: true) } ?? half
  }

  // ── what is asked of the terminal ──
  static let path = #"export PATH="$HOME/.local/bin:$HOME/bin:/opt/homebrew/bin:/usr/local/bin:$PATH""# + "\n"
  private static func isWord(_ s: String) -> Bool { s.range(of: "^[A-Za-z0-9_][A-Za-z0-9_.:-]*$", options: .regularExpression) != nil }
  static func isSafe(_ b: Body) -> Bool { isWord(b.hsession) && isWord(b.pane) && isSession(b.session) }
  static func isSession(_ s: String) -> Bool { s.range(of: "^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", options: .regularExpression) != nil }

  /// One pane, looked at once, and nothing changed. How the field is read is the core's own way (Scripts.doze): the rows between the last two rules, without the grey words of an empty one
  static func script(_ b: Body) -> String {
    path + #"""
    h() { herdr --session \#(b.hsession) "$@" </dev/null 2>/dev/null; }
    g=$(h agent get \#(b.pane)); case "$g" in *'"\#(b.session)"'*) ;; *) echo '@@GONE'; exit 0;; esac
    printf '@@AGENT %s\n' "$g"
    f=$(ls -t "$HOME"/.claude/projects/*/\#(b.session).jsonl 2>/dev/null | head -n 1)
    if [ -n "$f" ]; then
      printf '@@SAID %s\n' "$(stat -f %m "$f")"
      printf '@@LAST %s\n' "$(tail -c 300000 "$f" | LC_ALL=C grep -aE '"type":"(user|assistant)"' | tail -n 1 | LC_ALL=C cut -c1-3000)"
    fi
    s=$(h pane read \#(b.pane) --source visible --format ansi)
    # (the last row with a mark of its own at the very left, before anything that was said)
    printf '%s\n' "$s" | perl -CS -0777 -ne 's/\e\[[0-9;]*m//g; s/\r//g; my @l = split /\n/; my @at = grep { $l[$_] =~ /^\x{2500}{10,}/ } 0 .. $#l; exit if @at < 2 || !$at[-2];
      for (reverse @l[0 .. $at[-2] - 1]) { last if /^[\x{276f}\x{23fa}]/; next unless /^[\x{b7}*\x{2722}\x{2733}\x{2736}\x{273b}\x{273d}] /; print "\@\@TURN\n" if /\x{2026}/ && !/^. \S+ for \d/; last }'
    echo '@@FIELD'
    printf '%s\n' "$s" | perl -CS -0777 -ne '
      my @l = map { s/\r//gr } split /\n/; my @at = grep { (my $x = $l[$_]) =~ s/\e\[[0-9;]*m//g; $x =~ /^\x{2500}{10,}/ } 0 .. $#l; exit if @at < 2;
      (my $rule = $l[$at[-1]]) =~ s/\e\[[0-9;]*m//g; my $w = () = $rule =~ /\x{2500}/g; my @r = @l[$at[-2] + 1 .. $at[-1] - 1];
      for (@r) { s/\e\[7m.\e\[0m(?=\e\[2m)//; s/\e\[2m.*?(?=\e\[0m)//g; s/\e\[[0-9;]*m//g; s/\x{a0}/ /g; s/\s+$//; s/^(?:\x{276f}| ) ?// }
      print "$w\n", join("\n", @r), "\n"'
    echo '@@FOOT'
    # all that stands under the field: a list of what runs in the background may push the line that counts away from the end. Where there is no field, the last rows
    printf '%s\n' "$s" | perl -CS -0777 -ne 's/\e\[[0-9;]*m//g; s/\r//g; my @l = grep { /\S/ } split /\n/; my @at = grep { $l[$_] =~ /^\x{2500}{10,}/ } 0 .. $#l; print join("\n", @l[(@at > 1 ? $at[-1] + 1 : $#l > 7 ? $#l - 7 : 0) .. $#l]), "\n"'
    """# + "\n"
  }
  /// These words in a field are this letter of ours, and nothing else stands there. Claude Code folds up what is long, in one or several parts, and may leave the end as it is:
  /// "[Pasted text #2 +15 lines][Pasted text #3 +15 lines]ne 29 word". (Where a row ends the terminal has put a break of its own, so no space counts)
  static func isOurs(_ w: String, _ letter: String) -> Bool {
    let rest = w.replacingOccurrences(of: #"\[Pasted text #\d+( \+\d+ lines?)?\]"#, with: "", options: .regularExpression), all = letter.filter { !$0.isWhitespace }, r = rest.filter { !$0.isWhitespace }
    return rest.count < w.count ? all.hasSuffix(r) : r.count > 12 && all.hasPrefix(r)
  }
  /// The words of a piece stand in the field and nobody sent them: a Return for them, and only while it is they that stand there
  static func enter(_ b: Body) -> String { path + "herdr --session \(b.hsession) pane send-keys \(b.pane) Enter </dev/null >/dev/null 2>&1\n" }

  /// Which of these pieces stand in a conversation of this folder, whatever session it is by now (after a /clear it is another one): as words of a person, or as words that wait there for their turn
  static func hears(_ pieces: [String], _ folder: String, _ sessions: [String]) -> String {
    let marks = pieces.filter { $0.range(of: "^[A-Z0-9]{4,12}$", options: .regularExpression) != nil }.joined(separator: " ")
    // (how Claude Code calls the folder of a folder's conversations)
    let called = String(folder.utf16.map { u in (48...57).contains(u) || (65...90).contains(u) || (97...122).contains(u) ? Character(UnicodeScalar(UInt8(u))) : "-" })
    return #"""
    { echo "$HOME/.claude/projects/\#(called)"; for s in \#(sessions.filter(isSession).joined(separator: " ")); do ls "$HOME"/.claude/projects/*/"$s".jsonl 2>/dev/null | sed 's|/[^/]*$||'; done; } | sort -u | while IFS= read -r d; do
      [ -d "$d" ] || continue
      ls -t "$d" | grep 'jsonl$' | head -n 6 | while IFS= read -r f; do
        for m in \#(marks); do tail -c 8000000 "$d/$f" | LC_ALL=C grep -aF "[Discord #$m]" | LC_ALL=C grep -aqE '"type":"user"|"enqueue"' && echo "@@HEARD $m"; done
      done
    done
    echo '@@READ'
    """# + "\n"
  }
  /// nil: it could not be read, and nothing is known
  static func heard(_ d: Data) -> Set<String>? {
    let l = String(decoding: d, as: UTF8.self).split(separator: "\n")
    return l.contains("@@READ") ? Set(l.filter { $0.hasPrefix("@@HEARD ") }.map { String($0.dropFirst(8)) }) : nil
  }
}

/// Waits until one oracle does something else than now. herdr tells it by itself: nobody asks every few seconds, and it costs nothing meanwhile
@MainActor final class Waiter {
  private var process: Process?, about = ""
  /// atMost: seconds. Then `then` is called all the same, and one looks again
  func wait(_ b: Body, from status: String, atMost: Double, then: @escaping @MainActor () -> Void) {
    let now = "\(b.hsession) \(b.pane) \(b.session) \(status)"
    guard Glance.isSafe(b), about != now || process?.isRunning != true else { return }
    end()
    let p = Process(), until = ["idle", "working", "blocked", "done", "unknown"].filter { $0 != status }.map { "--until " + $0 }.joined(separator: " ")
    (p.executableURL, p.arguments) = (URL(fileURLWithPath: "/bin/bash"), ["-c", Glance.path + "exec herdr --session \(b.hsession) agent wait \(b.pane) \(until) --timeout \(Int(atMost * 1000))"])
    (p.standardInput, p.standardOutput, p.standardError) = (FileHandle.nullDevice, FileHandle.nullDevice, FileHandle.nullDevice)
    p.environment = ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("HERDR_") }
    let began = Date.now
    p.terminationHandler = { [weak self] p in
      // (herdr is away, or the pane is: not again at once, or it would go round and round)
      let pause = p.terminationStatus != 0 && Date.now.timeIntervalSince(began) < 5 ? 5.0 : 0
      Task { @MainActor in
        guard self?.process === p else { return }
        if pause > 0 { try? await Task.sleep(for: .seconds(pause)); guard self?.process === p else { return } }
        self?.process = nil; then()
      }
    }
    do { try p.run() } catch { return }
    (process, about) = (p, now)
  }
  func end() { let p = process; process = nil; if p?.isRunning == true { p?.terminate() } }
}
