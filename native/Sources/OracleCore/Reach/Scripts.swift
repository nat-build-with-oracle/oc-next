import Foundation

// What Reach asks of an account, as bash. Everything put into a script is either checked against a narrow pattern or base64.
enum Scripts {
  static let path = #"export PATH="$HOME/.local/bin:$HOME/bin:/opt/homebrew/bin:/usr/local/bin:$PATH""# + "\n"
  static func isSession(_ s: String) -> Bool { s.range(of: "^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", options: .regularExpression) != nil }
  static func isWord(_ s: String) -> Bool { s.range(of: "^[A-Za-z0-9_][A-Za-z0-9_.:-]*$", options: .regularExpression) != nil }

  /// "id:path in hex" (Body.talk): a path has whatever somebody called their folders, and so nothing in it means anything to a shell
  static func talk(_ session: String, _ file: String?) -> String { file.map { session + ":" + $0.utf8.map { String(format: "%02x", $0) }.joined() } ?? session }
  static func isTalk(_ s: String) -> Bool { s.range(of: "^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}(:([0-9a-f]{2})+)?$", options: .regularExpression) != nil }
  /// What herdr says of a pane names its conversation: of Claude Code and of Codex by its id, and of omp by its file, whose name ends with it. For `case`
  static func cases(_ session: String) -> String { #"*'"\#(session)"'*|*'_\#(session).jsonl"'*"# }

  /// Where the file of a conversation lies, and how it is written: `my ($file, $kind) = talk("id")`. Claude Code has a folder for each folder. Codex has one for the day on which it began, and that
  /// is told by its id (the first letters are the time). omp has a folder for each folder, too, and the time before the id. What was told of it is tried first
  static let talks = #"""
  sub codex { my ($s, $h) = @_; return unless $s =~ /^([0-9a-f]{8})-([0-9a-f]{4})-7/; my $t = int(hex($1 . $2) / 1000); ($h //= $ENV{HOME}) =~ s/([^A-Za-z0-9_\/.-])/\\$1/g;
      for my $d (0, -86400, 86400) { my @t = localtime($t + $d); my ($f) = glob(sprintf("%s/.codex/sessions/%04d/%02d/%02d/rollout-*-%s.jsonl", $h, $t[5] + 1900, $t[4] + 1, $t[3], $s)); return $f if $f } return }
  sub talk { my ($s, $x) = split /:/, $_[0]; my $f = $x ? pack("H*", $x) : ""; return ($f, $f =~ m{/rollout-[^/]*$} ? "codex" : "omp") if $f ne "" && -f $f;
      ($f) = sort { (stat $b)[9] <=> (stat $a)[9] } glob("$ENV{HOME}/.claude/projects/*/$s.jsonl"); return ($f, "claude") if $f;
      $f = codex($s); return ($f, "codex") if $f; ($f) = glob("$ENV{HOME}/.omp/agent/sessions/*/*_$s.jsonl"); return $f ? ($f, "omp") : () }
  """#
  /// Which conversation goes on in a pane of Codex or omp where herdr does not say it: `held("session", pane => "omp", ...)` gives pane => [id, file]. (Codex tells it with its first message, and a
  /// newer herdr loses what omp tells it, 2 Jan 2027.) Both have a file open that names it: Codex a lock (one with the server beside it, as it is without "--no-daemon", leaves that to the server: it is known from its first message on), and omp the conversation itself. Before omp has written there its
  /// own note for that terminal says it, if it is about the folder it runs in. No "'" in here: it stands in between two of them
  static let held = #"""
  sub held { my ($h, %kind) = @_; my $id = qr/[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}/; my (%at, %in, %open, %told, %out, $who); my $same = sub { my @a = stat $_[0]; @a ? "$a[0] $a[1]" : "" };
      for my $p (keys %kind) { open my $f, "-|", "sh", "-c", q(exec herdr --session "$1" pane process-info --pane "$2" </dev/null 2>/dev/null), "sh", $h, $p or next; my $j = join "", <$f>;
        for (split /(?="argv":)/, $j) { /"cwd":"([^"]*)".*"pid":(\d+)/ or next; ($at{$2}, $in{$2}) = ($p, $1); $told{$p} //= $1 if /"resume".*?"($id)"/; $told{$p} = "" if /"--no-session"/ } }
      return unless %at; my @pids = sort { $a <=> $b } keys %at;
      if (-d "/proc/self/fd") { for my $q (@pids) { push @{$open{$at{$q}}}, grep { defined } map { readlink } glob "/proc/$q/fd/*" } }
      elsif (open my $f, "-|", "sh", "-c", q(exec lsof -w -n -P -Fn -p "$1" </dev/null 2>/dev/null), "sh", join ",", @pids) { while (<$f>) { chomp; if (/^p(\d+)/) { $who = $at{$1} } elsif (s/^n// && $who) { push @{$open{$who}}, $_ } } }
      for my $p (keys %kind) { my @n = @{$open{$p} // []}; my ($s, $f);
        if ($kind{$p} eq "codex") { ($s) = sort map { m{/(?:thread-writer-locks/|rollout-[^/]*-)($id)\.(?:lock|jsonl)$} ? $1 : () } @n; $s ||= $told{$p}; ($f) = grep { $s && m{/rollout-[^/]*-$s\.jsonl$} } @n }
        else {
          ($f) = grep { m{/[^/]*_$id\.jsonl$} } @n;
          for my $q (!$f && ($told{$p} // "x") ne "" ? grep { $at{$_} eq $p } @pids : ()) { (my $t = `ps -o tty= -p $q`) =~ s/\s+$//; $t =~ tr{/}{-};
            for my $d ((map { m{^(.*)/agent\.db$} ? $1 : () } @n), "$ENV{HOME}/.omp/agent") { open my $g, "<", "$d/terminal-sessions/$t" or next; chomp(my @l = <$g>); $f ||= $l[1] if $same->($l[0] // "") eq $same->($in{$q}) } }
          ($s) = ($f // "") =~ m{^/.*_($id)\.jsonl$} }
        $out{$p} = [$s, $f] if $s }
      return %out }
  """#
  /// every agent in every running herdr session of the account, then size and time of their transcripts
  static let look = path + #"""
  command -v herdr >/dev/null || { echo "herdr is not installed there" >&2; exit 3; }
  printf '@@WHO %s %s\n' "$(id -un)" "$(hostname -s)"
  for s in $(herdr session list </dev/null | awk '$2=="running"{print $1}'); do
    printf '@@IN %s\n' "$s"
    herdr --session "$s" agent list </dev/null; echo
    printf '@@SPACES '; herdr --session "$s" workspace list </dev/null 2>/dev/null; echo
  done | perl -e '
  """# + talks + held + #"""
  # what herdr says goes on as it is, and names the transcripts. All in one program: to start one for each small thing took longer than the rest
  my (%k, @all) = map { split /=/ } split / /, $ENV{KNOWN} // ""; my (%at, %new);
  # (what the spaces are called goes along only where two or more sit in one)
  my ($company, $in) = (0, "");
  while (<STDIN>) {
    if (/^\@\@SPACES /) { print if $company; next } ($company, $in) = (0, $1) if /^\@\@IN (\S+)/;
    if (/"pane_id"/) { my %n; $company = grep { $_ > 1 } map { ++$n{$_} } /"pane_id":"([^":]+):/g }
    print; push @all, /"value":"([0-9a-f-]{36})"/g;
    # (of omp it names the file)
    while (/"value":"(\/[^"\\]*_([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})\.jsonl)"/g) { $at{$2} = $1; push @all, $2 }
    # (1 Jan 2027: a computer on which nobody has run "herdr integration install claude" does not say which conversation goes on in a pane, and nobody of it was shown at all. Alone in its folder it is the one written last there)
    if (/"agent":"claude","agent_status"/ and my $j = eval { require JSON::PP; JSON::PP::decode_json($_) }) {
      my @c = grep { ($_->{agent} // "") eq "claude" } @{$j->{result}{agents} // []}; my %n; $n{$_->{cwd} // ""}++ for @c;
      for my $a (grep { !$_->{agent_session} && $_->{cwd} && $n{$_->{cwd}} == 1 } @c) {
        (my $d = $a->{cwd}) =~ s/[^A-Za-z0-9]/-/g;
        my ($f) = sort { (stat $b)[9] <=> (stat $a)[9] } grep { m{/[0-9a-f-]{36}\.jsonl$} } glob("$ENV{HOME}/.claude/projects/$d/*.jsonl") or next;
        my ($s) = $f =~ m{/([0-9a-f-]{36})\.jsonl$}; print "\@\@TALKS $a->{pane_id} $s\n"; push @all, $s }
    }
    if (/"agent":"(?:codex|omp)","agent_status"/ and my $j = eval { require JSON::PP; JSON::PP::decode_json($_) }) {
      my %f = held($in, map { $_->{pane_id} => $_->{agent} } grep { ($_->{agent} // "") =~ /^(?:codex|omp)$/ && !$_->{agent_session} } @{$j->{result}{agents} // []});
      for my $p (sort keys %f) { my ($s, $file) = @{$f{$p}}; print "\@\@TALKS $p $s\n"; push @all, $s; $file ? ($at{$s} = $file) : ($new{$s} = 1) }
      # (omx can be set up for one project alone, and then its conversations lie in there)
      for my $a (grep { ($_->{agent} // "") eq "codex" && $_->{cwd} } @{$j->{result}{agents} // []}) { my $s = ($a->{agent_session} || {})->{value} // next; $at{$s} = codex($s, $a->{cwd}) || next unless codex($s) }
    }
  }
  print "\@\@FILES\n";
  # (omx tells herdr itself how it is, and some versions of herdr take only the "working" of its start: Codex writes down when a turn is over, and before the first one it has no file)
  my $over = sub { open my $h, "<", $_[0] or return; seek $h, -65536, 2; local $/; my ($l) = (<$h> // "") =~ /.*"type":"(task_started|task_complete|turn_aborted)"/s; ($l // "") =~ /complete|aborted/ };
  for my $s (@all) { my $f = $at{$s} || $k{$s} && "$ENV{HOME}/.claude/projects/$k{$s}/$s.jsonl"; ($f) = talk($s) unless $f && -e $f; unless ($f) { print "\@\@RESTS $s\n" if $new{$s}; next } my @a = stat $f; print "\@\@RESTS $s\n" if $f =~ m{/rollout-[^/]*$} && $over->($f); my ($d) = $f =~ m{/\.claude/projects/([^/ =]+)/}; print "$s $a[7] $a[9]", $d ? " $d" : $at{$s} ? " $f" : "", "\n" }
  for my $p (glob("$ENV{HOME}/.config/oc-next/avatars/*.{png,jpg,jpeg,webp}")) { my ($n) = $p =~ m{/([A-Za-z0-9._-]+)$} or next; my @a = stat $p; print "\@\@OWN $a[7] $a[9] $n\n" if $a[7] && $a[7] < 5e6 }
  for my $p (glob("$ENV{HOME}/.config/oc-next/missions/*.json")) { my ($n) = $p =~ m{/([A-Za-z0-9._-]+)$} or next; my @a = stat $p; print "\@\@OWN $a[7] $a[9] $n\n" if $a[7] && $a[7] <= 32000 }
  for my $p (glob("$ENV{HOME}/.config/oc-next/avatars/*.name")) { my ($n) = $p =~ m{/([A-Za-z0-9._-]+)$} or next; my @a = stat $p; next unless $a[7] && $a[7] < 1000 && open my $f, "<", $p; my $l = <$f>; $l =~ s/[\x00-\x1f\x7f]+/ /g; print "\@\@CALLED $a[9] $n $l\n" }'
  """#
  /// The same, told in which folders the transcripts were a moment ago: to look for each of them in every folder is most of what a look costs
  static func look(_ known: [String: String]) -> String {
    let k = known.filter { isSession($0.key) && $0.value.range(of: "^[A-Za-z0-9._-]+$", options: .regularExpression) != nil }.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: " ")
    return k.isEmpty ? look : "export KNOWN='\(k)'\n" + look
  }
  static func isLook(_ s: String) -> Bool { s.hasSuffix(look) }
  /// what kind of computer it is: "MacBook Pro", or the number that a PC's maker gave its case
  static let kind = #"""
  case "$(uname -s)" in
    # (never longer than a few seconds: on a Mac whose disk service stood still each of them stayed for ever, and an hour later there were hundreds. 31 Dec 2026)
    Darwin) perl -e 'alarm 8; exec @ARGV' system_profiler SPHardwareDataType 2>/dev/null </dev/null | sed -nE 's/^ *Model Name: *//p' | head -n 1;;
    *) echo "chassis $(cat /sys/class/dmi/id/chassis_type 2>/dev/null)";;
  esac
  """# + "\n"
  /// the saved computers of this account's herdr
  static let machines = path + #"herdr machine list --json </dev/null; printf '\n@@ALSO\n'; cat "$HOME/.config/herdr/peers-also.tsv" 2>/dev/null; true"# + "\n"

  /// The end of a transcript: what people and the oracle said, and of a picture only where in the file it stands. A transcript may have gigabytes, so it is
  /// never read from its beginning. `had`: size and time of the last look; the same again gives one line. `back`: when the person said
  /// nothing in that part (an oracle at work for hours), their last words are looked for further up, in the 100 MB before it. `more`: what stood there
  /// at `had` is known here, and only what came after it is wanted
  static func transcript(_ talk: String, had: String?, bytes: Int = 4_000_000, back: Bool = false, more: Bool = false) -> String {
    let had = had.flatMap { $0.range(of: "^[0-9]+-[0-9]+(-[0-9]+)?$", options: .regularExpression) != nil ? $0 : nil } ?? "-"
    return #"""
    exec perl -e '
    """# + "\n" + talks + #"""
      my ($s, $had, $max, $back) = @ARGV; my ($f, $kind) = talk($s);
      unless ($f) { print "\@\@NONE\n"; exit }
      # (much of what Codex and omp write down is not for reading: more of their files for as many words)
      my ($cx, $omp) = ($kind eq "codex", $kind eq "omp"); $max *= 4 if $cx || $omp;
      my @a = stat $f; my $tag = "$a[7]-$a[9]-$a[1]";
      print "\@\@AT $tag\n"; exit if $tag eq $had;
      open my $h, "<", $f or die "cannot read\n";
      # the same file, only longer (and not by more than is read of one at all: a night may lie between two looks), and what is known of it ends with a whole line
      my ($known, $file, $end) = ($had =~ /^(\d+)-\d+-(\d+)$/, "");
      if ($back == 2 && $known && $file == $a[1] && $known < $a[7] && $a[7] - $known <= $max) { seek $h, $known - 1, 0; read $h, $end, 1 }
      my $more = $end eq "\n"; $back = 0 if $back == 2;
      sub lean {
        my ($l, $from) = @_;
        if ($cx) { $l =~ s/data:image\/[a-z+]+;base64,[A-Za-z0-9+\/=]+//g; return $l }
        if ($omp) { $l =~ s/"data":"[A-Za-z0-9+\/=]{400,}"/"data":""/g; return $l }
        $l =~ s/"data":"([A-Za-z0-9+\/=]{400,})"/"\"data\":\"\",\"shot\":\"" . ($from + $-[1]) . "-" . length($1) . "\""/ge;
        $l =~ s/,"toolUseResult":.*?(?=,"(sourceToolAssistantUUID|session_id|sessionId|uuid|timestamp|userType|version|cwd)":)// if length $l > 60000;
        $l
      }
      sub said {
        return $_[0] =~ /"type":"message"/ && $_[0] =~ /"role":"user"/ && $_[0] =~ /"text":"(?!<|# AGENTS\.md)/ if $cx;
        return $_[0] =~ /"type":"message"/ && $_[0] =~ /"role":"user"/ && $_[0] !~ /"synthetic":true|"attribution":"agent"/ if $omp;
        index($_[0], "\"type\":\"user\"") >= 0 && index($_[0], "\"tool_result\"") < 0 && $_[0] !~ /"(isMeta|isSidechain|isCompactSummary)":true/
          && $_[0] =~ /"(?:content|text)":"(?:<pasted_content[^>]*>(?:\\n|\s)*)?+(?!\[[a-z][^"\]]{0,60}:|\[Request interr|PANE |<(?!command-))/
      }
      # from the beginning of the line that this falls into: one message with many pictures may be larger than all that is read
      my $from = $more ? $known : $a[7] > $max ? $a[7] - $max : 0;
      while ($from && !$more) {
        my $n = $from > 1048576 ? 1048576 : $from;
        seek $h, $from - $n, 0; read $h, my $part, $n;
        my $i = rindex $part, "\n";
        $from = $i < 0 ? $from - $n : $from - $n + $i + 1;
        last if $i >= 0;
      }
      seek $h, $from, 0;
      my ($found, @l);
      while (<$h>) {
        # (what is being written just now belongs to the next look)
        last if tell($h) > $a[7];
        if ($cx) { next if !/"type":"(message|(custom_tool|function)_call(_output)?|local_shell_call|turn_aborted)"/ or /"role":"(developer|system)"/ or length > 2e6 }
        elsif ($omp) { next if !/"type":"message"/ or !/"role":"(user|assistant|toolResult)"/ or length > 2e6 }
        else { next unless /"type":"(user|assistant)"/ or /"type":"queued_command"/ }
        next if /"isSidechain":true/;
        $found ||= said($_);
        push @l, lean($_, tell($h) - length $_);
      }
      if ($more) { print "\@\@MORE\n" } elsif ($from) {
        my ($to, $old, $oldat) = ($from);
        for (1 .. ($back && !$found ? 12 : 0)) {
          last if $old || !$to;
          my $at = $to > 8e6 ? $to - 8e6 : 0;
          seek $h, $at, 0; <$h> if $at;
          while (tell($h) < $to) { my $l = <$h>; last unless defined $l; ($old, $oldat) = ($l, tell($h) - length $l) if said($l) }
          $to = $at;
        }
        print "\@\@OLD\n", lean($old, $oldat) if $old;
        print "\@\@CUT\n";
      }
      print @l;
    '
    """# + " \(talk) \(had) \(bytes) \(back ? 1 : more ? 2 : 0)\n"
  }
  /// one of those pictures: so many letters of base64 from there on. Nothing else in the file can be had with it
  static func shot(_ session: String, _ at: Int, _ length: Int) -> String {
    #"""
    exec perl -e '
      my ($s, $at, $n) = @ARGV;
      my ($f) = sort { (stat $b)[9] <=> (stat $a)[9] } glob("$ENV{HOME}/.claude/projects/*/$s.jsonl");
      my ($head, $d) = ("", "");
      if ($f && open my $h, "<", $f) { seek $h, $at - 8, 0; read $h, $head, 8; read $h, $d, $n }
      unless ($head eq "\"data\":\"" && length $d == $n && $d =~ /^[A-Za-z0-9+\/=]+$/) { print STDERR "no picture there\n"; exit 4 }
      print $d
    '
    """# + " \(session) \(at) \(length)\n"
  }
  /// A picture that lies there, and only one whose path stands in this very conversation: whoever asks cannot name another. It is looked for from the end of the
  /// transcript, as far up as anybody can read there. What does not begin like a picture is not given away, whatever it is called
  static func disk(_ talk: String, _ file: String) -> String {
    #"""
    exec perl -MMIME::Base64 -e '
    """# + "\n" + talks + #"""
      my ($s, $p) = ($ARGV[0], decode_base64($ARGV[1])); my ($t) = talk($s);
      my ($told, $next, $left) = (0, "", 2e8);
      if (length $p && $t && open my $h, "<:raw", $t) {
        for (my $at = -s $t; $at > 0 && $left > 0 && !$told; ) {
          my $n = $at > 8388608 ? 8388608 : $at; $at -= $n; $left -= $n;
          seek $h, $at, 0; read $h, my $part, $n;
          $told = index($part . $next, $p) >= 0; $next = substr $part, 0, length $p;
        }
      }
      (my $f = $p) =~ s/^~(?=\/)/$ENV{HOME}/;
      my $d = "";
      if ($told && -f $f && -s _ <= 40e6 && open my $h, "<:raw", $f) { local $/; $d = <$h> }
      unless ($d =~ /^(?:\x89PNG\r\n|\xff\xd8\xff|GIF8|RIFF....WEBP)/s) { print STDERR "no picture there\n"; exit 4 }
      print encode_base64($d, "")
    '
    """# + " \(talk) \(Data(file.utf8).base64EncodedString())\n"
  }
  /// puts a file where those lie that were sent to this account: its bytes follow the script. Prints where it is
  static func put(_ name: String, _ size: Int) -> String {
    path + "umask 077; d=\"$HOME/.cache/oc-next/sent\"; mkdir -p \"$d\" || exit 1; f=\"$d/\(name)\"\n"
      + "p=\"$f.$$.part\"; cat > \"$p\" && [ \"$(wc -c < \"$p\")\" -eq \(size) ] && mv \"$p\" \"$f\" && printf '%s\\n' \"$f\" || { rm \"$p\" 2>/dev/null; echo 'the file did not arrive whole' >&2; exit 7; }\n"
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
  /// a picture an oracle gave itself, out of its own account (`look` told of it)
  static func ownPicture(_ file: String) -> String { "base64 < \"$HOME/.config/oc-next/avatars/\(file.filter { $0.isASCII && ($0.isLetter || $0.isNumber || "._-".contains($0)) })\"\n" }
  /// what an oracle wrote down of its mission (`look` told of it)
  static func mission(_ file: String) -> String { "head -c 32001 \"$HOME/.config/oc-next/missions/\(file.filter { $0.isASCII && ($0.isLetter || $0.isNumber || "._-".contains($0)) })\"\n" }
  /// one of those pictures
  static func picture(_ file: String) -> String { "base64 < \"$HOME/.config/oracle-chat/avatars/\(file.filter { $0.isLetter || $0.isNumber || "._-".contains($0) })\"\n" }
  private static func herdr(_ b: Body) -> String { "herdr --session \(b.hsession)" }
  /// has "what herdr says of the pane": does it still hold this conversation? Panes are closed and taken by others between two looks. Where herdr cannot know it, the files that are open there do.
  /// (That answers with its exit code: the bash of a Mac, 3.2, takes code apart at its "{a, b}" when it stands in a "$(...)")
  static func has(_ b: Body) -> String {
    let held = b.kind.holds ? #"*'"agent_session":{'*) return 1;; *) perl -e '\#(held) my %f = held(@ARGV[0 .. 2]); exit(($f{$ARGV[1]}[0] // "") ne $ARGV[3])' \#(b.hsession) \#(b.pane) \#(b.kind.id) \#(b.session);;"# : "*) return 1;;"
    return "has() { case $1 in \(cases(b.session))) return 0;; \(held) esac; }\n"
  }
  /// Goes on only while the pane still holds this conversation
  static func still(_ b: Body) -> String { path + has(b) + "has \"$(\(herdr(b)) agent get \(b.pane) </dev/null)\" || { echo 'it is not in that pane any more' >&2; exit 9; }\n" }
  /// What stands in the field of its terminal goes into S and W, in one look that changes nothing: "asks" (a question with boxes, which herdr does not know. Its keys stand in the last line, or in
  /// a chat that has a name in the one before it: Reading.menu), "none" (a list or a dialog stands there), "pasting" (it takes something in, and that is not in the field yet), "empty" (its grey
  /// words do not count), or "words" and what they are. " kept" behind it: Claude Code keeps somebody's draft already; " hidden": a list lies over the row that would say so, and nobody can tell
  private static func look(_ b: Body) -> String {
    /// (of Claude Code it is read below. A draft in any other can only be seen, and not be put aside: "words hidden", and our message waits)
    func field(_ f: AgentKind.Field) -> String {
      switch f {
      case .lines: ""
      case .arrow: #"my ($i) = grep { $p[$_] =~ /^\x{203a}/ } reverse 0 .. $#p; if ($i && $p[$i] =~ /^\x{203a} \d+\. / && $p[$i - 1] !~ /^\x{2500}{10}/) { print "none\n"; exit } my $r = defined $i ? $l[$i] : ""; $r =~ s/\e\[2m.*?(?=\e\[0m)//g; $r =~ s/\e\[[0-9;]*m//g; print $r =~ /^\x{203a}\s*\S/ ? "words hidden\n" : "empty\n"; exit;"#
      // Its usual shape has the corner "╰─ " before the words, others the mark "❯ "; two have neither, and there nobody can tell. What it guesses itself, and its hints far to the right, are no
      // draft: they have the grey of its theme, and so has the first sign of the line over the field. (At work that is a wheel in another colour, and it guesses nothing. For a moment after each turn it has a colour in between: what looks like words is looked at again, below)
      case .corner: #"""
        my ($i) = grep { $p[$_] =~ /^\x{2570}\x{2500}(?: |$)/ } reverse 0 .. $#p; my $is = defined $i; ($i) = grep { $p[$_] =~ /^\x{276f}(?: |$)/ } reverse 0 .. $#p unless $is;
        unless (defined $i) { print "none\n"; exit } my ($grey) = ($i ? $l[$i - 1] : "") =~ /\e\[(38;[0-9;]+)m(?:\e\[[0-9;]*m)*\x{3c0}/;
        my $r = $l[$i]; $r =~ s/\e\[\Q$grey\Em[^\e]*//g if $grey; $r =~ s/\e\[[0-9;]*m//g; $r =~ s/^(?:\x{2570}\x{2500}|\x{276f}) ?//; $r =~ s/\s*\x{2500}?\x{256f}\s*$//; $r = "" if $r =~ /^\s{10}/;
        print $r =~ /\S/ || $is && grep({ /\S/ } @p[$i + 1 .. $#p]) ? "words hidden\n" : "empty\n"; exit;
        """#
      case .unknown: #"print "empty\n"; exit;"#
      }
    }
    return #"""
    h() { \#(herdr(b)) "$@" </dev/null; }
    look() {
      # ("visible" is what the person's window shows: where they have scrolled up, the end is read. Not else, for a full screen herdr would scroll through it)
      local from=visible; G=$(h pane get \#(b.pane)); case $G in *'"offset_from_bottom":'[1-9]*) from="recent --lines 60";; esac
      W=$(h pane read \#(b.pane) --source $from --format ansi | perl -CS -0777 -ne '
        s/\r//g; my @l = split /\n/; my @p = map { s/\e\[[0-9;]*m//gr } @l; my @n = grep { /\S/ } @p; my ($up, $end);
        if (join("\n", @n > 1 ? @n[-2, -1] : @n) =~ /space to toggle.*esc to cancel/) { print "asks\n"; exit }
        \#(field(b.kind.field))
        # (a draft that is taller than its field: "─── ↑ 4 more ─────")
        my @at = grep { $p[$_] =~ /^\x{2500}{3,} [\x{2191}\x{2193}] \d+ more \x{2500}|^\x{2500}{10,}/ } 0 .. $#p;
        for (reverse 1 .. $#at) { if ($p[$at[$_ - 1] + 1] =~ /^[\x{276f}!]/ || $p[$at[$_ - 1]] =~ /\x{2191} \d+ more/) { ($up, $end) = @at[$_ - 1, $_]; last } }
        unless ($end) { print "none\n"; exit }
        my @r = @l[$up + 1 .. $end - 1]; for (@r) { s/\e\[7m.\e\[0m(?=\e\[2m)//; s/\e\[2m.*?(?=\e\[0m)//g; s/\e\[[0-9;]*m//g; s/\x{a0}/ /g; s/\s+$//; s/^\x{276f} ?// }
        # what Claude Code tells stands at the right, two columns from the edge: over the field, or (its classic look) under it. A list in that place, four columns from the left, hides it
        (my $w = $p[$end]) =~ s/\s+$//; (my $over = $up ? $p[$up - 1] : "") =~ s/\s+$//; my @under = @p[$end + 1 .. $#p];
        if (grep { /^\s*Pasting/ } @under) { print "pasting\n"; exit }
        my $told = $over eq "" || $over =~ /^ {5}/ && $over !~ /\x{2026}/ && length($over) == length($w) - 2;
        print "@r" =~ /\S/ ? "words" : "empty", (grep { /(?:^\W*|\s{3}|\x{b7} )(?:draft )?stashed\b/i } $over, @under) ? " kept" : $told && !(@under && $under[0] =~ /^(?: {4}|\s*\x{276f}\s)/) ? "" : " hidden", "\n", join("\n", @r)')
      S=${W%%$'\n'*}; W=${W#"$S"}
    }

    """#
  }
  /// Somebody may have begun to write in that terminal, and `herdr agent prompt` would send those words along with ours. Claude Code can put a draft aside (Ctrl+S), with its pictures, what is
  /// folded up and the place of the cursor, and brings it back when the next message has gone. It keeps one: where there is one already, or that cannot be seen, nothing is sent. K: what was put aside
  /// onlyFree: one that works by now gets nothing either. It is asked here, in the last look before the words go: what the app knows of it is some seconds old
  static func free(_ b: Body, onlyFree: Bool = false) -> String {
    look(b) + has(b) + #"""
    stop() { echo "$1" >&2; exit 8; }
    sees() {
      look; has "$G" || { echo 'it is not in that pane any more' >&2; exit 9; }
      case "$S $G" in asks*|none*'"agent_status":"blocked"'*) stop agent_blocked;; none*) stop '\#(PurrError.noField)';; esac\#(onlyFree ? "\n      case $G in *'\"agent_status\":\"working\"'*) stop '\(PurrError.atWork)';; esac" : "")
    }
    sees; K=
    if [ "$S" != empty ]; then
      # two messages at the same moment: the second one waits, or it would find the field empty while the words are put aside, and go out with them when they are back
      umask 077; Q="$HOME/.cache/oc-next/aside-\#(b.session)"; mkdir -p "$HOME/.cache/oc-next"
      until mkdir "$Q" 2>/dev/null; do [ $SECONDS -gt 10 ] && stop '\#(PurrError.halfWritten)'; [ -z "$(find "$Q" -maxdepth 0 -mmin +1 2>/dev/null)" ] || rmdir "$Q"; sleep 0.2; done
      trap 'rmdir "$Q" 2>/dev/null' EXIT
      # whoever is writing at this moment is left to it: nothing may have changed for a second
      sees; while case $S in words*|pasting) ;; *) false;; esac; do K=$W; sleep 1; sees; [ "$W" = "$K" ] && [ "$S" != pasting ] && break; [ $SECONDS -gt 10 ] && stop '\#(PurrError.halfWritten)'; done
      case $S in
        empty*) K=;;
        words) h pane send-keys \#(b.pane) ctrl+s >/dev/null; for i in 1 2 3 4 5 6 7 8; do look; [ "$S" = "empty kept" ] && break; sleep 0.1; done
          # (a question that has come up just now: the words are kept, and stand there again when our message goes, after it)
          case $S in "empty kept") ;; none|asks) stop agent_blocked;; empty*) h pane send-keys \#(b.pane) ctrl+s >/dev/null; stop '\#(PurrError.halfWritten)';; *) stop '\#(PurrError.halfWritten)';; esac;;
        *) stop '\#(PurrError.halfWritten)';;
      esac
    fi

    """#
  }
  /// The words that were put aside stand in the field again. Claude Code sees to that when ours have gone, but not for a shell line or half a command: there the key is pressed once more. No Return
  /// is ever pressed here: that person may have sent theirs by now, and begun to write something else
  static func back(_ b: Body, _ seconds: Int) -> String {
    #"""
    back() {
      i=0; A=12; case ${K#?} in /*|'!'*) A=1;; esac
      while [ $i -lt 40 ] && [ $SECONDS -lt \#(seconds) ]; do
        i=$((i + 1)); look; [ "$W" = "$K" ] && return
        case $S in none|asks) return 0;; pasting) ;; "words kept") [ $i -gt 20 ] && return;; "empty kept") [ $i -ge $A ] && { h pane send-keys \#(b.pane) ctrl+s >/dev/null; A=$((i + 4)); };; *) [ $i -gt 8 ] && return;; esac
        sleep 0.2
      done
    }

    """#
  }
  /// Words with pictures: Claude Code reads a picture before it takes a Return, and one that comes too early is lost. So it is pressed again for as long as the pictures stand in the field, until
  /// the transcript says that they were sent, or wait in line
  static func prompt(_ b: Body, _ text: String, pictures: Bool = false, onlyFree: Bool = false) -> String {
    let words = "T=$(printf %s '\(Data(b.kind.typed(text).utf8).base64EncodedString())' | base64 --decode)\n"
    let sends = "h agent prompt \(b.pane) \"$T\" || { c=$?; [ -z \"$K\" ] || back; exit $c; }\n"
    guard pictures else { return path + free(b, onlyFree: onlyFree) + back(b, 20) + words + sends + "[ -z \"$K\" ] || back\nexit 0\n" }
    return path + free(b) + back(b, 44) + words + #"""
    its() { ls -t "$HOME"/.claude/projects/*/\#(b.session).jsonl 2>/dev/null | head -n 1; }
    F=$(its); N=0; [ -n "$F" ] && N=$(( $(wc -c < "$F") ))
    """# + "\n" + sends + #"""
    i=0
    while [ $i -lt 100 ]; do
      i=$((i + 1)); sleep 0.25
      [ -n "$F" ] || F=$(its)
      [ -n "$F" ] && tail -c +$((N + 1)) "$F" | LC_ALL=C grep -aE '"type":"user"|"enqueue"' | grep -qaF '[Image #' && { [ -z "$K" ] || back; exit 0; }
      # (theirs may hold a picture, too: where words were put aside it is ours only for as long as Claude Code keeps them)
      [ $((i % 4)) -eq 0 ] && { look; [ -z "$K" ] || [ "$S" = "words kept" ]; } && case $W in *'[Image #'*) h pane send-keys \#(b.pane) Enter >/dev/null;; esac
    done
    echo '\#(PurrError.noPicture)' >&2; exit 7
    """# + "\n"
  }
  static func screen(_ b: Body) -> String { still(b) + "\(herdr(b)) pane read \(b.pane) --source visible </dev/null\n" }
  /// at: only while this question stands there as it was seen, and one after the other
  static func keys(_ b: Body, _ keys: [String], at m: Reading.Menu? = nil) -> String { goes(b, "pane send-keys \(b.pane) \(keys.filter(isKey).joined(separator: " "))", at: m) }
  /// words into the field at the cursor, and nothing after them
  static func type(_ b: Body, _ text: String, at m: Reading.Menu? = nil) -> String { goes(b, "pane send-text \(b.pane) \"$(printf %s '\(Data(text.utf8).base64EncodedString())' | base64 --decode)\"", at: m) }
  private static func goes(_ b: Body, _ it: String, at m: Reading.Menu?) -> String { still(b) + (m.map { alone(b, $0) } ?? "") + "\(herdr(b)) \(it) </dev/null" + (m == nil ? "\n" : " || exit\ngone\n") }
  /// A Mac and an iPad may answer at the same moment, or two people. Their arrows moved each other's Return, a second yes met the question after the first, and an Esc stopped the work that had begun
  /// (31 Dec 2026). A look right before the key is not enough: Claude Code draws a moment after a key, and until then that look sees what stood there before. So whoever presses one is alone with this
  /// chat, from the look that allows it until the screen shows what the key did. The others wait for that, and look then. (Here, in the account of the pane: whoever comes from anywhere meets the same one)
  private static func alone(_ b: Body, _ m: Reading.Menu) -> String {
    #"""
    umask 077; Q="$HOME/.cache/oc-next/keys-\#(b.session)"; mkdir -p "$HOME/.cache/oc-next"
    # (what a script left behind that was killed is taken away after a few seconds. Where nobody can be alone, on a full disk, the look has to do)
    until mkdir "$Q" 2>/dev/null && trap 'rmdir "$Q" 2>/dev/null' EXIT; do [ $SECONDS -gt 5 ] && break; perl -e 'my @a = stat $ARGV[0]; rmdir $ARGV[0] if @a && time - $a[9] > 3' "$Q"; sleep 0.05; done
    M=$(printf %s '\#(Data(m.marks.joined(separator: "\n").utf8).base64EncodedString())' | base64 --decode); set -f
    there() { local L IFS=$'\n'; W=$(\#(herdr(b)) pane read \#(b.pane) --source visible </dev/null); for L in ${M:-?}; do case $W in *"$L"*) ;; *) return 1;; esac; done; }
    gone() { local T=$SECONDS; touch -c "$Q"; while [ $((SECONDS - T)) -lt 2 ] && there; do sleep 0.03; done; }
    there || { echo '\#(PurrError.another.message)' >&2; exit 9; }
    """# + "\n"
  }
  static func isKey(_ s: String) -> Bool { s.range(of: "^[A-Za-z0-9]+(\\+[A-Za-z0-9]+)?$", options: .regularExpression) != nil }
  /// Words of one's own, into the field that stands at the cursor. Claude Code takes letters that come at once for a paste, and a Return right behind
  /// them is lost: so there is a pause, and it is pressed again only while the words still stand at the cursor.
  /// (Codex and omp: and all else of the question, too. What somebody said stands behind a "›" of its own up there, and of several questions the next one may have the same choices)
  static func words(_ b: Body, _ text: String, at m: Reading.Menu) -> String {
    let rest = m.marks.filter { !$0.hasPrefix("❯") }.joined(separator: "\n")
    let stands = b.kind.holds ? #"there && printf '%s\n' "$W" | grep -F -e '❯' -e '›'"# : "\(herdr(b)) pane read \(b.pane) --source visible </dev/null | grep -F '❯'"
    return still(b) + alone(b, m) + #"""
    T=$(printf %s '\#(Data(text.utf8).base64EncodedString())' | base64 --decode); S=$(printf %s '\#(Data(String(text.prefix(16)).utf8).base64EncodedString())' | base64 --decode)
    \#(herdr(b)) pane send-text \#(b.pane) "$T" </dev/null || exit
    \#(b.kind.holds ? "M=$(printf %s '\(Data(rest.utf8).base64EncodedString())' | base64 --decode)" : ":")
    sleep 0.4
    for n in 1 2 3 4 5; do
      touch -c "$Q"; \#(herdr(b)) pane send-keys \#(b.pane) Enter </dev/null
      for i in 1 2 3 4 5 6; do sleep 0.25; \#(stands) | grep -qF "$S" || exit 0; done
    done
    echo 'the words did not go out' >&2; exit 7
    """# + "\n"
  }
}
