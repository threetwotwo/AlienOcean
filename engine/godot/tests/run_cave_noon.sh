#!/bin/bash
# The First Cave at noon (sandboxes/cave_noon/PASS.md), about three minutes. GODOT=... tests/run_cave_noon.sh ; GAME=1 adds the two visits through the real game (N10, N11; five minutes more).
set -u
cd "$(dirname "$0")/.."
export G=${GODOT:?set GODOT to the Godot binary}; export O=${OUT:-$(mktemp -d /tmp/cave_noon.XXXXXX)}; mkdir -p "$O"; PY=${PYTHON:-python3}; echo "runs in $O"
[ -f assets/world/canyons/wall_00.res ] && [ -f assets/creatures/nurse_shark/body.res ] || { echo "FAIL assets are missing: run tools/fetch_assets.py"; exit 1; }
"$PY" -c "import json; s='sandboxes/canyons/'; assert json.load(open(s + 'profile.json'))['heap'] == json.load(open(s + 'heap.json'))" 2>/dev/null || { echo "FAIL the level's own copy of the sharks (canyons/profile.json, heap) is not heap.json"; exit 1; }
export P=${PLACE:-res://sandboxes/cave_noon/place.json}      # the cave: its record, its light, where she hangs, where she rushes from and to, the hours at which it stands still
T=res://tests/test_cave_noon_alone.gd; timeout 60 "$G" --headless --path . --script "$T" -- --place "$P" --secs 2 > "$O/load.log" 2>&1; if grep -A2 "SCRIPT ERROR" "$O/load.log"; then exit 1; fi
r() { echo "$1|$2"; }
{ r a "1 none 30 1 1 0;2 none 30 1 1 0;3 none 30 1 1 0;4 none 30 1 1 0"; r b "5 none 30 1 1 0;6 none 30 1 1 0;1 rush 30 1 1 0;2 rush 30 1 1 0"; r c "1 rest 30 1 1 0;2 rest 30 1 1 0;3 rest 30 1 1 0;4 rest 30 1 1 0"; r d "5 rest 30 1 1 0;6 rest 30 1 1 0;1 none 30 0 1 0;1 none 30 1 0 0;2 none 30 1 0 0"
  r e "1 none 60 1 1 0"; r f "1 none 120 1 1 0"; r g "1 none 30 1 1 1;2 none 30 1 1 1"; r h "3 none 30 1 1 1;3 rush 30 1 1 0"; } \
| xargs -P "$(nproc)" -d '\n' -I{} bash -c 'q="{}"; timeout 300 "$G" --headless --path . --script '$T' -- --place "$P" --secs 470 --runs "${q#*|}" > "$O/${q%%|*}.txt" 2>&1'
for h in $("$PY" -c "import json,sys; print(*json.load(open(sys.argv[1]))['hours'])" "${P#res://}"); do timeout 300 "$G" --headless --path . --script "$T" -- --place "$P" --hold $h --secs 3600 --runs "1 none 30 1 1 0" > "$O/hour_$h.log" 2>&1 & done; wait      # the hour stands still: an hour of play, at each of the place's hours
if [ "${GAME:-0}" = 1 ]; then for w in calm rushed; do "$G" --headless --fixed-fps 10 --path . --script res://tests/test_cave_noon.gd -- --who $w --secs 225 --out "$O/game_$w.json" > "$O/game_$w.log" 2>&1; done; fi      # one after the other: the cost is measured too
if grep -h -A2 "SCRIPT ERROR" "$O"/*.txt "$O"/*.log 2>/dev/null | head -6 | grep .; then exit 1; fi
"$PY" tests/noon_check.py "$O"
