#!/bin/bash
# The water behind a fish, and in its silver, is the water you see beside it (look/water_light_direct wd_water; Gary 1 Jan 2027: "10/10 silver fish", 30 Dec: "Fish looks pasted/fake"). A school whose
# fish are turned to nothing but "the water behind them" is drawn over the empty water, in open sea and in the calm garden's light: it has to vanish. About five minutes: it draws (xvfb, lavapipe).
# GODOT=... tests/run_fish_in_water.sh ; FAULT=1 gives the fish the lagoon's water wherever they swim and none of the level's haze, as it was until 2 Jan: each place must fail.
set -u
cd "$(dirname "$0")/.."
G=${GODOT:?set GODOT to the Godot binary}; O=$(mktemp -d /tmp/fish_in_water.XXXXXX); echo "runs in $O"; bad=0; export GALLIVM_PERF=${GALLIVM_PERF:-no_aos_sampling}
for place in ${PLACES:-open garden sunset}; do
  python3 - "$O" $place "${FAULT:-0}" <<'P'
import json, sys
o, place, fault = sys.argv[1:4]
fish = [{"species": "trevally", "n": 160, "secs": 4, "at": [0, 0, -5], "set": {"curious": 0.0}, "over": {}}]; ghost = {"cl_small_thing": 60.0}
s = {"like": "res://sandboxes/calm_garden/profile.json", "sun": {"clouds": 0.0}, "floor": 9, "down": 5, "fov": 60, "eye": 0.0, "fault_lagoon": fault == "1",
     "looks": [{"name": place + "_ghost", "none": True, "wait": 20, "schools": fish, "skins": ghost}, {"name": place + "_fish", "none": True, "wait": 8, "schools": fish}, {"name": place + "_water", "none": True, "wait": 8, "schools": []}]}
if place == "open": s["light"] = ""
if place == "sunset": s["mood"] = "golden_hour"; s["sun"]["turn"] = 348      # (she looks toward the low sun, whose gold the water keeps, water_physics w_side_gold: 2 Jan 2027)
json.dump(s, open(o + "/" + place + ".json", "w"))
P
  timeout 600 xvfb-run -a "$G" --path . --rendering-driver vulkan --script res://tools/far_fish_lab.gd -- --record studio --looks "$O/$place.json" --out "$O" --size 640 360 > "$O/$place.log" 2>&1
  grep "SCRIPT ERROR\|SHADER ERROR" "$O/$place.log" | head -3
  python3 - "$O" $place <<'P' || bad=1
import sys, numpy as np
from PIL import Image
o, place = sys.argv[1:3]; lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
g, f, w = [np.asarray(Image.open("%s/%s_%s.png" % (o, place, k)).convert("RGB")).astype(float) / 255 for k in ("ghost", "fish", "water")]
fish = np.abs(f - w).max(2) > .08; h = w.shape[0]; up = np.degrees(np.arctan((h / 2 - .5 - np.arange(h)) / (h / 2) * np.tan(np.radians(30)))); ok = True
for a, b, most in ((16, 28, .22), (8, 16, .16), (2, 8, .16), (-6, 2, .16)):      # degrees over the level line (from 16 up the waves overhead stand behind the fish, each level's own painting of them); (under it the lab's own sand stands behind the fish, painted otherwise than the table's)
    rows = (up >= a) & (up < b); m = fish & rows[:, None]; n = int(m.sum())
    if n < 200: print("FAIL %s %+d to %+d degrees: only %d pixels of fish" % (place, a, b, n)); ok = False; continue
    r = lin(g)[m].mean(0) / np.maximum(lin(w)[m].mean(0), 2e-3); good = bool((abs(r[1:] - 1) < most).all()); ok &= good
    print("%s %s %+d to %+d degrees: fish turned to water over the water beside it, green %.2f blue %.2f (1 = gone; at most %.2f off), red %.2f, %d pixels" % ("PASS" if good else "FAIL", place, a, b, r[1], r[2], most, r[0], n))
sys.exit(0 if ok else 1)
P
done
[ $bad = 0 ] && echo "ALL PASS" || echo "FAILED"; exit $bad
