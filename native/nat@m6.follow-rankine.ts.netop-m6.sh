cd ~/oc-s2c/native; mv bin/OracleDesk.new bin/OracleDesk; codesign -f -s - bin/OracleDesk 2>/dev/null; o=/tmp/top; mkdir -p $o
go(){ n=$1; shift; env OC_NEXT_ROOM=1 OC_NEXT_DATA=$o/$n.data perl -e 'alarm 50; exec @ARGV' ~/bin/oc-line bin/OracleDesk --lang en --look dark --size 1000x860 --do "settled;$1;wait=.2" > $o/$n.txt 2>&1; }
S="watch=Petkeeper;stand=small;side=right;wait=.8"
go a "$S;faces;tree=$o/a.tree"; 
xy=$(sed -nE 's/.*Petkeeper.* at ([0-9]+),([0-9]+) size ([0-9]+)x([0-9]+)$/\1 \2 \3 \4/p' $o/a.tree | tail -1 | awk '{print int($1+$3/2)","int($2+$4/2)}'); echo "face $xy"
go up "$S;pull=$xy,500,12;wait=1;standing" & go low "$S;pull=$xy,500,120;wait=1;standing;faces" & go look "$S;grab=$xy,500,12;wait=.5;shot=$o/up.png;letgo=500,12;wait=1;standing;shot=$o/full.png" & wait
t=$(sed -nE 's/^Button "Solis, .* at ([0-9]+),([0-9]+) size ([0-9]+)x([0-9]+)$/\1 \2 \3 \4/p' $o/a.tree | head -1 | awk '{print int($1+$3/2)","int($2+$4/2)}'); echo "row $t"
go list "held=$t,500,8;wait=1;standing" & go pin "held=$t,500,70;wait=1;standing;desk" & go hang "hang=$t,500,8;wait=.5;shot=$o/hang.png;letgo=500,8" & wait
for f in a up low look list pin; do echo "== $f"; grep -vE '^(SHOT|TREE)' $o/$f.txt | cut -c1-220 | tail -4; done; echo DONE
