#!/bin/bash
# A mission file that changes while the app is open: what the app sees itself has a time, and a mission that is through is kept as a page. APP FOLDER
E="$1"; o="$2"; d=$o/data; mkdir -p $d/missions; f=$d/missions/solis-oracle.json; z=$(date +%z | sed 's/..$/:&/')
t() { date -v"$1" +%Y-%m-%dT%H:%M:%S$z; }
m() { cat > $f.new <<J
{"title":"$1","milestones":[{"title":"Read the sun","state":"done","began":"$(t -3H)","ended":"$(t -2H)","proof":[{"title":"commit 11aa22b","link":"https://github.com/demo-co/solis-oracle/commit/11aa22b","at":"$(t -2H)"}]},{"title":"$2","state":"$3","began":"$(t -50M)","ended":"$([ $3 = done ] && t -30M)","due":"$(t -5M)","steps":[{"title":"Hold it against the clouds","state":"$3","began":"$(t -10M)"},{"title":"Send the numbers","state":"next","due":"$(t +2H)"}]}]}
J
mv $f.new $f; }
m "Run the house on the sun" "Forecast the sun" now
OC_NEXT_DATA=$d "$E" --lang ${lang:-en} --size 1000x1250 --limit 60 --clerk /usr/bin/false --do "watch=Solis;wait=.5;mission;appears=Run the house on the sun;note=one;press=By time;appears=the app saw it;tree=$o/s2.tree;note=two;appears=Watch the machine;press=Plan;appears=In the chat at that time;tree=$o/s3.tree;press=The one before;appears=Mission 1 of 2;tree=$o/s4.tree;press=The next one;wait=.4;press=Start a new one;wait=2.5;field;sent" > $o/log 2>&1 & p=$!
# (a little longer than the 60 seconds the app may take: one that ended without a word is not waited for)
for _ in $(seq 650); do /usr/bin/grep -q 'NOTE one' $o/log && break; sleep .1; done; m "Run the house on the sun" "Forecast the sun" "done"
for _ in $(seq 650); do /usr/bin/grep -q 'NOTE two' $o/log && break; sleep .1; done; m "Wash when the sun is out" "Watch the machine" now
wait $p
