import Foundation

/// A server that an oracle has started and that goes on without it: a program of its account that waits for calls on a port. Only its name and its ports are told, never how it was started nor
/// what it was given: a key may stand there
public struct LeftServer: Codable, Equatable, Sendable, Identifiable {
  public var pid: Int
  /// when that program began, to the second: a number is given to somebody else some day, and then it is not the same one
  public var began: String
  public var name: String
  public var ports: [Int]
  /// it still runs under its Claude Code, which may end it on its way out
  public var isInside: Bool?
  public var id: String { "\(pid)@\(began)" }
  public init(pid: Int, began: String, name: String, ports: [Int], isInside: Bool? = nil) { (self.pid, self.began, self.name, self.ports, self.isInside) = (pid, began, name, ports, isInside) }
}

extension Scripts {
  /// Who runs (number, parent, account, beginning, name) and who of this account waits on which ports. On Linux the ports stand in /proc, where nothing has to be installed for it
  private static let listeners = #"""
  use POSIX (); $ENV{LC_ALL} = "C"; my $linux = -d "/proc/self"; my (%up, %at, %is, %by);
  sub runs { (%up, %at, %is, %by) = (); open my $h, "-|", "ps", "-axo", "pid=,ppid=,uid=,stat=,lstart=,ucomm=" or exit 1;
    while (<$h>) { my ($i, $u, $o, $z, @r) = split " "; next if $z =~ /^Z/; my @w = splice @r, 0, 5; ($up{$i}, $by{$i}, $at{$i}, $is{$i}) = ($u, $o, join("_", @w), join("-", @r)) } close $h;
    # (there the kernel has it to the tick; what ps makes of it may be a second more or less the next time)
    if ($linux) { for my $i (keys %up) { open my $f, "<", "/proc/$i/stat" or next; my $l = <$f> // ""; my @f = $l =~ /.*\) (.*)/s ? split(" ", $1) : (); $at{$i} = $f[19] if @f > 19 } } }
  sub ports { my %p;
    if ($linux) { my %n; for my $f (qw(/proc/net/tcp /proc/net/tcp6)) { open my $h, "<", $f or next; while (<$h>) { my @c = split " "; $n{$c[9]} = hex $1 if @c > 9 && $c[3] eq "0A" && $c[7] eq $< && $c[1] =~ /:([0-9A-F]+)$/ } }
      for my $i (keys %up) { next unless $by{$i} == $<; for (glob "/proc/$i/fd/*") { my $l = readlink; $p{$i}{$n{$1}} = 1 if defined $l && $l =~ /^socket:\[(\d+)\]$/ && $n{$1} } } }
    elsif (open my $h, "-|", "lsof -w -nP -a -u $< -iTCP -sTCP:LISTEN -Fpn 2>/dev/null") { my $i = 0; while (<$h>) { if (/^p(\d+)/) { $i = $1 } elsif (/^n.*:(\d+)$/) { $p{$i}{$1} = 1 } } close $h }
    return \%p }
  # (node calls itself MainThread on Linux: there the file that it runs says more)
  sub name { my ($i) = @_; my $n = $is{$i} // ""; if ($linux && $n eq "MainThread") { my $f = readlink "/proc/$i/exe"; $n = $1 if defined $f && $f =~ m{([^/ ]+)(?: \(deleted\))?$} } $n =~ s/[^A-Za-z0-9._+-]//g; return $n eq "" ? "?" : $n }
  sub herdr { return ($is{$_[0]} // "") =~ /^herdr/ }
  # itself, who started it, and so on
  sub above { my ($i) = @_; my ($n, @a) = (0); while ($i && $i > 1 && defined $up{$i} && $n++ < 60) { push @a, $i; $i = $up{$i} } return @a }
  """#
  /// Which servers each of these has started. It is one's own when the pane that stands in its environment is that of the oracle; where macOS does not show that, when it runs under it. One with
  /// the pane of somebody else is theirs, and one that nobody can tell is nobody's: it is not named at all. Wherever two could be meant it is neither
  static func serves(_ of: [(session: String, hsession: String, pane: String)]) -> String {
    path + "exec perl -e '\n  alarm 18; $| = 1;\n" + listeners + #"""
      my %asked; while (@ARGV) { my ($s, $h, $p) = splice @ARGV, 0, 3; $asked{$s} = "$h $p" } delete $asked{"-"};
      runs(); my $p = ports();
      my @live; for my $f (glob "$ENV{HOME}/.claude/sessions/*.json") { open my $h, "<", $f or next; local $/; my $j = <$h> // ""; my ($i) = $j =~ /"pid"\s*:\s*(\d+)/; my ($s) = $j =~ /"sessionId"\s*:\s*"([0-9a-f-]{36})"/; push @live, [$s, $i] if $i && $s && defined $up{$i} && $by{$i} == $< }
      # The pane in which each of them was started, out of its environment: this goes no further than these lines. (ps writes it behind the arguments, and those are cut off: anything may stand there)
      my %env; my @of = ((map { $_->[1] } @live), keys %$p);
      sub says { my %o = map { $_ => 1 } @of; my ($i, %t) = (0); if (@of && open my $h, "-|", "ps", @_, "-ww", "-o", "pid=,command=", "-p", join(",", @of)) { while (<$h>) { $i = $1 if /^\s*(\d+) / && $o{$1}; $t{$i} .= $_ } close $h } return \%t }
      if ($linux) { for my $i (@of) { open my $h, "<", "/proc/$i/environ" or next; local $/; my $e = <$h> // ""; $e =~ tr/\0/ /; $env{$i} = " $e" } }
      else { my ($all, $args) = (says("-E"), says()); for my $i (keys %$all) { my $a = $args->{$i} // ""; $a =~ s/\s+$//; $env{$i} = $a ne "" && index($all->{$i}, $a) == 0 ? substr($all->{$i}, length $a) : "" } }
      for my $i (keys %env) { my $e = $env{$i}; my ($x) = $e =~ /.*\sHERDR_PANE_ID=([A-Za-z0-9_:.-]+)/s; my ($s) = $e =~ /.*\sHERDR_SESSION=([A-Za-z0-9_.-]+)/s; ($s) = $e =~ m{.*\sHERDR_SOCKET_PATH=\S*/sessions/([^/\s]+)/}s unless $s; $env{$i} = $x ? ($s // "default") . " $x" : "" }
      # an app with a window that it has opened is no server of its own, whatever it listens to: the very app that asks may be one. (Python on a Mac runs out of such a folder, too)
      my %app; if (!$linux && %$p && open my $h, "-|", "ps", "-o", "pid=,comm=", "-p", join(",", keys %$p)) { while (<$h>) { $app{$1} = 1 if m{^\s*(\d+) .*\.app/Contents/} && !m{/Python\.app/Contents/MacOS/Python$} } close $h }
      my %m; @m{qw(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec)} = 0 .. 11;
      sub born { my ($i) = @_; return $at{$i} if ($at{$i} // "") =~ /^\d+$/; my @w = split /_/, $at{$i} // ""; return 0 unless @w == 5 && defined $m{$w[1]}; my ($h, $n, $s) = split /:/, $w[3]; return POSIX::mktime($s, $n, $h, $w[2], $m{$w[1]}, $w[4] - 1900, 0, 0, -1) // 0 }
      # Which program each conversation is. The file of one that is gone may lie there still, with a number that is another program by now: herdr has the last word, and where that does not settle it, it is none
      my (%may, %pid); for (@live) { push @{$may{$_->[0]}}, $_->[1] if $env{$_->[1]} }
      for my $s (keys %may) { my @c = @{$may{$s}}; my @hit = $asked{$s} ? grep { $env{$_} eq $asked{$s} } @c : (); @hit = @c unless @hit; $pid{$s} = $hit[0] if @hit == 1 }
      # whose program each of them is ("-": of somebody awake who was not asked about), the shell of its pane, right under herdr, and whose each pane is
      my (%own, %root, %key, %over, %outer); for my $x (@live) { $own{$x->[1]} = "-"; $over{$_} = 1 for above($x->[1]) } $over{$_} = 1 for above($$);
      my %one = map { $pid{$_} => $_ } keys %pid;
      for my $s (keys %pid) { my $i = $pid{$s}; $own{$i} = $s; my ($r, $in) = ($i, 0); for (above($i)) { if (herdr($_)) { $in = 1; last } if ($_ != $i && $one{$_}) { $outer{$s} = $one{$_}; last } $r = $_ if $by{$_} == $< }
        # (what was started by one that another one has started belongs to that other one. And whoever is not in a pane any more has none)
        next unless $in; $root{$s} = $r; $own{$r} = exists $own{$r} && $own{$r} ne $s ? "-" : $s if $r != $i; $key{$env{$i}} = exists $key{$env{$i}} ? "" : $s }
      for my $i (sort { $a <=> $b } keys %$p) { next if !defined $up{$i} || $by{$i} != $< || $over{$i} || herdr($i) || $app{$i};
        my ($under, $in, $shell) = ("", 0, 0); for my $j (above($i)) { last if herdr($j); if ($own{$j}) { $under = $own{$j}; $in = 1 if $under ne "-" && $pid{$under} == $j; last } $shell = 1 if $j != $i && $is{$j} =~ /^-?(ba|z|da|fi)?sh$/ }
        # (what Claude Code runs for itself, without a shell between, are its tools and no servers: they come and go with it)
        next if $in && !$shell; $under = $outer{$under} while $outer{$under};
        # (a pane may get the number of one that was closed: what is older than its shell was left there by somebody else. And what runs under another one awake is theirs, whatever its environment says)
        my $s = $under; if ($env{$i}) { $s = $key{$env{$i}} // ""; $s = "" if $s ne "" && (born($i) < born($root{$s}) || $under ne "" && $under ne $s) }
        next unless $s ne "" && exists $asked{$s};
        print "\@\@SERVES $s $i $at{$i} ", name($i), " ", join(",", sort { $a <=> $b } keys %{$p->{$i}}), " ", ($in && $under eq $s ? 1 : 0), "\n" }
    '
    """# + of.map { " '\(isSession($0.session) ? $0.session : "-")' '\(isWord($0.hsession) ? $0.hsession : "-")' '\(isWord($0.pane) ? $0.pane : "-")'" }.joined() + "\n"
  }
  /// Ends these, and looks at each of them once more right before: the same number, the same beginning, the same name, and still at one of its ports. It is asked to go (TERM) and never made to.
  /// Whoever is there after some seconds is named, and so is one whose port is taken up again at once by another one of its name: somebody keeps it running
  static func ends(_ all: [LeftServer]) -> String {
    path + "exec perl -e '\n  alarm 25; $| = 1;\n" + listeners + #"""
      my @all; while (@ARGV) { my ($i, $at, $is, $on) = splice @ARGV, 0, 4; push @all, [$i, $at, $is, [split /,/, $on]] }
      runs(); my $p = ports(); my %me = map { $_ => 1 } above($$);
      sub same { my ($i, $at, $is) = @{$_[0]}; return defined $up{$i} && $by{$i} == $< && $at{$i} eq $at && name($i) eq $is }
      for my $x (@all) { my $i = $x->[0]; my $on = $p->{$i} || {}; if ($i > 1 && !$me{$i} && same($x) && grep { $on->{$_} } @{$x->[3]}) { kill "TERM", $i } else { print "\@\@OTHER $i\n" } }
      my $n = 0; while ($n++ < 25) { select undef, undef, undef, 0.25; runs(); last unless grep { same($_) } @all }
      select undef, undef, undef, 0.7; $p = ports(); runs(); my %on; for my $i (keys %$p) { $on{name($i) . " $_"} = 1 for keys %{$p->{$i}} }
      for my $x (@all) { my $stays = same($x) || grep { $on{"$x->[2] $_"} } @{$x->[3]}; print $stays ? "\@\@STAYS" : "\@\@GONE", " $x->[0]\n" }
    '
    """# + all.filter { isServer($0) }.map { " \($0.pid) '\($0.began)' '\($0.name)' \($0.ports.map(String.init).joined(separator: ","))" }.joined() + "\n"
  }
  static func isServer(_ s: LeftServer) -> Bool {
    s.pid > 1 && !s.ports.isEmpty && s.began.range(of: "^[A-Za-z0-9_:]+$", options: .regularExpression) != nil && (s.name == "?" || s.name.range(of: "^[A-Za-z0-9._+-]+$", options: .regularExpression) != nil)
  }
}

extension Reading {
  static func serves(_ d: Data) -> [String: [LeftServer]] {
    var out: [String: [LeftServer]] = [:]
    for l in String(decoding: d, as: UTF8.self).split(separator: "\n") where l.hasPrefix("@@SERVES ") {
      let w = l.split(separator: " ").map(String.init)
      guard w.count == 7, let pid = Int(w[2]) else { continue }
      let s = LeftServer(pid: pid, began: w[3], name: w[4], ports: w[5].split(separator: ",").compactMap { Int($0) }, isInside: w[6] == "1" ? true : nil)
      if Scripts.isServer(s) { out[w[1], default: []].append(s) }
    }
    return out
  }
  static func stays(_ d: Data) -> Set<Int> { Set(String(decoding: d, as: UTF8.self).split(separator: "\n").filter { $0.hasPrefix("@@STAYS ") }.compactMap { Int($0.dropFirst(8)) }) }
}

extension Reach {
  /// Each computer is asked once, for all of its own. Whoever has none, or whose computer does not answer, is not in it
  public func servers(_ all: [String]) async throws -> [String: [LeftServer]] {
    let mine = all.compactMap { s in (try? pane(s)).map { (s, $0) } }.filter { $0.1.agent == "claude" }
    return await withTaskGroup(of: [String: [LeftServer]].self) { g in
      for (a, some) in Dictionary(grouping: mine, by: \.1.account) {
        g.addTask {
          guard let d = try? await self.shell.run(Scripts.serves(some.map { ($0.1.session, $0.1.hsession, $0.1.pane) }), in: a, wait: 20) else { return [:] }
          let r = Reading.serves(d)
          return Dictionary(some.compactMap { s, b in
            Offered.shared.put(s, a, r[b.session] ?? [])
            return r[b.session].map { (s, $0) }
          }) { x, _ in x }
        }
      }
      return await g.reduce(into: [:]) { $0.merge($1) { x, _ in x } }
    }
  }
  /// Ends those of them that the person has ticked, by their ids, and gives back who did not go. Only what this Mac has found and named a moment ago can be ended, whoever asks and from where
  public func end(_ s: String, servers ids: [String]) async throws -> [LeftServer] {
    guard !ids.isEmpty else { return [] }
    guard let (a, all) = Offered.shared.take(s, Set(ids)), all.count == Set(ids).count else { throw PurrError(status: 409, message: PurrError.notOffered) }
    let stays = Reading.stays(try await shell.run(Scripts.ends(all), in: a, wait: 30))
    return all.filter { stays.contains($0.pid) }
  }
}
extension PurrError { static let notOffered = "nobody was asked about that server" }

/// what the last question named, for ten minutes, and each of them once
private final class Offered: @unchecked Sendable {
  static let shared = Offered()
  private let lock = NSLock()
  private var all: [String: (account: Account, servers: [LeftServer], at: Date)] = [:]
  func put(_ s: String, _ a: Account, _ servers: [LeftServer]) { lock.withLock { all[s] = servers.isEmpty ? nil : (a, servers, .now) } }
  func take(_ s: String, _ ids: Set<String>) -> (Account, [LeftServer])? {
    lock.withLock {
      guard let o = all[s], -o.at.timeIntervalSinceNow < 600 else { all[s] = nil; return nil }
      let some = o.servers.filter { ids.contains($0.id) }
      all[s]?.servers.removeAll { ids.contains($0.id) }
      return (o.account, some)
    }
  }
}
