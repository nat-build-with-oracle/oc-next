import Foundation

/// something Claude Code can be told to do by its name: "/recap"
public struct Skill: Codable, Identifiable, Equatable, Sendable {
  public var name: String
  /// what it is for, in its author's words
  public var about: String
  /// how much it is used there, and what was used lately counts more; 0: never
  public var used = 0
  public var id: String { name }
}

extension Reach {
  /// Those of an account, the one used most on top. (As with folders, whoever asks may sit at an iPad: only an account that is looked at)
  public func skills(of a: Account) async throws -> [Skill] {
    guard accounts().contains(a) else { throw PurrError(status: 404, message: PurrError.noPlace) }
    return Reading.skills(try await shell.run(Scripts.skills, in: a, wait: 25))
  }
}

extension Scripts {
  /// Skills, commands and what plugins bring along: how much each is used, its name, and the first words of its description. Of every file only its head
  /// is read, and of what Claude Code keeps about its use nothing but the counts (after a week a use counts half)
  static let skills = #"""
  perl -e '
    my (%seen, %use);
    my $c = eval { require JSON::PP; open my $h, "<", "$ENV{HOME}/.claude.json" or die; local $/; JSON::PP::decode_json(<$h>)->{skillUsage} };
    for my $k (ref $c eq "HASH" ? keys %$c : ()) { my $u = $c->{$k}; next unless ref $u eq "HASH"; $use{$k} = int(100 * ($u->{usageCount} || 0) * 0.5 ** ((time - ($u->{lastUsedAt} || 0) / 1000) / 604800)) }
    sub add {
      my ($f, $n) = @_;
      return if $seen{$n}++ || $n !~ /^[A-Za-z0-9][A-Za-z0-9_:.-]*$/;
      open my $h, "<", $f or return;
      my ($d, $in, $on) = ("", 0, 0);
      while (<$h>) {
        last if $. > 80;
        if (/^---\s*$/) { last if $in++; next }
        next unless $in;
        if ($on) { last unless /^\s+(\S.*)/; $d .= " $1"; next }
        if (/^description:\s*(.*?)\s*$/) { $d = $1; if ($d =~ /^[>|][+-]?$/) { ($d, $on) = ("", 1) } else { last } }
      }
      $d =~ s/^\s*["\x27]?//; $d =~ s/["\x27]\s*$//; $d =~ s/[\t\r\n]+/ /g;
      print $use{$n} || 0, "\t$n\t", substr($d, 0, 240), "\n";
    }
    for my $f (glob("$ENV{HOME}/.claude/skills/*/SKILL.md")) { add($f, $f =~ m{/skills/([^/]+)/SKILL\.md$}) }
    for my $f (glob("$ENV{HOME}/.claude/commands/*.md")) { add($f, $f =~ m{/commands/([^/]+)\.md$}) }
    my $j = eval { require JSON::PP; open my $h, "<", "$ENV{HOME}/.claude/plugins/installed_plugins.json" or die; local $/; JSON::PP::decode_json(<$h>) };
    my $p = ref $j eq "HASH" ? $j->{plugins} : undef;
    for my $k (sort keys %{ ref $p eq "HASH" ? $p : {} }) {
      (my $n = $k) =~ s/@.*//;
      for my $e (ref $p->{$k} eq "ARRAY" ? @{ $p->{$k} } : $p->{$k}) {
        my $at = ref $e eq "HASH" ? $e->{installPath} : undef; next unless $at && $at !~ /[*?\[{]/;
        for my $f (glob("\Q$at\E/skills/*/SKILL.md")) { add($f, "$n:" . ($f =~ m{/skills/([^/]+)/SKILL\.md$})[0]) }
      }
    }
  '
  """# + "\n"
}
extension Reading {
  static func skills(_ d: Data) -> [Skill] {
    String(decoding: d, as: UTF8.self).split(separator: "\n").compactMap { l in
      let p = l.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
      // (the last letter may have been cut in two)
      return p.count == 3 && !p[1].isEmpty ? Skill(name: p[1], about: p[2].trimmingCharacters(in: CharacterSet(charactersIn: "\u{fffd} ")), used: Int(p[0]) ?? 0) : nil
    }.sorted { ($1.used, $0.name) < ($0.used, $1.name) }
  }
}
