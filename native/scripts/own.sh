#!/bin/bash
# An address in the list of machines that is this very account is not asked by ssh: all its sessions are seen anyway. Made-up addresses, then the real localhost. A few seconds, nothing is opened:   scripts/own.sh
# EXE= another binary
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${ONE:-${EXE:-.build/debug/OracleOne}}"; out="$(mktemp -d)"; n=0; bad=0
OC_NEXT_DATA="$out/data" perl -e 'alarm 40; exec @ARGV' "$exe" --lang en --size 900x700 --limit 20 --do "wait=.3;owndoor=ME@localhost,somebodyelse@localhost,ME@127.0.0.1;sideof=1;wait=.1" > "$out/said" 2>&1
check() { n=$((n + 1)); if grep -qxF -- "$2" "$out/said"; then echo "ok   $1"; else echo "NOT  $1"; grep -E '^(DOOR|REAL|SIDE)' "$out/said"; bad=$((bad + 1)); fi; }
check "this account itself" "DOOR  = own"
check "the same user at localhost is this account" "DOOR kim@localhost = own"
check "and at the name this computer has in the network" "DOOR kim@studio.example = own"
check "another user on this computer is somebody else" "DOOR ada@localhost = other"
check "the same user on another computer, too" "DOOR kim@attic.example = other"
check "a port leads to a box, not to this account" "DOOR kim@studio.example:2230 = other"
check "a name without a user may lead anywhere" "DOOR studio.example = other"
check "a name that leads nowhere just now is not decided" "DOOR kim@nowhere.example = unknown"
check "really: this user at localhost" "REAL ME@localhost = own"
check "really: by its number" "REAL ME@127.0.0.1 = own"
check "really: another user at localhost" "REAL somebodyelse@localhost = other"
check "the order and the names at the side of herdr: this account, whichever address stands there" "SIDE  = 0 river “river songs”, 2 den “the den”"
check "  another computer" "SIDE kim@attic.example = 1 garden “attic”"
check "  one that is not in the list" "SIDE ada@barn.example = "
check "  and nothing at all where the list is empty: then it is as it was" "SIDE empty = none"
echo "$n checks, $bad failed"; [ "$bad" = 0 ]
