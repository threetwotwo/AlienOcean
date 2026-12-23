#!/bin/bash
# Alien Ocean: open the grey bloom level (the coral trees on the night they let go of their eggs, and the whale shark that comes for them). Double-click in Finder.
cd "$(dirname "$0")"
GODOT="../Godot_4.7/Godot.app/Contents/MacOS/Godot"
[ -x "$GODOT" ] || GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
if [ ! -x "$GODOT" ]; then echo "Godot 4.7 not found next to this folder (../Godot_4.7) or in /Applications."; read -r -p "Press Enter to close"; exit 1; fi
mkdir -p playtest_reports
"$GODOT" --headless --path engine/godot --import > playtest_reports/last_import.log 2>&1
"$GODOT" --path engine/godot res://sandboxes/grey_bloom/grey_bloom.tscn 2>&1 | tee playtest_reports/last_grey_bloom_run.log
