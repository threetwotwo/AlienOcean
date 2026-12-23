#!/bin/bash
# Alien Ocean: the Mac speed session (tools/perf_runner/mac_session.sh). Double-click, then leave the Mac alone for about 40 minutes.
# The charger is not needed (24 Dec): on battery it says how full it is, a whole session takes about half of it. It waits until Low Power Mode is off and no other Godot or Unreal is open, then runs by itself, full screen.
# STEPS="mirror swim" MINUTES=15 OUT=dir in front of it: only those steps, results there.
# Stop it any time: close this window. Double-click again and it goes on with the steps that are not done yet.
cd "$(dirname "$0")" || exit 1
R="$PWD"; UP="$(cd .. && pwd)"
for g in "$UP/Godot_4.7" "$UP/../Godot_4.7" /Applications; do [ -x "$g/Godot.app/Contents/MacOS/Godot" ] && { export GODOT="$(cd "$g" && pwd)/Godot.app/Contents/MacOS/Godot"; break; }; done
[ -n "${GODOT:-}" ] || { echo "Godot 4.7 was not found."; read -r -p "Press Enter to close"; exit 1; }
OUT=${OUT:-$UP/results}; [ -d "$UP/garden" ] && export GARDEN="$UP/garden"
said=""
while :; do
  w=""
  pmset -g | grep -Eq "lowpowermode +1" && w="$w Please turn Low Power Mode off (System Settings, Battery)."
  pgrep -x Godot > /dev/null && w="$w Please quit Godot."
  pgrep -x UnrealEditor > /dev/null && w="$w Please quit Unreal."
  [ -z "$w" ] && break
  [ "$w" = "$said" ] || { echo "$w It starts by itself after that."; said="$w"; }
  sleep 3
done
pmset -g batt | grep -q "AC Power" || echo "On battery: $(pmset -g batt | grep -Eo '[0-9]+%' | head -1). That is fine. What is finished is kept if it runs out."
echo "Starting. Please leave the Mac alone for about ${MINUTES:-40} minutes. The screen goes full screen several times."
mkdir -p "$OUT"
caffeinate -dims "$GODOT" --headless --path "$R/engine/godot" --import > "$OUT/import.log" 2>&1
bash "$R/engine/godot/tools/perf_runner/mac_session.sh" "$OUT" ${STEPS:-speed swim parts passes garden picture fast cause}; rc=$?
[ $rc = 3 ] || { echo; echo "Finished. You can close this window and tell Claude \"done\"."; }
