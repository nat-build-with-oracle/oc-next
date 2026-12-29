#!/bin/bash
# At each start (as oracle): herdr brings back who was here. Who of the team charter is missing then moves in, or moves in again. Without a charter: one folder
# for the first oracle with Claude Code in it, at the first start, or when herdr brought back nobody.
set -uo pipefail
[[ "$BOX_ORACLE" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || { echo "not OWNER/NAME: $BOX_ORACLE"; exit 1; }
for _ in $(seq 60); do herdr session list 2> /dev/null | grep -q running && break; sleep 0.5; done
mark=~/.config/oracle-box/begun; mkdir -p ~/.config/oracle-box; sleep 1
if [ -s /run/oracle-box/team.yaml ]; then exec 9> ~/.config/oracle-box/lock; flock -w 90 9 || { echo "somebody else is at the charter for too long"; exit 1; }; oracle-box-team --start /run/oracle-box/team.yaml && touch "$mark"; exit; fi
[ -e "$mark" ] && [ "$(herdr pane list | jq '.result.panes | length')" != 0 ] && { echo "herdr brought back who was here"; exit; }
dir=~/Code/github.com/$BOX_ORACLE; mkdir -p "$dir"
[ -d "$dir/.git" ] || git -C "$dir" init -q -b main
[ -e "$dir/CLAUDE.md" ] || printf '# %s\n\nYou are an oracle that lives in a box of its own (a container). Your home is this folder.\n' "${BOX_ORACLE#*/}" > "$dir/CLAUDE.md"
# (this one folder was made here, a moment ago: Claude Code need not ask whether it may be trusted. Any other folder it asks about)
f=~/.claude.json; [ -s "$f" ] || echo '{}' > "$f"
jq --arg d "$dir" '.hasCompletedOnboarding = true | .projects[$d].hasTrustDialogAccepted = true' "$f" > "$f.new" && mv "$f.new" "$f"
pane="$(herdr workspace create --cwd "$dir" --label "${BOX_ORACLE#*/}" | jq -r '.result.root_pane.pane_id // empty')"
[ -n "$pane" ] || { echo "herdr made no workspace"; exit 1; }
herdr pane wait-output "$pane" --regex '[$#] *$' --timeout 15000 > /dev/null 2>&1
herdr pane run "$pane" "$([ -e "$mark" ] && echo "claude --continue || claude" || echo claude)" > /dev/null && touch "$mark" && echo "Claude Code runs in $dir ($pane)"
