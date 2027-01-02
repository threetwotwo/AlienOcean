#!/usr/bin/env python3
"""The mother triggerfish's place in grey (sandboxes/grey_nest): open sand 13.6 m down with one wide dish in it, bits of broken coral round its rim, a rock far behind it. Writes ground.b64, place.json, nest.json and profile.json there. 2 Jan 2027."""
import base64, json, math, os, random, struct
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../sandboxes/grey_nest"); N, CELL, X0, UNIT = 300, 0.25, -37.5, 0.001
DEEP, WIDE, PIT, RIM = -13.6, 1.35, 0.36, 0.09      # the dish: up to 2 m wide, .7 m deep by the book (a smaller cousin's); ours is shallower, so that her eggs are seen from outside

def h(x, y):
    r = math.hypot(x, y * 1.08) * (1 + 0.05 * math.sin(3 * math.atan2(y, x) + 1))
    swell = 0.16 * math.sin(x * 0.11 + 0.7) * math.cos(y * 0.09) + 0.05 * math.sin(x * 0.31 + y * 0.22)
    dish = -PIT * math.exp(-((r / (WIDE * 0.72)) ** 2.4)) + RIM * math.exp(-(((r - WIDE * 1.12) / 0.26) ** 2))
    return DEEP + swell + dish

open(os.path.join(HERE, "ground.b64"), "w").write(base64.b64encode(b"".join(struct.pack("<h", round(h(X0 + i * CELL, X0 + j * CELL) / UNIT)) for j in range(N) for i in range(N))).decode())
R = random.Random(11); bits = {k: [] for k in "abcd"}
for i in range(330):      # what she carried and blew out of the dish: a bank on the side the swell pushes to, thin elsewhere, smaller and sparser outward, a few bits left inside. Never a ring of stones: that is what people lay (first film, 2 Jan)
    heap = i % 5 != 0; a = R.gauss(0.6, 0.62) if heap else R.uniform(0, 2 * math.pi); big = R.random() ** 3.5; out = abs(R.gauss(0.0, 0.34 if heap else 0.75)); r = WIDE * (R.uniform(0.55, 0.95) if i % 11 == 0 else 1.0 + out - 0.06); k = (0.03 + 0.12 * big) / (1.0 + 0.9 * out); x, y = r * math.cos(a), r * math.sin(a) / 1.08
    u, v, w = R.uniform(0, 2 * math.pi), R.uniform(-.5, .5), R.uniform(-.5, .5); cu, su, cv, sv, cw, sw = math.cos(u), math.sin(u), math.cos(v), math.sin(v), math.cos(w), math.sin(w)
    m = [[cu * cv, cu * sv * sw - su * cw, cu * sv * cw + su * sw], [su * cv, su * sv * sw + cu * cw, su * sv * cw - cu * sw], [-sv, cv * sw, cv * cw]]
    bits["abcd"[i % 4]].append([round(q, 4) for j, t in enumerate((x, y, h(x, y) + 0.12 * k)) for q in [c * k for c in m[j]] + [t]])
far = lambda piece, x, y, k, turn, up: {"piece": piece, "at": [k * math.cos(turn), -k * math.sin(turn), 0, x, k * math.sin(turn), k * math.cos(turn), 0, y, 0, 0, k, h(x, y) + up], "coat": "shell", "veil": 0}
json.dump({"schema": "scene-place/1", "what": "written by tools/blockout/nest_level.py", "stones": [far("v8_head_boulder_a", 19, 5, 2.4, 0.4, 0.2), far("v8_head_boulder_c", 16.5, 8.5, 1.2, 2.0, 0.1), far("v8_head_boulder_d", 21, 1.5, 1.0, 1.0, 0.1)], "reef": [], "soft": [], "sand": {"own_ripples": 1, "sand_paint": ["c4ad78", "ac915c"], "sand_slope": 3.5, "lag": True, "lag_grain_m": 0.8}, "rubble": [{"piece": "v8_head_stone_" + k, "coat": "shell", "fresh": 0, "at": v} for k, v in bits.items()]}, open(os.path.join(HERE, "place.json"), "w"))
Y0 = 2.4
json.dump({"nest": [0, round(h(0, 0) + Y0, 3), 0], "solids": []}, open(os.path.join(HERE, "nest.json"), "w"))
json.dump({"schema": "sandbox-profile/1", "level": "kit-level/1", "id": "grey_nest", "note": "A mother triggerfish and her eggs on open sand (core/m35_lives/nester.gd, PASS.md). Built by tools/blockout/nest_level.py; edit that, not this. Her body is the Picasso triggerfish's, a stand-in until the titan's is made.",
  "hour": 14.6, "light": "calm_garden", "sun": {"turn": 244}, "water": {"depth": 9.0, "lee": 0.35}, "stones": {"sand": "f0fcd0", "sand_shade": 0.3, "paint": 0.85, "deep": 1.7, "floor": 0.12}, "skins": {"ground": "sand"}, "swimmer": "girl",
  "ground": {"file": "ground.b64", "nx": N, "ny": N, "x0": X0, "y0": X0, "cell": CELL, "unit": UNIT, "even": True}, "spawn": {"at": [-15, 0, -12.0], "yaw": 90},
  "place": "place.json",
  "dwell": [{"mind": "nester", "grain": [0.88, 1.06, 1.04], "species": "triggerfish", "label": "Titan triggerfish", "seed": 1, "file": "res://sandboxes/grey_nest/nest.json"}]}, open(os.path.join(HERE, "profile.json"), "w"), indent=1)
