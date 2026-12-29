#!/bin/bash
# A box for oracles on this computer (Linux with Docker), which Oracle One and Oracle Desk can show.
#   box.sh up NAME --key "ssh-ed25519 …"|FILE [--port 2230] [--bind ADDRESS] [--oracle OWNER/NAME | --team CHARTER.yaml] [--memory 4g] [--cpus 2]
#   box.sh team NAME [CHARTER.yaml]               who is new in the charter moves in; nobody is taken away
#   box.sh login NAME        sign Claude Code in, in this terminal (a person does that)
#   box.sh token NAME        the same with a token of `claude setup-token`, read from standard input: never on the command line
#   box.sh status [NAME]     box.sh logs NAME     box.sh stop NAME     box.sh start NAME
#   box.sh backup NAME FILE.tgz                   the whole home of the box, without the token
#   box.sh down NAME         takes the container away. The home stays, and `up` finds it again
# Nothing here deletes a home: that is a person's own `docker volume rm`.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; conf="${XDG_CONFIG_HOME:-$HOME/.config}/oracle-box"
die() { echo "box.sh: $*" >&2; exit 1; }
verb="${1:-help}"; name="${2:-}"
[ "$verb" = help ] || [ "$verb" = --help ] && { sed -n '2,11s/^# \{0,1\}//p' "$0"; exit; }
command -v docker > /dev/null || die "Docker is not on this computer"
[ -z "$name" ] || [[ "$name" =~ ^[a-z][a-z0-9-]{0,30}$ ]] || die "a name is small letters, digits and -: $name"
[ "$verb" = status ] || [ -n "$name" ] || die "which box?"
env="$conf/$name.env"; box="oracle-box-$name-box-1"
compose() { docker compose --project-directory "$here" -f "$here/compose.yaml" --env-file "$env" "$@"; }
# the lead of a charter as OWNER/NAME, read without a YAML reader: the box reads it properly
lead() { local o l; o="$(sed -nE "s|^repo: *[\"']?([A-Za-z0-9_.-]+)/.*|\1|p" "$1" | head -n 1)"; l="$(sed -nE "s|^lead: *[\"']?([A-Za-z0-9_.-]+).*|\1|p" "$1" | head -n 1)"
  [ -n "$o" ] && [ -n "$l" ] || die "a charter needs repo: OWNER/NAME and lead: NAME: $1"; echo "$o/$l"; }
# the charter is read before anything is written or built, by the reader of the box and of `just charter`, so the words are the same
charter() { [ -s "$1" ] || die "there is no charter $1"
  if python3 -c 'import yaml' 2> /dev/null; then python3 "$here/team.py" "$1" --check > /dev/null
  else lead "$1" > /dev/null; echo "box.sh: python3-yaml is not here, so only repo: and lead: are looked at now; the box reads the members" >&2; fi; }
known() { [ -f "$env" ] || die "there is no box $name here"; }
say() { # what an app is given
  ( . "$env"; f="$(docker exec "$box" ssh-keygen -lf /etc/ssh/keys/ssh_host_ed25519_key.pub | cut -d' ' -f2)"; echo "CONNECT oracle@$BOX_BIND:$BOX_PORT"; echo "HOSTKEY $f"; echo "ORACLE $BOX_ORACLE" ) }
case "$verb" in
  up)
    shift 2; key="" port="" bind="" oracle="" team="" mem="" cpus=""
    while [ $# -gt 0 ]; do [ $# -ge 2 ] || die "$1 needs a value"; case "$1" in --key) key="$2";; --port) port="$2";; --bind) bind="$2";; --oracle) oracle="$2";; --team) team="$2";; --memory) mem="$2";; --cpus) cpus="$2";; *) die "I do not know $1";; esac; shift 2; done
    (umask 077; mkdir -p "$conf"); BOX_PORT="" BOX_BIND="" BOX_ORACLE="" BOX_MEMORY="" BOX_CPUS=""; [ -f "$env" ] && . "$env"
    keys="$conf/$name.keys"
    if [ -n "$key" ]; then [ -f "$key" ] && key="$(cat "$key")"; grep -q 'PRIVATE KEY' <<< "$key" && die "that is a private key: give the public one (.pub)"
      grep -Eq '^(ssh-ed25519|ssh-rsa|ecdsa-sha2-[a-z0-9-]+|sk-[a-z0-9@.-]+) [A-Za-z0-9+/=]+' <<< "$key" || die "that is no public ssh key"
    fi
    [ -n "$key" ] || [ -s "$keys" ] || die "who may come in? --key with a public ssh key"
    port="${port:-${BOX_PORT:-2230}}"; [[ "$port" =~ ^[0-9]+$ ]] && [ "$port" -ge 1024 ] && [ "$port" -le 65535 ] || die "a port from 1024 to 65535"
    bind="${bind:-${BOX_BIND:-$(tailscale ip -4 2> /dev/null | head -n 1 || true)}}"; bind="${bind:-127.0.0.1}"
    [[ "$bind" =~ ^[0-9]+(\.[0-9]+){3}$ ]] && [ "$bind" != 0.0.0.0 ] || die "--bind is one address of this computer, never 0.0.0.0: $bind"
    if [ -n "$team" ]; then [ -z "$oracle" ] || die "--oracle or --team, not both"; charter "$team"; oracle="$(lead "$team")"; fi
    oracle="${oracle:-${BOX_ORACLE:-me/$name-oracle}}"; [[ "$oracle" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || die "--oracle is OWNER/NAME"
    [[ "${mem:=${BOX_MEMORY:-4g}}" =~ ^[0-9]+[mg]$ ]] || die "--memory like 4g"; [[ "${cpus:=${BOX_CPUS:-2}}" =~ ^[0-9]+(\.[0-9]+)?$ ]] || die "--cpus like 2"
    docker ps -q --filter "name=^$box\$" | grep -q . || ! (exec 3<> "/dev/tcp/$bind/$port") 2> /dev/null || die "port $port is taken: --port"
    # (everything is right: only now is something written)
    [ -z "$key" ] || { touch "$keys"; grep -qxF "$key" "$keys" || echo "$key" >> "$keys"; chmod 644 "$keys"; }
    touch "$conf/$name.team.yaml"; [ -z "$team" ] || cat "$team" > "$conf/$name.team.yaml"; chmod 644 "$conf/$name.team.yaml"
    printf 'BOX_NAME=%s\nBOX_PORT=%s\nBOX_BIND=%s\nBOX_ORACLE=%s\nBOX_MEMORY=%s\nBOX_CPUS=%s\nBOX_TZ=%s\nBOX_KEYS=%s\nBOX_TEAM=%s\nBOX_IMAGE=%s\n' "$name" "$port" "$bind" "$oracle" "$mem" "$cpus" "$(cat /etc/timezone 2> /dev/null || echo UTC)" "$keys" "$conf/$name.team.yaml" "${BOX_IMAGE:-oracle-box:local}" > "$env"
    compose up -d --build --wait --wait-timeout 120 >&2
    # (a new key counts at once, also in a box that runs already)
    docker exec "$box" install -m 644 -o root -g root /run/oracle-box/authorized_keys /etc/ssh/keys/authorized_keys
    [ -z "$team" ] || "$0" team "$name"; say;;
  team) known; [ -z "${3:-}" ] || { charter "$3"; cat "$3" > "$conf/$name.team.yaml"; }
    [ -s "$conf/$name.team.yaml" ] || die "this box has no charter: box.sh team $name CHARTER.yaml"
    # (the first start may be at it at this moment: one at a time)
    docker exec -i -u oracle "$box" bash -lc 'umask 077; mkdir -p ~/.config/oracle-box; cat > ~/.config/oracle-box/team.yaml; exec 9> ~/.config/oracle-box/lock; flock -w 90 9 || { echo "somebody else is at the charter for too long" >&2; exit 1; }; oracle-box-team ~/.config/oracle-box/team.yaml' < "$conf/$name.team.yaml";;
  login) known; echo "Sign in, then type /exit. Everybody in the box is started again after it."; docker exec -it -u oracle -w /home/oracle "$box" bash -lic 'claude /login'; "$0" again "$name";;
  token) known; IFS= read -rs t || true; [[ "$t" =~ ^[A-Za-z0-9_-]{20,}$ ]] || die "that does not look like a token"
    printf %s "$t" | docker exec -i -u oracle "$box" bash -c 'umask 077; mkdir -p ~/.config/oracle-box; cat > ~/.config/oracle-box/token'; unset t; echo "kept in the box, for its own account only"; "$0" again "$name";;
  again) known; docker exec -u oracle "$box" bash -lc 'for p in $(herdr agent list | jq -r ".result.agents[] | select(.agent == \"claude\") | .pane_id"); do
      herdr pane send-keys "$p" C-c > /dev/null; sleep 0.5; herdr pane send-keys "$p" C-c > /dev/null; sleep 1.5; herdr pane run "$p" "exec bash -l" > /dev/null; sleep 1; herdr pane run "$p" "claude --continue || claude" > /dev/null; done'; echo "Claude Code starts again";;
  status) if [ -n "$name" ]; then known; docker ps -a --filter "name=^$box\$" --format '{{.Names}}  {{.Status}}'; docker ps -q --filter "name=^$box\$" | grep -q . || exit 0; say; docker exec -u oracle "$box" bash -lc 'herdr agent list | jq -r ".result.agents[] | \"AGENT \(.agent) \(.agent_status) \(.cwd) \(.agent_session.value // \"not known yet\")\""'
    else docker ps -a --filter 'name=^oracle-box-' --format '{{.Names}}  {{.Status}}  {{.Ports}}'; fi;;
  logs) known; docker logs --tail 80 "$box";;
  stop|start) known; compose "$verb";;
  backup) known; [ -n "${3:-}" ] && [ ! -e "$3" ] || die "a new FILE.tgz"; (umask 077; docker exec -u oracle -w /home/oracle "$box" tar -cz --exclude=./.config/oracle-box/token --exclude=./.claude/.credentials.json --exclude=./.local --exclude="./.config/herdr/*.sock" . > "$3") || [ $? = 1 ] || die "the backup did not work: $3 is not whole"   # (1: somebody wrote while tar read. That is as it should be)
    list="$(tar -tzf "$3" 2> /dev/null)" && grep -q CLAUDE.md <<< "$list" || die "the backup did not work: $3 is not whole"; ls -lh "$3";;
  down) known; compose down; echo "the home stays in the volume oracle-box-${name}_home";;
  *) die "I do not know $verb";;
esac
