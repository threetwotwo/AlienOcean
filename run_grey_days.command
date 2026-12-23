#!/bin/bash
# Alien Ocean: open the grey days level (the Coral Garden where the grouper and the moray live on while you are away; each start is their next morning). Double-click in Finder.
cd "$(dirname "$0")"
GODOT="../Godot_4.7/Godot.app/Contents/MacOS/Godot"
[ -x "$GODOT" ] || GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
if [ ! -x "$GODOT" ]; then echo "Godot 4.7 not found next to this folder (../Godot_4.7) or in /Applications."; read -r -p "Press Enter to close"; exit 1; fi
mkdir -p playtest_reports
"$GODOT" --headless --path engine/godot --import > playtest_reports/last_import.log 2>&1
"$GODOT" --path engine/godot res://sandboxes/grey_days/grey_days.tscn 2>&1 | tee playtest_reports/last_grey_days_run.log
