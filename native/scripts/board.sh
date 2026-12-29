#!/bin/bash
# Proves the board of Oracle Desk (Board.swift, CardWords.swift, Reach/Cards.swift): the columns, what an AI does with a card, and the still page. On made-up computers, with a
# stand-in for gh that keeps some issues in a file: nothing reaches GitHub, and all files are in a folder of their own.
#   swift build --scratch-path .build-one --product OracleDesk && scripts/board.sh      ends with the number of failures
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-one/debug/OracleDesk}"; exe="$(cd "$(dirname "$exe")" && pwd)/$(basename "$exe")"; out="$(mktemp -d)"; data="$out/data"; home="$out/github.com/demo-co/solis-oracle"; n=0; mkdir -p "$data" "$home"
trap '{ kill $(jobs -p); wait; } 2> /dev/null' EXIT
go() { "$exe" --lang "${lang:-en}" --size "${size:-1440x900}" --limit 90 --do "settled;level=tasks;board=on;wait=.4;$2" > "$out/$1" 2>&1 & }
check() { if grep -Eq -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }
part() { awk -v n="NOTE $2" '$0 == n {on=1; next} /^NOTE /{on=0} on' "$out/$1" > "$out/$1.$2"; }

# ── what one sees, on the made-up data ──
go all "cards;tree=$out/all.tree;whose=River;wait=.3;tree=$out/river.tree;press=List;wait=.4;tree=$out/list.tree"
go card "press=Card: The lights on the path;wait=.4;tree=$out/wait.tree;key=esc;wait=.3;tree=$out/shut.tree;press=Card: The tide table;wait=.4;tree=$out/todo.tree;press=Open on GitHub;press=Card: The solar chart;wait=.3;card=solar chart;wait=.3;tree=$out/ask.tree;press=One year;wait=.3;note=answered;cards"
go done "card=neighbours;wait=.3;press=Done;wait=.4;tree=$out/done.tree;note=done;cards;press=Put back;wait=.3;note=back;cards"
go drop "drop=numbers differ/Homekeeper;wait=.5;cards;tree=$out/drop.tree;card=;drop=tide table/Solis;wait=.4;tree=$out/where.tree;note=not;drop=solar chart/River;drop=inverter/River;drop=numbers differ/Homekeeper"
go file "still=$out/open.html;privates=on;still=$out/all.html;share;wait=.3;tree=$out/share.tree;privates=off;wait=.3;tree=$out/share2.tree"
size=1024x900 go pad "tree=$out/pad.tree"; size=520x900 go narrow "tree=$out/narrow.tree"; lang=th go thai "tree=$out/thai.tree"
wait
part card answered; for p in done back; do part done $p; done; part drop not

# ── on GitHub, as the stand-in has it ──
cat > "$out/gh" <<'G'
#!/usr/bin/env -S python3 -I
import fcntl, json, os, re, sys, time
here = os.path.dirname(os.path.abspath(__file__)); a = sys.argv[1:]; lock = open(here + '/lock', 'w'); fcntl.flock(lock, fcntl.LOCK_EX)
if not (a[:2] == ['api', 'graphql']): open(here + '/asked', 'a').write(json.dumps(a) + '\n')
S = json.load(open(here + '/state.json')); now = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())
def end(words='', save=True):
    if save: json.dump(S, open(here + '/state.json', 'w'))
    print(words); sys.exit()
def no(words): print(words, file=sys.stderr); sys.exit(1)
def after(k): return [a[i + 1] for i, w in enumerate(a) if w == k]
def inside(k): return next((w[len(k) + 1:] for w in a if w.startswith(k + '=')), None)
if a[:2] == ['api', 'graphql']:
    v = dict(w.split('=', 1) for w in after('-f')); q = v['q']; at = int(v.get('a', 0)); size = 50 if 'comments' in v['query'] else 100
    L = re.search(r'label:(\S+)', q); hits = []
    for id, i in S['issues'].items():
        repo, num = id.split('#')
        if 'repo:' + repo not in q.split() or ('is:closed' in q) != bool(i.get('closed')): continue
        if L and not set(L[1].split(',')) & set(i['labels']): continue
        hits.append(dict(number=int(num), title=i['title'], url=i.get('url', f'https://github.com/{repo}/issues/{num}'), createdAt='2026-12-01T10:00:00Z', updatedAt=now, closedAt=i.get('closed'), repository=dict(nameWithOwner=repo, isPrivate=S['repos'][repo] == 'PRIVATE'),
            assignees=dict(nodes=[dict(login=w) for w in i['who']]), labels=dict(nodes=[dict(name=l) for l in i['labels']]), closedByPullRequestsReferences=dict(nodes=[dict(number=i['pr'])] if i.get('pr') else []), subIssuesSummary=dict(total=3, completed=1) if num == '4' else dict(total=0, completed=0),
            **(dict(comments=dict(nodes=i['comments'])) if 'comments' in v['query'] else {})))
    end(json.dumps(dict(data=dict(search=dict(pageInfo=dict(hasNextPage=at + size < len(hits), endCursor=str(at + size)), nodes=hits[at:at + size])))), False)
if a[:3] == ['api', '--method', 'DELETE']:
    for i in S['issues'].values(): i['comments'] = [c for c in i['comments'] if not a[3].endswith('/' + str(c['id']))]
    end()
repo = a[2] if a[:2] == ['repo', 'view'] else after('--repo')[0]
if repo not in S['repos']: no(f"GraphQL: Could not resolve to a Repository with the name '{repo}'. (repository)")
if a[:2] == ['repo', 'view']: end(json.dumps(dict(visibility=S['repos'][repo])))
if a[:2] == ['label', 'create']: S['labels'].append(repo + ' ' + a[2]); end()
if a[:2] == ['pr', 'view']: end(json.dumps(dict(state='OPEN' if a[2] == '50' else 'MERGED')))
if a[:2] == ['issue', 'create']:
    S['issues'][repo + '#99'] = dict(title=inside('--title'), labels=[], who=[], comments=[]); end(f'https://github.com/{repo}/issues/99')
i = S['issues'].get(repo + '#' + a[2]) or no('GraphQL: Could not resolve to an issue or pull request with the number of ' + a[2])
def say(words): S['next'] += 1; i['comments'].append(dict(id=S['next'], body=words, createdAt=now, authorAssociation='OWNER'))
if a[1] == 'view': end(json.dumps(dict(title=i['title'], state='CLOSED' if i.get('closed') else 'OPEN', createdAt='2026-12-01T10:00:00Z', labels=[dict(name=l) for l in i['labels']], assignees=[dict(login=w) for w in i['who']], comments=i['comments'])))
if a[1] == 'edit':
    for l in after('--add-label') + after('--remove-label'):
        if repo + ' ' + l not in S['labels']: no(f"failed to update https://github.com/{repo}/issues/{a[2]}: '{l}' not found")
    i['labels'] = [l for l in i['labels'] if l not in after('--remove-label')] + after('--add-label'); end()
if a[1] == 'comment':
    # at number 8 somebody on another computer is a moment earlier
    if a[2] == '8' and 'Taken by' in inside('--body'): say('Taken by Harbor')
    say(inside('--body')); end(f'https://github.com/{repo}/issues/{a[2]}#issuecomment-{S["next"]}')
if a[1] == 'close': say(inside('--comment')); i['closed'] = now; end()
no('unknown command')
G
chmod +x "$out/gh"
python3 -I - "$out/state.json" <<'P'
import json, sys, time
s, r, day = 'demo-co/solis-oracle', 'demo-co/river-oracle', lambda n: time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime(time.time() - n * 86400))
def i(title, labels=(), who=(), comments=(), **k): return dict(title=title, labels=list(labels), who=list(who), comments=[dict(id=n, body=b, createdAt=day(1), authorAssociation=by) for n, (by, b) in enumerate(comments)], **k)
I = {s + '#1': i('A free one'), s + '#2': i('One with a label', ['doing'], comments=[('OWNER', 'Taken by Studio'), ('NONE', 'Taken by Nobody')]), s + '#3': i('One of a person', who=['kim']), s + '#4': i('One with a pull request', ['doing'], pr=40), s + '#5': i('One to approve', ['approval']),
     s + '#6': i('One that is over', closed=day(2)), s + '#7': i('One that waits', ['doing', 'waiting'], comments=[('OWNER', 'Taken by Attic'), ('OWNER', 'Waits for a person, says Attic:\n\nRed or blue?')]), s + '#8': i('One that two want'),
     s + '#9': i('</script><script>document.title="broken"</script><img src=x onerror=alert(1)>', url='javascript:alert(1)'), s + '#10': i('--repo other/thing\nsecond line\u2028third'), s + '#11': i('Another free one')}
I.update({f'{r}#{n}': i(f'Secret plan {n}') for n in range(1, 131)})
json.dump(dict(repos={s: 'PUBLIC', r: 'PRIVATE', 'demo-co/petkeeper-oracle': 'INTERNAL'}, labels=[s + ' waiting'], issues=I, next=1000), open(sys.argv[1], 'w'))
P
now="$(python3 -I -c 'import time; print(int(time.time() * 1000))')"
echo "{\"notes\":{\"n1\":{\"id\":\"n1\",\"text\":\"A private thought\",\"by\":\"\",\"at\":$now,\"changed\":$now,\"reads\":false,\"state\":\"open\"}}}" > "$data/notes.json"
export OC_NEXT_DATA="$data" OC_NEXT_DESK_SOCK="$out/desk.sock"
"$exe" --lang en --size 1440x900 --limit 200 --clerk "$out/gh" --do "settled;level=tasks;board=on;wait=10;tree=$out/many.tree;press=To do, ;wait=.6;tree=$out/more.tree;wait=170" > "$out/app" 2>&1 & app=$!
for _ in $(seq 150); do [ -f "$data/issues.json" ] && [ -S "$out/desk.sock" ] && break; sleep 0.2; done
desk() { local to="$out/$1"; shift; (cd "$home" && "$exe" tell "$@"; echo "rc=$?") > "$to" 2>&1; }
of() { jq -c --arg i "$1" '.issues[$i] | [.labels, (.comments[-1].body // null), (.closed != null)]' "$out/state.json"; }
desk list card list; jq -r '.cards[]? | "\(.card) \(.column) \(.who) \(.why) \(.pr) \(.subIssues) \(.isPrivate)"' <(head -1 "$out/list") > "$out/cards"
desk column card list --column review; desk whose card list --oracle solis; desk nocolumn card list --column later; desk nowhose card list --oracle nobody-here
sleep 10
# ── take, wait, back, done ──
desk take card take demo-co/solis-oracle#1 --as Lantern; of demo-co/solis-oracle#1 > "$out/taken"; desk seen card list --column doing; desk again card take demo-co/solis-oracle#1 --as lantern; desk other card take demo-co/solis-oracle#1 --as Harbor
desk held card take demo-co/solis-oracle#2 --as Harbor; desk kim card take demo-co/solis-oracle#3 --as Harbor; desk approve card take demo-co/solis-oracle#5 --as Harbor; desk asks card take demo-co/solis-oracle#7 --as Harbor; desk over card take demo-co/solis-oracle#6 --as Harbor
desk race card take demo-co/solis-oracle#8 --as Lantern; of demo-co/solis-oracle#8 > "$out/raced"
(desk two1 card take demo-co/solis-oracle#11 --as One & desk two2 card take demo-co/solis-oracle#11 --as Two & wait); cat "$out/two1" "$out/two2" | grep -c 'rc=0' > "$out/two"
desk wait card wait demo-co/solis-oracle#1 "Which colour? \$(id) \`id\`" --as Lantern; of demo-co/solis-oracle#1 > "$out/waits"; desk waiting card list --column waiting; desk early card done demo-co/solis-oracle#1
desk on card take demo-co/solis-oracle#1 --as Lantern; of demo-co/solis-oracle#1 > "$out/goes"
desk back card back demo-co/solis-oracle#1; of demo-co/solis-oracle#1 > "$out/free"; desk back2 card back demo-co/solis-oracle#1
desk openpr card done demo-co/solis-oracle#1 --pr 50; desk done card done demo-co/solis-oracle#1 --pr 51; of demo-co/solis-oracle#1 > "$out/closed"; desk finished card list --column done; desk twice card done demo-co/solis-oracle#1
# ── a new one ──
desk new card new demo-co/river-oracle --title "--repo other/thing" --body "It drips"; grep '"create"' "$out/asked" > "$out/created"
desk public card new demo-co/solis-oracle --title "For all" --body "Text"; desk internal card new demo-co/petkeeper-oracle --title "For the firm" --body "Text"; grep -c '"issue", "create"' "$out/asked" > "$out/creates"; jq -c '.notes[] | select(.state == "proposed") | [.repo, .title, .body, .by]' "$data/notes.json" > "$out/proposed"
desk lines card new demo-co/river-oracle --title "One
two" --body B; desk nobody card new demo-co/river-oracle --title T
# ── what must not get to gh ──
: > "$out/asked.bad"; before="$(wc -l < "$out/asked")"
for bad in "--repo" "demo-co/solis-oracle" "demo-co/solis-oracle#x" "demo-co/solis-oracle#1 --reason x" "../../x#1" "demo-co/solis-oracle#1
"; do desk bad card back -- "$bad"; grep -q '^rc=1' "$out/bad" || echo "taken: $bad" >> "$out/asked.bad"; done
desk name card take demo-co/solis-oracle#9 --as "@kim"; desk name2 card take demo-co/solis-oracle#9 --as "A
B"; desk empty card wait demo-co/solis-oracle#9 " "; [ "$(wc -l < "$out/asked")" = "$before" ] && echo same > "$out/untouched"
# ── the page ──
desk share board share "$out/p.html"; desk share2 board share "$out/a.html" --private; desk share3 board share "$out/w.html" --private --without "secret,thought"; desk share4 board share "$out/p.txt"
printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"tools/list"}' '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"desk_card_take","arguments":{"card":"demo-co/solis-oracle#9","as":"Tool"}}}' '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"desk_card_take","arguments":{"card":"demo-co/solis-oracle#9","as":"Other"}}}' \
  '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"desk_card_done","arguments":{"card":"demo-co/solis-oracle#9","pr":51}}}' "{\"jsonrpc\":\"2.0\",\"id\":5,\"method\":\"tools/call\",\"params\":{\"name\":\"desk_board_share\",\"arguments\":{\"out\":\"$out/m.html\"}}}" | (cd "$home" && "$exe" mcp) > "$out/mcp"
jq -r 'select(.id > 1) | "\(.id) \(.result.isError) \(.result.content[0].text)"' "$out/mcp" > "$out/mcpsaid"
sleep 6; desk later card list; jq -r '.cards[] | "\(.card) \(.column) \(.who)"' <(head -1 "$out/later") > "$out/laters"
{ kill "$app"; wait "$app"; } 2> /dev/null; unset OC_NEXT_DATA OC_NEXT_DESK_SOCK

check "every column has cards" all '^BOARD waiting 3 todo [1-9][0-9]* doing [1-9] review 2 done 5 '
check "a label makes one wait, and says why" all.tree 'Card: The lights on the path are on by day, Homekeeper #19' && check "an open pull request brings one to review" all '^  review demo-co/solis-oracle#9 '
check "whoever has it stands on it, by a label" all '^  doing demo-co/river-oracle#27 .* BY River$' && check "or because it was given to somebody" all '^  doing NOTE .*Sun forecast for next week BY Solis$'
check "what is closed is done" all '^  done demo-co/river-oracle#22 ' && check "so is a note" all '^  done NOTE You Pay for the domain$'
check "a press on an oracle shows its cards alone" river.tree 'Card: The river camera' 'Card: The tide table'
check "the list is still there" list.tree 'Button "Show 6 more"' 'Card: '
check "a press opens a card, with the reason" wait.tree 'At what time shall they go off' && check "and what one can do" wait.tree 'Give it to: The lights' && check "Escape shuts it" shut.tree 'Card: The lights' 'Give it to'
check "an issue opens on GitHub" card '^VISIT https://github.com/harbour-works/tide-oracle/issues/4$'
check "a question of a note is answered there" ask.tree 'Button "One year"' && check "and waits for the person no more" card.answered '^BOARD waiting 2 '
check "a task gets done there" done.done '^  done NOTE .*Ask the neighbours' && check "with a way back" done.back '^  todo NOTE .*Ask the neighbours'
check "a card let go over an oracle is given to it" drop '^  doing demo-co/solis-oracle#12 .* BY Homekeeper$' && check "one on several computers is asked for" where.tree 'On which computer shall Solis do it' && check "what is not free is not taken" drop.not '^DROP false$' 'DROP true'
check "sharing says what is in the file" share.tree 'Whoever gets this file can read the titles of [0-9]+ private cards' && check "and is without them at first" share2.tree 'no notes and nothing private'
check "all columns on an iPad's width" pad.tree 'Card: ' && check "and in a narrow window" narrow.tree 'Card: ' && check "in Thai, too" thai.tree 'รอคุณ' 'Waits for you'

check "to do: nobody has it" cards '^demo-co/solis-oracle#1 todo null null null null false$' && check "doing: by its label, and who took it" cards '^demo-co/solis-oracle#2 doing Studio null' && check "doing: by whoever is assigned" cards '^demo-co/solis-oracle#3 doing kim '
check "review: an open pull request, with its sub-issues" cards '^demo-co/solis-oracle#4 review null null 40 1/3 ' && check "waiting: for a yes" cards '^demo-co/solis-oracle#5 waiting ' && check "waiting: with who and why" cards '^demo-co/solis-oracle#7 waiting Attic Red or blue[?] '
check "done: closed a few days ago" cards '^demo-co/solis-oracle#6 done ' && check "all pages are read" cards '^demo-co/river-oracle#130 todo .* true$'
check "a stranger's comment takes nothing" cards '^demo-co/solis-oracle#2 doing Studio' 'Nobody'
check "one column alone" column '"column":"review"' '"column":"(todo|doing|done|waiting)"' && check "one oracle alone" whose 'solis-oracle#1"' 'river-oracle' && check "no such column" nocolumn 'which column.*waiting' 'rc=0' && check "no such oracle" nowhose 'nobody on the board' 'rc=0'
check "a full column begins with few" many.tree 'Button "To do, [0-9]+ more"' && [ "$(grep -c 'Card: Secret' "$out/many.tree")" -le 8 ] && [ "$(grep -c 'Card: ' "$out/more.tree")" -ge "$(($(grep -c 'Card: ' "$out/many.tree") + 20))" ] && echo ok > "$out/grows"; check "and shows more when asked" grows ok
check "taken: the label, and who" taken '^\[\["doing"\],"Taken by Lantern",false\]$' && check "a label that is not there is made" asked '"label", "create", "doing", "--repo", "demo-co/solis-oracle"' && check "the board knows at once" seen 'solis-oracle#1",.*"who":"Lantern"'
check "it says that a public comment can be read" take 'this repository is public.*' && check "the same one may ask again" again 'have .* already' 'rc=1' && check "another is refused, and told who" other 'Lantern has it' 'rc=0'
check "also by the comment alone" held 'Studio has it' 'rc=0' && check "or by the person assigned" kim 'kim has it' 'rc=0' && check "what waits for a yes is not taken" approve 'approval' 'rc=0' && check "nor what waits for an answer" asks 'Attic has it, and it waits for a person: Red or blue' 'rc=0' && check "nor what is closed" over 'closed already' 'rc=0'
check "of two on two computers the first has it" race 'Harbor took it a moment ago' 'rc=0' && check "and the other takes its words back" raced 'Taken by Harbor' 'Lantern' && check "of two on this Mac one" two '^1$'
check "it waits, with the reason as it was written" waits '^\[\["doing","waiting"\],"Waits for a person, says Lantern:\\n\\nWhich colour[?] \$\(id\) `id`",false\]$' && check "on the board" waiting 'solis-oracle#1",.*"why":"Which colour' && check "and is not done meanwhile" early 'waits for a person' 'rc=0'
check "whoever has it goes on" goes '^\[\["doing"\],"Taken by Lantern"' && check "given back, by the name of the folder" free '^\[\[\],"Given back by Solis",false\]$' && check "once" back2 'nobody has it' 'rc=0'
check "with an open pull request it is not done" openpr 'still open' 'rc=0' && check "done: closed, with the pull request" closed '^\[\[\],"Done by Solis in #51",true\]$' && check "on the board" finished 'solis-oracle#1"' && check "once" twice 'closed already' 'rc=0'
check "a private repository gets its issue" new 'opened: demo-co/river-oracle#99' && check "with its title as it is" created '"--title=--repo other/thing"'
check "a public one a proposal" public 'only proposed' && check "that the person reads" proposed '^\["demo-co/solis-oracle","For all","Text","demo-co/solis-oracle"\]$' && check "also where a firm can see it" internal 'only proposed' && check "and no issue" creates '^1$'
check "a title is one line" lines 'one line' 'rc=0' && check "and there is a body" nobody 'needs a body' 'rc=0'
wc -c < "$out/asked.bad" | tr -d ' ' > "$out/badsize"; check "what is no card is refused" badsize '^0$' && check "nor does a name call somebody" name 'who are you' 'rc=0' && check "or have two lines" name2 'who are you' 'rc=0' && check "a reason is needed" empty 'why does it wait' 'rc=0' && check "and nothing of it reaches gh" untouched same
check "the page is written" share 'said.*cards: .*p.html' 'private' && check "and says when private cards are in it" share2 '[0-9]+ of them private' && check "only as a page" share4 'ends with .html' 'rc=0'
check "for everybody: without private repositories and notes" p.html 'solis-oracle' 'Secret plan|private thought|river-oracle|River' && check "with them: all" a.html 'Secret plan 130.*' && check "the notes, too" a.html 'A private thought'
check "without some words: none of them" w.html 'solis-oracle' 'Secret plan|private thought'
check "no title ends the script" a.html 'u003c/script>.u003cscript>|u003c\\?/script' '<img src=x' && [ "$(grep -o '</script>' "$out/a.html" | wc -l | tr -d ' ')" = 1 ] && echo one > "$out/ends"; check "there is one end of it" ends one
check "an address that is none leads nowhere" a.html 'solis-oracle#?' 'javascript:' && check "and it asks no network" a.html "default-src 'none'" 'src="http|@import|fetch\('
check "the app's own file: the same without private ones" file '^FILE [0-9]+ cards, 0 private$' && check "and with them" file '^FILE [0-9]+ cards, [1-9][0-9]* private$' && check "nobody's notes are in the first" open.html 'solis-oracle' 'neighbours|homekeeper|Homekeeper'
check "the same as tools" mcp '"name":"desk_card_take"' && check "taken" mcpsaid '^2 false .*Tool has' && check "refused" mcpsaid '^3 true .*Tool has it' && check "done, with a number" mcpsaid '^4 false .*done: ' && check "and shared" mcpsaid '^5 false .*m.html'
check "the next look at GitHub agrees" laters '^demo-co/solis-oracle#1 done' && check "also of what was taken elsewhere" laters '^demo-co/solis-oracle#8 doing Harbor$'
if command -v node > /dev/null; then # the scripts of the page run as they stand there
  node -e 'const s = require("fs").readFileSync(process.argv[1], "utf8"), m = s.match(/const B=(.*),W=B\.words/s); const b = JSON.parse(m[1]); console.log(b.cards.filter(c => c.t.includes("</script>") && c.t.includes("onerror")).length)' "$out/a.html" > "$out/parsed" 2>&1; check "a hostile title is text in it" parsed '^1$'
fi
grep -l 'STAGE \|NOT FOUND' "$out"/* 2> /dev/null | while read -r f; do echo "look  $(basename "$f"): $(grep -m 1 'STAGE \|NOT FOUND' "$f")"; done
echo "$n failed, $out"
exit "$n"
