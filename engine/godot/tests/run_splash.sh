#!/bin/bash
# M40 splash and wake (bubble and splash thread): the water's own waves on the card, what is thrown by whom and how high, and each planted fault must FAIL.
# Usage: GODOT=/path/to/godot-4.7 tests/run_splash.sh    About 3 minutes.
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}
rc=0
"$G" --headless --path . --script res://tests/test_splash.gd > /tmp/splash.txt 2>&1 || rc=1; grep -E "PASS|FAIL" /tmp/splash.txt
for f in late bell soft; do if "$G" --headless --path . --script res://tests/test_splash.gd -- --fault $f >/dev/null 2>&1; then echo "SPLASH PLANTED FAULT $f NOT CAUGHT"; rc=1; else echo "splash planted fault $f caught"; fi; done
pool() { xvfb-run -a "$G" --path . --rendering-driver vulkan --audio-driver Dummy --script res://tests/test_touch_pool.gd -- "$@"; }      # the pool is worked out by the card
pool > /tmp/touch_pool.txt 2>&1 || rc=1; grep -E "PASS|FAIL" /tmp/touch_pool.txt
for f in speed kelvin stamp; do if pool --fault $f >/dev/null 2>&1; then echo "POOL PLANTED FAULT $f NOT CAUGHT"; rc=1; else echo "pool planted fault $f caught"; fi; done
exit $rc
