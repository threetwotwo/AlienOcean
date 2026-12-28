#!/bin/bash
# What each function of the game's scripts costs, ms a picture (one step of the game in each). No window, about 2 minutes, 5 GB.
#   GODOT=... tools/perf_runner/script_cost/run.sh [VIEW] [PROFILE.json] [VIEWS.json] [ROWS]
# The cloud machine is about half as fast as the Mac and shares its cores: compare parts of one run, not two days.
cd "$(dirname "$0")/../../.." || exit 1
export VIEW=${1:-ledge} PLACE=${2:-res://sandboxes/calm_garden/profile.json} VIEWS=${3:-res://tools/perf_runner/views_calm_garden.json}
log=$(mktemp); (yes c | AO_PRESET=${AO_PRESET:-performance} timeout -k 5 400 "$GODOT" -d --profiling --headless --fixed-fps 60 --path . --script tools/perf_runner/script_cost/cost.gd) > "$log" 2>&1
python3 tools/perf_runner/script_cost/read.py "$log" "${4:-45}"; echo "(all of it: $log)"
