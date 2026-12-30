#!/bin/bash
# Proves plugins that draw by themselves (docs/plan-guests.md), as far as it goes without a person: the commands, everything that is refused, the card and the hash of the yes, and a guest in the
# real Oracle Desk on made-up computers. macOS shows a guest without asking when it lies in the app's own bundle, so a copy of Oracle Desk with an id of its own (dev.oc.guesttest.*) has two in it:
# orbit, and one that is out to do harm (scripts/guests/odd). Nothing is seen on the screen; what macOS was told of is taken out again at the end.
#   for p in OracleDesk OracleOne; do swift build -c release --scratch-path .build-release --product $p; done; scripts/guests.sh       ends with the number of failures
# From a terminal that may use Accessibility: what a guest and macOS's switch say to a screen reader comes from other processes, and only then it can be read
#   scripts/guests.sh press      for a person: what only a press can show. A window comes up; press the nine dots, then Orbit, "Show the switch", and macOS's switch. It tells what came of it
set -uo pipefail
cd "$(dirname "$0")/.."; here="$PWD"; bin="${BIN:-$PWD/.build-release/release}"; exe="$bin/OracleDesk"; out="$(mktemp -d /tmp/oc-guests.XXXXXX)" || exit 2; out="$(cd "$out" && pwd -P)"; n=0
host="dev.oc.guesttest.r$$"; ls="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
known() { { "$ls" -dump | /usr/bin/grep -Eo 'dev\.oc\.guesttest\.[a-z0-9.-]+'; pluginkit -mAD | /usr/bin/grep -Eo 'dev\.oc\.guesttest\.[a-z0-9.-]+'; } | sort -u | /usr/bin/grep -c . ; }
clean() {
  { kill $(jobs -p); wait; pkill -f "$out/"; } 2> /dev/null
  find "$out" -name '*.app' -prune -print0 | while IFS= read -r -d '' a; do "$ls" -u "$a"; done > /dev/null 2>&1
  # macOS gives each sandbox a folder, and writes down each crash that was made here on purpose
  mkdir -p "$out/left"; find "$HOME/Library/Containers" -maxdepth 1 -name "$host.*" -exec mv {} "$out/left/" \; 2> /dev/null
  find "$HOME/Library/Logs/DiagnosticReports" -maxdepth 2 -name 'view-*.ips' -newer "$out/began" 2> /dev/null | while read -r f; do /usr/bin/grep -q "$host" "$f" && mv "$f" "$out/left/"; done
}
touch "$out/began"; trap clean EXIT
export OC_NEXT_DATA="$out/data" TZ=Asia/Kolkata; unset OC_NEXT_ONE_SOCK OC_NEXT_DESK_SOCK
desk() { "$exe" tell plugin "$@"; }
to() { local f="$out/$1"; shift; desk "$@" > "$f" 2>&1; echo "ends $?" >> "$f"; }
check() { if /usr/bin/grep -Eq -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! /usr/bin/grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1   ($2)"; n=$((n + 1)); fi; }
# a copy of Oracle Desk under the id of the check. inside: the guests that lie in it
bundle() { # DIR GUEST…
  local app="$1/Guest Test.app" g; shift; mkdir -p "$app/Contents/MacOS"; cp "$exe" "$app/Contents/MacOS/"; plutil -create xml1 "$app/Contents/Info.plist"
  for g in CFBundleIdentifier="$host" CFBundleName="Guest Test" CFBundleExecutable=OracleDesk CFBundlePackageType=APPL CFBundleVersion=1 CFBundleShortVersionString=1 LSMinimumSystemVersion=26.0; do plutil -insert "${g%%=*}" -string "${g#*=}" "$app/Contents/Info.plist"; done
  plutil -insert LSUIElement -bool "${agent:-true}" "$app/Contents/Info.plist"; plutil -insert NSHighResolutionCapable -bool true "$app/Contents/Info.plist"; scripts/guest-point.sh "$app"
  for g in "$@"; do desk wrap "$g" "$host" "$out/wrap-$(basename "$g")" > "$out/wrap" || cat "$out/wrap"; ditto "$out/wrap-$(basename "$g")/"*.app/Contents/Extensions/View.appex "$app/Contents/Extensions/$(basename "$g").appex"; done
  codesign --force --options runtime --sign - "$app" 2> /dev/null; "$ls" -f -R -trusted "$app" > /dev/null 2>&1; sleep 2
}

# ── with a person ──
if [ "${1:-}" = press ]; then
  g="$out/guests"; mkdir -p "$g/orbit"; cp plugins/orbit/* "$g/orbit/"; agent=false; bundle "$out/host"; app="$out/host/Guest Test.app/Contents/MacOS/OracleDesk"; export OC_NEXT_GUESTS=register
  echo "A window with made-up oracles comes up. Press the nine dots, then Orbit (an atom), then \"Show the switch\", then the switch beside Orbit, then Done. Close the window when you have seen enough."
  "$app" --demo --lang en --plugins "$out/none" --guests "$g" > "$out/app" 2>&1 & p=$!; saw=no
  while kill -0 $p 2> /dev/null; do pgrep -f "$out/data/guests/.*/view" > /dev/null && saw=yes; sleep 1; done
  echo "Did the guest run after your press: $saw"
  echo "// another version" >> "$g/orbit/guest.swift"
  "$app" --lang en --size 760x900 --limit 100 --plugins "$out/none" --guests "$g" --do "settled;guest=orbit;made=orbit;made=orbit;wait=3;guests;see=$out/after.png" > "$out/again" 2>&1
  /usr/bin/grep -q '^GUEST orbit ready' "$out/again" && echo "A new version of the same guest: macOS does not ask again (ours, in Oracle One, does)" || echo "A new version of the same guest: macOS asks again"
  echo "Its picture: $out/after.png"; cat "$out/again"; exit 0
fi
before="$(known)"

# ── an agent that knows only the help ──
to help help guest; cd "$out"; to new new until-then --guest; cd "$here"; u="$out/until-then"; to build build "$u"; to chk check "$u"
check "the help says how, and holds a whole guest" help '^  struct Guest: View|^struct Guest: View' && check "it says that no command says yes" help 'No command does either'
"$exe" tell plugin help guest | awk '/^import SwiftUI$/{on=1} on' | sed '$d' > "$out/said.swift"; cmp -s "$out/said.swift" "$u/guest.swift" && echo "ok    the guest in the help is the one that new writes" || { echo "FAIL  the guest in the help is the one that new writes"; n=$((n + 1)); }
check "new makes it" new '"ok":true' && check "build says that both compile" build '"guest":"guest.swift compiles"' && check "check makes it as the app does, and finds nothing" chk '"careful":\[\].*"ok":true'
s=(--store "$out/until.json" --lang en --now "2026-12-29 21:30"); to pressed try "$u" press page in 30 "${s[@]}"; to seen try "$u" view page "${s[@]}" --shot "$out/until.png"; to odder try "$u" press page out 30 "${s[@]}"
check "it may say what plugin.ts allows it, with a value of its own" pressed '"until":1798561800' && check "and nothing else" odder 'no button out with value 30'
check "try draws its own view" seen 'picture of the guest: .*until-760-dark.png'
for f in 760-dark:1424 760-light:1424 1440-dark:2104 1440-light:2104; do w="$(sips -g pixelWidth "$out/until-${f%%:*}.png" 2> /dev/null | awk '/pixelWidth/{print $2}')"; [ "$w" = "${f##*:}" ] && echo "ok    a picture ${f%%:*}" || { echo "FAIL  a picture ${f%%:*} ($w)"; n=$((n + 1)); }; done
[ -s "$out/until-parts.png" ] && echo "ok    and one of the parts, as an iPad shows it" || { echo "FAIL  no picture of the parts"; n=$((n + 1)); }

# ── what one sees of it before it is in the app ──
face() { mkdir -p "$out/face-$1/until-then"; cp "$u/"{plugin.json,plugin.ts,json.ts,plugin.wasm} "$out/face-$1/until-then/"; cat > "$out/face-$1/until-then/guest.swift"; }
draws() { local f="$1"; shift; to "f.$f" try "$out/face-$f/until-then" view page --lang en --look light --width 760 --shot "$out/f-$f.png" "$@"; }
face land <<'S'
import SwiftUI
struct Guest: View {
  let desk: Desk
  @State private var late = 0.0
  var body: some View {
    VStack(spacing: 0) {
      ScrollView(.horizontal) { HStack(spacing: 0) { Color(red: 1, green: 0, blue: 0); Color.green; Color(red: 0, green: 0, blue: 1) }.frame(width: 2040, height: 200) }
      TextField("", text: .constant("words")).textFieldStyle(.plain).padding().background(Color(red: 1, green: 0, blue: 1))
      Color.black.opacity(late).frame(height: 100).onAppear { withAnimation(.easeOut(duration: 0.3)) { late = 1 } }
    }.onAppear { print("hello from the guest") }
  }
}
S
face fits <<'S'
import SwiftUI
struct Guest: View { let desk: Desk; struct Given: Decodable { var until: Double?; var what: Int }; var body: some View { Text(desk.read(Given.self) == nil ? "no days" : "days") } }
S
face trap <<'S'
import SwiftUI
struct Guest: View { let desk: Desk; var body: some View { Text([1, 2][desk.lang.count + 3].description) } }
S
# the colour at a place, x and y from 0 to 1
at() { sips -s format bmp "$out/$1" --out "$out/at.bmp" > /dev/null 2>&1; python3 -I -c 'import struct, sys
d = open(sys.argv[1], "rb").read(); o, w, h, b = struct.unpack_from("<I", d, 10)[0], *struct.unpack_from("<ii", d, 18), struct.unpack_from("<H", d, 28)[0] // 8
x, y = int(float(sys.argv[2]) * w), int(float(sys.argv[3]) * abs(h)); y = abs(h) - 1 - y if h > 0 else y; p = o + y * ((w * b + 3) // 4 * 4) + x * b
c = [v > 127 for v in (d[p + 2], d[p + 1], d[p])]; print({(1, 0, 0): "red", (0, 1, 0): "green", (0, 0, 1): "blue", (0, 0, 0): "black", (1, 0, 1): "pink", (1, 1, 1): "white"}.get(tuple(map(int, c)), c))' "$out/at.bmp" "$2" "$3"; }
same() { [ "$2" = "$3" ] && echo "ok    $1" || { echo "FAIL  $1 ($2, not $3)"; n=$((n + 1)); }; }
draws land; cp "$out/f-land.png" "$out/f-first.png"; draws land --walk 1; draws fits; draws trap
same "try draws what lies in a scroll view" "$(at f-first.png 0.5 0.2)" red; same "a field for words, too" "$(at f-first.png 0.5 0.62)" pink; same "and what moves at the beginning when it has come to its end" "$(at f-first.png 0.5 0.8)" black; same "--walk looks at another place of it" "$(at f-land.png 0.5 0.2)" blue
check "what it prints is told, and not in the picture" f.land 'guest.swift says: hello from the guest'
check "a value that does not fit what it reads is told, with the field" f.fits 'desk.read.Given.: the value of plugin.ts does not fit.*(what|typeMismatch)' && check "and a crash, with what Swift says of it" f.trap 'it crashed while it was drawn .signal [0-9]+.*(Fatal error|out of range|often an index)'
to moved try "$u" view page --lang en --moves --look dark --width 760 --shot "$out/moved.png"; [ "$(/usr/bin/grep -c '^picture of the guest' "$out/moved")" = 1 ] && [ -s "$out/moved.png" ] && echo "ok    --moves needs no word after it, and --look counts" || { echo "FAIL  --moves and --look"; n=$((n + 1)); }
for w in "--look night|dark or light" "--width abc|a number from 240" "--walk 7|from 0" "--shot $out/nowhere/a.png|there is no folder"; do to slip try "$u" view page ${w%%|*}; check "a slip of the hand is said: ${w%% *}" slip "error.*${w#*|}"; done
to slip help gest; check "and help knows what it has" slip 'desk plugin help guest'; check "a press that is not allowed is told which are" odder 'guest.swift may say: in'

# ── orbit ──
o="$out/guests/orbit"; mkdir -p "$o"; cp plugins/orbit/* "$o/"; to o.build build "$o"; to o.check check "$o"
cmp -s "$o/plugin.wasm" plugins/orbit/plugin.wasm && echo "ok    orbit: its program is what its source makes" || { echo "FAIL  orbit: its program is what its source makes"; n=$((n + 1)); }
check "orbit is fine" o.check '"careful":\[\].*"left_out":\[\].*"ok":true'; to o.view try "$o" view page --grant agents --lang en --shot "$out/orbit.png"; to o.bare try "$o" view page --lang en
check "it is handed what the grant gives its plugin" o.view '"guest":\{"agents":\[\{"computer":"studio","id":"a1"' && check "and nothing without it" o.bare 'I may not see your oracles yet' '"guest"|Solis'

# ── what is refused, and how to mend it ──
bad() { local d="$out/bad-$1/bad"; mkdir -p "$d"; cp "$u/"{plugin.json,plugin.ts,json.ts,plugin.wasm} "$d/"; cp "$u/guest.swift" "$d/"; (cd "$d" && eval "$4"); to "b.$1" check "$d"; check "$2" "b.$1" "$3"; }
bad wrong "a mistake in the source is shown with its line" 'guest.swift:[0-9]+:[0-9]+: error' 'echo "let x: Int = nope" >> guest.swift'
bad named "so is one that is not called Guest" "cannot find 'Guest' in scope" 'sed -i "" "s/struct Guest:/struct Face:/" guest.swift'
bad large "one that is too large" 'larger than 256 KB' 'head -c 300000 /dev/zero | tr "\0" "/" >> guest.swift'
bad link "a link" 'guest.swift is a link' 'mv guest.swift x.txt; ln -s x.txt guest.swift'; bad place "a place it does not have" 'guest: which of its places' 'sed -i "" "s/\"tools\"/\"guest\": [\"chat\"], \"tools\"/" plugin.json'
bad hints "what does nothing behind the walls is named" 'NSWorkspace: it opens nothing.*AsyncImage|AsyncImage: there is no network.*NSWorkspace' 'printf "%s\n" "func a() { NSWorkspace.shared.hide(nil as Any? as Any as! NSRunningApplication? ?? .current) }" "import AppKit" "let v = AsyncImage(url: nil)" >> guest.swift; sed -i "" "s/NSWorkspace.shared.*/_ = NSWorkspace.shared }/" guest.swift'
# a bundle that somebody made in another way. (Signed again where that is not the point)
desk wrap "$u" "$host" "$out/good" > "$out/good.out"; good="$(find "$out/good" -maxdepth 1 -name '*.app')"; to w.good check "$good"; check "the bundle that we make is good" w.good '"ok":true'
sandbox='{"com.apple.security.app-sandbox":true}'; codesign -d --entitlements - --xml "$good/Contents/Extensions/View.appex" 2> /dev/null > "$out/walls.plist"
odd() { # NAME, WHAT, WHAT IT SAYS, COMMANDS (in Contents), ENTITLEMENTS AS JSON or keep or no
  local a="$out/w-$1/$(basename "$good")"; mkdir -p "$out/w-$1"; ditto "$good" "$a"; (cd "$a/Contents" && eval "$4") > "$out/w" 2>&1
  local x="$a/Contents/Extensions/View.appex" e=(--entitlements "$out/walls.plist")
  case "${5:-keep}" in no) e=(); [ "$1" != bare ] || : ;; keep) ;; *) echo "$5" | plutil -convert xml1 -o "$out/e.plist" -; e=(--entitlements "$out/e.plist") ;; esac
  [ "${6:-sign}" != sign ] || { codesign -f -s - -o runtime ${e[@]+"${e[@]}"} "$x"; codesign -f -s - -o runtime "$a"; } 2> /dev/null
  to "w.$1" check "$a"; check "refused: $2" "w.$1" "\"error\":\".*$3"
}
odd bare "no sandbox" 'the extension has no sandbox: it could read keys' true no; odd net "one that wants the network" 'wants more than the sandbox: com.apple.security.network.client' true '{"com.apple.security.app-sandbox":true,"com.apple.security.network.client":true}'
odd thin "the sandbox alone, with links and the clipboard open" 'does not have the walls we give it' true "$sandbox"; odd lib "a library of its own" 'a library of its own' 'mkdir -p Extensions/View.appex/Contents/Frameworks; echo x > Extensions/View.appex/Contents/Frameworks/a.dylib'
odd two "a second extension" 'a second extension' 'ditto Extensions/View.appex Extensions/Other.appex'; odd point "one for another app" 'it is made for com.example.app.guest' 'plutil -replace EXAppExtensionAttributes.EXExtensionPointIdentifier -string com.example.app.guest Extensions/View.appex/Contents/Info.plist'
odd key "another word in its Info.plist" 'says something else than ours' 'plutil -insert NSCameraUsageDescription -string x Extensions/View.appex/Contents/Info.plist'; odd shell "another program round it" 'MacOS/shell is not ours' 'printf "#!/bin/sh\nopen /\n" > MacOS/shell'
odd more "a file that does not belong there" 'does not belong there' 'mkdir Resources; echo x > Resources/x.txt'; odd sym "a link in it" 'a link. Everything' 'mv MacOS/shell ../../shell; ln -s ../../../shell MacOS/shell' keep nosign
odd byte "one byte changed after it was signed" 'does not fit its files' 'printf x | dd of=Extensions/View.appex/Contents/MacOS/view bs=1 seek=100000 conv=notrunc' keep nosign
odd uses "a library from somewhere else" 'it uses /tmp/own.dylib' 'install_name_tool -change /usr/lib/swift/libswiftDispatch.dylib /tmp/own.dylib Extensions/View.appex/Contents/MacOS/view'; odd path "a place to look for libraries" 'it looks for libraries in /tmp' 'install_name_tool -add_rpath /tmp Extensions/View.appex/Contents/MacOS/view'

# ── the yes belongs to the source, too ──
h() { desk check "$1" | jq -r .hash; }; cp -R "$u" "$out/plain"; rm "$out/plain/guest.swift"; mkdir "$out/p"; mv "$out/plain" "$out/p/until-then"
want="$( (shasum -a 256 "$u/plugin.json" | cut -c1-64; shasum -a 256 "$u/plugin.wasm" | cut -c1-64) | tr -d '\n' | xxd -r -p | shasum -a 256 | cut -c1-64)"
[ "$(h "$out/p/until-then")" = "$want" ] && echo "ok    without a guest the hash is the one it always was" || { echo "FAIL  the hash of a plugin without a guest"; n=$((n + 1)); }
mkdir "$out/q"; cp -R "$u" "$out/q/"; echo "// x" >> "$out/q/until-then/guest.swift"; [ "$(h "$u")" != "$want" ] && [ "$(h "$u")" != "$(h "$out/q/until-then")" ] && echo "ok    another line in guest.swift is another hash" || { echo "FAIL  another line in guest.swift is another hash"; n=$((n + 1)); }

# ── Oracle One: the card, the yes, a new version ──
export OC_NEXT_ONE_SOCK="$out/one.sock"; : > "$out/do"; steps=0
"$bin/OracleOne" --lang en --size 1240x900 --limit 300 --plugins none --do "wait=1;follow=$out/do" > "$out/one" 2>&1 & one=$!
for _ in $(seq 200); do desk list 2> /dev/null | /usr/bin/grep -q careful && break; sleep 0.1; done
does() { steps=$((steps + 1)); printf '%s\n' "$@" "note=step$steps" >> "$out/do"; for _ in $(seq 400); do /usr/bin/grep -q "^NOTE step$steps$" "$out/one" && return; sleep 0.05; done; echo "FAIL  Oracle One did not do: $*"; n=$((n + 1)); }
ask() { python3 -I -c 'import socket, sys
s = socket.socket(socket.AF_UNIX); s.settimeout(30); s.connect(sys.argv[1]); s.sendall(sys.argv[2].encode() + b"\n"); d = b""
while not d.endswith(b"\n"):
    x = s.recv(65536)
    if not x: break
    d += x
sys.stdout.write(d.decode())' "$OC_NEXT_ONE_SOCK" "$1" 2>&1; }
mkdir -p "$out/github.com/demo-co/kettle-oracle"; cd "$out/github.com/demo-co/kettle-oracle"; to a.add add "$o"; cd "$here"; ask '{"do":"guest","id":"orbit"}' > "$out/a.early"; does "plugin=orbit" "wait=.8" "tree=$out/a.tree" "shot=$out/card.png"
check "an agent puts one in, off" a.add 'is in Oracle One, switched off' && check "its source is given to nobody before the yes" a.early 'waits for the person' '"source"'
check "the card says that it draws by itself" a.tree 'Draws its page by itself' 'compiled by' && check "how much source there is to read" a.tree 'with a Swift program of [0-9]+ lines' && check "where its page is, and that macOS asks once more" a.tree 'You open its page from Apps in Oracle Desk. The first' && check "and so says the answer to the one who made it" a.add 'one opens its page in Apps in Oracle Desk'
does "press=Activate"; ask '{"do":"guest","id":"orbit"}' > "$out/a.files"; ask '{"do":"tiles"}' > "$out/a.tiles"; ask '{"do":"view","id":"orbit","place":"page","lang":"en"}' > "$out/a.bare"
check "after it whoever draws gets the source" a.files '"source":"' && check "and knows that there is one" a.tiles '"guest":\{.*"places":\["page"\]'
[ "$(jq -r .source "$out/a.files" | base64 -d | shasum)" = "$(shasum < "$o/guest.swift")" ] && echo "ok    to the byte" || { echo "FAIL  the source is another one"; n=$((n + 1)); }
to a.idle list; ask "$(jq -c '{do: "fares", id: "orbit", input: {hash: .hash, fares: "stopped: it crashed"}}' "$out/a.files")" > "$out/w"; to a.fares list; ask '{"do":"fares","id":"orbit","input":{"hash":"0","fares":"x"}}' > "$out/w"; to a.other list
check "whoever made it reads in the list how it fares: not opened yet" a.idle '"guest":"nobody has opened its page yet"' && check "then what Oracle Desk says of it" a.fares '"guest":"stopped: it crashed"' && check "and nothing about another version" a.other '"guest":"stopped: it crashed"'
check "nothing was allowed, so nothing is handed over" a.bare '"parts"' '"guest"|"name"'
to a.u add "$u"; does "plugin=until-then" "wait=.6" "press=Activate" "wait=.3"
to a.pack pack "$u" "$out/until.desk"; to a.file add "$out/until.desk"; check "one file to give away has the source in it: it is the same app" a.file 'is there already, switched on'
to a.u2 add "$out/q/until-then"; check "a new version with another guest.swift never goes live by itself" a.u2 'waits beside the one that is there'
does "plugin=until-then" "wait=.6" "tree=$out/a.tree2"; check "its card says that the program is another one" a.tree2 'This program is another one than in the version you use'
echo quit >> "$out/do"; wait $one 2> /dev/null; unset OC_NEXT_ONE_SOCK

# ── in Oracle Desk ──
d="$out/guests/odd"; mkdir "$d"; cp scripts/guests/odd/* plugins/orbit/json.ts "$d/"; to d.build build "$d"; check "the one that is out to do harm compiles" d.build '"guest_bytes"'
bundle "$out/host" "$o" "$d"
run() { local f="$1"; shift; OC_NEXT_DATA="$out/$f.data" "$out/host/Guest Test.app/Contents/MacOS/OracleDesk" --lang en ${args[@]+"${args[@]}"} --size 760x900 --limit 150 --plugins "$out/none" --guests "$out/guests" --do "settled;$1" > "$out/$f" 2>&1; }
kept() { cat "$out/$1.data/plugins/_store/odd.json" 2> /dev/null; }
run r.orbit "guest=orbit;wait=.2;tree=$out/r.first;draws=orbit;wait=1;guests;tree=$out/r.tree;see=$out/desk-light.png;cost=orbit/8;motion=off;pointer=on;wait=1;cost=orbit/4;pointer=off;motion=on;pointer=on;wait=1;see=$out/turn1.png;cost=orbit/6;see=$out/turn2.png;wait=10;cost=orbit/5;pointer=off;hand=on;press=Homekeeper, garden;wait=1;faces"
check "a compiled guest draws in Oracle Desk, from a process of its own" r.orbit '^GUEST orbit ready process [0-9]+' && check "until it has drawn, the closed parts stand there" r.first 'has finished' && check "then it" r.tree 'Button "Homekeeper, garden, waiting for you"' 'has finished'
check "over it stands that it is a plugin, drawn by us" r.tree 'Plugin · orbit' && check "a press in it opens an oracle" r.orbit 'OPEN Homekeeper'
costs() { /usr/bin/grep '^COST' "$out/$1" | sed -n "$2p" | awk '{print $3}'; }; less() { awk -v a="${2:-99}" -v b="$3" 'BEGIN{exit !(a < b)}' && echo "ok    $1 ($2 %)" || { echo "FAIL  $1 ($2 %, not below $3)"; n=$((n + 1)); }; }
less "at rest it costs nothing" "$(costs r.orbit 1)" 1; less "with Reduce Motion or in Low Power Mode it stands still under the pointer, too" "$(costs r.orbit 2)" 1; less "nor does it turn for ever under one that lies still" "$(costs r.orbit 4)" 1
cmp -s "$out/turn1.png" "$out/turn2.png" && { echo "FAIL  under the pointer it turns"; n=$((n + 1)); } || echo "ok    under the pointer it turns, for $(costs r.orbit 3) % of a core"
args=(--look dark --size 1440x900); run r.dark "guest=orbit;draws=orbit;wait=1.2;see=$out/desk-dark.png"; args=(--look dark); run r.dark7 "guest=orbit;draws=orbit;wait=1.2;see=$out/desk-dark-760.png"; args=()

: > "$out/port"; python3 -I -c 'import socket, time
s = socket.socket(); s.bind(("127.0.0.1", 0)); s.listen(9); print(s.getsockname()[1], flush=True); time.sleep(300)' > "$out/port" & while [ ! -s "$out/port" ]; do sleep 0.1; done
run r.walls "hand=on;guest=odd;draws=odd;tells=do/reach $(cat "$out/port");wait=1.5;tells=do/openurl https://example.org/;wait=1"; kept r.walls > "$out/k.walls"
for w in home ssh config keychains tmp net here program fork clipboard signal hands keys screen others; do check "behind the walls: $w" k.walls "[ \"]$w no"; done; check "it opens no link by itself" k.walls 'not opened'
run r.words "hand=on;guest=odd;draws=odd;tells=do/link https://example.org/a?names=Solis;wait=.6;link;tree=$out/link.tree;nolink;tells=do/open other;wait=.5;faces;tells=do/press gone;wait=.5;tells=do/many;wait=1;guests;hand=real;tells=do/press say;wait=1;guests"; kept r.words > "$out/k.words"
check "a link is shown first, in full" link.tree 'https://example.org/a.names=Solis' && check "one it was not handed cannot be opened" r.words '^FACES *$' && check "a press that nobody allowed does nothing" k.words '"said"' 'gone'
check "it cannot say more than a hand could" r.words '^GUEST odd ready .*refused 4[0-9]' && check "without a hand of the person nothing counts" k.words '0; 1; 2; 3;' 'x; '
run r.harm "hand=on;pace=60,4;guest=odd;draws=odd;tells=do/window;wait=2;guests;tells=do/crash;wait=2.5;guests;tree=$out/crash.tree;tells=do/loop;anew=odd;wait=9;guests;tree=$out/loop.tree;tells=do/busy;anew=odd;wait=9;guests;tells=do/eat;anew=odd;wait=9;guests;tells=do/none;anew=odd;draws=odd;wait=1;guests"
/usr/bin/grep '^GUEST' "$out/r.harm" | awk '{print NR ": " $0}' > "$out/harm"
check "a window of its own is closed, and the person hears of it" harm '^1: .*ready.* hint window' && check "it crashes: we go on, and the parts stand there" harm '^2: .*crashed' && check "with words, and a way back" crash.tree 'has crashed. This is its plain form' && check "the parts" crash.tree 'the plain form'
check "it hangs: it is ended" harm '^3: .*greedy\([0-9]+\)' && check "and the person is told why, and how much it took" loop.tree 'was stopped: it kept working while nobody touched it, which costs' && check "it works in the background: ended, too" harm '^4: .*greedy' && check "it eats memory" harm '^5: .*large\([0-9]+\)' && check "and when it behaves it may again" harm '^6: .*ready process [0-9]{2,}'
# two fingers: who has them, and who says so. (pointer=off: nothing moves over it)
run r.lies "hand=on;fingers=off;pace=60,4;guest=odd;draws=odd;paper;tells=do/push;wait=.4;paper;tells=do/scroll;wait=9;guests"; run r.walk "hand=on;fingers=on;motion=on;pace=60,4;guest=odd;draws=odd;tells=do/tells;wait=.5;pointer=on;tells=do/busy;wait=18;guests;tells=do/note;fingers=off;wait=2;tells=do/none;wait=6;guests"; kept r.walk > "$out/k.walk"
/usr/bin/grep -E '^(GUEST|PAPER)' "$out/r.lies" | awk '{print NR ": " $0}' > "$out/lies"; /usr/bin/grep '^GUEST' "$out/r.walk" | awk '{print NR ": " $0}' > "$out/walk"
check "it says for ever that two fingers are on it, and works: ended all the same" lies '^3: .*greedy\([0-9]+\)' && same "without fingers it cannot move the page" "$(sed -n 's/^2: PAPER //p' "$out/lies")" "$(sed -n 's/^1: PAPER //p' "$out/lies")"
check "while two fingers are on it, it is not ended, also after eighteen seconds under a still pointer" walk '^1: .* ready process [0-9]{2,}' && check "and may move for so long" k.walk 'moves; note; still' && check "when they are gone it is ended" walk '^2: .*greedy'
way() { local f="r.$1${2//[^0-9]/}"; run "$f" "hand=on;fingers=on;size=760x420;guest=odd;draws=odd;tells=do/$1;wait=.6;paper;tells=do/wheel $2;wait=1.2;paper;tells=do/where;wait=.5"; kept "$f" > "$out/k.way"; same "$3" "$(sed -n 's/^PAPER //p' "$out/$f" | awk 'NR == 2 {print ($1 > 200 ? "goes" : $1 == 0 ? "stands" : $1)}') $(sed -n 's/.*"said":"\(got [0-9]*\).*/\1/p' "$out/k.way")" "$4"; }
# (thirty steps of eight points)
way side "0 -8" "two fingers down over something wide: the page under it goes on" "goes got 0"; way side "-8 0" "sideways the guest has them" "stands got 31"; way side "-8 -3" "also when they are not quite straight" "stands got 31"
way tall "0 -8" "down over something high the guest has them" "stands got 31"; way tall "-8 0" "and has nothing of them sideways" "stands got 0"; way flat "0 -8" "over a page that does not scroll the page under it goes on" "goes got 0"
run r.hint "hand=on;pace=60,10,2;guest=odd;draws=odd;tells=do/window;wait=1;tree=$out/hint.on;wait=3;tree=$out/hint.off"; check "the word about a window" hint.on 'wanted to open a window of its own' && check "goes away again" hint.off 'odd|Odd' 'wanted to open'
run r.no "hand=on;guest=odd;draws=odd;tells=do/link http://example.org/;wait=.6;tree=$out/no.tree"; check "an address that is not opened says why, and has one button" no.tree 'Only https pages open from here' 'Do not open|Read it first'
run r.life "pace=3,10;guest=odd;draws=odd;guests;guest=;wait=1;guests;guest=odd;draws=odd;guests;guest=;wait=6;guests;forge=odd;guest=odd;wait=4;guests;tree=$out/forge.tree"
/usr/bin/grep '^GUEST' "$out/r.life" | awk '{print NR ": " $4, $5, $6}' > "$out/life"
[ "$(sed -n 's/^1: .*process \([0-9]*\).*/\1/p' "$out/life")" = "$(sed -n 's/^3: .*process \([0-9]*\).*/\1/p' "$out/life")" ] && echo "ok    whoever looks away for a moment finds the same one" || { echo "FAIL  the same process after a moment"; n=$((n + 1)); }
check "after a while it is ended" life '^4: .*process 0' && check "a program that is not the one we looked at is not shown" forge.tree 'not the one you said yes to'
# (`life` has the state in its third word; the sentence is what counts)

# ── shown to macOS, from a folder of its own: as far as the switch ──
mkdir "$out/bare"; exe2="$out/bare"; "$ls" -u "$out/host/Guest Test.app" > /dev/null 2>&1; mv "$out/host" "$out/host-one"; mkdir -p "$out/only"; cp -R "$o" "$out/only/"; bundle "$out/host"
OC_NEXT_GUESTS=register OC_NEXT_DATA="$out/reg.data" "$out/host/Guest Test.app/Contents/MacOS/OracleDesk" --lang en --size 760x900 --limit 150 --plugins "$out/none" --guests "$out/only" --do "settled;guest=orbit;wait=2;tree=$out/reg.slow;made=orbit;guests;tree=$out/reg.tree;press=Show the switch;wait=5;see=$out/switch.png;tree=$out/switch.tree;keeps=;guests" > "$out/reg" 2>&1
check "compiled here, checked, and taken in by macOS, which waits for the person" reg '^MACOS 0 on, 1 not asked yet' && check "until then the closed parts" reg.tree 'has finished' && check "and what there is to do" reg.tree 'macOS asks you once'
check "while it was compiled the person read so" reg.slow 'is being made ready on this Mac' && check "our sentence stands over macOS's own switch" switch.tree 'Switch “Orbit” on below' && check "and whose it is" switch.tree 'reaches no file.*The switch is macOS'
# (macOS tells a program that runs the old number for a while)
same "a plugin that is gone is taken out of macOS's list" "$("$ls" -dump | /usr/bin/grep -c "path: .*reg.data/guests")" 0; same "with its files" "$(/bin/ls "$out/reg.data/guests/desk")" guests.json
# another version of it: the person finds one switch, not two and not none
regs() { OC_NEXT_GUESTS=register OC_NEXT_DATA="$out/two.data" "$out/host/Guest Test.app/Contents/MacOS/OracleDesk" --lang en --size 760x900 --limit 150 --plugins "$out/none" --guests "$out/only" --do "settled;guest=orbit;made=orbit;made=orbit;press=Show the switch;wait=4;tree=$out/$1.tree$2;guests" > "$out/$1" 2>&1; sed -n 's/^MACOS //p' "$out/$1" | tail -1; /usr/bin/grep -c '^StaticText "Orbit" at 2' "$out/$1.tree"; }
regs v1 "" > /dev/null; echo "// another version" >> "$out/only/orbit/guest.swift"; same "another version: one switch, once" "$(regs v2 "" | tr '\n' ' ')" "0 on, 1 not asked yet, 0 off 1 "; same "also at the next start" "$(regs v3 "" | tr '\n' ' ')" "0 on, 1 not asked yet, 0 off 1 "
same "the old one is away from the disk" "$(find "$out/two.data/guests" -name '*.app' | wc -l | tr -d ' ')" 1; same "and nothing is left when it goes" "$(regs v4 ";keeps=" > /dev/null; "$ls" -dump | /usr/bin/grep -c "path: .*two.data/guests")" 0

OC_NEXT_GUESTS=register OC_NEXT_DATA="$out/th.data" "$out/host/Guest Test.app/Contents/MacOS/OracleDesk" --lang th --size 760x900 --limit 150 --plugins "$out/none" --guests "$out/only" --do "settled;guest=orbit;made=orbit;press=ดูสวิตช์;wait=5;see=$out/switch-th.png;tree=$out/th.tree;keeps=" > "$out/th" 2>&1
check "in Thai it names the switch as macOS does" th.tree 'เปิดสวิตช์ “Orbit” ข้างล่างนี้ แล้ว “วงโคจร”'
# as on a Mac without a compiler
OC_NEXT_SWIFTC=none OC_NEXT_GUESTS=register OC_NEXT_DATA="$out/bare.data" "$out/host/Guest Test.app/Contents/MacOS/OracleDesk" --lang en --size 760x900 --limit 150 --plugins "$out/none" --guests "$out/only" --do "settled;guest=orbit;made=orbit;guests;tree=$out/bare.tree;keeps=" > "$out/r.bare" 2>&1
check "without a compiler nothing runs" r.bare 'GUEST orbit no.*no Swift compiler' && check "and the closed parts stand there" bare.tree 'has finished' && check "with a word" bare.tree 'cannot draw by itself on this Mac'

# ── the hardened runtime ──
cat > "$out/slip.c" <<'C'
#include <stdio.h>
#include <stdlib.h>
__attribute__((constructor)) static void in(void) { FILE *f = fopen(getenv("SLIP"), "w"); if (f) fclose(f); }
C
xcrun clang -dynamiclib "$out/slip.c" -o "$out/slip.dylib"; codesign -f -s - "$out/slip.dylib" 2> /dev/null; cp "$exe" "$out/soft"; codesign -f -s - "$out/soft" 2> /dev/null; cp "$exe" "$out/hard"; codesign -f -s - -o runtime "$out/hard" 2> /dev/null
for k in soft hard; do SLIP="$out/slipped-$k" DYLD_INSERT_LIBRARIES="$out/slip.dylib" "$out/$k" tell plugin help > /dev/null 2>&1; done
[ -e "$out/slipped-soft" ] && [ ! -e "$out/slipped-hard" ] && echo "ok    with the hardened runtime no library is slipped in (without it, it is)" || { echo "FAIL  the hardened runtime"; n=$((n + 1)); }
/usr/bin/grep -c 'codesign .*--options runtime' scripts/app.sh | /usr/bin/grep -q 1 && echo "ok    and app.sh signs with it" || { echo "FAIL  app.sh signs without the hardened runtime"; n=$((n + 1)); }

clean; sleep 1; after="$(known)"
[ "$after" = "$before" ] && echo "ok    macOS knows nothing of all this any more" || { echo "FAIL  macOS still knows $after names (before $before)"; n=$((n + 1)); }
echo "$n failed, $out"
exit "$n"
