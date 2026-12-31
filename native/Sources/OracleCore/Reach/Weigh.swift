import Foundation

/// What one gets back when somebody sleeps: the memory of its Claude Code with all that this has started, and what lies in its repository that can be built anew. It is measured when the person
/// asks who shall sleep, and at no other time
public struct Weight: Codable, Equatable, Sendable {
  /// bytes
  public var ram: Double, disk: Double
  /// the repository or worktree it stands in: two in one place have its files only once. nil: nothing there may be cleared
  public var folder: String?
  public init(ram: Double, disk: Double = 0, folder: String? = nil) { (self.ram, self.disk, self.folder) = (ram, disk, folder) }
}

extension Scripts {
  /// Names under which build tools keep what they can make again. Only these, only where git itself ignores them, never through a link, and never the `wt` of a repository: those are worktrees of others
  private static let built = #"""
  my %b = map { $_ => 1 } qw(node_modules .build .build-release .build-ios .next .turbo DerivedData);
  sub top { my ($d) = @_; my $t = ""; if (open my $g, "-|", "git", "-C", $d, "rev-parse", "--show-toplevel") { $t = <$g> // ""; chomp $t; close $g } return $t =~ m{/github\.com/[^/]+/[^/]+} ? $t : "" }
  sub hits { my ($t) = @_; my @h; my @q = ([$t, 0]);
    while (my $x = shift @q) { my ($d, $n) = @$x; opendir my $o, $d or next;
      for my $e (readdir $o) { next if $e eq "." || $e eq ".." || $e eq ".git" || $e eq "wt"; my $p = "$d/$e"; next if -l $p || !-d $p;
        if ($b{$e} || $e eq "target" && -e "$d/Cargo.toml") { push @h, $p if system("git", "-C", $t, "check-ignore", "-q", $p) == 0 } elsif ($n < 4) { push @q, [$p, $n + 1] } } }
    return @h }
  # whatever runs: its folder and its program. (A service may run out of such a folder: then nothing there is touched)
  sub places { my %p; if (-d "/proc/self") { for my $l (glob "/proc/[0-9]*") { my ($i) = $l =~ /(\d+)$/; for (qw(cwd exe)) { my $r = readlink "$l/$_"; push @{$p{$i}}, $r if $r } } }
    elsif (open my $l, "-|", "lsof -w -n -P -u $< -a -d cwd,txt -Fpn 2>/dev/null") { my $i = 0; while (<$l>) { if (/^p(\d+)/) { $i = $1 } elsif (/^n(\/.*)/) { push @{$p{$i}}, $1 } } close $l } return \%p }
  my (%kids, %kb, %up, %is); open my $ps, "-|", "ps -axo pid=,ppid=,rss=,comm=" or exit 1; while (<$ps>) { my ($i, $u, $r, $c) = split " ", $_, 4; push @{$kids{$u}}, $i; ($kb{$i}, $up{$i}, $is{$i}) = ($r, $u, $c) } close $ps;
  sub tree { my @a = @_; my %s; while (defined(my $i = shift @a)) { next if $s{$i}++; push @a, @{$kids{$i} || []} } return keys %s }
  my %pid; for my $f (glob "$ENV{HOME}/.claude/sessions/*.json") { open my $h, "<", $f or next; local $/; my $j = <$h>; my ($i) = $j =~ /"pid"\s*:\s*(\d+)/; my ($s) = $j =~ /"sessionId"\s*:\s*"([0-9a-f-]{36})"/; $pid{$s} = $i if $i && $s && defined $kb{$i} }
  """#
  /// of: the conversations, each with the folder it stands in
  static func weigh(_ of: [(session: String, folder: String)]) -> String {
    "exec perl -e '\n  alarm 35; $| = 1;\n" + built + #"""
      my (%top, %ours); my @a = @ARGV; my @all; while (@a) { my ($s, $d) = splice @a, 0, 2; my $i = $pid{$s}; my @t = $i ? tree($i) : (); my $r = 0; $r += $kb{$_} // 0 for @t; print "\@\@RAM $s $r\n"; # (the shell of its pane goes with it)
        my $u = $i ? $up{$i} : 0; push @t, $u if $u && $is{$u} =~ m{(^|/|-)(zsh|bash|fish|sh)$}; my $t = top($d); push @all, [$s, $t]; $ours{$t}{$_} = 1 for @t }
      my $p = places(); my %du;
      for my $t (grep { $_ } map { $_->[1] } @all) { next if exists $du{$t}; my $busy = 0;
        for my $i (keys %$p) { next if $ours{$t}{$i}; for (@{$p->{$i}}) { if ($_ eq $t || index($_, "$t/") == 0 && index($_, "$t/wt/") != 0) { $busy = 1; last } } last if $busy }
        my @h = $busy ? () : hits($t); my $k = 0; if (@h && open my $u, "-|", "du", "-sk", @h) { while (<$u>) { $k += (split)[0] } close $u } $du{$t} = $k }
      print "\@\@DISK $_->[0] ", $du{$_->[1]} // 0, " $_->[1]\n" for grep { $_->[1] } @all;
    """# + "' " + of.map { "'\(isSession($0.session) ? $0.session : "-")' \(quoted($0.folder))" }.joined(separator: " ") + "\n"
  }
  /// clears what `weigh` counted in one repository, and looks once more whether anything runs there. Says how much it was
  static func sweep(_ folder: String) -> String {
    "exec perl -e '\n" + built + #"""
      use File::Path (); my $t = top($ARGV[0]); exit 3 unless $t; my $p = places();
      for my $i (keys %$p) { for (@{$p->{$i}}) { if ($_ eq $t || index($_, "$t/") == 0 && index($_, "$t/wt/") != 0) { print STDERR "something runs there\n"; exit 9 } } }
      my @h = hits($t); my $k = 0; if (@h && open my $u, "-|", "du", "-sk", @h) { while (<$u>) { $k += (split)[0] } close $u }
      File::Path::remove_tree($_, {safe => 0}) for @h; print "\@\@SWEPT $k\n";
    """# + "' \(quoted(folder))\n"
  }
}

extension Reading {
  static func weights(_ d: Data) -> [String: Weight] {
    var out: [String: Weight] = [:]
    for l in String(decoding: d, as: UTF8.self).split(separator: "\n") {
      let p = l.split(separator: " ", maxSplits: 3).map(String.init)
      if p.count >= 3, p[0] == "@@RAM", let k = Double(p[2]) { out[p[1], default: Weight(ram: 0)].ram = k * 1024 }
      if p.count == 4, p[0] == "@@DISK", let k = Double(p[2]) { out[p[1], default: Weight(ram: 0)].disk = k * 1024; out[p[1]]?.folder = k > 0 ? p[3] : nil }
    }
    return out
  }
}

extension Reach {
  /// Each computer is asked once, for all of its own. One that does not answer in time is not in it, and the app goes on with what it takes for usual
  public func weights(_ all: [String]) async throws -> [String: Weight] {
    let mine = all.compactMap { s in (try? pane(s)).map { (s, $0) } }.filter { $0.1.agent == "claude" }
    if shell is DemoShell { return Dictionary(mine.map { s, b in let n = b.session.utf8.reduce(0) { ($0 * 31 + Int($1)) % 997 }; let w = Weight(ram: Double(280 + n % 260) * 1_048_576, disk: n % 5 == 0 ? Double(300 + n * 3) * 1_048_576 : 0, folder: n % 5 == 0 ? b.host + ":" + b.cwd : nil); if let f = w.folder { Weighed.shared.add(f, b.account, b.cwd, w.disk) }; return (s, w) }) { a, _ in a } }
    return await withTaskGroup(of: [String: Weight].self) { g in
      for (a, some) in Dictionary(grouping: mine, by: \.1.account) {
        g.addTask {
          guard let d = try? await self.shell.run(Scripts.weigh(some.map { ($0.1.session, $0.1.cwd) }), in: a, wait: 38) else { return [:] }
          let r = Reading.weights(d)
          return Dictionary(some.compactMap { s, b in r[b.session].map { w in let key = w.folder.map { "\(b.host):\($0)" }; if let key, let path = w.folder { Weighed.shared.add(key, a, path, w.disk) }; return (s, Weight(ram: w.ram, disk: w.disk, folder: key)) } }) { a, _ in a }
        }
      }
      return await g.reduce(into: [:]) { $0.merge($1) { a, _ in a } }
    }
  }
  /// The build files of a place where nobody is any more. Only a place that this Mac has weighed itself, and the script looks once more whether anything runs there
  public func sweep(_ folder: String) async throws -> Double {
    guard let (a, path) = Weighed.shared.at(folder) else { throw PurrError(status: 404, message: "not weighed") }
    if shell is DemoShell { return Weighed.shared.disk(folder) }
    let d = try await shell.run(Scripts.sweep(path), in: a, wait: 90), s = String(decoding: d, as: UTF8.self)
    guard let k = s.firstMatch(of: #/@@SWEPT (\d+)/#).flatMap({ Double($0.1) }) else { throw PurrError(status: 502, message: "no answer") }
    return k * 1024
  }
}
/// where the last weighing found something to clear
private final class Weighed: @unchecked Sendable {
  static let shared = Weighed()
  private let lock = NSLock()
  private var all: [String: (account: Account, path: String, disk: Double)] = [:]
  func add(_ key: String, _ a: Account, _ path: String, _ disk: Double) { lock.withLock { all[key] = (a, path, disk) } }
  func at(_ key: String) -> (Account, String)? { lock.withLock { all[key].map { ($0.account, $0.path) } } }
  func disk(_ key: String) -> Double { lock.withLock { all[key]?.disk ?? 0 } }
}
