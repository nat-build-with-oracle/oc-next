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
  static let machines = path + "herdr machine list --json </dev/null\n"

  /// The end of a transcript: what people and the oracle said, without the pictures' bytes. A transcript may have gigabytes, so it is
  /// never read from its beginning. `had`: size and time of the last look; the same again gives one line
  static func transcript(_ session: String, had: String?, bytes: Int = 4_000_000) -> String {
    let had = had.flatMap { $0.range(of: "^[0-9]+-[0-9]+$", options: .regularExpression) != nil ? $0 : nil } ?? "-"
    return #"""
    exec perl -e '
      my ($s, $had, $max) = @ARGV;
      my ($f) = sort { (stat $b)[9] <=> (stat $a)[9] } glob("$ENV{HOME}/.claude/projects/*/$s.jsonl");
      unless ($f) { print "\@\@NONE\n"; exit }
      my @a = stat $f; my $tag = "$a[7]-$a[9]";
      print "\@\@AT $tag\n"; exit if $tag eq $had;
      open my $h, "<", $f or die "cannot read\n";
      if ($a[7] > $max) { seek $h, $a[7] - $max, 0; <$h>; print "\@\@CUT\n" }
      while (<$h>) {
        next unless /"type":"(user|assistant)"/ or /"type":"queued_command"/;
        next if /"isSidechain":true/;
        s/"data":"[A-Za-z0-9+\/=]{400,}"/"data":""/g;
        s/,"toolUseResult":.*?(?=,"(sourceToolAssistantUUID|session_id|sessionId|uuid|timestamp|userType|version|cwd)":)// if length > 60000;
        print;
      }
    '
    """# + " \(session) \(had) \(bytes)\n"
  }
  private static func herdr(_ b: Body) -> String { "herdr --session \(b.hsession)" }
  /// Goes on only while the pane still holds this conversation: panes are closed and taken by others between two looks
  private static func still(_ b: Body) -> String { path + "\(herdr(b)) agent get \(b.pane) </dev/null | grep -q '\"\(b.session)\"' || { echo 'it is not in that pane any more' >&2; exit 9; }\n" }
  static func prompt(_ b: Body, _ text: String) -> String {
    still(b) + "T=$(printf %s '\(Data(text.utf8).base64EncodedString())' | base64 --decode)\n\(herdr(b)) agent prompt \(b.pane) \"$T\" </dev/null\n"
  }
  static func screen(_ b: Body) -> String { still(b) + "\(herdr(b)) pane read \(b.pane) --source visible </dev/null\n" }
  static func keys(_ b: Body, _ keys: [String]) -> String { still(b) + "\(herdr(b)) pane send-keys \(b.pane) \(keys.filter(isWord).joined(separator: " ")) </dev/null\n" }
  static func words(_ b: Body, _ text: String) -> String {
    still(b) + "T=$(printf %s '\(Data(text.utf8).base64EncodedString())' | base64 --decode)\n\(herdr(b)) pane send-text \(b.pane) \"$T\" </dev/null && \(herdr(b)) pane send-keys \(b.pane) Enter </dev/null\n"
  }
}
