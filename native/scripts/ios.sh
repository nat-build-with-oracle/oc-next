#!/bin/bash
# The iPhone and iPad apps, from the command line (ios/OracleChat.xcodeproj does the same in Xcode):
#   scripts/ios.sh build [maus grok open one desk]          for the simulator, each into its own .build-ios/LOOK, side by side
#   scripts/ios.sh run LOOK DEVICE [ARGUMENTS]       install and open; e.g. run maus "iPhone 18 Pro" --demo
#   scripts/ios.sh shot LOOK DEVICE OUT.png SCENE [ARGUMENTS]   a picture of a scene on made-up data (Scenes.swift)
#        --do "…" adds steps, and shot=FILE among them takes more pictures in the same run
#        --side landscapeLeft   --fold 180 (iPhone Duo: 0 closed, 180 flat)   --size accessibility-large (the reader's text)
#        Without these it is upright, closed and at the usual text size, whatever the last picture was
#   scripts/ios.sh walk LOOK DEVICE [TEST]           taps through the app like a person, pictures into out/walk
#   scripts/ios.sh tap LOOK DEVICE "STEPS" [ARGUMENTS]   taps, types, swipes, turns, folds and looks as you say (ios/Walk/Taps.swift)
#        --size accessibility-large, right after the steps: with the reader's text so large
#        e.g. tap maus "iPhone 18 Pro" "tap=needs;see=/tmp/needs.png;audit" --scene home --lang en
#   scripts/ios.sh fold DEVICE DEGREES [SIDE]
#   scripts/ios.sh idle LOOK DEVICE [ARGUMENTS]      how much of a processor's core it takes while nobody does anything
# DEVICE: a simulator's name or its id. It is started when it sleeps. One command at a time works on a device; the others wait.
set -euo pipefail
cd "$(dirname "$0")/.."
data="$PWD/.build-ios"; mkdir -p "$data"
what="${1:-}"; [ $# = 0 ] || shift
title() { echo "$(tr '[:lower:]' '[:upper:]' <<< "${1:0:1}")${1:1}"; }
app() { echo "$data/$1/Build/Products/Debug-iphonesimulator/Oracle$(title "$1").app"; }
bundle() { echo "com.buildwithoracle.ocnext.$1"; }
make() { # what, which scheme, build or build-for-testing
  local ok=0
  xcodebuild -project ios/OracleChat.xcodeproj -scheme "$2" -destination 'generic/platform=iOS Simulator' -derivedDataPath "$data/$1" -skipMacroValidation ARCHS=arm64 ONLY_ACTIVE_ARCH=YES COMPILER_INDEX_STORE_ENABLE=NO "$3" > "$data/$1.log" 2>&1 || ok=$?
  grep -Eo '[^/ ]+\.swift:[0-9]+:[0-9]+: (error|warning): .*|xcodebuild: error.*|\*\* .*(SUCCEEDED|FAILED) \*\*' "$data/$1.log" | sort -u | sed "s/^/$1: /" || true
  return $ok
}
find_device() {
  xcrun simctl list devices available -j | python3 -c '
import json, sys
all = [d for l in json.load(sys.stdin)["devices"].values() for d in l]
hit = [d for d in all if sys.argv[1] in (d["udid"], d["name"])]
if hit: d = sorted(hit, key=lambda d: d["state"] != "Booted")[0]; print(d["udid"], "duo" if "Duo" in d["deviceTypeIdentifier"] else "one")' "$1"
}
# until file 9 is ours: asked once a second, because lockf's own waiting takes a third of a core
await() { local end=$((SECONDS + $1)); until lockf -s -t 0 9; do [ "$SECONDS" -lt "$end" ] || return 1; sleep 1; done; }
# from here on this device is ours until the script ends
take() {
  # whose turn it is on a device, and how that was left: one place for all checkouts of this computer
  held="$HOME/.cache/oc-next-ios"; mkdir -p "$held"
  [ -z "${look:-}" ] || [ -d "$(app "$look")" ] || { echo "build it first: scripts/ios.sh build $look" >&2; exit 2; }
  read -r id kind <<< "$(find_device "$1")" || true
  [ -n "${id:-}" ] || { echo "no simulator called $1" >&2; exit 2; }
  # (scripts/real-ios.sh holds it already)
  [ "${OC_NEXT_HELD:-}" = "$id" ] || { exec 9> "$held/$id.lock"; await 1200 || { echo "$1 is busy for 20 minutes" >&2; exit 2; }; }
  xcrun simctl bootstatus "$id" -b > /dev/null
}
# those of our apps on this device that had a whole core for nearly all of their time (what `idle` looks for): iOS waits for such
# a one before it opens another, without an end
hung() {
  ps -axo pid=,etime=,time=,command= | awk -v device="/Devices/$id/data/" '
    function seconds(t,  p, n, i, s) { n = split(t, p, /[-:]/); s = 0; for (i = 1; i <= n; i++) s = s * (n == 4 && i == 2 ? 24 : 60) + p[i]; return s }
    index($0, device) && /\/Oracle(Maus|Grok|Open|One|Desk)\.app\// && seconds($2) > 30 && seconds($3) > seconds($2) * 0.8 { print $1 }'
}
# installed again only when the one on the device is not the one built last (another checkout may have put its own there)
install() {
  local a b on f; a="$(app "$1")"; b="Oracle$(title "$1").debug.dylib"
  [ -d "$a" ] || { echo "build it first: scripts/ios.sh build $1" >&2; exit 2; }
  hung | while read -r f; do echo "an app that hung there was ended" >&2; kill -9 "$f"; done
  on="$(xcrun simctl get_app_container "$id" "$(bundle "$1")" app 2>/dev/null || true)"
  for f in "$b" Info.plist; do [ -n "$on" ] && cmp -s "$a/$f" "$on/$f" || { xcrun simctl install "$id" "$a"; return; }; done
}
# the walk is built once and does not hold the apps: it opens the one that is installed
walk() { # look, which test, more settings for it
  local products="$data/walk/Build/Products" from run ok=0
  # two devices may want it at the same moment
  lockf -k -s -t 900 "$data/walk.lock" "$PWD/scripts/ios.sh" tests >&2 || { echo "the walk does not build" >&2; exit 1; }
  # the newest: after an update of Xcode the one of the older system still lies there
  from="$products/$(cd "$products" && ls -t Walk*.xctestrun | grep -v -- '-for-' | head -1)"; run="${from%.xctestrun}-for-$1-$id.xctestrun"
  cp "$from" "$run"
  # Xcode writes the app's path without ".app"
  plutil -replace Walk.UITargetAppPath -string "$(app "$1")" "$run"
  # and the file also names the app the walk was built with: Xcode would put that one over the one installed here
  plutil -remove Walk.DependentProductPaths.0 "$run"; plutil -insert Walk.DependentProductPaths.0 -string "$(app "$1")" "$run"
  # without a place of its own every run leaves a folder of some megabytes in Xcode's DerivedData; here the last one of a device stays
  rm -rf "${data:?}/runs/${id:?}"
  env "${@:3}" xcodebuild -xctestrun "$run" -destination "id=$id" -derivedDataPath "$data/runs/$id" -only-testing:"$2" test-without-building > "$data/$1-$id-walk.log" 2>&1 || ok=$?
  return $ok
}
# what the app said when it died in a run whose output nobody sees (LastWords.swift)
words() {
  local f; f="$(xcrun simctl get_app_container "$id" "$(bundle "$1")" data 2>/dev/null || true)/tmp/last-words.txt"
  [ ! -s "$f" ] || { cat "$f"; mv "$f" "$data/$1-$id-last-words.txt"; }
}
# what a device was set to last is written down, so nothing is done twice
is() { [ "$(cat "$held/$id.$1" 2>/dev/null)" = "$2" ]; }
now() { echo "$2" > "$held/$id.$1"; }
# how it is held and, on an iPhone Duo, how far it is open. A Duo is only moved by a UI test, the others by devicectl
pose() { # degrees, side
  if [ "$kind" = duo ]; then
    is fold "$1" && is side "$2" && return 0
    local l any=""; for l in maus grok open one desk; do [ -d "$(app $l)" ] && any=$l; done
    walk "${any:?build an app first}" Walk/Fold "TEST_RUNNER_DEGREES=$1" "TEST_RUNNER_SIDE=$2" || { grep -hE 'error|failed' "$data/$any-$id-walk.log" | head -5 >&2; echo "it does not fold" >&2; exit 1; }
    now fold "$1"; now side "$2"
  else is side "$2" || { xcrun devicectl device orientation set --device "$id" "$2" > /dev/null 2>&1 && now side "$2"; }; fi
}
size() { is size "$1" || { xcrun simctl ui "$id" content_size "$1" && now size "$1"; }; }
picture() { # an iPhone Duo has two screens and the dark one gives a black picture: the larger file is the lit one
  local to="$1" n
  if [ "$kind" = duo ]; then
    for n in 1 3; do xcrun simctl io "$id" screenshot --display=$n --type=png "$data/$id-$n.png" > /dev/null 2>&1 || : > "$data/$id-$n.png"; done
    if [ "$(stat -f %z "$data/$id-1.png")" -gt "$(stat -f %z "$data/$id-3.png")" ]; then n=1; else n=3; fi
    cp "$data/$id-$n.png" "$to.part"
  else xcrun simctl io "$id" screenshot --type=png "$to.part" > /dev/null 2>&1 || echo "no picture" > "$to.part"; fi
  mv "$to.part" "$to"; echo "$to"
}
case "$what" in
  build)
    [ $# -gt 0 ] || set -- maus grok open one desk
    all=(); for l in "$@"; do make "$l" "Oracle$(title "$l")" build & all+=($!); done
    bad=0; for p in "${all[@]}"; do wait "$p" || bad=1; done; exit $bad ;;
  tests)
    [ -f "$data/walk.built" ] && [ -z "$(find ios/Walk ios/project.yml -newer "$data/walk.built")" ] && exit 0
    make walk Walk build-for-testing && touch "$data/walk.built" ;;
  run)
    look="$1"; take "$2"; shift 2
    install "$look"
    # for a person at a terminal: the window of the simulators (another program from Xcode 27 on)
    [ ! -t 1 ] || for a in DeviceHub Simulator; do [ -d "$(xcode-select -p)/../Applications/$a.app" ] && { open "$(xcode-select -p)/../Applications/$a.app"; break; }; done
    xcrun simctl launch --terminate-running-process "$id" "$(bundle "$look")" "$@" ;;
  shot)
    look="$1"; take "$2"; out="$3"; scene="$4"; shift 4
    more=(); steps=""; fold=0; side=portrait; size=large
    while [ $# -gt 0 ]; do case "$1" in --do) steps="$2"; shift 2 ;; --fold) fold="$2"; shift 2 ;; --side) side="$2"; shift 2 ;; --size) size="$2"; shift 2 ;; *) more+=("$1"); shift ;; esac; done
    case "$out" in /*) ;; *) out="$PWD/$out" ;; esac
    install "$look"; pose "$fold" "$side"; size "$size"
    xcrun simctl launch --console-pty --terminate-running-process "$id" "$(bundle "$look")" --scene "$scene" ${more[@]+"${more[@]}"} --do "${steps:+$steps;}shot=$out" 2>&1 | {
      end="" last="" patience=60 began=$SECONDS
      # an app that iOS has put to sleep (somebody opened another one over it) never says anything again
      while IFS= read -r -t $patience line; do
        line="${line%$'\r'}"; last="$line"
        case "$line" in
          *"STAGE begins"*) patience=180 ;;
          "SHOT "*) to="${line#SHOT }"; mkdir -p "$(dirname "$to")"; picture "$to" ;;
          "STAGE done") end=done; xcrun simctl terminate "$id" "$(bundle "$look")" > /dev/null 2>&1 || true ;;
          "STAGE crashed"*) end=crashed; echo "$line" ;;
          STAGE*|DUMP*|DESK*|WATCH*|SPOTS*|NAV*|SCROLL*|NOTE*|ROW*|JOB*|CONNECTION*|PICTURE*|NO\ *|"  "*|*atal\ error*) echo "$line" ;;
          # iOS says things without an end of the line
          *FIELD\ \"*) echo "FIELD ${line#*FIELD }" ;;
          *) [ "$end" != crashed ] || echo "  $line" ;;
        esac
      done
      # the steps are the main window's. An iPad opens an app in the window that was last on the screen
      [ -n "$end" ] || { if [ $patience = 60 ] && [ $((SECONDS - began)) -ge 60 ]; then echo "the app did not begin. On an iPad an earlier run may have left a chat's own window open, and only that one came: xcrun simctl uninstall $id $(bundle "$look")"; else echo "the app ended, or said nothing for three minutes, before its steps were done: $last"; fi >&2; xcrun simctl terminate "$id" "$(bundle "$look")" > /dev/null 2>&1 || true; }
      [ "$end" = done ]
    } ;;
  fold) take "$1"; now fold ""; pose "$2" "${3:-portrait}"; echo "folded to $2" ;;
  walk)
    look="$1"; take "$2"; only="Walk/Walk${3:+/$3}"
    install "$look"; size large; now side ""; mkdir -p out/walk
    walk "$look" "$only" "TEST_RUNNER_LOOK=$look" "TEST_RUNNER_PICTURES=$PWD/out/walk" && ok=0 || ok=$?
    grep -E "^Test Case .*(passed|failed)|error: -\\[" "$data/$look-$id-walk.log" | sed 's/^.*error: /  /' | sort -u || true
    [ $ok != 0 ] || grep -q "^Test Case" "$data/$look-$id-walk.log" || { echo "there is no test $only" >&2; ok=1; }
    words "$look"; exit $ok ;;
  tap)
    look="$1"; take "$2"; steps="$3"; shift 3; size=large
    if [ "${1:-}" = --size ]; then size="$2"; shift 2; fi
    # it may turn and fold the device itself: what is written down is no longer known
    install "$look"; size "$size"; now side ""; now fold ""
    walk "$look" Walk/Taps "TEST_RUNNER_LOOK=$look" "TEST_RUNNER_STEPS=$steps" "TEST_RUNNER_ARGUMENTS=${*:---demo}" "TEST_RUNNER_ENGINE=${SIMCTL_CHILD_OC_NEXT_ENGINE:-}" && ok=0 || ok=$?
    grep -aE "^TAPS |error: -\\[" "$data/$look-$id-walk.log" | sed 's/^TAPS //; s/^.*error: /  /' || true
    words "$look"; exit $ok ;;
  idle)
    # a view that measures itself and changes by what it measured can go round in circles for ever: one sees nothing of it, and the
    # battery is empty by noon
    look="$1"; take "$2"; shift 2; install "$look"
    pid="$(xcrun simctl launch --terminate-running-process "$id" "$(bundle "$look")" "$@" | awk '{ print $2 }')"
    secs() { ps -o time= -p "$pid" | LC_ALL=C awk -F: '{ s = 0; for (i = 1; i <= NF; i++) s = s * 60 + $i; print s }'; }
    # what the system draws for it counts, too: a ring that turns for ever costs the app nothing, and keeps the whole screen at work
    bb="$(ps -axo pid,command | grep -E '[b]ackboardd' | grep "$(xcrun simctl getenv "$id" SIMULATOR_ROOT)" | awk '{ print $1; exit }')"
    draws() { ps -o time= -p "$bb" | LC_ALL=C awk -F: '{ s = 0; for (i = 1; i <= NF; i++) s = s * 60 + $i; print s }'; }
    sleep 8; from="$(secs || true)"; one="$(draws || true)"
    # (scripts/battery.sh counts more than the time: ENERGY is its tool)
    if [ -n "${ENERGY:-}" ]; then sleep 12; "$ENERGY" 20 "$pid" "$bb" | paste -d ' ' <(printf 'energy app\nenergy system\n') -; xcrun simctl terminate "$id" "$(bundle "$look")" > /dev/null 2>&1 || true; exit; fi
    sleep 8; to="$(secs || true)"; two="$(draws || true)"
    xcrun simctl terminate "$id" "$(bundle "$look")" > /dev/null 2>&1 || true
    [ -n "$from" ] && [ -n "$to" ] || { words "$look" >&2; echo "it has ended" >&2; exit 1; }
    LC_ALL=C awk -v a="$from" -v b="$to" -v c="$one" -v d="$two" 'BEGIN { printf "%.1f %% of a core, and the system draws %.1f %% for it\n", (b - a) / 8 * 100, (d - c) / 8 * 100 }' ;;
  *) sed -n '2,15p' "$0"; exit 2 ;;
esac
