#!/bin/bash
# A far fish is the same fish as a near one (sandboxes/grey_far/PASS.md L10 to L13; Gary 30 Dec 2026: "Fish looks pasted/fake, it's an old problem"). About five minutes: it draws (xvfb, lavapipe).
# GODOT=... tests/run_far_belong.sh ; FAULT=1 plants four faults instead, each of which must be found.
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; O=$(mktemp -d /tmp/far_belong.XXXXXX); echo "runs in $O"; bad=0; export GALLIVM_PERF=${GALLIVM_PERF:-no_aos_sampling}
mesh() { timeout 200 "$G" --headless --path . --script res://tests/test_far_mesh.gd -- "$@" > "$O/mesh.txt" 2>&1; local r=$?; grep "^PASS\|^FAIL\|^   [a-z_]*_nemo\|SCRIPT ERROR" "$O/mesh.txt" | tail -${TAIL:-9}; return $r; }
draw() { timeout 900 xvfb-run -a "$G" --path . --rendering-driver vulkan --script res://tools/far_fish_lab.gd -- --record studio --looks "$O/looks.json" --out "$O" --size 960 540 > "$O/draw.log" 2>&1; grep "SCRIPT ERROR\|SHADER ERROR" "$O/draw.log" | head -3; python3 tests/far_belong_check.py check "$O" ${1:-}; }
if [ "${FAULT:-0}" = 1 ]; then
  for f in fold torn; do TAIL=1 mesh --fault $f && { echo "PLANTED FAULT $f NOT FOUND"; bad=1; } || echo "planted fault $f found"; done
  sed 's/void fragment() {/void fragment() { vec3 own_light = w_Td(1.0);/' fish/far_fish.gdshader > "$O/own_light.gdshader"; python3 tests/far_belong_check.py lights "$O/own_light.gdshader" > /dev/null && { echo "PLANTED FAULT a light of its own NOT FOUND"; bad=1; } || echo "planted fault a light of its own found"
  python3 tests/far_belong_check.py looks "$O/looks.json" '{"mat": {"cl_small_thing": 0.0}}'; draw > "$O/fault.txt" && { echo "PLANTED FAULT the water's law for walls NOT FOUND"; cat "$O/fault.txt"; bad=1; } || echo "planted fault the water's law for walls found"
  exit $bad
fi
mesh || bad=1
python3 tests/far_belong_check.py lights || bad=1
python3 tests/far_belong_check.py looks "$O/looks.json"; draw || bad=1
[ $bad = 0 ] && echo "ALL PASS" || echo "FAILED"; exit $bad
