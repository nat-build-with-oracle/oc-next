import Foundation

/// A server that an oracle has started and that goes on without it: a program of its account that waits for calls on a port. Only its name and its ports are told, never how it was started nor
/// what it was given: a key may stand there
public struct Server: Codable, Equatable, Sendable, Identifiable {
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
  /// Who runs (of this account only: number, parent, beginning, name) and who of them waits on which ports. On Linux both stand in /proc, where nothing has to be installed for it
  private static let listeners = #"""
  use POSIX (); $ENV{LC_ALL} = "C"; my $linux = -d "/proc/self"; my (%up, %at, %is, %by);
  sub runs { (%up, %at, %is, %by) = (); open my $h, "-|", "ps", "-axo", "pid=,ppid=,uid=,stat=,lstart=,ucomm=" or exit 1;
    while (<$h>) { my ($i, $u, $o, $z, @r) = split " "; next if $z =~ /^Z/; my @w = splice @r, 0, 5; ($up{$i}, $by{$i}, $at{$i}, $is{$i}) = ($u, $o, join("_", @w), join("-", @r)) } close $h }
  sub ports { my %p;
    if ($linux) { my %n; for my $f (qw(/proc/net/tcp /proc/net/tcp6)) { open my $h, "<", $f or next; while (<$h>) { my @c = split " "; $n{$c[9]} = hex $1 if @c > 9 && $c[3] eq "0A" && $c[7] eq $< && $c[1] =~ /:([0-9A-F]+)$/ } }
      for my $i (keys %up) { next unless $by{$i} == $<; for (glob "/proc/$i/fd/*") { my $l = readlink; $p{$i}{$n{$1}} = 1 if defined $l && $l =~ /^socket:\[(\d+)\]$/ && $n{$1} } } }
    elsif (open my $h, "-|", "lsof -w -nP -a -u $< -iTCP -sTCP:LISTEN -Fpn 2>/dev/null") { my $i = 0; while (<$h>) { if (/^p(\d+)/) { $i = $1 } elsif (/^n.*:(\d+)$/) { $p{$i}{$1} = 1 } } close $h }
    return \%p }
  """#
  /// Which servers each of these has started. It is one's own when the pane that stands in its environment is that of the oracle; where macOS does not show that, when it runs under it. One with
  /// the pane of somebody else is theirs, and one that nobody can tell is nobody's: it is not named at all
  static func serves(_ of: [(session: String, hsession: String, pane: String)]) -> String {
    path + "exec perl -e '\n  alarm 18; $| = 1;\n" + listeners + #"""
      my %asked; while (@ARGV) { my ($s, $h, $p) = splice @ARGV, 0, 3; $asked{$s} = "$h $p" }
      runs(); my $p = ports();
      my @live; for my $f (glob "$ENV{HOME}/.claude/sessions/*.json") { open my $h, "<", $f or next; local $/; my $j = <$h>; my ($i) = $j =~ /"pid"\s*:\s*(\d+)/; my ($s) = $j =~ /"sessionId"\s*:\s*"([0-9a-f-]{36})"/; push @live, [$s, $i] if $i && $s && defined $up{$i} && $by{$i} == $< }
      # the pane in which each of them was started, out of its environment: this goes no further than these lines
      my %env; my @of = ((map { $_->[1] } @live), keys %$p);
      if ($linux) { for my $i (@of) { open my $h, "<", "/proc/$i/environ" or next; local $/; my $e = <$h> // ""; $e =~ tr/\0/ /; $env{$i} = $e } }
      elsif (@of && open my $h, "-|", "ps", "-E", "-ww", "-o", "pid=,command=", "-p", join(",", @of)) { my %o = map { $_ => 1 } @of; my $i = 0; while (<$h>) { $i = $1 if /^\s*(\d+) / && $o{$1}; $env{$i} .= $_ } close $h }
      for my $i (keys %env) { my $e = $env{$i}; my ($x) = $e =~ /.*\sHERDR_PANE_ID=([A-Za-z0-9_:.-]+)/s; my ($s) = $e =~ /.*\sHERDR_SESSION=([A-Za-z0-9_.-]+)/s; ($s) = $e =~ m{.*\sHERDR_SOCKET_PATH=\S*/sessions/([^/\s]+)/}s unless $s; $env{$i} = $x ? ($s // "default") . " $x" : "" }
      # an app with a window that it has opened is no server of its own, whatever it listens to: the very app that asks may be one. (Python on a Mac runs out of such a folder, too)
      my %app; if (!$linux && %$p && open my $h, "-|", "ps", "-o", "pid=,comm=", "-p", join(",", keys %$p)) { while (<$h>) { $app{$1} = 1 if m{^\s*(\d+) .*\.app/Contents/} && !m{/Python\.app/Contents/MacOS/Python$} } close $h }
      my %m; @m{qw(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec)} = 0 .. 11;
      sub born { my ($i) = @_; my @w = split /_/, $at{$i} // ""; return 0 unless @w == 5 && defined $m{$w[1]}; my ($h, $n, $s) = split /:/, $w[3]; return POSIX::mktime($s, $n, $h, $w[2], $m{$w[1]}, $w[4] - 1900, 0, 0, -1) // 0 }
      # (a file of one that is gone may lie there still, with a number that is another program by now)
      my %pid; for (sort { born($a->[1]) <=> born($b->[1]) } @live) { my ($s, $i) = @$_; next if $asked{$s} && $env{$i} && $env{$i} ne $asked{$s} && $pid{$s} && $env{$pid{$s}} eq $asked{$s}; $pid{$s} = $i }
      my (%own, %root, %key, %above);
      for my $s (keys %pid) { my $i = $pid{$s}; my ($r, $j, $n, $h) = ($i, $i, 0, 0);
        while ($j && $j > 1 && $n++ < 60) { $above{$j} = 1; $h = 1 if $is{$j} eq "herdr"; $r = $j unless $h || $by{$j} != $<; $j = $up{$j}; $j = 0 unless $j && defined $up{$j} }
        # (the shell of its pane, right under herdr)
        $r = $i unless $h; ($own{$r}, $own{$i}, $root{$s}) = ($s, $s, $r); my $k = $env{$i} || $asked{$s} or next; $key{$k} = exists $key{$k} && $key{$k} ne $s ? "" : $s }
      { my $j = $$; my $n = 0; while ($j && $j > 1 && $n++ < 60) { $above{$j} = 1; $j = $up{$j} // 0 } }
      for my $i (sort { $a <=> $b } keys %$p) { next if !defined $up{$i} || $by{$i} != $< || $above{$i} || $is{$i} eq "herdr" || $app{$i}; my ($s, $in, $n, $j) = ("", 0, 0, $i);
        my ($under, $by_shell) = ("", 0); while ($j && $j > 1 && $n++ < 60) { if ($own{$j}) { $under = $own{$j}; $in = $pid{$under} == $j ? 1 : 0; last } $by_shell = 1 if $is{$j} =~ /^-?(ba|z|da|fi)?sh$/ && $j != $i; $j = $up{$j} // 0 }
        # (what Claude Code runs for itself, without a shell between, are its tools and no servers: they come and go with it)
        next if $in && !$by_shell;
        # (a pane gets the number of one that was closed: what is older than its shell was left there by somebody else)
        if ($env{$i}) { $s = $key{$env{$i}} // ""; $s = "" if $s && born($i) < born($root{$s}) } else { $s = $under }
        next unless $s && exists $asked{$s}; (my $name = $is{$i}) =~ s/[^A-Za-z0-9._+-]//g; $in = 0 if $under ne $s;
        print "\@\@SERVES $s $i $at{$i} ", $name || "?", " ", join(",", sort { $a <=> $b } keys %{$p->{$i}}), " $in\n" }
    '
    """# + of.map { " '\(isSession($0.session) ? $0.session : "-")' '\(isWord($0.hsession) ? $0.hsession : "-")' '\(isWord($0.pane) ? $0.pane : "-")'" }.joined() + "\n"
  }
  /// Ends these, and looks at each of them once more right before: the same number, the same beginning, the same name, and still at one of its ports. It is asked to go (TERM) and never made to.
  /// Whoever is there after some seconds, or whose port is taken up again at once, is named
  static func ends(_ all: [Server]) -> String {
    path + "exec perl -e '\n  alarm 25; $| = 1;\n" + listeners + #"""
      my @all; while (@ARGV) { my ($i, $at, $is, $on) = splice @ARGV, 0, 4; push @all, [$i, $at, $is, [split /,/, $on]] }
      runs(); my $p = ports(); my %me; { my $j = $$; my $n = 0; while ($j && $j > 1 && $n++ < 60) { $me{$j} = 1; $j = $up{$j} // 0 } }
      sub same { my ($i, $at, $is) = @{$_[0]}; my $n = $is{$i} // ""; $n =~ s/[^A-Za-z0-9._+-]//g; return defined $up{$i} && $by{$i} == $< && $at{$i} eq $at && ($n || "?") eq $is }
      for my $x (@all) { my $i = $x->[0]; if ($i > 1 && !$me{$i} && same($x) && grep { $p->{$i}{$_} } @{$x->[3]}) { kill "TERM", $i } else { print "\@\@OTHER $i\n" } }
      my $n = 0; while ($n++ < 25) { select undef, undef, undef, 0.25; runs(); last unless grep { same($_) } @all } $p = ports(); my %on; for my $i (keys %$p) { $on{$_} = 1 for keys %{$p->{$i}} }
      for my $x (@all) { print same($x) || (grep { $on{$_} } @{$x->[3]}) ? "\@\@STAYS" : "\@\@GONE", " $x->[0]\n" }
    '
    """# + all.filter { isServer($0) }.map { " \($0.pid) '\($0.began)' '\($0.name)' \($0.ports.map(String.init).joined(separator: ","))" }.joined() + "\n"
  }
  static func isServer(_ s: Server) -> Bool {
    s.pid > 1 && !s.ports.isEmpty && s.began.range(of: "^[A-Za-z0-9_:]+$", options: .regularExpression) != nil && (s.name == "?" || s.name.range(of: "^[A-Za-z0-9._+-]+$", options: .regularExpression) != nil)
  }
}

extension Reading {
  static func serves(_ d: Data) -> [String: [Server]] {
    var out: [String: [Server]] = [:]
    for l in String(decoding: d, as: UTF8.self).split(separator: "\n") where l.hasPrefix("@@SERVES ") {
      let w = l.split(separator: " ").map(String.init)
      guard w.count == 7, let pid = Int(w[2]) else { continue }
      let s = Server(pid: pid, began: w[3], name: w[4], ports: w[5].split(separator: ",").compactMap { Int($0) }, isInside: w[6] == "1" ? true : nil)
      if Scripts.isServer(s) { out[w[1], default: []].append(s) }
    }
    return out
  }
  static func stays(_ d: Data) -> Set<Int> { Set(String(decoding: d, as: UTF8.self).split(separator: "\n").filter { $0.hasPrefix("@@STAYS ") }.compactMap { Int($0.dropFirst(8)) }) }
}

extension Reach {
  /// Each computer is asked once, for all of its own. Whoever has none, or whose computer does not answer, is not in it
  public func servers(_ all: [String]) async throws -> [String: [Server]] {
    let mine = all.compactMap { s in (try? pane(s)).map { (s, $0) } }.filter { $0.1.agent == "claude" }
    return await withTaskGroup(of: [String: [Server]].self) { g in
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
  public func end(_ s: String, servers ids: [String]) async throws -> [Server] {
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
  private var all: [String: (account: Account, servers: [Server], at: Date)] = [:]
  func put(_ s: String, _ a: Account, _ servers: [Server]) { lock.withLock { all[s] = servers.isEmpty ? nil : (a, servers, .now) } }
  func take(_ s: String, _ ids: Set<String>) -> (Account, [Server])? {
    lock.withLock {
      guard let o = all[s], -o.at.timeIntervalSinceNow < 600 else { all[s] = nil; return nil }
      let some = o.servers.filter { ids.contains($0.id) }
      all[s]?.servers.removeAll { ids.contains($0.id) }
      return (o.account, some)
    }
  }
}
