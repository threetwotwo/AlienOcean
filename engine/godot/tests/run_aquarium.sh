#!/bin/bash
# Aquarium sandbox (S1): headless run (AQ1a-AQ1d) at 30/60/120 fps, then the planted fault (tank walls without
# collision) must FAIL AQ1b. Usage: GODOT=/path/to/godot-4.7 tests/run_aquarium.sh [ticks]     exit 0 = all green
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}
OUT=${OUT:-/tmp}
T=${1:-3600}
rc=0
for r in 30 60 120; do
  "$G" --headless --fixed-fps $r --path . --script res://tests/test_aquarium.gd -- --ticks "$T" --out "$OUT/aq_$r.json" 2>&1 | grep -E "^PASS|^FAIL|^AQ|SCRIPT ERROR" || true
  python3 -c "import json,sys; d=json.load(open('$OUT/aq_$r.json')); sys.exit(0 if all(x['ok'] for x in d['results']) else 1)" || rc=1
done
"$G" --headless --fixed-fps 60 --path . --script res://tests/test_aquarium.gd -- --ticks "$T" --fault nowall --out "$OUT/aq_fault.json" >/dev/null 2>&1
python3 -c "import json,sys; d=json.load(open('$OUT/aq_fault.json')); sys.exit(0 if not [x for x in d['results'] if x['id']=='AQ1b'][0]['ok'] else 1)" && echo "aquarium planted fault nowall caught" || { echo "AQUARIUM PLANTED FAULT NOWALL NOT CAUGHT"; rc=1; }
# the enclosed-water switch (look/water_box.gdshaderinc) needs a drawing renderer: a display, or xvfb-run in the cloud
XR=""; [ "$(uname)" = Linux ] && [ -z "${DISPLAY:-}" ] && XR="xvfb-run -a"
if [ -z "$XR" ] || command -v xvfb-run >/dev/null; then
  $XR "$G" --path . --rendering-driver vulkan --script res://tests/test_water_box.gd > "$OUT/aq_water_box.log" 2>&1 || rc=1
  grep -E "^PASS|^FAIL|^WATER_BOX|SCRIPT ERROR|SHADER ERROR" "$OUT/aq_water_box.log" || { echo "FAIL WB: no result (see $OUT/aq_water_box.log)"; rc=1; }
else echo "FAIL WB: no display and no xvfb-run"; rc=1; fi
echo "== result: $([ $rc = 0 ] && echo ALL GREEN || echo FAILURES)"
exit $rc
