import Foundation

// What an oracle has beside its chats: what came into its inbox, its notes, its labs, and the pull requests and issues of its repository. The files are those of its folder ψ, read on its own computer and
// only when somebody looks; GitHub is asked by the Mac's `gh`, as for the board. Nothing is written, and nothing of it is kept on a disk. (The pages: OracleDesk/HomePage.swift)

/// a file or a folder of ψ. path: from ψ on, "inbox/handoff/2027-01-02.md"
public struct HomePaper: Codable, Equatable, Identifiable, Sendable {
  public var path: String, at: Double
  /// of something that was looked for: the words round it
  public var words: String?
  public var id: String { path }
  public init(path: String, at: Double, words: String? = nil) { (self.path, self.at, self.words) = (path, at, words) }
  /// "2026-05-30_14-22_m5-mawjs_quick-ping.md" is "m5 mawjs quick ping": the day stands beside it
  public var title: String {
    var t = (path as NSString).lastPathComponent
    for e in [".md", ".txt"] where t.hasSuffix(e) { t.removeLast(e.count) }
    let bare = t.replacingOccurrences(of: #"^\d{4}-\d{2}-\d{2}([_T-]\d{2}[-:.]?\d{2}([-:.]?\d{2})?)?[_-]*"#, with: "", options: .regularExpression)
    return (bare.isEmpty ? t : bare).replacingOccurrences(of: "[_-]+", with: " ", options: .regularExpression)
  }
  /// "handoff"; of what lies in the inbox itself nothing
  public var folder: String? { let p = path.split(separator: "/"); return p.count > 2 ? String(p[1]) : nil }
}
/// a pull request or an issue that is open
public struct HomeWork: Codable, Equatable, Identifiable, Sendable {
  public var number: Int, title: String, at: Double, who: String, isPull: Bool, note: String?
  public var id: String { (isPull ? "pr " : "issue ") + "\(number)" }
}
public struct OracleHome: Codable, Equatable, Sendable {
  /// "demo-co/solis-oracle"; nil: nobody knows which repository it is
  public var repo: String?
  public var inbox: [HomePaper], labs: [HomePaper], work: [HomeWork]
  /// so many lie in the inbox, and the newest of them are here
  public var all: Int
  /// it has such a folder
  public var hasFolder: Bool
  /// why GitHub said nothing
  public var trouble: String?
}
public struct HomeText: Codable, Equatable, Sendable {
  public var text: String, isCut: Bool
  /// of a folder: what is in it
  public var inside: [String]
}

extension Scripts {
  static let homes = #"\@\@HOMED"#
  /// what: list, read, seek, marks (which notes there are) or texts (the beginnings of some of them, HomeMind.swift). Everything else in hex, so that nothing in it means anything to a shell
  static func home(_ what: String, _ cwd: String, _ words: [String] = []) -> String {
    #"""
    exec perl -e '
      use strict; use Cwd qw(realpath); alarm 40; my ($what, @w) = @ARGV; @w = map { pack "H*", $_ } @w; my $cwd = shift @w; my $psi = "\xcf\x88";
      sub hx { unpack "H*", $_[0] }
      # (a worktree has its own copy, or none: the one of the main checkout is where the oracle lives)
      # (read from .git itself: git does not answer in a folder that belongs to another user of the computer)
      my $top = $cwd; $top =~ s{/[^/]*$}{} until -e "$top/.git" || $top !~ m{/}; my $git = $top;
      if (-f "$top/.git" && open my $g, "<", "$top/.git") { my $l = <$g> // ""; $git = $1 if $l =~ m{^gitdir:\s*(/.*?)/\.git/worktrees/} }
      my ($root) = grep { defined && -d } map { length $_ ? "$_/$psi" : undef } $git, $top, $cwd;
      unless ($root) { print "\@\@HOMED 0 0\n"; exit }
      # a path of it, and nothing outside: no step up, nothing hidden, and a link only where a folder of ψ itself is one
      sub inside { my ($p) = @_; return if $p =~ /\0/; my @s = split m{/}, $p; return if !@s || grep { $_ eq "" || /^\./ } @s;
        my $top = realpath("$root/$s[0]") // return; my $r = realpath("$root/$p") // return; $r eq $top || index($r, "$top/") == 0 ? $r : undef }
      if ($what eq "list") {
        my (@in, @labs); my $d = "$root/inbox";
        for my $f (glob(quotemeta($d) . "/*"), glob(quotemeta($d) . "/*/*")) { next if -l $f || !-f $f; push @in, [(stat _)[9], substr $f, length($root) + 1] }
        for my $f (glob(quotemeta("$root/lab") . "/*")) { push @labs, [(stat _)[9], substr $f, length($root) + 1] if -d $f }
        my $n = @in; @in = sort { $b->[0] <=> $a->[0] } @in; splice @in, 300 if @in > 300; @labs = sort { $b->[0] <=> $a->[0] } @labs; splice @labs, 300 if @labs > 300;
        print "\@\@IN $_->[0] ", hx($_->[1]), "\n" for @in; print "\@\@LAB $_->[0] ", hx($_->[1]), "\n" for @labs; print "\@\@HOMED 1 $n\n";
      } elsif ($what eq "read") {
        my $r = inside($w[0]); unless ($r) { print "\@\@NONE\n"; exit }
        if (-d $r) { opendir my $h, $r or exit; my @all = sort grep { !/^\./ } readdir $h; my ($m) = grep { /^readme\.md$/i } @all; splice @all, 200 if @all > 200;
          print "\@\@INSIDE ", hx($_), "\n" for @all; $r = $m && !-l "$r/$m" ? "$r/$m" : ""; }
        my $t = ""; if ($r && -f $r) { open my $h, "<", $r or exit; read $h, $t, 200_001; }
        if ($t =~ /\0/) { print "\@\@BINARY\n"; $t = "" }
        print "\@\@TEXT ", (length $t > 200_000 ? 1 : 0), " ", hx(substr $t, 0, 200_000), "\n\@\@HOMED 1 0\n";
      } elsif ($what eq "texts") {
        for my $p (@w) { my $r = inside($p); next unless $r && -f $r; my $t = ""; open my $h, "<", $r or next; read $h, $t, 9000; close $h; $t = "" if $t =~ /\0/; print "\@\@NOTE ", hx($p), " ", hx($t), "\n" }
        print "\@\@HOMED 1 0\n";
      } elsif ($what eq "marks") {
        my $n = 0; my @dirs = map { inside($_) ? [$_, "$root/$_"] : () } qw(memory inbox writing plans learn lab outbox);
        while (my $x = shift @dirs) { last if $n >= 30000; my ($rel, $dir) = @$x; opendir my $h, $dir or next;
          for my $e (readdir $h) { next if $e =~ /^\./ || $e eq "node_modules" || $e eq "origin"; my $f = "$dir/$e"; next if -l $f; if (-d _) { push @dirs, ["$rel/$e", $f]; next }
            next unless $e =~ /\.(md|txt)$/i && -s _ && -s _ < 2_000_000; $n++; print "\@\@MARK ", (stat _)[9], " ", -s _, " ", hx("$rel/$e"), "\n" } }
        print "\@\@HOMED 1 $n\n";
      } else {
        my @re = map { qr/\Q$_\E/i } @w; my @hits; my $seen = 0;
        my @dirs = map { inside($_) ? [$_, "$root/$_"] : () } qw(memory inbox writing plans learn lab outbox);
        while (my $x = shift @dirs) { last if time - $^T > 15; my ($rel, $dir) = @$x; opendir my $h, $dir or next;
          for my $e (readdir $h) { next if $e =~ /^\./ || $e eq "node_modules" || $e eq "origin"; my $f = "$dir/$e"; next if -l $f;
            if (-d _) { push @dirs, ["$rel/$e", $f]; next } next unless $e =~ /\.(md|txt)$/i && -s _ < 2_000_000; my $at = (stat _)[9]; open my $o, "<", $f or next; local $/; my $t = <$o> // ""; $seen++;
            my ($v, $p) = (0, undef); for my $i (0 .. $#re) { my $in = $t =~ $re[$i] ? $-[0] : undef; $p //= $in; $v += defined $in ? 1 : 0; $v += 0.6 if $e =~ $re[$i] } next unless $v;
            push @hits, [$v, $at, "$rel/$e", $p // 0]; } }
        @hits = sort { $b->[0] <=> $a->[0] || $b->[1] <=> $a->[1] } @hits; splice @hits, 40 if @hits > 40;
        for (@hits) { my $t = ""; if (open my $o, "<", "$root/$_->[2]") { seek $o, ($_->[3] > 90 ? $_->[3] - 90 : 0), 0; read $o, $t, 420 } $t =~ s/^[\x80-\xbf]+//; $t =~ s/\s+/ /g; print "\@\@HIT $_->[1] ", hx($_->[2]), " ", hx($t), "\n" }
        print "\@\@HOMED 1 $seen\n";
      }
    '
    """# + " \(what) \(([cwd] + words).map { $0.utf8.map { String(format: "%02x", $0) }.joined() }.joined(separator: " "))\n"
  }
}

extension Reading {
  static func unhex(_ s: Substring) -> String {
    let u = Array(s.utf8)
    func n(_ c: UInt8) -> UInt8 { c > 96 ? c - 87 : c &- 48 }
    return String(decoding: stride(from: 0, to: u.count - 1, by: 2).map { n(u[$0]) << 4 | n(u[$0 + 1]) }, as: UTF8.self)
  }
  /// the lines of such an answer, when it came to its end
  static func home(_ d: Data) -> (lines: [[Substring]], has: Bool, count: Int)? {
    let all = String(decoding: d, as: UTF8.self).split(separator: "\n").map { $0.split(separator: " ", omittingEmptySubsequences: false) }
    guard let end = all.last(where: { $0.first == "@@HOMED" }), end.count > 2 else { return nil }
    return (all, end[1] == "1", Int(end[2]) ?? 0)
  }
  static func homeList(_ d: Data) -> OracleHome? {
    guard let (all, has, n) = home(d) else { return nil }
    func papers(_ k: String) -> [HomePaper] { all.filter { $0.first! == k && $0.count > 2 }.map { HomePaper(path: unhex($0[2]), at: (Double($0[1]) ?? 0) * 1000) } }
    return OracleHome(repo: nil, inbox: papers("@@IN"), labs: papers("@@LAB"), work: [], all: n, hasFolder: has)
  }
  static func homeText(_ d: Data) -> HomeText? {
    guard let (all, _, _) = home(d), let t = all.first(where: { $0.first == "@@TEXT" && $0.count > 2 }) else { return nil }
    return HomeText(text: unhex(t[2]), isCut: t[1] == "1", inside: all.filter { $0.first! == "@@INSIDE" && $0.count > 1 }.map { unhex($0[1]) })
  }
  static func homeHits(_ d: Data) -> [HomePaper]? {
    home(d).map { $0.lines.filter { $0.first! == "@@HIT" && $0.count > 3 }.map { HomePaper(path: unhex($0[2]), at: (Double($0[1]) ?? 0) * 1000, words: unhex($0[3]).replacingOccurrences(of: "\u{FFFD}", with: "")) } }
  }
  static func homeWork(_ d: Data, isPull: Bool) throws -> [HomeWork] {
    struct Who: Decodable { var login: String? }
    struct Label: Decodable { var name: String }
    struct Raw: Decodable { var number: Int, title: String, updatedAt: String?, author: Who?, labels: [Label]?, isDraft: Bool?, reviewDecision: String? }
    return try JSONDecoder().decode([Raw].self, from: d).map { r in
      HomeWork(number: r.number, title: r.title, at: r.updatedAt.flatMap(ms) ?? 0, who: r.author?.login ?? "", isPull: isPull, note: r.isDraft == true ? "draft" : r.reviewDecision == "APPROVED" ? "approved" : r.reviewDecision == "CHANGES_REQUESTED" ? "changes requested" : r.labels?.prefix(3).map(\.name).joined(separator: ", "))
    }
  }
}

extension Reach {
  private func homeBody(_ s: String) throws -> Body { guard let b = body(s) else { throw PurrError(status: 404, message: "it is not there any more") }; return b }
  /// its repository, as its folder says it
  private func repo(of b: Body) async -> String? {
    let own = Soul.key(b.cwd), all = await MainActor.run { board.souls.first { $0.bodies.contains { $0.id == b.id } }?.id }
    return [all, own].compactMap { $0 }.first { $0.range(of: #"^[A-Za-z0-9_][A-Za-z0-9_.-]*/[A-Za-z0-9_.][A-Za-z0-9_.-]*$"#, options: .regularExpression) != nil }
  }
  public func home(_ s: String) async throws -> OracleHome {
    let b = try homeBody(s), repo = await repo(of: b)
    async let files = shell.run(Scripts.home("list", b.cwd), in: b.account, wait: 45)
    var work: [HomeWork] = [], trouble: String?
    if let repo {
      if shell is DemoShell, gh == nil { work = Self.madeUp } else if let gh {
        do {
          async let p = gh(["pr", "list", "--repo", repo, "--state", "open", "--limit", "50", "--json", "number,title,updatedAt,author,isDraft,reviewDecision,labels"])
          async let i = gh(["issue", "list", "--repo", repo, "--state", "open", "--limit", "50", "--json", "number,title,updatedAt,author,labels"])
          work = try await Reading.homeWork(p, isPull: true) + Reading.homeWork(i, isPull: false)
        } catch { trouble = error.localizedDescription }
      }
    }
    guard var h = Reading.homeList(try await files) else { throw PurrError(status: 502, message: "not understood") }
    (h.repo, h.work, h.trouble) = (repo, work.sorted { $0.at > $1.at }, trouble)
    return h
  }
  public func homeRead(_ s: String, _ path: String) async throws -> HomeText {
    let b = try homeBody(s)
    guard path.utf8.count < 1000, let t = Reading.homeText(try await shell.run(Scripts.home("read", b.cwd, [path]), in: b.account, wait: 45)) else { throw PurrError(status: 404, message: "it is not there any more") }
    return t
  }
  public func homeSeek(_ s: String, _ question: String) async throws -> [HomePaper] {
    let b = try homeBody(s), words = Recalling.words(String(question.prefix(400)))
    guard !words.isEmpty, let h = Reading.homeHits(try await shell.run(Scripts.home("seek", b.cwd, words), in: b.account, wait: 45)) else { throw PurrError(status: 400, message: "not understood") }
    return h
  }
  /// what stands in one of them: only of its own repository. id: "pr 12" or "issue 12"
  public func homeWork(_ s: String, _ id: String) async throws -> IssueText {
    let b = try homeBody(s), p = id.split(separator: " ")
    guard p.count == 2, p[0] == "pr" || p[0] == "issue", let n = Int(p[1]), let repo = await repo(of: b) else { throw PurrError(status: 400, message: "not understood") }
    if shell is DemoShell, gh == nil { return try await issueText(repo + "#\(n)") }
    guard let gh else { throw PurrError(status: 501, message: "not here") }
    return try IssueText.read(try await gh([String(p[0]), "view", "\(n)", "--repo", repo, "--json", "body,comments"]))
  }
  private static var madeUp: [HomeWork] {
    let now = Date.now.timeIntervalSince1970 * 1000
    return [HomeWork(number: 41, title: "Tomorrow's sun comes from two models", at: now - 1_800_000, who: "kim", isPull: true, note: "draft"), HomeWork(number: 38, title: "Three days of the meter are missing", at: now - 9_000_000, who: "kim", isPull: false, note: "bug"), HomeWork(number: 35, title: "Send the weekly report by itself", at: now - 200_000_000, who: "ada", isPull: false, note: nil)]
  }
}
