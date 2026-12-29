#!/bin/bash
# Does it work from nothing? Two tests that make everything new and look at it from outside.
#   fresh.sh docker [CHARTER.yaml]   a new box, its image built without the cache (Linux with Docker, about 3 minutes)
#   fresh.sh vm [CHARTER.yaml]       a new computer first: a bare Ubuntu in a virtual machine, setup.sh, then the test above in it
#                                    (Linux with /dev/kvm, qemu and cloud-localds or genisoimage; no root; 2 processors, 4 GB, about 8 GB of disk)
# FRESH_KEEP=1 leaves the box or the machine running; the last lines say how to come in. FRESH_DIR: where the machine lies (default: a new folder in /tmp).
# FRESH_CACHE=1 takes the image from the cache: quicker while you change something here, but no proof.
# The box, its volumes and its image go when the test is over, by their exact names. Files are never deleted: the last line says which folder is left.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; verb="${1:-help}"; charter="${2:-$here/teams/garden.yaml}"; t0=$SECONDS
die() { echo "fresh.sh: $*" >&2; exit 1; }
n=0; bad=0
ok() { n=$((n + 1)); echo "ok   $1"; }
no() { n=$((n + 1)); bad=$((bad + 1)); echo "FAIL $1"; }
is() { local what="$1"; shift; if "$@" > /dev/null 2>&1; then ok "$what"; else no "$what"; fi; }
isnt() { local what="$1"; shift; if "$@" > /dev/null 2>&1; then no "$what"; else ok "$what"; fi; }
refuses() { local what="$1" words="$2"; shift 2; if ! "$@" > "$tmp/no" 2>&1 && grep -q -- "$words" "$tmp/no"; then ok "$what"; else no "$what"; fi; }   # and for this reason, not for another
until_ok() { local s="$1"; shift; for _ in $(seq "$s"); do "$@" > /dev/null 2>&1 && return; sleep 1; done; return 1; }
free_port() { local p; for p in $(seq "$1" $(($1 + 60))); do (exec 3<> "/dev/tcp/127.0.0.1/$p") 2> /dev/null || { echo "$p"; return; }; done; die "no free port"; }

docker_test() {
  command -v docker > /dev/null || die "Docker is not on this computer: box/setup.sh"
  [ -s "$charter" ] || die "there is no charter $charter"
  name="fresh-$$"; port="$(free_port 22310)"; tmp="$(mktemp -d /tmp/oracle-fresh.XXXXXX)"
  export XDG_CONFIG_HOME="$tmp/conf" BOX_IMAGE="oracle-box:fresh-$$"; box="oracle-box-$name-box-1"
  clean() { set +e; [ -n "${FRESH_KEEP:-}" ] && { echo "KEPT the box $name: ssh -p $port -i $tmp/key oracle@127.0.0.1"; return; }
    "$here/box.sh" down "$name" > /dev/null 2>&1; docker volume rm "oracle-box-${name}_home" "oracle-box-${name}_keys" > /dev/null 2>&1
    docker image rm "$BOX_IMAGE" > /dev/null 2>&1; echo "left: $tmp ($(du -sh "$tmp" | cut -f1))"; }
  trap clean EXIT
  ssh-keygen -q -t ed25519 -N '' -f "$tmp/key"; ssh-keygen -q -t ed25519 -N '' -f "$tmp/stranger"
  go() { ssh -n -p "$port" -i "$1" -o IdentitiesOnly=yes -o IdentityAgent=none -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=yes -o UserKnownHostsFile="$tmp/known" oracle@127.0.0.1 "$2"; }

  echo "== the image, from nothing"
  if [ -n "${FRESH_CACHE:-}" ]; then docker build -q -t "$BOX_IMAGE" "$here" > /dev/null; echo "(from the cache: not from nothing)"
  else docker build -q --pull --no-cache -t "$BOX_IMAGE" "$here" > /dev/null; ok "the image is built without the cache"; fi
  echo "== the box, with $(basename "$charter")"
  refuses "0.0.0.0 is refused" "never 0.0.0.0" "$here/box.sh" up "$name" --key "$tmp/key.pub" --port "$port" --bind 0.0.0.0 --team "$charter"
  refuses "a private key is refused" "that is a private key" "$here/box.sh" up "$name" --key "$tmp/key" --port "$port" --bind 127.0.0.1 --team "$charter"
  sed 's/^lead:.*/lead: nobody/' "$charter" > "$tmp/wrong.yaml"
  refuses "a charter whose lead is no member is refused" "charter: the lead nobody is no member" "$here/box.sh" up "$name" --key "$tmp/key.pub" --port "$port" --bind 127.0.0.1 --team "$tmp/wrong.yaml"
  is "and nothing is written for it" test ! -e "$XDG_CONFIG_HOME/oracle-box/$name.env"
  "$here/box.sh" up "$name" --key "$tmp/key.pub" --port "$port" --bind 127.0.0.1 --team "$charter" 2> "$tmp/up.err" | tee "$tmp/up" || { cat "$tmp/up.err"; die "the box did not start"; }
  key="$(sed -n 's/^HOSTKEY //p' "$tmp/up")"
  echo "== from outside, as the app comes in"
  ssh-keyscan -t ed25519 -p "$port" 127.0.0.1 > "$tmp/known" 2> /dev/null
  is "the ssh key is the one the box told" test "$(ssh-keygen -lf "$tmp/known" | cut -d' ' -f2)" = "$key"
  is "the owner comes in" go "$tmp/key" true
  isnt "a stranger does not" go "$tmp/stranger" true
  ssh-keygen -q -t ed25519 -N '' -f "$tmp/second"; "$here/box.sh" up "$name" --key "$tmp/second.pub" > /dev/null 2>&1 || true
  is "a second key counts at once" go "$tmp/second" true
  docker exec -u oracle "$box" oracle-box-team /run/oracle-box/team.yaml --check | sed -n 's/^MEMBER //p' | sort > "$tmp/want"
  # two witnesses: herdr's list, which the app reads, and the processes themselves; and still so five seconds later
  who() { go "$tmp/key" 'herdr agent list' | docker exec -i "$box" jq -r '.result.agents[] | select(.agent == "claude") | .cwd' | sed 's|.*/github.com/||' | sort > "$tmp/got"
    go "$tmp/key" 'oracle-box-team --who' | sed 's|.*/github.com/||' | sort > "$tmp/run"; cmp -s "$tmp/want" "$tmp/got" && cmp -s "$tmp/want" "$tmp/run"; }
  all() { who && sleep 5 && who; }
  is "everybody in the charter runs Claude Code: $(paste -sd' ' "$tmp/want")" until_ok 90 all
  while read -r m; do is "$m knows who it is" go "$tmp/key" "grep -qx '# ${m#*/}' ~/Code/github.com/$m/CLAUDE.md"; done < "$tmp/want"
  echo "== again, with one more, and after a stop"
  awk '{print} /^members:/ {print "  - name: guest-oracle\n    role: came later"}' "$charter" > "$tmp/more.yaml"
  "$here/box.sh" team "$name" "$tmp/more.yaml" | tee "$tmp/again"
  is "nobody is made twice, one is new" test "$(grep -c '^NEW ' "$tmp/again")" = 1
  { cat "$tmp/want"; echo "$(sed -n 's/^ORACLE //p' "$tmp/up" | cut -d/ -f1)/guest-oracle"; } | sort > "$tmp/w2"; mv "$tmp/w2" "$tmp/want"
  is "the new one is there too" until_ok 60 all
  "$here/box.sh" stop "$name" > /dev/null 2>&1; "$here/box.sh" start "$name" > /dev/null 2>&1
  is "after a stop and a start all run again" until_ok 120 all
  docker logs "$box" > "$tmp/log" 2>&1 || die "no logs"; grep -q 'herdr stopped, starts again' "$tmp/log" && no "herdr ran through" || ok "herdr ran through"
  docker kill -s KILL "$box" > /dev/null; docker wait "$box" > /dev/null; "$here/box.sh" start "$name" 2> "$tmp/start.err" || cat "$tmp/start.err"
  is "after the power went all run again" until_ok 120 all
  echo "== what may not be"
  is "no sudo in the box" docker exec -u oracle "$box" sh -c '! command -v sudo'
  is "no Docker socket in the box" docker exec "$box" sh -c '! test -e /var/run/docker.sock'
  printf 'not-a-real-token-0123456789' | docker exec -i -u oracle "$box" sh -c 'cat > ~/.config/oracle-box/token; [ -e ~/.claude/.credentials.json ] || echo "{}" > ~/.claude/.credentials.json'
  "$here/box.sh" backup "$name" "$tmp/b.tgz" > /dev/null; tar -tzf "$tmp/b.tgz" > "$tmp/files"
  is "the backup has the homes" grep -q "Code/github.com/$(head -n 1 "$tmp/want")/CLAUDE.md" "$tmp/files"
  isnt "the backup has no sign-in" grep -Eq 'oracle-box/token|[.]credentials.json' "$tmp/files"
  [ -n "${FRESH_KEEP:-}" ] || { "$here/box.sh" down "$name" > /dev/null 2>&1; is "down leaves the home" docker volume inspect "oracle-box-${name}_home"; }
}

vm_test() {
  for c in qemu-system-x86_64 qemu-img curl ssh; do command -v $c > /dev/null || die "$c is missing"; done
  [ "$(uname -m)" = x86_64 ] && [ -w /dev/kvm ] || die "this needs an x86_64 Linux and /dev/kvm"
  [ -s "$charter" ] || die "there is no charter $charter"
  base=https://cloud-images.ubuntu.com/releases/24.04/release; img=ubuntu-24.04-server-cloudimg-amd64.img
  dir="${FRESH_DIR:-$(mktemp -d /tmp/oracle-fresh-vm.XXXXXX)}"; mkdir -p "$dir"; port="$(free_port 22410)"
  [ ! -e "$dir/disk.qcow2" ] || die "there is a machine in $dir already"
  [ "$(df -Pk "$dir" | awk 'NR==2 {print $4}')" -gt 12000000 ] || die "less than 12 GB free at $dir"
  come="ssh -p $port -i $dir/key -o IdentitiesOnly=yes -o IdentityAgent=none -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=$dir/known you@127.0.0.1"
  vm_clean() { set +e; [ -n "${FRESH_KEEP:-}" ] && { echo "KEPT the machine: $come"; return; }
    [ -s "$dir/pid" ] && { $come 'sudo poweroff' > /dev/null 2>&1; for _ in $(seq 30); do [ -s "$dir/pid" ] && kill -0 "$(cat "$dir/pid")" 2> /dev/null || break; sleep 1; done; [ ! -s "$dir/pid" ] || kill "$(cat "$dir/pid")" 2> /dev/null; }
    echo "left: $dir ($(du -sh "$dir" | cut -f1)), the machine is off"; }
  trap vm_clean EXIT
  echo "== a bare Ubuntu 24.04"
  curl -fsSL "$base/SHA256SUMS" -o "$dir/SHA256SUMS"; curl -fsSL "$base/$img" -o "$dir/$img"
  is "the image has the checksum Ubuntu gives" bash -c "cd '$dir' && grep '[ *]$img\$' SHA256SUMS | sha256sum -c -"; [ $bad = 0 ] || die "the image is not right"
  qemu-img create -q -f qcow2 -b "$dir/$img" -F qcow2 "$dir/disk.qcow2" 24G
  ssh-keygen -q -t ed25519 -N '' -f "$dir/key"
  printf 'instance-id: fresh-%s\nlocal-hostname: fresh\n' $$ > "$dir/meta-data"
  printf '#cloud-config\nusers:\n  - name: you\n    shell: /bin/bash\n    sudo: "ALL=(ALL) NOPASSWD:ALL"\n    ssh_authorized_keys: ["%s"]\n' "$(cat "$dir/key.pub")" > "$dir/user-data"
  if command -v cloud-localds > /dev/null; then cloud-localds "$dir/seed.iso" "$dir/user-data" "$dir/meta-data"
  else iso="$(command -v genisoimage || command -v mkisofs)" || die "cloud-localds or genisoimage is missing"; (cd "$dir" && "$iso" -quiet -output seed.iso -volid cidata -joliet -rock user-data meta-data); fi
  qemu-system-x86_64 -name oracle-fresh -enable-kvm -cpu host -smp 2 -m 4096 -display none -serial "file:$dir/console.log" -daemonize -pidfile "$dir/pid" \
    -drive "file=$dir/disk.qcow2,if=virtio" -drive "file=$dir/seed.iso,if=virtio,format=raw,readonly=on" -netdev "user,id=n,hostfwd=tcp:127.0.0.1:$port-:22" -device virtio-net-pci,netdev=n
  is "it starts and lets me in" until_ok 180 $come true; [ $bad = 0 ] || { tail -n 20 "$dir/console.log"; die "no way in"; }
  $come 'cloud-init status --wait > /dev/null; . /etc/os-release; echo "$PRETTY_NAME, $(nproc) processors, $(free -m | awk "/Mem/{print \$2}") MB"'
  isnt "there is no Docker in it" $come 'command -v docker'
  echo "== this folder goes in, and setup.sh"
  tar -C "$here/.." -cz box justfile | $come 'mkdir -p oc-next && tar -xz -C oc-next'
  $come 'cat > oc-next/box/teams/fresh.yaml' < "$charter"
  $come 'cd oc-next && box/setup.sh' > "$dir/setup.log" 2>&1 || { tail -n 20 "$dir/setup.log"; die "setup.sh failed"; }; tail -n 1 "$dir/setup.log"
  is "setup.sh brought Docker and just" $come 'docker info && just --version'
  echo "== in it: just fresh docker ($((SECONDS - t0)) s so far)"
  if $come 'cd oc-next && just fresh docker box/teams/fresh.yaml' 2>&1 | sed 's/^/   | /'; then ok "the test in the new computer"; else no "the test in the new computer"; fi
  echo "== and as a person does it: just up"
  if $come 'cd oc-next && ssh-keygen -q -t ed25519 -N "" -f ~/.ssh/id_ed25519 && just up garden box/teams/fresh.yaml ~/.ssh/id_ed25519.pub 2> up.err && just status garden' | sed 's/^/   | /'; then ok "just up"; else no "just up"; fi
}

case "$verb" in docker) docker_test;; vm) vm_test;; *) sed -n '2,9s/^# \{0,1\}//p' "$0"; exit;; esac
echo; echo "FRESH $verb: $((n - bad)) of $n ok, $((SECONDS - t0)) s"; [ $bad = 0 ]
