#!/bin/bash
# Alien Ocean: measure what each system costs on this Mac (about 1 minute, then it closes by itself).
# The result is saved as playtest_reports/bench_<time>.json. Don't touch the mouse or pad while it runs.
# Runs full screen (the real screen size, half resolution + FSR on Retina). AO_WINDOWED=1 measures a 960x540 window instead.
cd "$(dirname "$0")"
GODOT="$(cd .. && pwd)/Godot_4.7/Godot.app/Contents/MacOS/Godot"
[ -x "$GODOT" ] || GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
mkdir -p playtest_reports
"$GODOT" --headless --path engine/godot --import > playtest_reports/last_import.log 2>&1
# opened through LaunchServices (godot_open.sh) so it is full screen at once, not a small window for the first seconds
. engine/godot/tools/perf_runner/godot_open.sh
GODOT="$GODOT" ao_godot_open "$PWD/playtest_reports/last_bench.log" AO_BENCH=1 -- --path "$PWD/engine/godot" res://scenes/test_level.tscn
grep BENCH playtest_reports/last_bench.log
echo "Done. You can close this window."
