#!/bin/bash
# Proves Oracle One on made-up computers (Sources/OracleCore/Demo/DemoShell.swift): the real app, the real scripts' answers, no network.
#   swift build --scratch-path .build-one --product OracleOne && scripts/reach.sh      ends with the number of failures
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-one/debug/OracleOne}"; out="$(mktemp -d)"
s() { printf 's:00000000-0000-4000-8000-%012d' "$1"; }
go() { "$exe" --lang en --size 1240x800 --limit 40 --do "$2;tree=$out/$1.tree" ${3:-} > "$out/$1" 2>&1 & }
sips -s format png -Z 300 ../docs/pictures/one.jpg --out "$out/look.png" > /dev/null
go list "open=$(s 1);wait=2.5"
go send "open=$(s 4);wait=2;type=Is the camera on?;key=return;wait=.6;until=answered;wait=1;dump;open=$(s 5);wait=1;dump"
go news "open=$(s 4);wait=2;type=Is the camera on?;key=return;wait=.3;open=$(s 5);wait=4;list"
go ask "open=$(s 6);until=ask;wait=1;dump;key=2;wait=5;dump"
go no "open=$(s 4);wait=1.5;type=Pack the old records;key=return;until=ask;wait=.6;choose=No;until=here=done as you chose;dump"
go boxes "open=$(s 1);wait=2;type=Ask me several things;key=return;until=ask;wait=.6;tree=$out/boxes1.tree;list;type=And a torch;key=return;wait=1;note=queued;list;key=1;key=3;wait=.3;key=return;until=here=packed;until=here=I am at;wait=.5;dump"
go trust "open=$(s 4);wait=1.5;type=Look into the new folder;key=return;until=ask;wait=.6;list;choose=Yes, I trust;until=here=done as you chose;dump"
go own "open=$(s 4);wait=2;type=Ask me several things;key=return;until=ask;wait=.6;boxes=Boots+a good book;until=here=packed;dump"
go look "open=$(s 4);wait=1.5;file=$out/look.png;wait=.8;type=Is this high?;key=return;until=here=I see 1;wait=.5;dump;pictures"
echo '<html>not here</html>' > "$out/fake.jpg"; echo 'at,kwh' > "$out/data.csv"
go files "open=$(s 4);wait=1.5;file=$out/fake.jpg;file=$out/data.csv;file=$out/look.png;wait=.8;type=All three;key=return;until=here=I see 1;wait=.5;dump"
go steps "open=$(s 7);wait=1.5;steps;wait=.4;tree=$out/steps1.tree;press=Read sketch.png;wait=1.2;tree=$out/steps2.tree;press=Ran render --draft 2;wait=1.2;tree=$out/steps3.tree;press=Ran render --draft 9;wait=1.2"
# screens of a real Claude Code 2.1.358 (scripts/real/screens; the narrow ones are 58 columns wide), each as it is read
"$exe" --lang en --limit 20 --do "$(for f in scripts/real/screens/*.txt; do printf 'note=%s;menu=%s;' "$(basename "$f" .txt)" "$PWD/$f"; done)wait=.1" 2> /dev/null | awk '/^NOTE /{n = $2} /^MENU /{print n ": " $0} /^SHOWS /{print n " shows " $2}' > "$out/screens" &
go look2 "open=$(s 1);wait=1.5;file=$out/look.png;wait=.8;key=cmd+j;key=cmd+j;key=cmd+j;wait=.3;type=Look;key=return;wait=4.5;open=$(s 3);wait=1.5;dump;pictures;retry;wait=4;note=once more;dump"
go find "wait=2;search=river attic;wait=1"
# who a folder belongs to: the members of a team live in worktrees of its repo and are somebody of their own; every other worktree is a work of its repo
g=/home/kim/Code/github.com/demo-co; go whose "whose=$g/garden-team;whose=$g/garden-team/wt/fern-oracle;whose=$g/garden-team/wt/fern-oracle/docs;whose=$g/garden-team/wt/fix-gate;whose=$g/solis-oracle/wt/river-oracle;whose=/srv/garden-team/wt/fern-oracle;whose=$g/fern-oracle;wait=.1"
go keys "open=$(s 1);wait=2;key=cmd+k;wait=.4;type=river attic;wait=.4;key=return;wait=1;note=found;nav;key=cmd+shift+i;wait=1.5;note=screen;nav;key=esc;wait=.4;note=back;nav"
go place "wait=2;team=garden;wait=1"
go many "open=$(s 1);wait=2;press=All 3 chats;wait=1;nav"
go pick "open=$(s 1);wait=2;press=All 3 chats;wait=.6;press=move db, ada@garden;wait=1;nav"
go screen "open=$(s 4);wait=2;page=screen;wait=2"
go tree "open=$(s 1);wait=2;press=Tree;wait=.8"
go leaf "open=$(s 1);wait=2;press=Tree;wait=.8;press=garden ada, move db;wait=1;nav"
go panel "open=$(s 1);panel=details;wait=2.5"
go jobs "open=$(s 1);wait=2;press=Tree;wait=.6;tree=$out/jobs1.tree;press=Show side jobs;wait=.6"
# one oracle in all its places: read in one, and written to at once; one of them left out
go every "wait=2;press=Tree;wait=.6;press=All 3 places of Solis;wait=2.5;tree=$out/every1.tree;draft=Where are you?;wait=.3;press=Send 3;wait=7;tree=$out/every2.tree;press=Solis attic;wait=.3;draft=And now?;wait=.3;press=Send 2;wait=7;tree=$out/every3.tree;press=Go to the chat at studio;wait=1;nav"
# a picture an oracle gave itself where it lives, and one the person gave it: the newer one is shown. (The name of a copy tells which one it is)
for t in theirs mine; do mkdir -p "$out/$t.data/avatars"; cp ../docs/pictures/one.jpg "$out/$t.data/avatars/river-oracle.jpg"; done
touch -t 202601010000 "$out/theirs.data/avatars/river-oracle.jpg"; touch -t 202701010000 "$out/mine.data/avatars/river-oracle.jpg"
OC_NEXT_DATA="$out/theirs.data" go theirs "wait=5"; OC_NEXT_DATA="$out/mine.data" go mine "wait=5"
# the same with what it calls itself: "river-oracle.name"
for t in called older; do mkdir -p "$out/$t.data/avatars"; done; printf 'Big River Oracle\nmore\n' > "$out/older.data/avatars/river-oracle.name"; cp "$out/older.data/avatars/river-oracle.name" "$out/called.data/avatars/"
touch -t 202601010000 "$out/called.data/avatars/river-oracle.name"; touch -t 202701010000 "$out/older.data/avatars/river-oracle.name"
OC_NEXT_DATA="$out/called.data" go called "wait=5" --nicknames; OC_NEXT_DATA="$out/older.data" go older "wait=5" --nicknames
# a worktree: made from the app, with its first task in it, and closed again; one that finishes by itself; and a chat that is none
go branch "wait=2;press=Tree;wait=.6;press=New worktree of Solis;wait=.8;tree=$out/branch1.tree;type=Fix the gate please;press=On garden ada;wait=.4;tree=$out/branch2.tree;press=Make it;wait=6;nav;tree=$out/branch3.tree;sheet=close;wait=2;tree=$out/branch4.tree;press=Close it now;wait=3;nav"
go servers "wait=2;press=Tree;wait=.6;press=New worktree of River;wait=.8;type=Look at the gate please;press=Make it;wait=6;sheet=close;wait=2;tree=$out/servers1.tree;press=End the server 4795;wait=.4;press=Close it now;wait=3;nav;open=$(s 4);panel=details;wait=1.5;press=Let it sleep;wait=1.5;tree=$out/servers2.tree;press=End the server 5173;wait=.3;press=Let it sleep;wait=3"
go finish "open=$(s 3);wait=.8;sheet=close;wait=2;tree=$out/finish1.tree;press=Let it finish by itself;wait=2.5;nav"
go main "open=$(s 1);wait=.8;sheet=close;wait=2;press=Close it now;wait=1.5;tree=$out/main1.tree;key=esc;wait=.4;nav"
go puts "wait=2;press=Tree;open=$(s 1);sheet=branch;wait=.8;type=ช่วยแก้ประตูหน่อย;press=Make it;wait=6;press=All 4 places of Solis;wait=1;tree=$out/puts1.tree;press=Hide 1 side job;wait=.4;tree=$out/puts2.tree"
go wide "open=$(s 1);wait=2;key=cmd+j;key=cmd+j;key=cmd+j;wait=.3;tree=$out/wide1.tree;type=How are you?;key=return;wait=5;press=See the answers;wait=2.5"
go family "open=$(s 1);wait=2;key=cmd+l;wait=.3;tree=$out/family1.tree;key=cmd+l;wait=.3;tree=$out/family2.tree;key=esc;wait=.2;type=Only you;key=return;until=answered;wait=1;dump;open=$(s 4);wait=1;dump"
go command "open=$(s 1);wait=2;key=cmd+j;key=cmd+j;type=/rrr;key=return;wait=.6;tree=$out/command1.tree;note=asked;field;key=return;wait=3;dump"
go twin "open=$(s 7);wait=2.5"
# one sleeps, in the details, and a word wakes it; one at work is asked about first
go sleep "open=$(s 5);panel=details;wait=2;press=Let it sleep;wait=.6;press=Let it sleep;wait=2.5;tree=$out/sleep1.tree;type=Is it there now?;key=return;wait=.8;tree=$out/sleep2.tree;until=answered;wait=1;dump"
go works "open=$(s 8);panel=details;wait=2;press=Let it sleep;wait=1;tree=$out/works1.tree;press=Let it sleep;wait=2.5"
go others "open=$(s 1);wait=2;press=Homekeeper wrote;wait=.6"
go long "open=$(s 4);wait=2;draft=' && touch /tmp/no \$(id) \`id\`;send;wait=4;dump"
# Codex keeps its conversations elsewhere and writes them down in another way: a made-up one in a home of its own, read by the script that every computer gets
cx=01a2bad6-3f84-7eb3-bc37-b264a2a88cba; day="$out/home/.codex/sessions/$(date -r 1798430932 +%Y/%m/%d)"; mkdir -p "$day"
python3 -I - > "$day/rollout-x-$cx.jsonl" <<'PY'
import json
def line(t, **p): print(json.dumps({"timestamp": f"2026-12-28T04:08:{t:02d}.000Z", "type": "response_item", "payload": p}, separators=(",", ":")))
def say(t, role, *words): line(t, type="message", role=role, id=f"m{t}", content=[{"type": "input_text" if role != "assistant" else "output_text", "text": w} for w in words])
say(1, "developer", "Be brief"); say(2, "user", "# AGENTS.md instructions for /x\n<INSTRUCTIONS>no</INSTRUCTIONS>", "<environment_context>\n<cwd>/x</cwd>\n</environment_context>")
say(3, "user", "Count the birds"); say(4, "assistant", "I look at the list first.")
line(5, type="custom_tool_call", id="c5", call_id="k5", name="exec", input='text((await tools.exec_command({cmd:"wc -l \\"birds.txt\\""})).output)')
line(6, type="custom_tool_call_output", id="c6", call_id="k5", output=[{"type": "input_text", "text": "12 birds.txt"}]); say(7, "assistant", "There are twelve birds.")
PY
HOME="$out/home" "$exe" --lang en --limit 30 --do "reads=$cx" > "$out/codex" 2>&1 &
wait
n=0
# the second chat of that run alone
awk '/^DUMP/{d++} d==2' "$out/send" > "$out/other"
rows() { grep -oE '^Button "[A-Z][a-z]+, [^"]*' "$out/$1" | sed 's/^Button "//'; }
rows list.tree > "$out/rows"
check() { if grep -Eq -- "$3" "$out/$2" && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }
check "a chat is one row, with its place" rows '^Solis, studio, Done\. Only the missing days'
check "the same oracle elsewhere is another row, and says what is done there" rows '^Solis, attic, Running bun run forecast'
check "a side job names itself" rows '^Solis, garden ada · move db, '
check "every oracle stands in the list by its name, with its computers" rows '^Solis, 3 computers, 3 chats'
check "the row tells what the oracle answered the person, not what agents said since" rows '^Solis, studio, Done' '^Solis, studio, All 48'
check "what one waits for stands on top" rows '^Homekeeper, garden ada, waiting for you'
check "the text field names the place" list.tree 'To Solis at studio'
check "a conversation of Codex is read: what was asked" codex '^READ me: Count the birds$' 'AGENTS|environment|Be brief'
check "what it said and ran on the way" codex '^READ oracle: .*say I look at the list first\. .*Bash wc -l "birds.txt"' && check "and its answer" codex 'There are twelve birds\.'
check "a computer that does not answer says why" list.tree 'barn'
check "a message is typed into that chat and answered there" send 'I am at kim@attic.example, in river'
check "the same oracle in the other place heard nothing of it" other 'sends a picture every 5 minutes' 'Is the camera on'
check "an answer that came meanwhile is news" news "ROW $(s 4) .* unread=true"
check "a terminal's question becomes a card" ask 'ASK menu:.*What goes up first'
check "and a key answers it, with the choice of that number" ask.tree 'done as you chose[.] [(]Everything[)]' && check "a no to a question that counts down is a no" no 'done as you chose[.] [(]No[)]'
awk '/^NOTE queued/{on=1} on' "$out/boxes" > "$out/queued"
check "a question with several answers is noticed, though herdr calls that pane done" boxes "ROW $(s 1) .*needsYou .*asks=1"
check "its card has boxes, and a button that sends them" boxes1.tree 'asks you to pick one or more'
check "words written meanwhile wait, and do not go into the question" queued "ROW $(s 1) .*queued=1"
check "1, 3 and Return answer it" boxes 'packed: Umbrella, Map\.'
check "and then those words go out" boxes 'me sent .*And a torch'
check "a picture goes along, to another computer" look 'I see 1 picture\. I am at kim@attic\.example'
check "with other files, and what only calls itself a picture is a file" files 'me sent files=3 .*All three'
check "a step that is closed shows and loads no picture" steps1.tree 'Read sketch.png' 'Look at|Loading'
check "opened, it shows the picture that the oracle looked at" steps2.tree 'Look at sketch.png'
check "and one that a command made, from the disk of its computer" steps3.tree 'Look at two.png'
check "one that is not there any more is told by its name" steps.tree 'gone.png cannot be shown'
check "a choice, what is said about it, and where the cursor stands" screens '^boxes: MENU at 3 sends [?] Which fruits do you like[?] [?] 1\[x\] Apple -- crisp [|] 2\[ \] Mango -- sweet [|] 3\[x\] Durian -- strong [|] 4\[ \] Type something else \(words\)$'
check "a line that looks like a choice is none" screens '^boxes-odd-words: MENU at 1 sends .* 1\[ \] 1[.] short -- 2[.] a line that looks like a choice [|] 2\[ \] 2[.] long -- esc to cancel, they say [|] 3\[ \] None [|] 4' && check "and none in the question" screens '^one-answer-number-question: MENU at 1 [?] 1[.] or 2[.][?] [?] 1 One -- first [|] 2 Two'
check "the keys' own words in a question or a choice are words" screens '^one-answer-odd-words: .*Which do you want to confirm[?] [?] 1 1[.] short .* [|] 2 2[.] long -- easy to navigate [|] 3 None [|] 4'
check "words of one's own are told apart, however many lines they take" screens '^boxes-narrow: MENU at 4 sends .* 4\[x\] words of my own .* so that they break \(words\)$' && check "and the line that sends" screens '^boxes-on-submit: MENU at 5 sends '
check "the clock is not part of the question" screens '^countdown-narrow: MENU at 1 left 119 .* Do you want to proceed[?] [?] 1 Yes [|] 2 No$' '⚠'
check "one of several questions, also while it plans" screens '^planning: MENU at 1 sends [?] Which fruits do you like[?] / Fruits · Colour [?] 1' && check "and the list before all of it goes out" screens '^review: MENU at 1 [?] Fruits:  Apple / Colour:  Green [?] 1 Submit answers [|] 2 Cancel$'
check "what is no such question is none" screens '^answered: MENU none$' && check "nor are words that look like one" screens '^keys-in-words: MENU none$' && check "nor a list to scroll in" screens '^list-to-scroll: MENU none$'
check "a question of a chat with a name, which has a line with that name under it" screens '^permission-named: MENU at 1 left 118 .* Do you want to proceed[?] [?] 1 Yes [|] 2 No$' && check "also where it is taller than its terminal" screens '^permission-tall-named: MENU at 1 left 118 .* Do you want to proceed[?] [?] 1 Yes [|] 2 No$'
check "and with choices, and with boxes" screens '^one-answer-named: MENU at 1 [?] Which colour do you like[?] [?] 1 Red' && check "what somebody only types there is none" screens '^typed-list-named: MENU none$'
check "several questions in a chat with a name" screens '^several-named: MENU at 1 [?] Which colour shall the gate have.* / Colour · Fruit · How often [?] 1 Green .* [|] 3 Type something else \(words\)$' && check "and that is seen of one that is said to rest" screens '^several-named shows true$'
check "what only looks like a question is not seen of one that rests" screens '^answered shows false$' '^(keys-in-words|list-to-scroll|typed-list-named) shows true$'
# and those of Codex 0.180, which omx starts, and of omp 19.2: told by the name of the file
check "Codex: what it wants to run, and the ways to answer, without its keys for them" screens '^codex-approval: MENU at 1 [?] Would you like to run the following command[?] / Environment: local / Reason: Shall this be written[?] / [$] touch /home/kim/Code/demo/outside-2 [?] 1 Yes, proceed [|] 2 Yes, and .* [|] 3 No, and tell Codex what to do differently$' && check "  also in a narrow terminal" screens '^codex-approval-narrow: MENU at 1 [?] Would you like .* [|] 3 No, and tell Codex what to do differently$'
check "  a question, and which of several" screens '^codex-question: MENU at 1 [?] Which colour[?] [?] 1 Red -- warm [|] 2 Blue -- cold [|] 3 None of the above \(words\)$' && check "  where its keys take two lines" screens '^codex-question-narrow: MENU at 1 [?] Which colour[?] [?] 1 Red -- warm [|] 2 Blue -- cold [|] 3 None of the above \(words\)$' && check "  the second one" screens '^codex-question-second: MENU at 1 [?] Which size[?] / 2/2 [?] 1 Small -- s [|] 2 Large -- l [|] 3 '
check "  the field for words of one's own, and what stands in it" screens "^codex-own-words-empty: MENU at 3 notes '' [?] Which size[?]" && check "  over two lines" screens "^codex-own-words-narrow: MENU at 3 notes 'a rather long answer that does not fit into one line of a narrow terminal at all' [?] Which colour[?] [?]"
check "  may it trust this folder" screens '^codex-trust: MENU at 1 [?] Folder access / /home/kim/Code/demo/fifth-oracle / .* [?] 1 Trust and continue [|] 2 ' && check "  at work, and with a draft, it asks nothing" screens '^codex-at-work: MENU none$' '^codex-draft: MENU at'
check "  about its hooks, before it takes any words" screens '^codex-hooks: MENU at 1 [?] Hooks need review / .* [?] 1 Review hooks [|] 2 Trust all and continue [|] 3 Continue without trusting .hooks won.t run.$' && check "  and that is seen where herdr does not know of it" screens '^codex-hooks shows true$' '^codex-(at-work|draft) shows true$'
check "omp: what it wants to run" screens '^omp-approval: MENU at 1 [?] Allow tool: bash / Command: touch /home/kim/x/outside-1 [?] 1 Approve [|] 2 Approve bash for this session [|] 3 Deny$' && check "  also in a narrow terminal" screens '^omp-approval-narrow: MENU at 1 [?] Allow tool: bash / Command: touch .* [?] 1 Approve [|] 2 .* [|] 3 Deny$'
check "  a question" screens '^omp-question: MENU at 2 [?] Which colour[?] [?] 1 Red -- about red [|] 2 Blue -- about blue [|] 3 Other \(words\)$' && check "  the first of two, without the other one" screens '^omp-question-first: MENU at 1 [?] Which colour[?] / 1/2 [?] 1 Red -- about red [|] 2 Blue -- about blue [|] 3 Other \(words\)$' && check "  the second one, with boxes" screens '^omp-question-second: MENU at 1 sends [?] Which sizes[?] / 2/2 [?] 1\[ \] Small -- about small [|] 2\[ \] Large -- about large [|] 3\[ \] Other \(words\)$'
check "  what is ticked, and words of one's own" screens '^omp-boxes: MENU at 2 sends [?] Which sizes[?] [?] 1\[ \] Small -- about small [|] 2\[x\] Large -- about large [|] 3\[x\] tiny \(words\)$' && check "  one that somebody left with an Esc" screens '^omp-left: MENU at no choice [?] Which colour[?]' && check "  in a narrow terminal, where nothing says so" screens '^omp-left-narrow: MENU at no choice [?] Which colour[?]'
check "  answered, called off, and a draft: none" screens '^omp-answered: MENU none$' '^omp-(cancelled|draft|boxes-on-submit): MENU at'
check "a question without numbers is one, by the keys under it" screens '^trust: MENU at 1 [?] Trust this folder[?] / .* [?] 1 No, exit [|] 2 Yes, I trust this folder$' && check "also in a narrow terminal" screens '^trust-repository: MENU at 1 [?] Trust this repository[?] / .* [?] 1 No, exit [|] 2 Yes, I trust this repository$'
check "and it is answered from here: the cursor goes to the choice first" trust 'All right, done as you chose[.] .Yes, I trust this repository.'
check "and to a whole session" look2 'I see 1 picture\. I am at ada@garden\.example'
check "a chat it was not sent from shows it out of the transcript" look2 'PICTURE image 300 x [0-9]+ from=the transcript'
awk '/^NOTE once more/{on=1} on' "$out/look2" | grep -c 'I see 1 picture' > "$out/look3"
check "it can be sent once more from there, too" look3 '^2$'
check "words of one's own go along with the boxes" own 'packed: Boots, a good book\.'
check "search takes a name and a computer" find.tree 'Button "River, attic' 'Button "River, studio'
check "Cmd-K, some letters and Return open a chat" keys "NAV chat=$(s 4) page=chat"
check "all places of an oracle stand over them in the tree" every1.tree 'Button "All 3 places of Solis"' && check "every message says where it was said" every1.tree 'Button "Go to the chat at garden ada . move db"' && check "and the field is for all of them" every1.tree 'TextArea "To all 3 of Solis"'
grep -c 'StaticText "Where are you?"' "$out/every2.tree" | sed 's/^/times /' > "$out/once"; check "what went to all of them stands there once" once '^times 1$' && check "with the answer of the first" every2.tree 'I am at this computer' && check "of the second" every2.tree 'I am at kim@attic' && check "and of the third" every2.tree 'I am at ada@garden'
awk '/And now[?]/{on=1} on' "$out/every3.tree" > "$out/every4"; check "one that was taken out is not asked" every4 'I am at ada@garden' 'I am at kim@attic'
check "a place's name leads to its chat" every 'NAV chat=s:00000000-0000-4000-8000-000000000001 page=chat'
check "an oracle is called what it calls itself, word for word, without what would hide or turn other words" called.tree 'Button "แม่น้ำ Oracle, ' 'Button "River, ' && check "the newer of two names counts, and only its first line" older.tree 'Button "Big River Oracle, ' 'แม่น้ำ|more'
check "only for whoever lives in that account" called.tree 'Button "Solis, ' 'Nobody'
/bin/ls "$out/theirs.data/faces" > "$out/faces1" 2>/dev/null; /bin/ls "$out/mine.data/faces" > "$out/faces2" 2>/dev/null
check "an oracle can give itself a picture where it lives" faces1 '^own-river-oracle-4711-' 'petkeeper|passwd' && check "a newer one of the person comes before it" faces2 '^own-river-oracle-' 'oracle-4711'
check "a new worktree can be on any computer the oracle is on" branch1.tree 'Button "On attic"' && check "it is called by its first words, whose it is and the day" branch2.tree 'StaticText "wt/fix-the-gate-solis-[0-9]{1,2}[a-z]{3}-[a-z]{3}[0-9]{4}"'
check "then it is open" branch 'NAV chat=s:00000000-0000-4000-8000-0000000002[0-9]+ page=chat .*sheet=-' && check "with its first task" branch3.tree 'StaticText "Fix the gate please"' && check "it stands under its computer, beside the others there" branch3.tree 'Button "fix the gate, ready"' && check "and those are still there" branch3.tree 'Button "move db, '
check "before one is closed it says whether anything is left over" branch4.tree 'Nothing is left over' && check "and closed it is gone from the list" branch.tree 'Button "Solis, studio' 'fix the gate'
check "what is not saved is told" finish1.tree '2 files are not committed' && check "and what is on one computer only" finish1.tree '1 commit is only on this computer' && check "and what git ignores, by its name and size" finish1.tree '\.env · 212 bytes' && check "or it is told to finish by itself" finish.tree 'StaticText "/herdr-done"'
check "the servers that it leaves behind stand there with a tick each" servers1.tree 'Button "End the server 4795, bun, too"' && check "  and one that was ticked has ended with it" servers2.tree 'Button "End the server 5173, node, too, may end by itself"' 'End the server 4795' && check "  the same where one sleeps, over the field" servers.tree 'It sleeps'
check "an oracle's own chat is not closed from here" main1.tree 'This is its own chat' && check "and stays" main.tree 'Button "Solis, studio'
check "without a letter for a name one is made up" puts1.tree 'Button "[a-z]+ [a-z]+ [0-9a-f]{4}, ready"' && check "the side jobs of one computer can be put away" puts2.tree 'Button "Show 1 side job"' 'Button "[a-z]+ [a-z]+ [0-9a-f]{4}, ready"'
check "Shift-Cmd-I shows its terminal, Esc brings the messages back" keys 'NAV chat=.* page=screen'
check "one computer shows only who is there" place.tree 'Button "Homekeeper' 'Button "Petkeeper'
check "a member of a team is somebody of its own, in the team's repo, too" whose 'garden-team/wt/fern-oracle -> demo-co/fern-oracle, work -$' && check "  the same one as in its own repo" whose 'demo-co/fern-oracle -> demo-co/fern-oracle, work -$' && check "  also deeper in, and outside of GitHub's folders" whose 'fern-oracle/docs -> demo-co/fern-oracle, work -$' && check "  there" whose '/srv/garden-team/wt/fern-oracle -> fern-oracle, work -$'
check "any other worktree is a work of its repo" whose 'garden-team/wt/fix-gate -> demo-co/garden-team, work fix-gate$' && check "  whatever it is called" whose 'solis-oracle/wt/river-oracle -> demo-co/solis-oracle, work river-oracle$'
check "an oracle in many places shows all its chats" many.tree 'Solis has 3 chats'
check "and one of them opens with a click" pick "NAV chat=$(s 3) page=chat"
check "the tree has an oracle once, and its computers under it" tree.tree 'Button "Solis, studio, attic, garden ada"'
check "a computer in the tree says what its chat does" tree.tree 'Button "attic, river, working"'
check "a chat opens from the tree" leaf "NAV chat=$(s 3) page=chat"
check "the details stand beside the chat, with the terminal and the other chats" panel.tree 'Solis has 3 chats'
check "without side jobs a computer has one line, and one that has nothing else says what it is" jobs1.tree 'Button "garden ada, move db, done, unread"'
check "and with them they are told" jobs.tree 'Button "garden ada, move db, done, unread"'
check "Cmd-J three times is the whole session" wide1.tree 'Button "Whole session home 4"'
check "its words reach everybody there, and the answers stand on one page" wide.tree 'Sent to 4 chats at .* 4 answered'
check "Cmd-L is this oracle here, twice also elsewhere" family2.tree 'Button "With side jobs, everywhere 2"'
check "after Esc a message goes to the open chat alone" family 'me sent .*Only you'
check "a command for several is asked for once more" command1.tree 'This command runs in 2 chats'
check "and then arrives bare" command 'me sent .* /rrr$' 'from studio home'
check "the terminal stands in the place of the messages" screen.tree 'kim@attic'
check "an oracle sleeps with one press, and its chat stays" sleep1.tree 'It sleeps' && check "with the way to wake it" sleep1.tree 'Button "Wake"' && check "a word to it wakes it" sleep2.tree 'waking' && check "and is answered there" sleep 'I am at this computer, in home'
check "one at work is asked about in the same place" works1.tree 'It is at work\. Let it sleep anyway' && check "and sleeps with the second press" works.tree 'It sleeps'
check "one conversation in two panes is marked" twin.tree 'open in two places'
check "what another oracle wrote is not the person's: one line, that opens" others.tree "I need yesterday's numbers for the morning report\."
check "quotes and dollar signs arrive as they were typed" long "me sent .*' && touch /tmp/no \\\$\(id\) \`id\`"
echo "$n failed, $out"
exit "$n"
