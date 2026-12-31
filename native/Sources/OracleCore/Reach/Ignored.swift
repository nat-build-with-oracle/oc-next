import Foundation

// What git ignores in a worktree, and what would be lost with its folder: a `.env`, a database, a folder with data. `git status` says nothing of these, and `git worktree remove` takes them along without
// a word. So they are looked for before a folder goes, named with their size, and the folder stays until the person has said yes to just these. When in doubt something counts

/// what lies in a worktree, is ignored by git, and is nowhere else on that computer
public struct Ignored: Codable, Equatable, Sendable {
  /// a file, or a folder with all that is in it, as git names it
  public struct Thing: Codable, Equatable, Sendable {
    public var path: String, bytes: Double, files: Int
    public init(path: String, bytes: Double, files: Int) { (self.path, self.bytes, self.files) = (path, bytes, files) }
  }
  /// It stands for all of them as they are now: another file, or one that was written since, makes another mark. A yes is for a mark
  public var mark: String
  /// the largest first
  public var things: [Thing]
  /// how many things, files and bytes there are, also when not all of them are in `things`
  public var count: Int, files: Int, bytes: Double
  public init(mark: String, things: [Thing], count: Int, files: Int, bytes: Double) { (self.mark, self.things, self.count, self.files, self.bytes) = (mark, things, count, files, bytes) }
  public var isNone: Bool { count == 0 }
  /// every one of them is named. Without that nobody can say yes
  public var isNamed: Bool { things.count == count }
  /// so many are named
  public static let most = 60
}

extension Scripts {
  /// Names under which build tools keep what they can make again: the ones that `sweep` clears
  static let anew = "node_modules .build .build-release .build-ios .next .turbo DerivedData"
  /// `left FOLDER MAIN SECONDS`: sets K (the mark), N (how many things) and O (what `Reading.ignored` reads). It fails when it could not look at everything in time: then nobody knows what is in there.
  /// What does not count: folders of build tools (and `dist`, `__pycache__`, and `target` beside its Cargo.toml or pom.xml) that git itself ignores as a whole and that are no repository of their own;
  /// a file that lies at the same place in the main checkout with the same content; a link, which holds nothing. A file that git was told not to look at (skip-worktree, assume-unchanged) counts when
  /// it was changed: git is silent about that one, too
  static let left = #"""
  left() {
    O=$(perl -MCwd=abs_path -e '
      my ($t, $m, $s) = @ARGV; alarm $s; $t = abs_path($t); $m = $m ? abs_path($m) : ""; exit 3 unless $t && -d $t && $t ne ($m // "");
      my %b = map { $_ => 1 } qw(\#(anew) dist __pycache__); my $read = 256 << 20; my @all;
      sub same { my ($r, $n) = @_; return 0 unless $m; my ($a, $b) = ("$t/$r", "$m/$r"); return 0 if -l $b || !-f $b || (-s $b || 0) != $n || $n > $read;
        my $real = abs_path($b) // return 0; return 0 if index($real, "$t/") == 0; $read -= $n;
        open my $x, "<:raw", $a or return 0; open my $y, "<:raw", $b or return 0;
        while (1) { my $i = read $x, my $p, 1 << 20; my $j = read $y, my $q, 1 << 20; return 0 unless defined $i && defined $j && $i == $j && $p eq $q; return 1 unless $i } }
      sub count { my ($top) = @_; my ($k, $n, $c) = (0, 0, 0); my @q = ($top);
        while (defined(my $r = pop @q)) { my @i = lstat "$t/$r"; if (!@i) { $n++ unless $!{ENOENT}; next } next if -l _;
          if (-d _) { if (opendir my $o, "$t/$r") { push @q, map { "$r/$_" } grep { $_ ne "." && $_ ne ".." } readdir $o } else { $n++ } next }
          next if !-f _ || $r =~ m{(^|/)\.DS_Store$} || same($r, $i[7]); $k += $i[7]; $n++; $c = $i[10] if $i[10] > $c }
        push @all, [$top, $k, $n, $c] if $n }
      sub git { open my $g, "-|", "git", "-C", $t, @_ or exit 4; local $/; my $d = <$g> // ""; close $g or exit 4; return $d }
      my @e = split /\0/, git(qw(status --porcelain=v1 -z --ignored=matching --untracked-files=normal));
      while (defined(my $e = shift @e)) { my ($k, $r) = (substr($e, 0, 2), substr($e, 3)); shift @e if $k =~ /[RC]/; next unless $k eq "!!";
        if ($r =~ s{/$}{}) { my ($d, $n) = $r =~ m{^(.*/)?([^/]+)$}; $d = "$t/" . ($d // "");
          next if !-l "$t/$r" && !-e "$t/$r/.git" && ($b{$n} || $n eq "target" && (-e $d . "Cargo.toml" || -e $d . "pom.xml")) }
        count($r) }
      for (split /\0/, git(qw(ls-files -v -z))) { my ($k, $r) = /^(\S) (.*)$/s or next; next unless $k =~ /[Sa-z]/; next if -l "$t/$r" || !-f "$t/$r";
        count($r) if git("hash-object", "--", $r) ne git("rev-parse", "--verify", "-q", ":0:$r") }
      my ($k, $n) = (0, 0); for (@all) { $k += $_->[1]; $n += $_->[2] }
      print "\@\@IGNORED ", scalar(@all), " $n $k\n"; print "\@\@HAS $_->[1] $_->[2] $_->[3] ", unpack("H*", $_->[0]), "\n" for sort { $b->[1] <=> $a->[1] || $a->[0] cmp $b->[0] } @all;
    ' "$1" "$2" "$3" 2>/dev/null) && K=$(printf '%s\n' "$O" | (cd / && git hash-object --stdin)) && [ -n "$K" ] || { echo 'what git ignores in it could not be looked at' >&2; return 1; }
    N=$(printf '%s\n' "$O" | sed -n '1s/^@@IGNORED \([0-9]*\) .*/\1/p'); [ -n "$N" ] || return 1
    O=$(echo "@@MARK $K"; printf '%s\n' "$O" | head -n \#(Ignored.most + 1))
  }

  """#
}

extension Reading {
  /// nil: nobody looked, or not everything arrived. That is not the same as "there is nothing"
  static func ignored(_ d: Data) -> Ignored? {
    var out: Ignored?, mark: String?
    for l in String(decoding: d, as: UTF8.self).split(separator: "\n") {
      let w = l.split(separator: " ").map(String.init)
      if w.count == 2, w[0] == "@@MARK" { mark = w[1] }
      if w.count == 4, w[0] == "@@IGNORED", let m = mark, let c = Int(w[1]), let f = Int(w[2]), let b = Double(w[3]) { out = Ignored(mark: m, things: [], count: c, files: f, bytes: b) }
      if w.count == 5, w[0] == "@@HAS", let b = Double(w[1]), let f = Int(w[2]) { out?.things.append(.init(path: path(w[4]), bytes: b, files: f)) }
    }
    return out.flatMap { $0.things.count == min($0.count, Ignored.most) ? $0 : nil }
  }
  /// (it goes as numbers: a name may hold a line break)
  private static func path(_ hex: String) -> String {
    let h = Array(hex.utf8), b = stride(from: 0, to: h.count - 1, by: 2).compactMap { UInt8(String(decoding: h[$0...$0 + 1], as: UTF8.self), radix: 16) }
    return String(String(decoding: b, as: UTF8.self).map { $0.isNewline ? " " : $0 })
  }
}

#if os(macOS)
/// for a check: what the script that every computer gets finds in a worktree of this account
public func ignoredHere(_ folder: String, of main: String) async -> [String] {
  guard let d = try? await RealShell().run(Scripts.path + Scripts.left + "left \(Scripts.quoted(folder)) \(Scripts.quoted(main)) 20 || exit 5; printf '%s\\n' \"$O\"\n", in: Account(""), wait: 30), let i = Reading.ignored(d) else { return ["IGNORED could not look"] }
  return ["IGNORED \(i.count) things \(i.files) files \(Int(i.bytes)) bytes named \(i.isNamed)"] + i.things.map { "  HAS \(Int($0.bytes)) in \($0.files) \($0.path)" }
}
#endif
