import Foundation

// What else stands in the space of one that sleeps. Only when no agent is left in it: an empty shell goes with it, so that the space goes, too; whatever runs stays

extension Scripts {
  /// Behind `doze`, once its own pane is gone. It says of each other pane: @@STOOD (a line that stood in one that was closed), @@RUNS (the program that keeps one open), @@OPEN (one that stays,
  /// because nobody can tell whether something is typed in it). Closed is only a shell that has nothing under it nor on its terminal, and whose last row is its prompt and nothing more
  static func beside(_ space: String) -> String {
    guard isWord(space) else { return "" }
    return #"""
    # is this pane an empty shell? FREE and what stood in it, RUNS and a name, or OPEN
    judge() { h pane read "$1" --source recent-unwrapped --lines 200 2>/dev/null | perl -CS -e '
      my $j = shift; my ($s) = $j =~ /"shell_pid":(\d+)/; my ($f) = $j =~ /"foreground_process_group_id":(\d+)/; my @l = map { s/[\s\x{a0}]+$//; $_ } <STDIN>;
      sub is { my ($w, $n) = @_; $n =~ s/[^A-Za-z0-9._+-]//g; print $w, $n eq "" ? "" : " $n", "\n"; exit }
      is("OPEN", "") unless $s && $f; my %p; $ENV{LC_ALL} = "C";
      open my $h, "-|", "ps", "-axo", "pid=,ppid=,pgid=,tty=,stat=,ucomm=" or is("OPEN", ""); while (<$h>) { my ($i, $u, $g, $t, $z, @n) = split " "; $p{$i} = [$u, $g, $t, join("-", @n)] if $z !~ /^Z/ } close $h;
      my $me = $p{$s} or is("OPEN", "");
      # (what was sent to the background is under the shell or, when that has let go of it, still on its terminal: herdr names neither)
      my @on = grep { $_ != $s && ($p{$_}[0] == $s || $p{$_}[2] eq $me->[2] && $me->[2] =~ /\w/) } sort { $a <=> $b } keys %p;
      if (@on) { my ($x) = ((grep { $p{$_}[1] == $f } @on), @on); is("RUNS", $p{$x}[3]) }
      # (a shell that works through a file is a program, too)
      my ($a) = $j =~ /"argv":\[((?:"(?:[^"\\]|\\.)*",?)*)\]/; my @a = ($a // "") =~ /"((?:[^"\\]|\\.)*)"/g; shift @a;
      is("RUNS", $me->[3]) if $f != $s || $me->[3] !~ /^-?(ba|z|da|k|fi)?sh$/ || grep { !/^-/ || /^-\w*c$/ } @a;
      # Its last row has one sign of a prompt, at the end. And where earlier rows show a prompt with a command behind it, it looks as one of them does: else it may be typed words that end so
      pop @l while @l && $l[-1] eq ""; my $last = pop @l // ""; my $sign = qr/[\$%#>\x{276f}\x{279c}\x{2717}\x{3bb}](?=\s|$)/;
      is("OPEN", "") unless $last =~ /[\$%#\x{276f}]$/ && (() = $last =~ /$sign/g) == 1;
      my @was = grep { /$sign\s+\S/ } @l; is("OPEN", "") if @was && !grep { index($_, "$last ") == 0 } @was;
      my @t = grep { $_ ne "" && $_ ne $last } @l; print "FREE\n", map { "$_\n" } @t > 12 ? @t[-12 .. -1] : @t' "$(h pane process-info --pane "$1" 2>/dev/null)"; }
    if [ -z "$X" ]; then
      L=$(h pane list --workspace '\#(space)' 2>/dev/null)
      case "$L" in *'"agent":'*|*'"agent_session":'*) L=;; esac
      for q in $(printf '%s' "$L" | grep -oE '"pane_id":"[^"]+"' | cut -d'"' -f4); do
        # (the app waits a minute for all of this)
        [ $SECONDS -lt 45 ] && V=$(judge "$q") || V=OPEN
        case "$V" in
          FREE*) h pane close "$q" >/dev/null 2>&1
            case "$(h pane get "$q" 2>&1)" in *pane_not_found*) printf '%s\n' "$V" | sed -n 's/^/@@STOOD /; 2,$p';; *) echo '@@OPEN';; esac;;
          RUNS*) echo "@@$V";;
          *) echo '@@OPEN';;
        esac
      done
    fi
    """# + "\n"
  }
}

extension PurrError {
  private static let besides = "it sleeps, and beside it stays: "
  /// (it sleeps all the same) names: what runs there; none: a terminal of which nobody can tell whether it is empty
  static func beside(_ names: [String]) -> String { besides + names.joined(separator: " ") }
  /// nil: the trouble is another one
  public static func beside(_ message: String) -> [String]? { message.hasPrefix(besides) ? message.dropFirst(besides.count).split(separator: " ").map(String.init) : nil }
}

extension Reading {
  /// stood: the last lines of what was closed, without one that may hold a key. stays: what runs in the panes that are left, each once; nil: none is left
  static func beside(_ d: Data) -> (stood: [String]?, stays: [String]?) {
    let l = String(decoding: d, as: UTF8.self).components(separatedBy: "@@SLEPT\n")[0].components(separatedBy: "\n")
    let stood = l.filter { $0.hasPrefix("@@STOOD ") }.map { String($0.dropFirst(8)) }.filter { !hasKey("", $0) }, runs = l.filter { $0.hasPrefix("@@RUNS ") }.map { String($0.dropFirst(7)) }
    return (stood.isEmpty ? nil : stood, runs.isEmpty && !l.contains("@@OPEN") ? nil : Array(runs.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.prefix(3)))
  }
}
