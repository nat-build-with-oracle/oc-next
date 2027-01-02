import Foundation

// Which token a Claude Code runs on, by its name alone, how much is left of each, and the same conversation on another one. The key itself is never read, shown or sent: `maw token` writes its
// name into the .envrc of the folder, and the shell that starts there asks `pass` for it.

/// how much of a token was used, as our status lines wrote it down (~/.oracle/usage-cache). nil: nobody has looked. ends: when it is whole again, seen: when that was read, ms
public struct TokenShare: Codable, Equatable, Sendable, Identifiable {
  public var name: String, week: Int?, weekEnds: Double?, hours: Int?, hoursEnd: Double?, seen: Double?
  public var id: String { name }
  public init(name: String, week: Int? = nil, weekEnds: Double? = nil, hours: Int? = nil, hoursEnd: Double? = nil, seen: Double? = nil) { (self.name, self.week, self.weekEnds, self.hours, self.hoursEnd, self.seen) = (name, week, weekEnds, hours, hoursEnd, seen) }
  /// so much of the week is left, %. What was read before the week turned says nothing of this one
  public func left(_ now: Double) -> Int? { week.flatMap { w in weekEnds.map { $0 > now } ?? true ? max(0, 100 - w) : nil } }
  public func isSpent(_ now: Double) -> Bool { left(now).map { $0 < 2 } == true || rests(now) != nil }
  /// only the five hours are used up, and much of the week may be left: then it goes on at this time, ms
  public func rests(_ now: Double) -> Double? { left(now).map { $0 < 2 } != true && (hours ?? 0) >= 99 ? hoursEnd.flatMap { $0 > now ? $0 : nil } : nil }
}
public struct TokenBook: Codable, Equatable, Sendable {
  public var current: String?, all: [TokenShare]
  /// others that are awake in the same account and run on the same one, by the id of their session
  public var same: [String]
  /// the best to go to first: most is left, and somebody has looked lately
  public func choices(_ now: Double) -> [TokenShare] {
    func key(_ t: TokenShare) -> (Int, Int, String) { (t.isSpent(now) ? 2 : t.left(now) == nil || now - (t.seen ?? 0) > 2 * 86_400_000 ? 1 : 0, -(t.left(now) ?? 0), t.name) }
    return all.filter { $0.name != current }.sorted { key($0) < key($1) }
  }
}

extension Scripts {
  /// a folder, and the nearest .envrc from there up to the home: its place and the name of the token in it
  private static let finds = #"""
  sub tok { my $d = shift; while ($d =~ m{^/.}) { if (open my $f, "<", "$d/.envrc") { my $n = ""; while (<$f>) { next if /^\s*#/; if (/CLAUDE_TOKEN_NAME="?([A-Za-z0-9._-]+)/) { $n = $1 } elsif ($n eq "" && m{pass show claude/token-([A-Za-z0-9._-]+)}) { $n = $1 } } return ($d, $n) } last if $d eq $ENV{HOME}; $d =~ s{/[^/]*$}{} } return ("", "") }
  """#
  static let hasTokens = "@@TOKENS"
  /// The name as the program that runs there has it: the .envrc may have been changed since it started, and then it is still on the old one. Only the name leaves this line, the key beside it does not
  private static func runs(_ b: Body) -> String {
    #"""
    for p in $(herdr --session '\#(b.hsession)' pane process-info --pane '\#(b.pane)' </dev/null 2>/dev/null | grep -oE '"pid":[0-9]+' | cut -d: -f2); do
      case "$(ps -o comm= -p "$p" 2>/dev/null)" in *claude*) ;; *) continue;; esac
      n=$( { if [ -r "/proc/$p/environ" ]; then tr '\0' '\n' < "/proc/$p/environ"; else ps -Eww -o command= -p "$p" | tr ' ' '\n'; fi; } 2>/dev/null | sed -nE 's/^CLAUDE_TOKEN_NAME=([A-Za-z0-9._-]+)$/\1/p' | tail -1)
      [ -z "$n" ] || { echo "@@RUNS $n"; break; }
    done
    """# + "\n"
  }
  static func tokens(_ b: Body, _ others: [(session: String, folder: String)]) -> String {
    let folder = b.cwd
    return path + (isWord(b.hsession) && isWord(b.pane) ? runs(b) : "") + #"""
    command -v maw >/dev/null || { echo 'maw is not there: the token cannot be changed from here' >&2; exit 3; }
    echo '\#(hasTokens)'
    cd \#(quoted(folder)) 2>/dev/null || { echo 'its folder is not there any more' >&2; exit 6; }
    maw token list </dev/null 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' | awk '/^Tokens/{on=1;next} /^[^ ]/{on=0} on' | sed -nE 's/^ *[0-9]+\. ([A-Za-z0-9._-]+).*/@@NAME \1/p'
    perl -MJSON::PP -e '
    """# + "\n" + finds + #"""
      my ($d, $n) = tok(shift); print "\@\@NOW $n\n" if $n ne "";
      while (@ARGV) { my ($s, $f) = splice @ARGV, 0, 2; my ($e, $m) = tok($f); print "\@\@SAME $s\n" if $m ne "" && $m eq $n }
      for my $f (glob("$ENV{HOME}/.oracle/usage-cache/*.json")) { open my $h, "<", $f or next; local $/; my $o = eval { decode_json(<$h>) } or next; next unless ref $o eq "HASH" && ($o->{account} // "") =~ /^[A-Za-z0-9._-]+$/;
        print join(" ", "\@\@SHARE", $o->{account}, map { defined $o->{$_} && $o->{$_} =~ /^[0-9.]+$/ ? int $o->{$_} : "-" } qw(seven_day_pct seven_day_reset five_hour_pct five_hour_reset ts)), "\n" }
    ' \#(quoted(folder)) \#(others.filter { isSession($0.session) }.map { "\($0.session) \(quoted($0.folder))" }.joined(separator: " "))
    """# + "\n"
  }
  /// The name of another one into the .envrc that counts there. It says which one it was
  static func retoken(_ folder: String, _ name: String) -> String {
    path + #"""
    command -v maw >/dev/null || { echo 'maw is not there: the token cannot be changed from here' >&2; exit 3; }
    r=$(perl -e '
    """# + "\n" + finds + #"""
      my ($d, $n) = tok(shift); print "$n $d"' \#(quoted(folder)))
    was=${r%% *}; d=${r#* }
    [ -n "$d" ] && cd "$d" || { echo 'there is no .envrc in its folder: nobody knows which token it has' >&2; exit 6; }
    team=--no-team; grep -q '^export CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1' .envrc && team=
    maw token use '\#(isWord(name) ? name : "none")' $team </dev/null >/dev/null 2>&1 || { echo 'maw could not write the name of the token' >&2; exit 5; }
    perl -e '
    """# + "\n" + finds + #"""
      my ($d, $n) = tok(shift); exit($n eq shift() ? 0 : 1)' \#(quoted(folder)) '\#(isWord(name) ? name : "none")' || { echo 'the token is still the old one' >&2; exit 5; }
    echo "@@WAS $was"
    """# + "\n"
  }
}
extension Reading {
  static func tokens(_ d: Data) -> TokenBook {
    var names: [String] = [], now: String?, runs: String?, same: [String] = [], shares: [String: TokenShare] = [:]
    for l in String(decoding: d, as: UTF8.self).split(separator: "\n") {
      let w = l.split(separator: " ").map(String.init)
      guard w.count > 1 else { continue }
      switch w[0] {
      case "@@NAME": if Scripts.isWord(w[1]), !names.contains(w[1]) { names.append(w[1]) }
      case "@@NOW": if Scripts.isWord(w[1]) { now = w[1] }
      case "@@RUNS": if Scripts.isWord(w[1]) { runs = w[1] }
      case "@@SAME": same.append(w[1])
      case "@@SHARE" where w.count > 6:
        func n(_ i: Int) -> Double? { Double(w[i]) }
        func ms(_ i: Int) -> Double? { n(i).flatMap { $0 > 0 ? $0 * 1000 : nil } }
        shares[w[1]] = TokenShare(name: w[1], week: n(2).map { Int($0) }, weekEnds: ms(3), hours: n(4).map { Int($0) }, hoursEnd: ms(5), seen: ms(6))
      default: break
      }
    }
    // (those beside it were compared by what stands in their folders. When that is not what runs here they are somebody else's)
    return TokenBook(current: runs ?? now, all: names.map { shares[$0] ?? TokenShare(name: $0) }, same: runs == nil || runs == now ? same : [])
  }
}

extension Reach {
  public func tokens(_ s: String) async throws -> TokenBook {
    let b = try pane(s), others = awake(b.account).filter { $0.can(.tokens) && $0.session != b.session }.prefix(80).map { (session: $0.session, folder: $0.cwd) }
    return Reading.tokens(try await shell.run(Scripts.tokens(b, others), in: b.account, wait: 25))
  }
  /// Its Claude Code ends and comes up again with the same conversation, on this token; nil: on the one it has. The name is changed first: when that does not work nothing has stopped. words: what it
  /// hears then. What ran in its background does not come back by itself
  public func restart(_ s: String, token: String?, words: String?) async throws -> Woken {
    let b = try pane(s), id = b.id, talk = b.session
    guard b.can(.tokens) else { throw PurrError(status: 422, message: PurrError.cannot(b.kind, .tokens)) }
    var was: String?
    if let token {
      guard Scripts.isWord(token) else { throw PurrError(status: 400, message: "no such token") }
      let d = try await shell.run(Scripts.retoken(b.cwd, token), in: b.account, wait: 30)
      was = String(decoding: d, as: UTF8.self).split(separator: "\n").first { $0.hasPrefix("@@WAS ") }.map { String($0.dropFirst(6)) }
    }
    do { try await sleep(id, anyway: true) } catch {
      // (it goes on as it was: so does its .envrc)
      if let was, Scripts.isWord(was), (error as? PurrError).map({ [7, 8, 9].contains($0.status) }) == true { _ = try? await shell.run(Scripts.retoken(b.cwd, was), in: b.account, wait: 30) }
      throw error
    }
    let r = try await rouse(talk)
    if let words, !words.isEmpty, case .ready(let up) = r.opened { try? await type(words, into: up.id) }
    return r
  }
}
