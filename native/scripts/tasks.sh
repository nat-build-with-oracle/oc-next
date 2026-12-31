#!/bin/bash
# Proves the page of tasks in Oracle Desk on made-up computers and made-up notes (Sources/OracleDesk/Tasks.swift): the real app, no network, no GitHub, and nothing of the
# person's own notes is touched.
#   swift build --scratch-path .build-one --product OracleDesk && scripts/tasks.sh      ends with the number of failures
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-one/debug/OracleDesk}"; out="$(mktemp -d)"; n=0
go() { "$exe" --lang "${lang:-en}" --size "${size:-1000x1300}" --limit 90 --do "settled;level=tasks;wait=.4;$2" > "$out/$1" 2>&1 & }
# (some at a time: each is a whole app)
go all "tasks;tree=$out/all.tree;level=teams;wait=.4;tree=$out/teams.tree"
go keys "key=cmd+5;wait=.3;key=cmd+shift+n;wait=.3;type=Water the plants;wait=.2;key=return;wait=.3;type=Feed the cat;wait=.2;key=return;wait=.3;tasks;tree=$out/keys.tree"
go plus "key=cmd+shift+n;wait=.2;type=   ;wait=.2;key=return;wait=.3;note=empty;tasks;press=AI sorts it;wait=.2;key=cmd+shift+n;wait=.2;type=Clean the lens;wait=.2;press=Add the note;wait=.3;note=added;tasks"
go idea "level=teams;wait=.4;tree=$out/foot.tree;press=Write an idea down;wait=.6;type=Paint the fence;wait=.2;key=return;wait=.4;tree=$out/idea.tree;key=esc;wait=.4;tree=$out/shut.tree;press=Shows Teams;wait=.4;desk;tree=$out/turned.tree;tasks"
go answer "press=One year;wait=.3;tasks;tree=$out/answer.tree"
go own "answer=Since the spring;wait=.3;tasks"
go approve "press=Read all of it;wait=.3;tree=$out/read.tree;press=Open the issue;wait=.3;tasks;tree=$out/approve.tree"
go keep "press=Keep as a task;wait=.3;tasks"
go tick "press=Done: Ask the neighbours;wait=.4;note=ticked;tasks;tree=$out/tick.tree;press=Undo, Ask the neighbours;wait=.4;note=back;tasks;press=Done: Ask the neighbours;wait=8;note=gone;tasks;press=Done today;wait=.3;tree=$out/done.tree;press=Put back: Ask the neighbours;wait=.3;note=again;tasks"
wait
go filter "press=Show 6 more;wait=.3;tree=$out/more.tree;press=Show tasks;wait=.3;tree=$out/tasks.tree;press=Show issues;wait=.3;tree=$out/issues.tree"
go open "press=from your note: The river chart;wait=.3;tree=$out/open.tree;press=Undo the issue: The river chart;wait=.3;tasks;tree=$out/unmade.tree"
go visit "press=Open on GitHub: Wednesday;press=Open on GitHub: The river chart"
go reader "reader=;wait=.3;tasks;tree=$out/nobody.tree;reader=River;wait=.3;tree=$out/river.tree;note=chosen;tasks"
go give "give=waterproof/Homekeeper;wait=.5;tasks;tree=$out/give.tree;give=numbers differ/Solis;wait=.5;note=issue;tasks;press=Homekeeper has it;wait=2;talk;tree=$out/words.tree"
go issue "give=numbers differ/River;wait=.5;tasks;watch=River/3;wait=1;tree=$out/issue.tree"
go fails "hush=garden;give=waterproof/Homekeeper;appears=did not get it;tasks;tree=$out/fails.tree;press=Leave it;wait=.3;note=left;tasks"
go stuck "stuck=waterproof/trust;wait=.3;tree=$out/trust.tree;trusts=yes;wait=.5;tree=$out/trust2.tree;stuck=waterproof/asks;wait=.3;tree=$out/asks.tree;stuck=waterproof/half;wait=.3;tree=$out/half.tree;filter=issues;wait=.3;tree=$out/hidden.tree"
wait
go doubt "doubt=HTTP 502 from api;wait=.3;tree=$out/doubt.tree"
size=560x1000 go narrow "tree=$out/narrow.tree"
lang=th go thai "tree=$out/thai.tree"
go session "new=attic/library;wait=.6;oracle=homekeeper;go;wait=.5;desk;tree=$out/session.tree"
wait
check() { if grep -Eq -- "$3" "$out/$2" && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }
part() { awk -v n="NOTE $2" '$0 == n {on=1; next} /^NOTE /{on=0} on' "$out/$1" > "$out/$1.$2"; }
for p in empty added; do part plus $p; done; for p in ticked back gone again; do part tick $p; done; part reader chosen; part give issue; part fails left
check "it counts issues and tasks, each once" all '^TASKS 9 issues 5 tasks 6 repos, new 3, for me 2, done 2, '
check "an issue that came from a note is one line with it" all '^  ISSUE demo-co/petkeeper-oracle#8 .* FROM 1$'
check "one that GitHub has not told yet is there, too" all '^  ISSUE demo-co/river-oracle#31 '
check "the switch says how many need the person" all.tree 'Button "Tasks, 2 waiting for you"' && check "also on another page" teams.tree 'Button "Tasks, 2 waiting for you"' 'Just written'
check "the page has no computers" all.tree 'Button "Done: Buy five metres' 'Button "attic, 3 teams'
check "whoever has a task stands beside it, with what they do" all.tree 'Button "Solis has it: working"'
check "Return adds a note, and the cursor stays for the next one" keys '^  NEW waiting Feed the cat$' && check "both are there" keys '^  NEW waiting Water the plants$' && check "and wait to be read" keys.tree 'waits to be read'
check "on every other page a button takes an idea" foot.tree 'Button "Write an idea down"' && check "but not where the field stands on top" all.tree 'TextField|TextArea' 'Button "Write an idea down"'
check "it opens a field with the cursor in it, and Return writes it down" idea '^  NEW waiting Paint the fence$' && check "it says who reads it" idea.tree 'Solis will read it' && check "Escape puts it away" shut.tree 'Button "Write an idea down"' 'Solis will read it'
check "the button for the left thumb goes on to the next page of the bar" turned.tree 'Button "Shows Sessions[.]'
check "nothing is no note" plus.empty 'new 3, '
check "without the AI it is a task at once" plus.added '^  TASK Clean the lens FROM 1$' 'NEW .*Clean the lens' && check "with the button, too" plus.added 'sorts false'
check "a press on an answer answers, and the note waits to be read again" answer '^  NEW waiting The solar chart .* ANSWER One year$' && check "it asks no more" answer 'for me 1,' && check "and the answer can be read" answer.tree 'How far back[?] → One year' 'Button "One month"'
check "so do words of one's own" own '^  NEW waiting The solar chart .* ANSWER Since the spring$'
check "all of a proposal can be read before the yes" read.tree 'The README names the parts.* size [0-9]+x1[0-9][0-9]$' 'Button "Read all of it"' && check "which is only its beginning at first" all.tree 'The README names the parts.* size [0-9]+x[0-9][0-9]$'
check "the yes is a wish, and the Mac does the rest" approve '^  NEW proposed .* WISH approve$' && check "and it says so" approve.tree 'the issue is being opened' 'Button "Open the issue"'
check "or it stays a task" keep '^  TASK Describe the setup from start to finish FROM 1$' 'NEW proposed'
check "a ticked task is out of the count, and stays for some seconds" tick.ticked 'issues 4 tasks .*done 2' && check "with a way back" tick.tree 'Button "Undo, Ask the neighbours'
check "back it is a task again" tick.back '^TASKS 9 issues 5 tasks .*done 2'
check "after that it is done" tick.gone '^TASKS 9 issues 4 tasks .*done 3' 'TASK Ask the neighbours' && check "and stands under what is done today" done.tree 'Button "Put back: Ask the neighbours'
check "from where it comes back as well" tick.again '^TASKS 9 issues 5 tasks'
check "eight lines stand there first" all.tree 'Button "Show 6 more"' 'Export the report' && check "then all of them" more.tree 'Export the report as a PDF'
check "tasks alone" tasks.tree 'Button "Done: Choose three photos' 'Button "Open on GitHub' && check "and issues alone" issues.tree 'Button "Open on GitHub' 'Button "Done: '
check "an issue shows the words it came from" open.tree 'Two hours are missing in yesterday' && check "which it does not at first" all.tree 'from your note: The river chart' 'Two hours are missing'
check "what the reader made can be taken back" open '^  ISSUE demo-co/river-oracle#31 .* WISH undo$' && check "once" unmade.tree 'It is being taken back' 'Button "Undo the issue'
check "an issue opens on GitHub" visit '^VISIT https://github[.]com/demo-co/solis-oracle/issues/12$' && check "also one that only a note knows" visit '^VISIT https://github[.]com/demo-co/river-oracle/issues/31$'
check "when nobody reads, it says so" nobody.tree 'Nobody reads your notes yet' && check "with a way to choose" nobody.tree 'Button "Choose a reader"'
check "whoever is chosen is named" river.tree 'River reads the notes' 'Nobody reads your notes' && check "by the id of the oracle" reader.chosen 'reader demo-co/river-oracle'
check "a task given to an oracle gets a worktree and a session there" give '^  TASK Buy five metres .* GIVEN Homekeeper@garden ada buy-five-metres-homekeeper[^ ]* works' 'GIVING'
check "and the oracle stands in its line" give.tree 'Button "Homekeeper has it: working"'
check "an issue nobody wrote a note for remembers it, too, and stays one line" give.issue '^  ISSUE demo-co/solis-oracle#12 Wednesday.s numbers differ from the meter GIVEN Solis@' && check "without another in the count" give.issue '^TASKS 9 issues 5 tasks'
check "a press on the face opens the chat" give '^WATCH Homekeeper@garden ada open'
check "the first words name the task" words.tree 'Buy five metres of waterproof cable'
check "and the issue with its address" issue.tree 'Issue: demo-co/solis-oracle#12 https://github'
check "when it cannot be given, it says why" fails.tree 'Homekeeper did not get it' && check "and nobody has it" fails '^  TASK Buy five metres of waterproof cable FROM 1$' && check "it can be left at that" fails.left '^TASKS' 'GIVING'
check "a folder Claude Code does not know is asked about" trust.tree 'Button "Yes, go on"' && check "and an answer that does not get there is told" trust2.tree 'did not get it' 'Button "Yes, go on"'
check "what stands on its screen is shown" asks.tree 'Choose a colour' && check "words that did not get there are told" half.tree 'the task was not sent' && check "also when its line is not on the page" hidden.tree 'the task was not sent'
check "GitHub's silence is one line" doubt.tree 'GitHub did not answer: HTTP 502' && check "and what is known stays" doubt.tree 'Button "Open on GitHub'
check "a narrow window has all of it" narrow.tree 'Button "Tasks, 2 waiting for you"' && check "and the same ways to give" narrow.tree 'Give it to: Buy five'
check "in Thai, too" thai.tree 'เพิ่งจด' 'Just written'
check "a new session made from here is shown among the others" session.tree 'Button "attic, ' 'Just written'
# whatever was done above was done to made-up notes
if grep -Eqs '"demo-1"|waterproof cable' "$HOME/.config/oc-next/notes.json" "$HOME/.config/oc-next/issues.json"; then echo "FAIL  the person's own notes were not touched"; n=$((n + 1)); else echo "ok    the person's own notes were not touched"; fi
grep -l 'STAGE \|NOT FOUND' "$out"/* 2> /dev/null | while read -r f; do echo "look  $(basename "$f"): $(grep -m 1 'STAGE \|NOT FOUND' "$f")"; done
echo "$n failed, $out"
exit "$n"
