#!/bin/bash
# The game's sound (sound thread): the live system without a speaker, its planted faults, and the checks of the mix with theirs. About 20 s.
# Usage: GODOT=/path/to/godot-4.7 tests/run_sound.sh
set -u; cd "$(dirname "$0")/.."; G=${GODOT:?set GODOT to the Godot binary}; rc=0
t() { "$G" --headless --path . --script res://tests/test_sound.gd -- "$@" 2>&1; }
t > /tmp/sound_test.txt || rc=1; grep -E "^(PASS|FAIL|SOUND|SCRIPT ERROR)" /tmp/sound_test.txt; grep -q "SCRIPT ERROR" /tmp/sound_test.txt && rc=1
for q in flat:S9 echo:S9 deaf:S11 repeat:S3 slack:S6 curve:S1 rush:S7; do f=${q%:*}; if t --fault $f | grep -q "^FAIL ${q#*:}"; then echo "sound planted fault $f caught by ${q#*:}"; else echo "SOUND PLANTED FAULT $f NOT CAUGHT"; rc=1; fi; done
python3 -I tools/sound/credits.py --check || rc=1
python3 -I tests/test_mix_check.py || rc=1
exit $rc
