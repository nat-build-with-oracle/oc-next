#!/bin/bash
# What does this Mac still need for Oracle Desk?
#   desk.sh look         looks only, changes nothing
#   desk.sh get [one]    the newest Oracle Desk (or Oracle One) into Downloads, its checksum compared
set -u
REPO=nat-build-with-oracle/oc-next
# (the same places as the app looks in: herdr's installer leaves PATH alone)
export PATH="$PATH:$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin"
ok() { printf 'ok    %-7s %s\n' "$1" "$2"; }
todo() { printf 'TODO  %-7s %s\n' "$1" "$2"; }
note() { printf 'note  %-7s %s\n' "$1" "$2"; }

look() {
  local os arm app="" a s all=0 seen=0 list hook
  os=$(sw_vers -productVersion 2>/dev/null || echo 0)
  arm=$(sysctl -n hw.optional.arm64 2>/dev/null || echo 0)
  if [ "$arm" = 1 ] && [ "${os%%.*}" -ge 26 ]; then ok mac "macOS $os, Apple silicon"
  else todo mac "needs Apple silicon and macOS 26 or later; this is macOS $os on $(uname -m)"; fi

  if command -v claude >/dev/null; then ok claude "$(claude --version </dev/null 2>/dev/null | head -n 1)"
  else todo claude "Claude Code is not found"; fi

  if command -v herdr >/dev/null; then
    ok herdr "$(herdr --version </dev/null 2>/dev/null | head -n 1)"
    hook=$(herdr integration status </dev/null 2>/dev/null | sed -n 's/^claude: *//p' | sed 's/ (\/.*//')
    case "$hook" in
      ""|"not installed"*) todo hook "Claude Code does not tell herdr who it is, so Oracle Desk cannot show it" ;;
      outdated*) ok hook "there, though herdr has a newer one: $hook" ;;
      *) ok hook "$hook" ;;
    esac
    while read -r s; do
      [ -n "$s" ] || continue
      list=$(herdr --session "$s" agent list </dev/null 2>/dev/null) || continue
      a=$(jq '[.result.agents[]?] | length' <<<"$list" 2>/dev/null); all=$((all + ${a:-0}))
      a=$(jq '[.result.agents[]? | select(.agent_session.value)] | length' <<<"$list" 2>/dev/null); seen=$((seen + ${a:-0}))
    done < <(herdr session list </dev/null 2>/dev/null | awk '$2=="running"{print $1}')
    if [ "$seen" -gt 0 ]; then ok agent "$seen that Oracle Desk can show"
    elif [ "$all" -gt 0 ]; then todo agent "$all in herdr, but none that Oracle Desk can show: start it again once the hook is there"
    else todo agent "nobody is open in herdr"; fi
    [ "$seen" -gt 0 ] && [ "$all" -gt "$seen" ] && note agent "$((all - seen)) more cannot be shown: started before the hook, or nothing said to them yet"
  else
    todo herdr "not installed"
    todo hook "after herdr"
    todo agent "after herdr"
  fi

  for a in "/Applications/Oracle Desk.app" "$HOME/Applications/Oracle Desk.app"; do [ -d "$a" ] && { app=$a; break; }; done
  if [ -n "$app" ]; then ok app "$app, $(defaults read "$app/Contents/Info" CFBundleShortVersionString 2>/dev/null) ($(defaults read "$app/Contents/Info" CFBundleVersion 2>/dev/null))"
  else todo app "Oracle Desk is not in Applications"; fi
  command -v gh >/dev/null && gh auth status >/dev/null 2>&1 || note gh "not there or not signed in; only the tasks and the board need it"
}

get() {
  local name=Oracle-Desk-mac-arm64.zip all tag url want dir file
  case "${1:-desk}" in desk) ;; one) name=Oracle-One-mac-arm64.zip ;; *) echo "get what? desk or one" >&2; return 2 ;; esac
  # (every release is a pre-release so far, and GitHub's "latest" leaves those out)
  all=$(curl -fsSL --max-time 30 "https://api.github.com/repos/$REPO/releases?per_page=10") || { echo "GitHub does not answer: https://github.com/$REPO/releases" >&2; return 1; }
  IFS=$'\t' read -r tag url want < <(jq -r --arg n "$name" '[.[] | select(.draft | not) | .tag_name as $t | .assets[] | select(.name == $n) | [$t, .browser_download_url, .digest // ""]][0] // empty | @tsv' <<<"$all")
  [ -n "${url:-}" ] || { echo "no $name in the last releases" >&2; return 1; }
  [ -n "${want:-}" ] || { echo "GitHub names no checksum for $name, so nothing was downloaded" >&2; return 1; }
  dir="${DEST:-$HOME/Downloads}/Oracle-$tag"; file="$dir/$name"
  mkdir -p "$dir" || return 1
  if [ ! -f "$file" ]; then
    curl -fL --progress-bar --max-time 600 -o "$file.part" "$url" || { rm -f "$file.part"; echo "the download broke off" >&2; return 1; }
    if [ "sha256:$(shasum -a 256 "$file.part" | cut -d' ' -f1)" != "$want" ]; then rm -f "$file.part"; echo "the checksum is another than the one on GitHub: thrown away" >&2; return 1; fi
    mv "$file.part" "$file"
  elif [ "sha256:$(shasum -a 256 "$file" | cut -d' ' -f1)" != "$want" ]; then echo "$file is there already, and is not the one on GitHub. Look at it first" >&2; return 1; fi
  # (marked as a download, as a browser does, so that the Mac makes its own check and the person decides)
  xattr -w com.apple.quarantine "0083;$(printf %x "$(date +%s)");curl;" "$file"
  echo "ok    $tag, checksum as on GitHub: $file"
  [ -n "${DEST:-}" ] || open -R "$file"
}

case "${1:-look}" in look) look ;; get) shift; get "$@" ;; *) sed -n '2,4p' "$0"; exit 2 ;; esac
