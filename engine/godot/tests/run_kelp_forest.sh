#!/bin/bash
# The kelp forest (sandboxes/kelp_forest): the ropes against PASS.md. Under a minute. Needs a graphics device (a cloud machine: xvfb-run). Usage: GODOT=/path/to/godot-4.7 tests/run_kelp_forest.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; mkdir -p "$OUT"; X=""; [ "$(uname)" = Linux ] && X="xvfb-run -a"
$X "$G" --path . --rendering-driver vulkan --script res://tests/test_kelp_rope.gd > "$OUT/kelp_rope.log" 2>&1
grep -ah "^PASS\|^FAIL\|SCRIPT ERROR" "$OUT/kelp_rope.log"; grep -aq "^KELP ROPE ALL PASS" "$OUT/kelp_rope.log"
