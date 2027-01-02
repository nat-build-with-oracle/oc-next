#!/bin/bash
export PATH=/opt/homebrew/bin:$PATH; cd ~/oc-swipe
[ -n "${NOBUILD:-}" ] || scripts/ios.sh build desk > build.txt 2>&1 || { grep error: build.txt | head -5; echo DONE; exit 1; }
t() { scripts/ios.sh tap desk oc-next-pad "wait=3;$2;wait=1;tree=/tmp/rf-$1.tree;see=/tmp/rf-$1.png" --demo --lang en --do "settled;room=evening;wait=70" > /tmp/rf-$1.log 2>&1; echo "$1 $(grep -oE 'NOT FOUND.*' /tmp/rf-$1.log | head -1)"; }
export SIMCTL_CHILD_OC_NEXT_ROOM=1 OC_NEXT_ROOM=1 TEST_RUNNER_OC_NEXT_ROOM=1
t rest "wait=1"
t typed "tap=Say it to the whole room;wait=1.5;type=Good night"
t held "hold=Say it to the whole room;wait=.5"
echo DONE
