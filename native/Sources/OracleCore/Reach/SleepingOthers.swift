import Foundation

// Sleeping and waking for the agents that are not Claude Code: Codex, also when omx started it, and omp. What is the same for all of them (the pane that is closed, the space that goes with it, the
// terminal that is opened) stands in Sleeping.swift; here is what each of them shows and takes. Tried with the real programs on 2 Jan 2027, and held by scripts/agents.sh

extension Scripts {
  /// What stands in its field: "none" (a list or a dialog is there), "empty", "words" with the rows behind it, or "odd": words that the screen does not show in full. Something pasted or a picture is
  /// only a mark in the field, and omp scrolls a tall draft without saying so
  private static func field(_ f: AgentKind.Field) -> String {
    f == .arrow ? #"""
      my ($i) = grep { $p[$_] =~ /^\x{203a}(?: |$)/ } reverse 0 .. $#p; unless (defined $i) { print "none\n"; exit }
      my $ruled = $i && $p[$i - 1] =~ /^\x{2500}{10,}/; if (!$ruled && $p[$i] =~ /^\x{203a} \d+\. /) { print "none\n"; exit } my ($e) = grep { $ruled ? $p[$_] =~ /^\x{2500}{10,}/ : $p[$_] !~ /\S/ } $i + 1 .. $#p; $e //= @p;
      my @r = @l[$i .. $e - 1]; for (@r) { s/\e\[2m.*?(?=\e\[(?:0|22)?m)//g; s/\e\[[0-9;]*m//g; s/^(?:\x{203a}| ) ?//; s/\s+(?:[\x{2191}\x{2193}]\s*)?$// }
      my $t = join "\n", @r; print $t !~ /\S/ ? "empty\n" : !$ruled || $t =~ /\[(?:Pasted Content \d|Image #\d)/ ? "odd\n$r[0]\n" : "words\n$t\n";
      """# : #"""
      my ($i) = grep { $p[$_] =~ /^\x{2570}\x{2500}(?: |$)/ } reverse 0 .. $#p; my $is = defined $i; ($i) = grep { $p[$_] =~ /^\x{276f}(?: |$)/ } reverse 0 .. $#p unless $is;
      unless (defined $i) { print "none\n"; exit } my ($grey) = ($i ? $l[$i - 1] : "") =~ /\e\[(38;[0-9;]+)m(?:\e\[[0-9;]*m)*\x{3c0}/;
      my $wide = sub { (my $x = $_[0]) =~ s/\p{Mn}|\p{Me}|\p{Cf}//g; length($x) + (() = $x =~ /[\x{1100}-\x{115f}\x{2e80}-\x{a4cf}\x{ac00}-\x{d7a3}\x{f900}-\x{faff}\x{fe30}-\x{fe6f}\x{ff00}-\x{ff60}\x{1f300}-\x{1faff}]/g) };
      (my $rule = $i ? $p[$i - 1] : "") =~ s/\s+$//; my $w = $wide->($rule) - 3; my $all = @l; my @r = @l[$i .. $#l];
      for (@r) { s/\e\[\Q$grey\Em[^\e]*//g if $grey; s/\e\[[0-9;]*m//g; s/\s+$// } $r[0] =~ s/^(?:\x{2570}\x{2500}|\x{276f}) ?//; $r[0] =~ s/\s*\x{2500}?\x{256f}$//; $r[0] = "" if $r[0] =~ /^\s{10}/;
      pop @r while @r > 1 && $r[-1] eq ""; my $list = grep { /\S/ && !/^ {3}/ } @r[1 .. $#r]; s/^ {3}// for @r[1 .. $#r];
      # (a word longer than a row is cut at the edge; else a row ends where the next word would not have fitted, or where somebody pressed Return)
      my $t = $r[0]; for my $n (1 .. $#r) { my ($end) = $r[$n - 1] =~ /(\S*)$/; my ($next) = $r[$n] =~ /^(\S*)/; my $cut = $wide->($r[$n - 1]) >= $w && $wide->($end . $next) > $w;
        $t .= ($cut ? "" : $r[$n - 1] ne "" && $next ne "" && $wide->($next) <= $w && $wide->($r[$n - 1]) + 1 + $wide->($next) > $w ? " " : "\n") . $r[$n] }
      print $t !~ /\S/ ? "empty\n" : !$is || $list || @r > 1 && @r > $all / 4 || $t =~ /[\x{1f4c4}\x{1f4f7}\x{1f5bc}] ?#\d|\[(?:Image|Paste)/ ? "odd\n$r[0]\n" : "words\n$t\n";
      """#
  }
  /// S: how its field stands, W: what stands in it. (omp guesses the next message and shows it there, in the grey of its theme, by which it is told from real words: the first sign of its line has
  /// that, too, but not for a moment after each turn. What looks like words is looked at again)
  private static func reads(_ b: Body) -> String {
    #"""
    reads() { glance\#(b.kind.field == .corner ? "; case $S in words|odd) sleep 0.6; glance;; esac" : ""); }
    glance() { W=$(h pane read \#(b.pane) --source visible --format ansi | perl -CS -0777 -ne 's/\r//g; my @l = split /\n/; my @p = map { s/\e\[[0-9;]*m//gr } @l;
      \#(field(b.kind.field))'); S=${W%%$'\n'*}; W=${W#"$S"}; W=${W#$'\n'}; }

    """#
  }
  /// What stood in its field goes back into it, marked as pasted: there a line break would send it. Only when that field is there and empty. Typed into a list that has come up meanwhile, it would
  /// choose something in it. (Who has begun to write there keeps what they have)
  static func puts(_ b: Body, _ draft: String) -> String {
    still(b) + "h() { herdr --session \(b.hsession) \"$@\" </dev/null; }\n" + reads(b) + #"""
    i=0
    while [ $i -lt 12 ]; do
      i=$((i + 1)); reads
      case $S in empty) D=\#(quoted(draft)); h pane send-text \#(b.pane) "$(printf '\033[200~%s\033[201~' "$D")" >/dev/null; exit;; words|odd) exit 0;; esac
      sleep 0.4
    done
    exit 7

    """#
  }
  /// Its work is stopped when the person knows of that (anyway), what was typed is told and its field emptied, its word for the end is typed as a person would type it, and its program is gone
  /// afterwards. Where anything else shows up it stays as it was. T: what stood in its field
  static func ends(_ b: Body, _ pid: Int, anyway: Bool) -> String {
    let k = b.kind, p = b.pane, isCodex = k.field == .arrow
    let busy = isCodex
      ? #"case "$g" in *'"agent_status":"blocked"'*|*'[ ! ] Action Required'*) return 0;; esac; see | grep -v '^ *$' | tail -n 14 | grep -qE '\([0-9hms ]+ • esc to interrupt\)'"#
      : #"case "$g" in *'"agent_status":"blocked"'*|*'"agent_status":"working"'*) return 0;; esac; printf '%s' "$g" | grep -qE '"terminal_title[a-z_]*":"π +[^> ]'"#
    // (Codex writes what Ctrl+C takes out into its history, word for word and with its id: what the screen shows only has to be in there)
    let whole = isCodex ? #"""
    D=$(printf '%s' "$W" | perl -CS -MJSON::PP -0777 -e '
      my ($id, $at, $d, $x) = @ARGV; (my $w = <STDIN> // "") =~ s/\s+//g; my $r = pack "H*", $x // "";
      my @h = ($r =~ m{^(.*)/sessions/\d+/} ? "$1/history.jsonl" : (), "$ENV{HOME}/.codex/history.jsonl", "$d/.codex/history.jsonl", glob("\Q$d\E/.omx/runtime/codex-home/*/history.jsonl"));
      for my $f (@h) { open my $h, "<", $f or next; seek $h, -400000, 2; for my $l (reverse split /\n/, <$h> // "") { my $j = eval { JSON::PP::decode_json($l) } or next; last if ($j->{ts} // 0) < $at;
        next if ($j->{session_id} // "") ne $id; (my $t = $j->{text} // "") =~ s/\s+//g; if (index($t, $w) >= 0) { print $j->{text}; exit 0 } } }
      exit 1' '\#(b.session)' "$N" \#(quoted(b.cwd)) '\#((b.file ?? "").utf8.map { String(format: "%02x", $0) }.joined())') || { h pane send-keys \#(p) Up >/dev/null; stop '\#(PurrError.wordsStand)' 8; }
    """# : "D=$W"
    return reads(b) + #"""
    stop() { echo "$1" >&2; exit "$2"; }
    busy() { local g="$(h agent get \#(p))"; \#(busy); }
    first() { reads; printf '%s\n' "$W" | head -n 1; }
    back() { [ -z "$D" ] || h pane send-text \#(p) "$(printf '\033[200~%s\033[201~' "$D")" >/dev/null; }
    D=; i=0
    while busy; do
      [ \#(anyway ? 1 : 0) = 1 ] || stop '\#(Stir.words([.works]))' 8
      i=$((i + 1)); [ $i -gt 8 ] && stop '\#(PurrError.stays)' 7
      h pane send-keys \#(p) Escape >/dev/null; sleep 0.8
    done
    reads
    case $S in
      empty) ;;
      # (whoever is writing at this moment is left to it: nothing may have changed for a second. And never Ctrl+C into an empty field, that ends Codex)
      words) K=$W; sleep 1; reads; [ "$S" = words ] && [ "$W" = "$K" ] || stop '\#(PurrError.wordsStand)' 8
        N=$(($(date +%s) - 1)); h pane send-keys \#(p) ctrl+c >/dev/null; sleep 0.5; W=$K
        \#(whole)
        reads; [ "$S" = empty ] || { [ "$S" = none ] && h pane send-keys \#(p) Escape >/dev/null; stop '\#(PurrError.wordsStand)' 8; };;
      none) stop '\#(PurrError.listStands)' 8;;
      *) stop '\#(PurrError.wordsStand)' 8;;
    esac
    h pane send-text \#(p) \#(k.program.bye) >/dev/null; sleep 0.5
    # (nothing is sent but this word: where something else stands beside it, or its field cannot be read, it goes again)
    [ "$(first)" = \#(k.program.bye) ] || { sleep 0.6; [ "$(first)" = \#(k.program.bye) ]; } || { i=0; while [ $i -lt \#(k.program.bye.count) ]; do i=$((i + 1)); h pane send-keys \#(p) Backspace >/dev/null; done; back; stop '\#(PurrError.stays)' 7; }
    h pane send-keys \#(p) Enter >/dev/null
    i=0
    while kill -0 \#(pid) 2>/dev/null; do
      i=$((i + 1)); [ $((i % 12)) -eq 0 ] && [ "$(first)" = \#(k.program.bye) ] && h pane send-keys \#(p) Enter >/dev/null
      { [ $i -gt 150 ] || [ $SECONDS -gt 42 ]; } && { h pane send-keys \#(p) Escape >/dev/null; back; stop '\#(PurrError.stays)' 7; }
      sleep 0.2
    done
    T=$(printf '=\n%s' "$D")

    """#
  }
  /// whether its conversation is there, and whether a program has it already
  static func alone(_ n: Nap) -> String {
    (n.isBlank == true ? "" : #"""
    T=$(perl -e '\#(talks) my ($f) = talk($ARGV[0]); print $f // ""' \#(talk(n.session, n.file)))
    [ -n "$T" ] || { echo '\#(PurrError.lost)' >&2; exit 4; }
    # (the server that Codex keeps beside its terminals holds on to a conversation for a while: that is nobody)
    for q in $(if [ -d /proc/self/fd ]; then perl -MCwd -e 'my ($w, %s) = Cwd::abs_path($ARGV[0]); for my $l (glob "/proc/[0-9]*/fd/*") { $s{$1}++ if (readlink($l) // "") eq $w && $l =~ m{/proc/(\d+)/} } print "$_\n" for keys %s' "$T"; else lsof -w -n -P -t -- "$T" 2>/dev/null; fi); do
      case "$(ps -o command= -p "$q" 2>/dev/null)" in *' app-server'*|'') ;; *) echo '\#(PurrError.taken)' >&2; exit 9;; esac
    done

    """#)
  }
  /// It comes up in the terminal P, under the name N. herdr starts Codex and omp itself. It does not know omx: that one is typed in, as a person does it, and gets its name when herdr sees Codex there
  static func comes(_ n: Nap) -> String { comes(n.kind, by: n.by, in: n.hsession, (n.isBlank == true ? [] : [n.kind.program.again, n.session]) + n.flags) }
  /// words: what stands behind its name. isNew: somebody new, who shall be known before anything was said (Program.alone. Where the program does not know that switch yet it goes without)
  static func comes(_ k: AgentKind, by: String?, in hsession: String, _ words: [String], isNew: Bool = false) -> String {
    guard let by else {
      return ends + #"""
      F=(\#(words.map(quoted).joined(separator: " ")))
      \#(isNew ? k.program.alone.map { #"\#(k.program.name) --help 2>/dev/null </dev/null | grep -q -e '\#($0)' && F+=('\#($0)')"# } ?? "" : "")
      A=$N; n=1; i=0; O=$(mktemp); trap 'rm "$O" 2>/dev/null' EXIT
      while [ $i -lt 100 ]; do
        i=$((i + 1)); : > "$O"
        (nohup herdr --session \#(hsession) agent start "$A" --kind \#(k.id) --pane "$P" --timeout 45000 -- "${F[@]}" </dev/null >"$O" 2>&1; echo ended >> "$O") </dev/null >/dev/null 2>&1 &
        j=0; o=; up=; q=0
        # (as soon as herdr sees it there: what its screen shows is looked at by the app, and herdr would wait for more than that. Of one that is gone again in a second it says nothing for 45)
        while [ $j -lt 460 ]; do
          j=$((j + 1)); sleep 0.1; o=$(cat "$O"); case "$o" in *ended*) break;; esac
          h agent get "$P" 2>/dev/null | grep -q '"agent":"\#(k.id)"' && { echo "@@PANE $W $P $A"; exit 0; }
          if idle; then q=$((q + 1)); [ -n "$up" ] && [ $q -gt 4 ] && ended; else up=1; q=0; fi
        done
        case "$o" in
          *agent_started*|*agent_not_ready*) echo "@@PANE $W $P $A"; exit 0;;
          *agent_name_taken*) n=$((n + 1)); A="$N-$n";;
          *agent_pane_busy*) sleep 0.2;;
          *) break;;
        esac
      done
      h pane close "$P" >/dev/null 2>&1
      why "$o"; exit 5
      """# + "\n"
    }
    // ("resume" is its word, and not a switch: it stands in front. It may ask at its start whether it shall bring itself up to date, and nobody sits there)
    let line = (["env", "OMX_AUTO_UPDATE=0", by] + words.prefix { $0 == k.program.again } + ["--direct"] + words.drop { $0 == k.program.again }).map(typed).joined(separator: " ")
    return ends + #"""
    L=\#(quoted(line)); i=0; s=
    while [ $i -lt 50 ]; do i=$((i + 1)); t=$(h pane read "$P" --source visible | grep -v '^ *$'); [ -n "$t" ] && [ "$t" = "$s" ] && break; s=$t; sleep 0.3; done
    h pane run "$P" "$L" >/dev/null || { h pane close "$P" >/dev/null 2>&1; exit 5; }
    i=0; q=0
    while [ $i -lt 220 ]; do
      i=$((i + 1)); sleep 0.2
      case "$(h agent get "$P" 2>/dev/null)" in *'"agent":"\#(k.id)"'*)
        A=$N; n=1; while [ $n -lt 9 ]; do case "$(h agent rename "$P" "$A" 2>&1)" in *taken*) n=$((n + 1)); A="$N-$n";; *) break;; esac; done
        echo "@@PANE $W $P $A"; exit 0;; esac
      if [ $i -gt 10 ] && idle; then q=$((q + 1)); [ $q -gt 2 ] && ended; else q=0; fi
    done
    echo "@@PANE $W $P $N"
    """# + "\n"
  }
  /// idle: only the shell is left in the terminal P. (Asked of the processes: a newer herdr calls one that has a name there for ever.) ended: its program came up and is gone again. What it said itself
  /// is the reason, the first line that speaks of one; and the terminal goes
  private static let ends = #"""
    num() { printf '%s' "$1" | grep -oE "\"$2\":[0-9]+" | head -n 1 | cut -d: -f2; }
    idle() { local g; g=$(h pane process-info --pane "$P" 2>/dev/null); [ -n "$(num "$g" shell_pid)" ] && [ "$(num "$g" foreground_process_group_id)" = "$(num "$g" shell_pid)" ]; }
    ended() {
      local o; o=$(h pane read "$P" --source recent-unwrapped --lines 80 | perl -CS -ne 's/\s+$//; if (/^(?:error\b|\[\w+\] .*(?:refused|conflict|failed|error)|.*not found\b)/i) { print substr($_, 0, 300); exit }')
      h pane close "$P" >/dev/null 2>&1; echo "\#(PurrError.wentAgain)${o:+: $o}" >&2; exit 5
    }

    """#
  /// It ends by its own key before its terminal goes. An omx whose terminal is closed under it leaves a note in its folder, and then omx starts nobody there any more until a person has looked at that
  static func leaves(_ k: AgentKind, in pane: String, of hsession: String) -> String {
    k.holds ? "P='\(pane)'\nh() { herdr --session \(hsession) \"$@\" </dev/null; }\n" + ends + #"""
    i=0; while [ $i -lt 20 ] && ! idle; do i=$((i + 1)); h pane send-keys "$P" ctrl+c >/dev/null 2>&1 || break; sleep 0.5; done

    """# : ""
  }
  static let gone = "@@GONE"
  private static func at(_ r: NewPane) -> String { path + "P='\(r.pane)'\nh() { herdr --session \(r.session) \"$@\" </dev/null; }\n" + ends }
  /// its screen, and behind it whether nobody is there any more
  static func glanceOrGone(_ r: NewPane) -> String { at(r) + "h pane read \"$P\" --source visible || exit\nidle && printf '\\n\(gone)\\n'\nexit 0\n" }
  /// it is gone: why, and its terminal goes, too
  static func ended(_ r: NewPane) -> String { at(r) + "idle && ended\nexit 0\n" }
  /// a word of a command line as somebody would type it
  private static func typed(_ s: String) -> String { s.range(of: "^[A-Za-z0-9_./:=@%+,-]+$", options: .regularExpression) != nil ? s : "'" + s.replacingOccurrences(of: "'", with: #"'\''"#) + "'" }
}

extension Reading {
  /// it works, or a program that it has started runs on in the background
  static func isAtWork(_ screen: String, _ k: AgentKind, _ status: String) -> Bool {
    guard k.field == .arrow else { return status == "working" }
    // (not by what herdr says: some versions of it call an omx at work for ever)
    let l = screen.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.suffix(14)
    return l.contains { $0.contains(#/\([0-9hms ]+ • esc to interrupt\)/#) || $0.contains(#/^\d+ background terminals? running\b/#) }
  }
  /// its field stands there, and nothing is asked in its place
  static func hasField(_ screen: String, _ f: AgentKind.Field) -> Bool {
    switch f {
    case .lines: return hasField(screen)
    case .unknown: return false
    case .arrow, .corner:
      guard menu(screen, f) == nil else { return false }
      let l = screen.split(separator: "\n").map(String.init).filter { $0.contains { !$0.isWhitespace } }
      guard f == .arrow else { return l.suffix(20).contains { $0.hasPrefix("╰─") || $0.hasPrefix("❯ ") || $0 == "❯" } }
      // (a list has the same sign in front of the choice it stands on, and one that still loads its model swallows what is typed)
      guard let i = l.lastIndex(where: { $0.hasPrefix("›") }), l[i].firstMatch(of: #/^› \d+\. /#) == nil, !l.contains(where: { $0.contains(#/model:\s+loading/#) }) else { return false }
      return i > l.count - 12
    }
  }
}
