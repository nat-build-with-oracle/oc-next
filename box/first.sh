#!/bin/bash
# The first start (as oracle): a folder for the first oracle, and Claude Code in it. Later starts change nothing: herdr brings everybody back by itself.
set -uo pipefail
[[ "$BOX_ORACLE" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || { echo "not OWNER/NAME: $BOX_ORACLE"; exit 1; }
for _ in $(seq 60); do herdr session list 2> /dev/null | grep -q running && break; sleep 0.5; done
mark=~/.config/oracle-box/begun; [ -e "$mark" ] && { echo "herdr brings back who was here"; exit; }
dir=~/Code/github.com/$BOX_ORACLE; mkdir -p "$dir" ~/.config/oracle-box
[ -d "$dir/.git" ] || git -C "$dir" init -q -b main
[ -e "$dir/CLAUDE.md" ] || printf '# %s\n\nYou are an oracle that lives in a box of its own (a container). Your home is this folder.\n' "${BOX_ORACLE#*/}" > "$dir/CLAUDE.md"
# (this one folder was made here, a moment ago: Claude Code need not ask whether it may be trusted. Any other folder it asks about)
f=~/.claude.json; [ -s "$f" ] || echo '{}' > "$f"
jq --arg d "$dir" '.hasCompletedOnboarding = true | .projects[$d].hasTrustDialogAccepted = true' "$f" > "$f.new" && mv "$f.new" "$f"
pane="$(herdr workspace create --cwd "$dir" --label "${BOX_ORACLE#*/}" | jq -r '.result.root_pane.pane_id // empty')"
[ -n "$pane" ] || { echo "herdr made no workspace"; exit 1; }
herdr pane wait-output "$pane" --regex '[$#] *$' --timeout 15000 > /dev/null 2>&1
herdr pane run "$pane" claude > /dev/null && touch "$mark" && echo "Claude Code runs in $dir ($pane)"
