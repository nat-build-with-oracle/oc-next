#!/bin/bash
# Pictures of an app on made-up data, without taking the focus:
#   scripts/shot.sh maus out/ home approval menu            one PNG and one list of controls per scene
#   scripts/shot.sh grok out/ --look dark --lang en home    any app option goes to every scene
# The app must be built first: swift build --scratch-path .build-maus --product OracleMaus
set -uo pipefail
cd "$(dirname "$0")/.."
app="$1"; out="$2"; shift 2
name="Oracle$(tr '[:lower:]' '[:upper:]' <<< "${app:0:1}")${app:1}"
bin=".build-$app/debug/$name"; [ -x "$bin" ] || bin=".build/debug/$name"
options=(); scenes=()
while [ $# -gt 0 ]; do case "$1" in --*) options+=("$1" "$2"); shift 2;; *) scenes+=("$1"); shift;; esac; done
mkdir -p "$out"
for s in "${scenes[@]}"; do
  "$bin" --scene "$s" ${options[@]+"${options[@]}"} --limit 25 --do "wait=1;tree=$out/$s.txt;shot=$out/$s.png" 2>&1 | grep -v '^SHOT' &
  while [ "$(jobs -rp | wc -l)" -ge 6 ]; do sleep 0.1; done
done
wait
ls "$out"
