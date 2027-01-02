import Foundation

// Who works how much: the turns of a day, and how long they took, out of what Claude Code and Codex write down themselves at the end of each (omp does not: there a turn goes from the person's words to
// the last answer). A transcript may have gigabytes: the beginning of the day is looked for in it by halves, and nothing before it is read (80 of them, 8.6 GB in all, took 1.5 s). Nothing is kept on that computer

/// what one conversation did within a day
public struct TurnTally: Codable, Equatable, Sendable {
  /// those that ended in it. (One that somebody stopped with Esc counts, too: it worked)
  public var turns: Int
  /// how long they took, ms, as far as it lies within the day, and every minute once. What waited for a yes is in it
  public var ms: Double
  public var longest: Double
  /// the one that has not ended yet: since when, ms. It may also be one that broke off: whether somebody is at work is known to herdr alone
  public var open: Double?
  /// what it said last on that day, and when, ms
  public var say: String?, at: Double?
  public init(turns: Int, ms: Double, longest: Double = 0, open: Double? = nil, say: String? = nil, at: Double? = nil) { (self.turns, self.ms, self.longest, self.open, self.say, self.at) = (turns, ms, longest, open, say, at) }
}
/// of: by the id of a body, only those that had a turn. silent: the computers that did not answer, so that nobody takes theirs for idle
public struct TurnDay: Codable, Equatable, Sendable {
  public var of: [String: TurnTally], silent: [String]
  public init(of: [String: TurnTally] = [:], silent: [String] = []) { (self.of, self.silent) = (of, silent) }
}

extension Scripts {
  /// (as it stands in the script, where perl wants it so)
  static let hasTurns = #"\@\@TURNS"#
  /// from, to: seconds. The clock is that of whoever asks: a day begins where the person is
  static func turns(_ talks: [String], from: Int, to: Int) -> String {
    #"""
    exec perl -e '
      use JSON::PP; use Time::Local; alarm 50;
    """# + "\n" + Self.talks + #"""
      my ($from, $to, @all) = @ARGV; my @dirs = glob("$ENV{HOME}/.claude/projects/*/");
      sub iso { my @t = gmtime $_[0]; sprintf "%04d-%02d-%02dT%02d:%02d:%02d", $t[5] + 1900, $t[4] + 1, @t[3, 2, 1, 0] }
      sub secs { $_[0] =~ /^(\d+)-(\d+)-(\d+)T(\d+):(\d+):(\d+)(\.\d+)?/ ? timegm($6, $5, $4, $3, $2 - 1, $1) + ($7 // 0) : 0 }
      my ($begin, $end) = (iso($from), iso($to));
      for my $s (@all) {
        # (the folders of Claude Code are listed once for all of them)
        my ($f) = $s =~ /:/ ? () : sort { (stat $b)[9] <=> (stat $a)[9] } grep { -e } map { "$_$s.jsonl" } @dirs; my $kind = "claude"; ($f, $kind) = talk($s) unless $f; my ($cx, $omp) = (($kind // "") eq "codex", ($kind // "") eq "omp");
        next unless $f && (stat $f)[9] >= $from && open my $h, "<", $f;
        my ($lo, $hi) = (0, -s $f);
        while ($hi - $lo > 2e6) {
          my $mid = int(($lo + $hi) / 2); my $t = ""; seek $h, $mid, 0; <$h>;
          while (tell($h) < $hi) { my $l = <$h>; last unless defined $l; if ($l =~ /"timestamp":"(\d{4}-[0-9T:.-]+)/) { $t = $1; last } }
          if ($t ne "" && $t lt $begin) { $lo = $mid } else { $hi = $mid }
        }
        seek $h, $lo, 0; <$h> if $lo;
        my ($n, $open, $say, $at, @spans) = (0, 0, "", "");
        my $add = sub { my ($x, $y) = @_; $x = $from if $x < $from; push @spans, [$x, $y] if $y > $x };
        while (<$h>) {
          my $k = $cx ? (/"type":"task_complete"/ ? 1 : /"type":"task_started"/ ? 2 : /"type":"turn_aborted"/ ? 3 : 0)
            : $omp ? (!/"type":"message"/ ? 0 : /"role":"user"/ && !/"synthetic":true|"steering":true/ ? 2 : !/"role":"assistant"/ ? 0 : /"stopReason":"(?:stop|length|error)"/ ? 1 : /"stopReason":"aborted"/ ? 3 : 2)
            : index($_, "\"subtype\":\"turn_duration\"") >= 0 ? 1 : index($_, "\"type\":\"assistant\"") >= 0 ? 2 : index($_, "\"text\":\"[Request interrupted by user") >= 0 ? 3 : 0;
          next if !$k || index($_, "\"isSidechain\":true") >= 0;
          my ($t) = /"timestamp":"(\d{4}-[0-9T:.-]+)/ or next; next if $t lt $begin;
          my ($d) = $k == 1 ? /"duration(?:Ms|_ms)":(\d+)/ : ();
          if ($t ge $end) {
            # (one that goes on over midnight: what lies before it belongs to this day, and the turn itself to the next)
            last unless $open; next if $k == 2;
            $add->($open, $to) if $omp || $k == 3 || secs($t) - ($d // 0) / 1000 < $to; $open = 0; last
          }
          if ($omp && $k == 1) { $n++; $add->($open || secs($t), secs($t)); $open = 0; ($say, $at) = ($_, $t) if /"type":"text"/ }
          elsif ($k == 1) { $n++; $add->(secs($t) - ($d // 0) / 1000, secs($t)); $open = 0; ($say, $at) = ($_, $t) if $cx && /"last_agent_message":"/ }
          elsif ($k == 3) { if ($open) { $n++; $add->($open, secs($t)); $open = 0 } }
          else { $open ||= secs($t); ($say, $at) = ($_, $t) if !$cx && !$omp && index($_, "\"type\":\"text\"") >= 0 && index($_, "\"isApiErrorMessage\":true") < 0 }
        }
        next unless $n || $open || @spans;
        # (Claude Code reckons some turns from an earlier prompt, so that they lie over others: 22 hours in a day of 16. A minute counts once)
        my ($ms, $longest, $till) = (0, 0, 0);
        for (sort { $a->[0] <=> $b->[0] } @spans) { my ($x, $y) = @$_; $longest = ($y - $x) * 1000 if ($y - $x) * 1000 > $longest; $x = $till if $x < $till; if ($y > $x) { $ms += ($y - $x) * 1000; $till = $y } }
        my $w = "";
        if ($say ne "" && (my $o = eval { decode_json($say) })) { $w = $cx ? $o->{payload}{last_agent_message} // "" : join "\n", map { $_->{text} // "" } grep { ref $_ eq "HASH" && ($_->{type} // "") eq "text" } @{$o->{message}{content}} }
        print "\@\@TURNS ", encode_json({ id => substr($s, 0, 36), turns => $n, ms => int $ms, longest => int $longest, $open ? (open => int($open * 1000)) : (), $w ne "" ? (say => substr($w, 0, 600), at => int(secs($at) * 1000)) : () }), "\n";
      }
      print "\@\@TURNED\n";
    '
    """# + " \(from) \(to) \(talks.filter(isTalk).joined(separator: " "))\n"
  }
}
extension Reading {
  /// by Claude Code's own id of the conversation. nil: it did not come to its end, and what is missing would look like somebody who did nothing
  static func turns(_ d: Data) -> [String: TurnTally]? {
    struct Row: Decodable { var id: String }
    var out: [String: TurnTally] = [:], isWhole = false
    for l in String(decoding: d, as: UTF8.self).split(separator: "\n") {
      if l == "@@TURNED" { isWhole = true }
      guard l.hasPrefix("@@TURNS ") else { continue }
      let j = Data(l.dropFirst(8).utf8)
      if let r = try? JSONDecoder().decode(Row.self, from: j), let t = try? JSONDecoder().decode(TurnTally.self, from: j) { out[r.id] = t }
    }
    return isWhole ? out : nil
  }
}

extension Reach {
  /// Each computer is asked once, for all of its own. A day that is over is read only once: nothing comes to it any more
  public func turns(_ all: [String], from: Double, to: Double) async throws -> TurnDay {
    guard from.isFinite, to.isFinite, from > 0, to > from, to - from <= 2 * 86_400, to < 1e11 else { throw PurrError(status: 400, message: "no such day") }
    let isOver = to < Date.now.timeIntervalSince1970, day = "\(Int(from))-\(Int(to))"
    var told: Set<String> = [], out = TurnDay(), asked: [(id: String, body: Body)] = []
    for s in all {
      // (the same conversation open in two panes has one transcript, and counts once)
      guard let b = body(s), Scripts.isSession(b.session), told.insert("\(b.account.target) \(b.session)").inserted else { continue }
      if isOver, let t = Turned.shared.at(day, b) { if let t = t.tally { out.of[s] = t } } else { asked.append((s, b)) }
    }
    // (only yes or no comes out of the group: InTurn.swift says why)
    let found = Shelf<Account, [String: TurnTally]>(), by = Dictionary(grouping: asked, by: \.body.account)
    await inTurn(by.map { ($0, $1.map(\.body.talk)) }, most: 8) { a, some in
      if let d = try? await self.shell.run(Scripts.turns(some, from: Int(from), to: Int(to)), in: a, wait: 55), let r = Reading.turns(d) { found.put(a, r) }
      return true
    }
    let now = found.now
    for (a, some) in by {
      guard let r = now[a] else { out.silent.append(some[0].body.host); continue }
      for (id, b) in some {
        let t = r[b.session]
        if let t { out.of[id] = t }
        // (one that went over midnight and has not ended yet is not all told)
        if isOver, t?.open == nil { Turned.shared.keep(day, b, t) }
      }
    }
    out.silent = Set(out.silent).sorted()
    return out
  }
}
/// the days that are over, for as long as the app runs
private final class Turned: @unchecked Sendable {
  struct Kept { let tally: TurnTally? }
  static let shared = Turned()
  private let lock = NSLock()
  private var days: [String: [String: Kept]] = [:]
  private func key(_ b: Body) -> String { "\(b.account.target) \(b.session)" }
  func at(_ day: String, _ b: Body) -> Kept? { lock.withLock { days[day]?[key(b)] } }
  func keep(_ day: String, _ b: Body, _ t: TurnTally?) {
    lock.withLock {
      days[day, default: [:]][key(b)] = Kept(tally: t)
      if days.count > 10, let old = days.keys.min() { days[old] = nil }
    }
  }
}
