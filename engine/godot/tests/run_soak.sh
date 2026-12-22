#!/bin/bash
# 1.0.0 soak (MILESTONES.md: "30 min cloud soak, 0 script errors"): tests/test_soak.gd plays the real test level (lagoon assets,
# scripted pad, mood cycle, teleports) in two runs, then two planted faults (short headless runs) must FAIL:
#   game   headless, --fixed-fps 60, 30 min of GAME time (SOAK_GAME_SECS): every gameplay script, physics, school, UI tick
#          (about 17 min wall on a 4-core cloud machine)
#   drawn  lavapipe Vulkan under xvfb, 30 min of WALL time after load (SOAK_SECS): the render paths, the moods' relights and the
#          sea states drawn. The software GPU draws about one frame per 1.7 s, so this is ~1000 frames, ~5 min of game time.
# Gates: S1 ran / S3 player / S4 memory from the script, plus 0 "SCRIPT ERROR" lines and a clean exit, read here.
# Other engine "ERROR:" lines are counted and listed (reported, not gated). Planted faults: error (a real script error), leak.
# Cloud: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json XVFB="xvfb-run -a"; needs python3 tools/fetch_assets.py first.
# Usage: GODOT=... tests/run_soak.sh        exit 0 = green.  SOAK_FAULTS=0 skips the planted faults, SOAK_DRAWN=0 the drawn run.
set -u
export GALLIVM_PERF=${GALLIVM_PERF:-no_aos_sampling}   # cloud renderer: without it Godot loses most of the bounce light (CHANGELOG 22 Dec); no effect on a real GPU
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}
X=${XVFB:-}
OUT=${OUT:-/tmp}/soak
mkdir -p "$OUT"
SECS=${SOAK_SECS:-1800}
GSECS=${SOAK_GAME_SECS:-1800}
CYCLE=${SOAK_CYCLE:-360}
rc=0
python3 ../../tools/fetch_assets.py --check > "$OUT/assets.txt" 2>&1 || { echo "FAIL assets missing: run tools/fetch_assets.py first"; tail -1 "$OUT/assets.txt"; exit 1; }

soak() {   # name drawn|game secs cycle [--fault f]
  local n=$1 mode=$2 s=$3 c=$4; shift 4
  if [ "$mode" = drawn ]; then
    $X "$G" --path . --rendering-driver vulkan --script res://tests/test_soak.gd -- --secs "$s" --cycle "$c" --out "$OUT/$n.json" "$@" > "$OUT/$n.log" 2>&1
  else
    "$G" --headless --fixed-fps 60 --path . --script res://tests/test_soak.gd -- --game-secs "$s" --cycle "$c" --out "$OUT/$n.json" "$@" > "$OUT/$n.log" 2>&1
  fi
  local code=$?
  local se; se=$(grep -c "SCRIPT ERROR" "$OUT/$n.log")
  local ok=1
  grep -q "^SOAK ALL PASS" "$OUT/$n.log" || ok=0
  [ "$code" = 0 ] || ok=0
  [ "$se" = 0 ] || ok=0
  echo "$ok $code $se"
}

report() {   # name ok code se
  local n=$1 ok=$2 code=$3 se=$4
  grep -E "^(PASS|FAIL) S" "$OUT/$n.log" | sed "s/^\(PASS\|FAIL\) /\1 $n /" | cut -c1-400
  if [ "$se" = 0 ]; then echo "PASS $n S2 errors  0 script errors"; else
    echo "FAIL $n S2 errors  $se script errors; first ones:"; grep -A3 "SCRIPT ERROR" "$OUT/$n.log" | head -24; fi
  grep -q "^SOAK \(ALL PASS\|FAIL\)" "$OUT/$n.log" || echo "FAIL $n soak did not finish (exit $code; crash or killed: $(tail -2 "$OUT/$n.log" | tr '\n' ' ' | cut -c1-200))"
  echo "REPORT $n engine ERROR lines: $(grep -c '^ERROR:' "$OUT/$n.log") ($(grep '^ERROR:' "$OUT/$n.log" | sort | uniq -c | sort -rn | head -3 | tr -s ' ' | tr '\n' ';' | cut -c1-300))"
  [ "$ok" = 1 ] || rc=1
}
read ok code se < <(soak game game "$GSECS" "$CYCLE"); report game "$ok" "$code" "$se"
if [ "${SOAK_DRAWN:-1}" = 1 ]; then read ok code se < <(soak drawn drawn "$SECS" "$CYCLE"); report drawn "$ok" "$code" "$se"; fi

if [ "${SOAK_FAULTS:-1}" = 1 ]; then
  read ok code se < <(soak fault_error game 150 120 --fault error)
  if [ "$ok" = 1 ] || [ "$se" = 0 ]; then echo "SOAK PLANTED FAULT error NOT CAUGHT by S2"; rc=1; else echo "SOAK planted fault error caught ($se script errors)"; fi
  read ok code se < <(soak fault_leak game 240 120 --fault leak)
  if [ "$ok" = 1 ] || ! grep -q "^FAIL S4" "$OUT/fault_leak.log"; then echo "SOAK PLANTED FAULT leak NOT CAUGHT by S4"; rc=1; else echo "SOAK planted fault leak caught: $(grep -E '^FAIL S4' "$OUT/fault_leak.log" | cut -c1-200)"; fi
fi
echo "== SOAK result: $([ $rc = 0 ] && echo ALL GREEN || echo FAILURES)"
exit $rc
