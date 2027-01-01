#!/bin/bash
# The game closes also while background work waits in line (adapters/godot/quit_clean.gd). Usage: GODOT=/path/to/godot-4.7 tests/run_quit_clean.sh
set -u
cd "$(dirname "$0")/.."; G=${GODOT:?set GODOT to the Godot binary}; bad=0
go() { timeout -k 2 10 "$G" --headless --path . --script res://tests/test_quit_clean.gd > /dev/null 2>&1; }
for i in 1 2 3; do go || bad=1; done
[ $bad = 0 ] && echo "PASS QC1 gone within ten seconds, three times" || echo "FAIL QC1 it hangs at quit"
if AO_QUIT_CLEAN=0 go; then echo "FAIL QC2 the fault was not seen (has a newer Godot cured it? then quit_clean.gd can go)"; bad=1; else echo "PASS QC2 without the cure it hangs"; fi
kept() { timeout -k 2 60 "$G" --headless --path . --script res://tests/test_kept_quit.gd > /dev/null 2>&1; }
if kept && AO_FRAMES=20 kept; then echo "PASS QC3 closed while pictures are still being packed, a clean end"; else echo "FAIL QC3 it crashes at quit while pictures are being packed"; bad=1; fi
exit $bad
