#!/bin/bash
# M31 fish schools: golden port check, stress harness (S2-S10 + monkey runs), planted fault must fail.
# Usage: GODOT=/path/to/godot-4.7 tests/run_school.sh [monkey_runs] [monkey_secs]     exit 0 = all green
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}
OUT=${OUT:-/tmp}
mkdir -p "$OUT"   # the checks write their result there last; without the folder they never ended
rc=0
echo "== M31 port check (numpy school.py golden trace)"
"$G" --headless --path . --script res://tests/test_golden_school.gd 2>&1 | grep -E "PASS|FAIL" ; "$G" --headless --path . --script res://tests/test_golden_school.gd >/dev/null 2>&1 || rc=1
echo "== M36 individuals"
"$G" --headless --path . --script res://tests/test_individual.gd 2>&1 | grep -E "PASS|FAIL"; [ "${PIPESTATUS[0]}" = 0 ] || rc=1
echo "== who sees the fish (eye, mirror, soft shadows' map)"
"$G" --headless --path . --script res://tests/test_school_maps.gd 2>&1 | grep -E "PASS|FAIL"; [ "${PIPESTATUS[0]}" = 0 ] || rc=1
for f in --fault --pack; do "$G" --headless --path . --script res://tests/test_school_maps.gd -- $f >/dev/null 2>&1 && { echo "FAIL planted fault $f passed"; rc=1; }; done
echo "== what is kept or shared over the cores gives the same answer"
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_kept_work.gd 2>&1 | grep -E "PASS|FAIL"; [ "${PIPESTATUS[0]}" = 0 ] || rc=1
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_kept_work.gd -- --fault >/dev/null 2>&1 && { echo "FAIL planted fault of test_kept_work passed"; rc=1; }
echo "== every species is told by its movement alone"
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_gaits.gd -- --out "$OUT/gaits.json" 2>&1 | grep -E "PASS|FAIL"; [ "${PIPESTATUS[0]}" = 0 ] || rc=1
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_gaits.gd -- --fault --out "$OUT/gaits_fault.json" >/dev/null 2>&1 && { echo "FAIL planted fault of test_gaits passed"; rc=1; }
echo "== each fish eats its own way, and its mouth meets its food"
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_eats.gd 2>&1 | grep -E "PASS|FAIL"; [ "${PIPESTATUS[0]}" = 0 ] || rc=1
for f in same air; do "$G" --headless --fixed-fps 60 --path . --script res://tests/test_eats.gd -- --fault $f >/dev/null 2>&1 && { echo "FAIL planted fault $f of test_eats passed"; rc=1; }; done
echo "== M31 stress harness"
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_school.gd -- --monkey "${1:-4}" --monkey-secs "${2:-40}" --out "$OUT/m31.json" 2>&1 | grep -E "PASS|FAIL|M31" || true
python3 -c "import json,sys; d=json.load(open('$OUT/m31.json')); sys.exit(0 if all(x['ok'] for x in d['results']) else 1)" || rc=1
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_school.gd -- --fault --only S3 --out "$OUT/m31_fault.json" >/dev/null 2>&1
python3 -c "import json,sys; d=json.load(open('$OUT/m31_fault.json')); sys.exit(0 if not all(x['ok'] for x in d['results'] if x['id']=='S3') else 1)" && echo "M31 planted fault caught" || { echo "M31 PLANTED FAULT NOT CAUGHT"; rc=1; }
echo "== result: $([ $rc = 0 ] && echo ALL GREEN || echo FAILURES)"
exit $rc
