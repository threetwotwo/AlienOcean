#!/bin/bash
# Alien Ocean: the calm garden as on a first visit: Atlas knows no species yet, so every scan comes again. What he remembers from your other visits stays as it is. Double-click in Finder.
cd "$(dirname "$0")"
GODOT="../Godot_4.7/Godot.app/Contents/MacOS/Godot"
[ -x "$GODOT" ] || GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
if [ ! -x "$GODOT" ]; then echo "Godot 4.7 not found next to this folder (../Godot_4.7) or in /Applications."; read -r -p "Press Enter to close"; exit 1; fi
mkdir -p playtest_reports
"$GODOT" --headless --path engine/godot --import > playtest_reports/last_import.log 2>&1
AO_ATLAS_FRESH=1 "$GODOT" --path engine/godot res://sandboxes/calm_garden/calm_garden.tscn 2>&1 | tee playtest_reports/last_calm_garden_run.log
