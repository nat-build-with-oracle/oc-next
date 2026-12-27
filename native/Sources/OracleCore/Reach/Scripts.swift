import Foundation

// What Reach asks of an account, as bash. Everything put into a script is either checked against a narrow pattern or base64.
enum Scripts {
  static let path = #"export PATH="$HOME/.local/bin:$HOME/bin:/opt/homebrew/bin:/usr/local/bin:$PATH""# + "\n"
  static func isSession(_ s: String) -> Bool { s.range(of: "^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", options: .regularExpression) != nil }
  static func isWord(_ s: String) -> Bool { s.range(of: "^[A-Za-z0-9_][A-Za-z0-9_.:-]*$", options: .regularExpression) != nil }

  /// every agent in every running herdr session of the account, then size and time of their transcripts
  static let look = path + #"""
  command -v herdr >/dev/null || { echo "herdr is not installed there" >&2; exit 3; }
  printf '@@WHO %s %s\n' "$(id -un)" "$(hostname -s)"
  all=
  for s in $(herdr session list </dev/null | awk '$2=="running"{print $1}'); do
    printf '@@IN %s\n' "$s"
    j=$(herdr --session "$s" agent list </dev/null)
    printf '%s\n' "$j"
    all="$all $(printf '%s' "$j" | grep -oE '"value":"[0-9a-f-]{36}"' | cut -d'"' -f4 | tr '\n' ' ')"
  done
  echo '@@FILES'
  perl -e 'for my $s (@ARGV) { my ($f) = sort { (stat $b)[9] <=> (stat $a)[9] } glob("$ENV{HOME}/.claude/projects/*/$s.jsonl"); next unless $f; my @a = stat $f; print "$s $a[7] $a[9]\n" }' $all
  """#
  /// the saved computers of this account's herdr
  static let machines = path + #"herdr machine list --json </dev/null; printf '\n@@ALSO\n'; cat "$HOME/.config/herdr/peers-also.tsv" 2>/dev/null; true"# + "\n"

  /// The end of a transcript: what people and the oracle said, without the pictures' bytes. A transcript may have gigabytes, so it is
  /// never read from its beginning. `had`: size and time of the last look; the same again gives one line. `back`: when the person said
  /// nothing in that part (an oracle at work for hours), their last words are looked for further up, in the 100 MB before it
  static func transcript(_ session: String, had: String?, bytes: Int = 4_000_000, back: Bool = false) -> String {
    let had = had.flatMap { $0.range(of: "^[0-9]+-[0-9]+$", options: .regularExpression) != nil ? $0 : nil } ?? "-"
    return #"""
    exec perl -e '
      my ($s, $had, $max, $back) = @ARGV;
      my ($f) = sort { (stat $b)[9] <=> (stat $a)[9] } glob("$ENV{HOME}/.claude/projects/*/$s.jsonl");
      unless ($f) { print "\@\@NONE\n"; exit }
      my @a = stat $f; my $tag = "$a[7]-$a[9]";
      print "\@\@AT $tag\n"; exit if $tag eq $had;
      open my $h, "<", $f or die "cannot read\n";
      sub lean {
        my $l = $_[0];
        $l =~ s/"data":"[A-Za-z0-9+\/=]{400,}"/"data":""/g;
        $l =~ s/,"toolUseResult":.*?(?=,"(sourceToolAssistantUUID|session_id|sessionId|uuid|timestamp|userType|version|cwd)":)// if length $l > 60000;
        $l
      }
      sub said {
        index($_[0], "\"type\":\"user\"") >= 0 && index($_[0], "\"tool_result\"") < 0 && $_[0] !~ /"(isMeta|isSidechain|isCompactSummary)":true/
          && $_[0] =~ /"(?:content|text)":"(?:<pasted_content[^>]*>(?:\\n|\s)*)?+(?!\[[a-z][^"\]]{0,60}:|\[Request interr|PANE |<(?!command-))/
      }
      my $from = $a[7] > $max ? $a[7] - $max : 0;
      if ($from) { seek $h, $from, 0; <$h> }
      my ($found, @l);
      while (<$h>) {
        next unless /"type":"(user|assistant)"/ or /"type":"queued_command"/;
        next if /"isSidechain":true/;
        $found ||= said($_);
        push @l, lean($_);
      }
      if ($from) {
        my ($to, $old) = ($from);
        for (1 .. ($back && !$found ? 12 : 0)) {
          last if $old || !$to;
          my $at = $to > 8e6 ? $to - 8e6 : 0;
          seek $h, $at, 0; <$h> if $at;
          while (tell($h) < $to) { my $l = <$h>; last unless defined $l; $old = $l if said($l) }
          $to = $at;
        }
        print "\@\@OLD\n", lean($old) if $old;
        print "\@\@CUT\n";
      }
      print @l;
    '
    """# + " \(session) \(had) \(bytes) \(back ? 1 : 0)\n"
  }
  /// What the oracles of this account are called, their colours and pictures, as the person set them for Oracle Chat
  static let looks = #"""
  perl -MJSON::PP -e '
    my $d = "$ENV{HOME}/.config/oracle-chat"; open(my $h, "<", "$d/oracles.json") or exit; local $/;
    my $all = eval { decode_json(<$h>) } or exit;
    for my $o (@{ref $all eq "ARRAY" ? $all : []}) {
      my ($p) = $o->{id} =~ /^[A-Za-z0-9_-]+$/ ? grep { -s $_ && -s $_ < 5e6 } glob("$d/avatars/$o->{id}.{png,jpg,jpeg,webp}") : ();
      my @a = $p ? stat $p : ();
      print encode_json({ id => $o->{id}, cwd => $o->{cwd}, name => $o->{name}, color => $o->{color}, emoji => $o->{emoji}, file => $p ? ($p =~ s{.*/}{}r) : undef, tag => $p ? "$a[7]-$a[9]" : undef }), "\n";
    }
  '
  """# + "\n"
  /// one of those pictures
  static func picture(_ file: String) -> String { "base64 < \"$HOME/.config/oracle-chat/avatars/\(file.filter { $0.isLetter || $0.isNumber || "._-".contains($0) })\"\n" }
  private static func herdr(_ b: Body) -> String { "herdr --session \(b.hsession)" }
  /// Goes on only while the pane still holds this conversation: panes are closed and taken by others between two looks
  private static func still(_ b: Body) -> String { path + "\(herdr(b)) agent get \(b.pane) </dev/null | grep -q '\"\(b.session)\"' || { echo 'it is not in that pane any more' >&2; exit 9; }\n" }
  /// herdr refuses words for a pane that waits for an answer, but it does not know a question with boxes: they would go into it
  private static func free(_ b: Body) -> String { "\(herdr(b)) pane read \(b.pane) --source visible </dev/null | LC_ALL=C awk 'NF { l = $0 } END { print l }' | grep -q 'space to toggle.*esc to cancel' && { echo agent_blocked >&2; exit 8; }\n" }
  static func prompt(_ b: Body, _ text: String) -> String {
    still(b) + free(b) + "T=$(printf %s '\(Data(text.utf8).base64EncodedString())' | base64 --decode)\n\(herdr(b)) agent prompt \(b.pane) \"$T\" </dev/null\n"
  }
  static func screen(_ b: Body) -> String { still(b) + "\(herdr(b)) pane read \(b.pane) --source visible </dev/null\n" }
  static func keys(_ b: Body, _ keys: [String]) -> String { still(b) + "\(herdr(b)) pane send-keys \(b.pane) \(keys.filter(isWord).joined(separator: " ")) </dev/null\n" }
  static func words(_ b: Body, _ text: String) -> String {
    still(b) + "T=$(printf %s '\(Data(text.utf8).base64EncodedString())' | base64 --decode)\n\(herdr(b)) pane send-text \(b.pane) \"$T\" </dev/null && \(herdr(b)) pane send-keys \(b.pane) Enter </dev/null\n"
  }
}
