#!/bin/bash
# The kelp forest (sandboxes/kelp_forest): the ropes against PASS.md, and the near leaves' own physics. About a minute. Needs a graphics device (a cloud machine: xvfb-run). Usage: GODOT=/path/to/godot-4.7 tests/run_kelp_forest.sh
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; OUT=${OUT:-/tmp}; mkdir -p "$OUT"; X=""; [ "$(uname)" = Linux ] && X="xvfb-run -a"
bad=0
for t in rope leaf; do
	$X "$G" --path . --rendering-driver vulkan --script res://tests/test_kelp_$t.gd > "$OUT/kelp_$t.log" 2>&1
	grep -ah "^PASS\|^FAIL\|SCRIPT ERROR" "$OUT/kelp_$t.log"; grep -aq "^KELP $(echo $t | tr a-z A-Z) ALL PASS" "$OUT/kelp_$t.log" || bad=1
done
exit $bad
