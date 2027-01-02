#!/bin/bash
# Nothing that git ignores is deleted with a worktree before it was named (Sources/OracleCore/Reach/Ignored.swift): the real Oracle Desk, the real scripts, git and herdr, in a home and a herdr session
# made up for this, with stand-ins for Claude Code (scripts/sleep/claude.py) and gh (the one of split.sh). Nothing reaches GitHub, and no folder of yours is touched.
#   swift build -c release --scratch-path .build-release --product OracleDesk && EXE=.build-release/release/OracleDesk scripts/ignored.sh      ends with the number of failures
# A minute and a half: what does not hang together runs at the same time. KEEP=1 leaves its home there.
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-one/debug/OracleDesk}"; case "$exe" in /*) ;; *) exe="$PWD/$exe";; esac; out="$(mktemp -d /tmp/oc-ignored.XXXXXX)" || exit 2; n=0
herdr="$(command -v herdr)" || { echo "herdr is not there" >&2; exit 2; }
export HOME="$out/home" CFFIXED_USER_HOME="$out/home" SHELL=/bin/bash
for v in $(/usr/bin/env | grep -oE '^(HERDR|CLAUDE|ANTHROPIC|XDG|GIT)[A-Z_]*'); do unset "$v"; done
r="$HOME/Code/github.com/demo-co"; data="$out/data"; mkdir -p "$HOME/.local/bin" "$r" "$data" "$out/gh"
ln -s "$herdr" "$HOME/.local/bin/herdr"; cp scripts/sleep/claude.py "$HOME/.local/bin/claude"; chmod +x "$HOME/.local/bin/claude"
sed -n "/^cat > .*<<'G'$/,/^G$/p" scripts/split.sh | sed '1d;$d' > "$out/gh/gh"; chmod +x "$out/gh/gh"
export PATH="$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
echo 'export PATH="$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin" BASH_SILENCE_DEPRECATION_WARNING=1 PS1="$ "' > "$HOME/.bash_profile"
echo '{"accounts":[],"purrbots":[],"asksHerdr":false}' > "$data/places.json"
git config --global user.email kim@example.com; git config --global user.name kim; git config --global init.defaultBranch main
h() { herdr --session fern "$@" < /dev/null; }
quit() { herdr session stop fern > /dev/null 2>&1; chmod -R u+rwx "$out/edge" 2> /dev/null; [ -n "${KEEP:-}" ] && echo "kept: $out" || rm -r "$out" 2> /dev/null; }
trap quit EXIT
check() { if grep -Eq -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }
is() { local w="$1"; shift; if "$@"; then echo "ok    $w"; else echo "FAIL  $w"; n=$((n + 1)); fi; }
not() { ! "$@"; }
fill() { head -c "$2" /dev/zero > "$1"; }
desk() { local f="$1"; OC_NEXT_DATA="${own:-$data}" OC_NEXT_CONTACTS="$out/none" "$exe" --live --lang en --look dark --size 1000x900 --limit 150 --clerk "$out/gh/gh" --do "settled;$2" > "$out/$f" 2>&1; }

# ── what counts, one after another, by the script that every computer gets ──
repo() { git init -q "$1"; printf 'node_modules/\n.env*\n*.db\n.build/\ndist/\ntarget/\n__pycache__/\ndata/\nlink\n.DS_Store\n' > "$1/.gitignore"; echo one > "$1/settings"; git -C "$1" add .; git -C "$1" commit -qm one; }
e="$out/edge/main"; w="$e/wt/job"; mkdir -p "$out/edge"; repo "$e"; git -C "$e" worktree add -q "$w" -b job
part() { awk -v p="NOTE $1" '$0 == p { on = 1; next } /^NOTE / { on = 0 } on && /^(IGNORED|  HAS)/' "$out/edges" > "$out/edge.$1"; }
try() { own="$out/edgedata" desk edge1 "note=$1;ignored=$w,$e"; cat "$out/edge1" >> "$out/edges"; part "$1"; }
mkdir -p "$out/edgedata"; cp "$data/places.json" "$out/edgedata/"
{
try empty
mkdir -p "$w/node_modules/a" "$w/.build/x" "$w/dist" "$w/sub/__pycache__" "$w/target" "$w/data"; touch "$w/Cargo.toml"; for f in node_modules/a/i.js .build/x/o dist/app.js sub/__pycache__/a.pyc target/bin .DS_Store; do fill "$w/$f" 5000; done
ln -s /etc/hosts "$w/link"; echo KEY=1 > "$e/.env"; echo KEY=1 > "$w/.env"; mkdir "$e/data"; echo same > "$e/data/same"; echo same > "$w/data/same"
try anew
echo KEY=2 > "$w/.env"; fill "$w/log.db" 300000; echo own > "$w/data/own"
try own
rm "$w/log.db" "$w/data/own" "$w/Cargo.toml"; echo KEY=1 > "$w/.env"; git init -q "$w/dist"; rm "$e/data/same"; ln -s "$w/data/same" "$e/data/same"
try doubt
rm -r "$w/dist" "$w/target" "$w/data"; git -C "$w" update-index --skip-worktree settings; echo two > "$w/settings"; fill "$w/$(printf 'two\nlines.db')" 7; mkdir "$w/data"; chmod 000 "$w/data"
try hidden
chmod 755 "$w/data"; for i in $(seq 70); do echo "$i" > "$w/n$i.db"; done
try many
} & edges=$!

# ── an idea of Worktrees, from its line to the end of its folder ──
o="$r/solis-oracle"; repo "$o"; echo .trust >> "$o/.gitignore"; git -C "$o" commit -qam two; git init -q --bare "$out/origin.git"; git -C "$o" remote add origin "$out/origin.git"; git -C "$o" push -q origin main; echo KEY=1 > "$o/.env"
(cd "$out" && nohup herdr --session fern server > "$out/herdr.log" 2>&1 &)
for _ in $(seq 60); do h pane list > /dev/null 2>&1 && break; sleep 0.1; done
h workspace create --cwd "$o" --label solis --no-focus > "$out/space"; p="$(grep -oE '"pane_id":"[^"]+"' "$out/space" | head -n 1 | cut -d'"' -f4)"; h agent start solis --kind claude --pane "$p" --timeout 30000 > /dev/null
seen() { for _ in $(seq 400); do grep -q -- "$1" "$out/way" 2> /dev/null && return; sleep 0.1; done; echo "never: $1" >&2; }
{ for _ in $(seq 300); do a="$(ls -d "$o"/wt/issue*-count-* 2> /dev/null)"; b="$(ls -d "$o"/wt/issue*-oil-* 2> /dev/null)"; [ -n "$a" ] && [ -n "$b" ] && break; sleep 0.1; done
  echo "$a" > "$out/a"; echo "$b" > "$out/b"
  # (without a folder nothing is written: it would go to the root of the disk)
  [ -d "$a" ] && [ -d "$b" ] || { echo "no worktree was made" >&2; exit 1; }
  echo KEY=2 > "$a/.env"; fill "$a/ledger.db" 300000; mkdir -p "$a/node_modules/x" "$b/node_modules/x"; fill "$a/node_modules/x/i.js" 9000; fill "$b/node_modules/x/i.js" 9000; echo KEY=1 > "$b/.env"
  for x in "$a" "$b"; do git -C "$x" push -q origin HEAD; done; seen "NOTE written"; echo 1 > "$out/gh/prs"
  seen "NOTE asked"; [ -f "$a/ledger.db" ] && echo yes > "$out/kept.merged"; echo changed >> "$a/ledger.db"
  seen "NOTE refused"; [ -f "$a/ledger.db" ] && echo yes > "$out/kept.changed"; } & made=$!
desk way "level=tasks;split=Count the ledger;split=Oil the hinge;wait=22;note=written;wait=16;splits;tree=$out/way1.tree;press=Merge;wait=.4;press=Yes, merge;wait=9;note=merged;splits;press=Delete this worktree…;wait=.5;tree=$out/way2.tree;note=asked;wait=1.5;press=Delete 2 files;wait=9;note=refused;splits;wait=1;press=Delete this worktree…;wait=.5;press=Delete 2 files;wait=12;note=agreed;splits"
wait $made; a="$(cat "$out/a")"; b="$(cat "$out/b")"; is "two ideas get a worktree each" test -n "$a" -a -n "$b"; a="${a:-$out/none}"; b="${b:-$out/none}"
after() { awk -v p="NOTE $1" '$0 == p { on = 1; next } /^NOTE / { on = 0 } on' "$out/way" > "$out/way.$1"; }; for x in written merged refused agreed; do after "$x"; done
h pane list > "$out/panes"

# ── one that was only just made, and is not trusted ──
printf '#!/bin/bash\n[ "$1" = 0000000000000000000000000000000000000000 ] && touch .trust && case "$PWD" in */mend-*) echo KEY=9 > .env;; esac\nexit 0\n' > "$o/.git/hooks/post-checkout"; chmod +x "$o/.git/hooks/post-checkout"
touch "$o/.trust"; for x in 1 2; do cp -R "$data" "$out/data$x"; done
own="$out/data1" desk trust1 "hold=Solis;wait=.4;stay;take=sprout;wait=.4;sprout=mend the pump;sprouted;press=No;wait=5" & t1=$!
own="$out/data2" desk trust2 "hold=Solis;wait=.4;stay;take=sprout;wait=.4;sprout=paint the fence;sprouted;press=No;wait=5" & wait $t1 $! $edges

[ "${1:-}" = show ] && { cat "$out/edges"; grep -E '^(SPLIT|LEFT|NOTE|PRESSED|NOT FOUND)' "$out/way"; cat "$out/trust1" "$out/trust2"; ls "$o/wt"; }
check "an empty worktree has nothing" edge.empty '^IGNORED 0 things'
check "what is built anew, a copied .env, a link: none of them counts" edge.anew '^IGNORED 0 things'
check "a .env that differs is named, a database, and in a folder only what is its own" edge.own '^IGNORED 3 things 3 files 300010 bytes named true'
for x in '300000 in 1 log.db' '6 in 1 .env' '4 in 1 data'; do check "  $x" edge.own "HAS $x"; done
check "in doubt it counts: a dist that is a repository" edge.doubt 'HAS [0-9]+ in [0-9]+ dist$' && check "  a target without a Cargo.toml" edge.doubt 'HAS 5000 in 1 target$' && check "  a copy that is only a link to this one" edge.doubt 'HAS 5 in 1 data$'
check "a changed file that git was told not to look at" edge.hidden 'HAS 4 in 1 settings$' && check "  a name with a line break" edge.hidden 'HAS 7 in 1 two lines.db$' && check "  a folder that cannot be read" edge.hidden 'HAS 0 in 1 data$'
check "more than one can name: it says so" edge.many '^IGNORED 7[0-9] things .* named false'
check "an idea with a .env and a database of its own: its worktree stays" way.written "^SPLIT .* review .* out $(basename "$a")" && check "  both are named, with their size" way.written '^LEFT .* ledger.db · 300 KB' && check "  " way.written '^LEFT .* \.env · 6 bytes' 'node_modules'
check "  the page says it" way1.tree 'its worktree stays: 2 files are only in it'
check "one with a node_modules and the same .env goes by itself" way.written "^SPLIT .* away $(basename "$b")" && is "  its folder is gone" not test -e "$b"
check "merged, and finished by itself: it still stays" way.merged "^SPLIT .* merged .* out $(basename "$a")" && is "  the files are there" test -s "$out/kept.merged"
check "before the yes all of it stands there" way2.tree 'Delete 2 files, 300 KB' && check "  " way2.tree 'ledger.db · 300 KB'
is "written after one looked: the old yes does not count" test -s "$out/kept.changed" && check "  it is still out" way.refused "^SPLIT .* out $(basename "$a")"
check "a yes to just these puts it away" way.agreed "^SPLIT .* away $(basename "$a")" 'LEFT' && is "  its folder is gone" not test -e "$a"
is "  its branch is there" git -C "$o" show-ref --verify -q "refs/heads/$(basename "$a")"
check "one that is not trusted" trust1 '^SPROUTED trust' && is "  with a .env from a hook: its folder stays" test -n "$(ls "$o"/wt/mend-*/.env 2> /dev/null)"
check "  without one" trust2 '^SPROUTED trust' && is "  it goes again" test -z "$(ls -d "$o"/wt/paint-* 2> /dev/null)"
[ $n = 0 ] && echo "all of it" || echo "$n failed"; exit $n
