#!/bin/bash
# The small animal that lives on a soft one (adapters/godot/soft_perch.gd, blockout/blockout_perch.gd): the porcelain crab on the clownfish family's anemone: its seat by itself with two planted faults that must FAIL (about a minute),
# then over a calm and a rushing visit to the calm garden (eight minutes). Usage: GODOT=... tests/run_perch.sh [quick]      quick = without the visits
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; rc=0; mkdir -p "$OUT"
T="$G --headless --path . --script res://tests/test_soft_perch.gd"
$T > "$OUT/perch.txt" 2>&1 || rc=1; grep -E "FAIL|failed|(SCRIPT|SHADER) ERROR" "$OUT/perch.txt"
$T -- --fault low > /dev/null 2>&1 & A=$!
$T -- --fault still > /dev/null 2>&1 & B=$!
wait $A && { echo "PERCH TOO LOW PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Perch too low planted fault caught"
wait $B && { echo "PERCH HELD STILL PLANTED FAULT NOT CAUGHT"; rc=1; } || echo "Perch held still planted fault caught"
[ "${1:-}" = quick ] && exit $rc
# one after the other: two whole gardens at once want more than 16 GB
for w in calm rushed; do "$G" --headless --fixed-fps 10 --path . --script res://tests/test_perch_garden.gd -- --who $w --out "$OUT/perch_$w.json" > "$OUT/perch_$w.txt" 2>&1 || rc=1; done
for w in calm rushed; do [ "$(grep -c "^PASS  PG" "$OUT/perch_$w.txt")" = 4 ] || { echo "PERCH IN THE GARDEN, $w: not all four passed"; rc=1; }; grep -hE "PG[1-4]|SCRIPT ERROR" "$OUT/perch_$w.txt" | sed "s/^/$w /"; done
exit $rc
