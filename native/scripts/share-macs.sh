#!/bin/bash
# How long from the typed figures to the first words, and to a line from one Mac straight to the other? Two real Macs, N times:
#   scripts/share-macs.sh HOST FRIEND [N]        each an ssh target, "me@studio.example". The server runs here, both reach it through ssh; what goes straight goes over the network
#   ENVS="OC_NEXT_NODIRECT=1" …                  the same over the server alone
# Ends with the number of runs that failed. Its programs lie in ~/oc-share-proof on both, and stay
set -uo pipefail
cd "$(dirname "$0")/.."
a="$1"; b="$2"; n="${3:-10}"; bad=0; out="$(mktemp -d)"; exe=.build/debug/ShareTry; bun="$(command -v bun || echo ~/.bun/bin/bun)"
port="$("$bun" -e 'const s = Bun.serve({ port: 0, hostname: "127.0.0.1", fetch: () => new Response() }); console.log(s.port); s.stop(true)')"
KNOCKS=9000 "$bun" ../signal/signal.ts "$port" > /dev/null 2>&1 & server=$!; trap 'kill $server 2>/dev/null' EXIT
for m in "$a" "$b"; do ssh -n -o BatchMode=yes "$m" 'mkdir -p ~/oc-share-proof' && rsync -az "$exe" "$m:oc-share-proof/ShareTry" || exit 2; done
# (a port of the same number there leads to the server here. Where that port is this very server, it is there already)
lines=""; for m in "$a" "$b"; do case "$m" in *@localhost) ;; *) ssh -n -N -o BatchMode=yes -o ExitOnForwardFailure=yes -R "$port:127.0.0.1:$port" "$m" & lines="$lines $!";; esac; done; trap 'kill $server $lines 2>/dev/null' EXIT; sleep 2
on() { ssh -o BatchMode=yes "$1" "$2"; }
sees() { for _ in $(seq $((${3:-30} * 20))); do grep -qE "$2" "$1" 2>/dev/null && return 0; sleep 0.05; done; return 1; }
at() { awk -v p="$2" '$0 ~ p { print $1; exit }' "$1"; }
for i in $(seq "$n"); do
  h="$out/$i.host"; f="$out/$i.friend"; mkfifo "$h.in" "$f.in"
  on "$a" "${ENVS:-} OC_NEXT_SHARE=http://127.0.0.1:$port ~/oc-share-proof/ShareTry --host 2>&1 >/dev/null" < "$h.in" > "$h" 2>/dev/null & exec 7> "$h.in"
  sees "$h" LINK || { echo "FAIL  $i: no host"; bad=$((bad + 1)); echo stop >&7; exec 7>&-; continue; }
  on "$b" "${ENVS:-} ~/oc-share-proof/ShareTry --friend '$(sed -n 's/.*LINK //p' "$h")' 2>&1 >/dev/null" < "$f.in" > "$f" 2>/dev/null & exec 8> "$f.in"
  sees "$f" CODE; echo "code $(sed -n 's/.*CODE //p' "$f" | head -1)" >&7; sees "$h" 'HERE server|HERE direct'; echo "say hello $i" >&7
  case "${ENVS:-}" in *NODIRECT*) ;; *) sees "$h" 'HERE direct' 25;; esac
  sees "$f" "ROW host: hello $i" && r=ok || { r=FAIL; bad=$((bad + 1)); }
  # (all by the clock of the host: the two Macs' own may differ)
  t="$(at "$h" TYPED)"; d() { [ -n "$1" ] && awk -v x="$1" -v t="$t" 'BEGIN { printf "%.2f s", x - t }' || echo never; }
  echo "$r    $i: first words $(d "$(at "$h" 'HERE server')"), straight $(d "$(at "$h" 'HERE direct')")"; echo stop >&7; sees "$f" OVER 10 || { echo "FAIL  $i: Stop was not heard"; bad=$((bad + 1)); }; exec 7>&- 8>&-; sleep 0.3
done
echo "$bad failed, $out"; exit "$bad"
