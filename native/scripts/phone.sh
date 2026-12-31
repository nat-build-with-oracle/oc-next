#!/bin/bash
# Proves that Oracle Desk can be used with a finger on a phone of 375 x 667 (issue #76): whole names, controls of 44 points, nothing under something else, and what one writes in sight.
#   scripts/ios.sh build desk && scripts/phone.sh "iPhone SE (3rd generation)"      about three minutes; ends with the number of failures. PICTURES=FOLDER keeps the pictures
# (such a device is made with: xcrun simctl create NAME com.apple.CoreSimulator.SimDeviceType.iPhone-SE-3rd-generation RUNTIME)
set -uo pipefail
cd "$(dirname "$0")/.."
device="${1:?which simulator}"; out="${PICTURES:-$(mktemp -d)}"; mkdir -p "$out"; n=0
check() { if grep -Eq -- "$3" "$out/$2" && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }
go() { scripts/ios.sh tap desk "$device" "$2" --size "${5:-large}" --lang "${3:-en}" --do "${4:-level=teams;talks=Petkeeper/9;talks=Solis/7;talks=River/5;talks=Mosaic/3}" > "$out/$1" 2>&1; }
# opened and closed again, and after each one the page is there: leave LANGUAGE SEARCH CLOSE NEW CANCEL SETTINGS DONE IDEA
leave() { go "leave-$1" "wait=3;tap=$2;wait=1;on=$3;tap=$3;wait=1;on=$6;tap=$4;wait=1.5;on=$5;tap=$5;wait=1;on=$6;tap=$6;wait=1.5;on=$7;tap=$7;wait=1;on=$6;tap=$8;wait=1.5;on=$3;tap=$3;wait=1;on=$6" "$1"; }
left() { [ "$(grep -c "^ON $2: works (" "$out/leave-$1")" = 4 ] && ! grep -Eq "covered|COVERED|NOT FOUND|not there" "$out/leave-$1"; }
words="A longer message that needs more than one line, to see what is left of the chat above it"
go page "wait=4;see=$out/page.png;on=Find an oracle;on=New session;on=Settings;drag=187,420,187,120;drag=187,420,187,60;wait=1;see=$out/down.png;on=Petkeeper, studio, working, Dock;drag=187,300,187,400;wait=1;on=Petkeeper, studio, working, Dock;small"
go card "wait=3;tap=Homekeeper, garden;wait=1.5;see=$out/card.png;on=More;on=Close;on=Screen;tap=Mission;wait=1;has=has not written down a mission;tap=Make it small;wait=1;see=$out/dock.png;tap=put away, Dock;wait=1.5;has=Looking at Homekeeper;small;tap=Close;wait=1;has=Looking at Homekeeper"
go keys "wait=3;tap=Solis, attic;wait=1.5;tap=@180,621;wait=1.5;type=$words;wait=1;see=$out/keys.png;on=Send;on=composer;tap=Put the keyboard away;wait=1;on=More"
leave en "Find an oracle" Close "New session" Cancel Settings Done "Write an idea down"
leave th "หา oracle" "ปิด" "เปิด session" "ยกเลิก" "ตั้งค่า" "เสร็จ" "จดไอเดีย"
go keys-th "wait=3;tap=Solis, attic;wait=1.5;tap=@180,621;wait=1.5;type=ข้อความยาวกว่าหนึ่งบรรทัด เพื่อดูว่าเหลือที่ให้แชทข้างบนอีกเท่าไร;wait=1;see=$out/keys-th.png;on=ส่ง;tap=เก็บคีย์บอร์ด;wait=1;on=เพิ่มเติม;tap=ปิด;wait=1;has=กำลังดู Solis" th
# (the small face is 36 points wide. Pressed 3 points beside its ring it opens all the same)
go edge "wait=3;tap=@84,258;wait=1.2;has=Projects;tap=@187,640;wait=1;drag=187,420,187,120;drag=187,420,187,60;drag=187,420,187,290;wait=1.5;on=Mosaic, working;edge=Mosaic, working;wait=1.5;has=Looking at Mosaic"
go switch "wait=3;tap=@300,559;wait=.6;has=it is a task at once" en "level=tasks;board=off"
# the largest text there is: a card with a question and with words in its field, its empty mission, and the page of tasks, which was wider than the screen
go large "wait=3;tap=Homekeeper;wait=1.5;see=$out/large.png;on=ปิด;tap=composer;wait=1;type=ข้อความยาวกว่าหนึ่งบรรทัด เพื่อดูว่าเหลือที่ให้แชทข้างบนอีกเท่าไร;wait=1;on=ส่ง;tap=เก็บคีย์บอร์ด;wait=1;tap=ภารกิจ;wait=1;see=$out/large-mission.png;on=ปิด;tap=ปิด;wait=1;has=กำลังดู Homekeeper" th "" accessibility-extra-extra-extra-large
go large-tasks "wait=3;see=$out/large-tasks.png;on=แอป" th "level=tasks;board=off" accessibility-extra-extra-extra-large
check "search and a new session stand in the bar, uncovered" page '^TAPS|^ON New session: works \(' '^ON (Find an oracle|New session|Settings): .*(covered|not there)'
check "the Dock is there when one scrolls up again" page '^ON Petkeeper, studio, working, Dock: works \('
check "a card has its buttons, uncovered" card '^ON Close: works \(' '^ON (More|Close|Screen): .*(covered|not there)'
check "a tab is pressed by its word" card '^HAS has not written down a mission: yes'
check "whoever is put away stands in the Dock, and comes back from there" card '^HAS Looking at Homekeeper: yes'
check "and the card can be closed" card '^HAS Looking at Homekeeper: no'
check "no control of a card is smaller than 44 points" card '^SMALL ' '^SMALL [0-9]+x.* (Close|More|Make it small|Chat|Mission|Canvas|Screen|Send|Attach.*)$'
check "three lines stand in the field, and Send with them" keys '^ON Send: works \(' '^ON Send: .*covered'
check "the keyboard is put away, and the head comes back" keys '^ON More: works \('
check "in Thai three lines stand in the field, and the card can be left" keys-th '^HAS กำลังดู Solis: no' 'covered|COVERED|NOT FOUND|not there'
check "a small face in a team is taken beside its ring, too" edge '^HAS Looking at Mosaic: yes'
check "Teams opens its menu 3 points over its edge" edge '^HAS Projects: yes'
check "Ask for it is 44 points high" card '^SMALL ' '^SMALL .*Ask for it'
check "the whole line of the switch turns it" switch '^HAS it is a task at once: yes'
check "with the largest text a card can be written in, and closed from its empty mission" large '^HAS กำลังดู Homekeeper: no' 'covered|COVERED|NOT FOUND|not there'
check "and the page of tasks is not wider than the screen" large-tasks '^ON แอป: works \(' 'covered|not there'
if left en Settings; then echo "ok    search, new session, settings and idea can be left"; else echo "FAIL  search, new session, settings and idea can be left"; n=$((n + 1)); fi
if left th "ตั้งค่า"; then echo "ok    and in Thai"; else echo "FAIL  and in Thai"; n=$((n + 1)); fi
cat "$out/page" "$out/card" | grep '^SMALL' | sort -u | sed 's/^/      /'
echo "$n failed, $out"
exit "$n"
