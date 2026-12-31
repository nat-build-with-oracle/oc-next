#!/bin/bash
# diary.sh: a report of MetricKit, in the words Apple's own look like, is read (OracleKit/Diary.swift). That iPadOS brings one only a real device can show. EXE=…/OracleDesk scripts/diary.sh
set -u; cd "$(dirname "$0")/.."; exe="${EXE:-$PWD/.build-release/release/OracleDesk}"; o="$(mktemp -d)"; bad=0
check() { if /usr/bin/grep -qE -- "$2" "$o/out"; then echo "ok    $1"; else echo "FAIL  $1"; bad=$((bad + 1)); fi; }
cat > "$o/a.json" <<'J'
{"timeStampBegin":"2026-12-30 17:00:00","timeStampEnd":"2026-12-31 17:00:00",
"crashDiagnostics":[{"version":"1.0.0","callStackTree":{"callStacks":[{"threadAttributed":true,"callStackRootFrames":[{"binaryUUID":"70B89F27-1634-3580-A695-57CDB41D7743","offsetIntoBinaryTextSegment":165304,"binaryName":"OracleDesk","address":7170766264}]}]},"diagnosticMetaData":{"appBuildVersion":"1348","appVersion":"26.12.31","exceptionType":1,"signal":11,"terminationReason":"Namespace SIGNAL, Code 0xb","osVersion":"iPhone OS 26.7","deviceType":"iPad13,8"}}],
"hangDiagnostics":[{"version":"1.0.0","diagnosticMetaData":{"hangDuration":"3 sec","appBuildVersion":"1348"}}],
"cpuExceptionDiagnostics":[{"diagnosticMetaData":{"totalCPUTime":"20 sec","totalSampledTime":"25 sec","appBuildVersion":"1348"}}]}
J
cat > "$o/b.json" <<'J'
{"timeStampBegin":"2026-12-30 00:00:00","timeStampEnd":"2026-12-30 23:59:00","metaData":{"appBuildVersion":"1348"},"cpuMetrics":{"cumulativeCPUTime":"1,234 sec"},"gpuMetrics":{"cumulativeGPUTime":"20 sec"},"applicationTimeMetrics":{"cumulativeForegroundTime":"7200 sec"},"applicationExitMetrics":{"backgroundExitData":{"cumulativeMemoryPressureExitCount":2}}}
J
echo 'no json' > "$o/c.json"
OC_NEXT_DATA="$o/data" "$exe" --lang en --size 700x500 --limit 30 --do "settled;diary=$o/a.json;diary=$o/b.json;diary=$o/c.json" > "$o/out" 2>&1
check "a crash is read, with its version and why" '^DIARY crash 1348 SIGSEGV · Namespace SIGNAL'; check "a hang, and how long" '^DIARY hang 1348 3 sec'; check "too much of the processor" '^DIARY cpu 1348 20 sec / 25 sec'
check "a day in numbers" '^DAY cpu 1234 gpu 20 open 7200 killed 2$'
[ "$(/usr/bin/grep -c '^DIARY crash' "$o/out")" = 3 ] && echo "ok    what is no report changes nothing" || { echo "FAIL  what is no report ($o/out)"; bad=$((bad + 1)); }
[ $bad = 0 ] && echo "all of it" || echo "$bad failed, $o/out"; exit $bad
