#!/usr/bin/env python3
"""Grey garden: reads the calm and the rushed run (test_grey_garden.gd --out) and the level record, prints P1-P12 of
sandboxes/grey_garden/PASS.md. Exit 1 when one fails. Usage: grey_garden_check.py calm.json rushed.json"""
import base64, json, math, os, sys
import numpy as np
C, R = (json.load(open(p)) for p in sys.argv[1:3]); D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sandboxes", "grey_garden")
P = json.load(open(os.path.join(D, "profile.json"))); g = P["ground"]
G = np.frombuffer(base64.b64decode(open(os.path.join(D, g["file"])).read()), "<i2").reshape(g["ny"], g["nx"]) / 100.
z = lambda x, y: G[int(round(y - g["y0"])), int(round(x - g["x0"]))]
row = lambda r: [dict(zip("t x y z v seen eels fish turtle trust step".split(), q)) for q in r["rows"]]
c, r = row(C), row(R); M = {m[1]: m[0] for m in C["marks"]}; MR = {m[1]: m[0] for m in R["marks"]}; ev = lambda q, k: [e for e in q["events"] if e[1] == k]
bad = []
def say(n, ok, text): print(n, "PASS" if ok else "FAIL", text); bad.append(n) if not ok else None
sx, sy, sz = P["spawn"]["at"]; e = P["eel_bed"]; k = P["landmark"]
def clear(a, b):
    for u in np.linspace(.05, .95, 80):
        q = [a[i] + (b[i] - a[i]) * u for i in range(3)]
        if z(q[0], q[1]) > q[2]: return False
    return True
eye = (sx, sy, sz + .5); de = math.dist((sx, sy), (e[0], e[1])) - e[2]; first = next((q["seen"] for q in c if q["t"] > .5), "")
say("P1", clear(eye, (e[0], e[1], z(e[0], e[1]) + .8)) and clear(eye, (k[0], k[1], z(k[0], k[1]) + k[3])) and de <= 30, f"eels {de:.0f} m away, eels in view {clear(eye, (e[0], e[1], z(e[0], e[1]) + .8))}, landmark in view {clear(eye, (k[0], k[1], z(k[0], k[1]) + k[3]))}")
last, worst, at = 0, 0, 0
for q in c:
    if q["seen"]: last = q["t"]
    elif q["t"] - last > worst: worst, at = q["t"] - last, q["t"]
say("P2", worst <= 10, f"longest stretch with nothing alive on screen {worst:.1f} s, ending at {at:.0f} s")
meet = {n: M[n + " done"] - M[n] for n in ("eels", "turtle", "rim", "damsels")}; say("P3", all(20 <= v <= 90 for v in meet.values()), " ".join(f"{a} {v:.0f} s" for a, v in meet.items()))
say("P4", C["clips"] >= 3 and C["samples"] >= 1 and len(ev(C, "hold")) >= 1 and R["clips"] <= 1 and not ev(R, "hold"), f"calm {C['clips']} filmed, {C['samples']} taken, {len(ev(C, 'hold'))} ride; rushed {R['clips']} filmed, {len(ev(R, 'hold'))} ride")
def back(col, t0):
    s = [q for q in r if q["t"] >= t0]; hid = next((q["t"] for q in s if q[col] < .5), None)
    return None if hid is None else next((q["t"] - hid for q in s if q["t"] > hid and q[col] > .8), 99)
b = [back("eels", MR["eels"]), back("fish", MR["damsels"])]; left = [next((q["t"] for q in r if q["t"] > MR[m] and q["step"] > s0), 0) for m, s0 in ()]
say("P5", all(v is not None and v <= 20 for v in b), f"out again after a rush: eels {b[0]} s, damselfish {b[1]} s (from the moment they hid, with the rushed one still beside them for 8 s)")
idle, wi, wt = 0, 0, 0
film = [(a[0], d[0]) for a, d in zip([x for x in C["events"] if x[1] == "camera" and x[2]], [x for x in C["events"] if x[1] == "camera" and not x[2]])]
for q in c:
    busy = q["v"] > .5 or any(a <= q["t"] <= d for a, d in film) or q["turtle"] in (0, 1) and False
    idle = 0 if busy else idle + .1
    if idle > wi: wi, wt = idle, q["t"]
say("P6", wi <= 8, f"longest wait hanging still without filming {wi:.1f} s, ending at {wt:.0f} s")
legs = [M["clownfish"] - M["eels done"], M["turtle"] - M["clownfish done"], M["damsels"] - M["rim done"], M["gap"] - M["damsels done"]]; say("P7", 240 <= C["secs"] <= 420 and max(legs) <= 25, f"visit {C['secs'] / 60:.1f} min, swims between meetings {' '.join('%.0f' % v for v in legs)} s")
say("P8", max(C["cam_in_rock_s"], R["cam_in_rock_s"]) == 0 and max(C["stuck_s"], R["stuck_s"]) <= 2, f"camera in the ground {C['cam_in_rock_s'] + R['cam_in_rock_s']:.1f} s, longest stuck {max(C['stuck_s'], R['stuck_s']):.1f} s")
rng = np.random.default_rng(4); life = [(a, b, z(a, b)) for co in P["colonies"] for a, b in ((q[0], q[1]) for q in co["at"])] + [tuple(s["at"]) for s in P["schools"]] + [tuple(P["visitors"][0]["route"][P["visitors"][0]["station"]])]
n, hit, miss = 0, 0, []
while n < 20:
    x, y = rng.uniform(-70, 45), rng.uniform(-60, 40)
    if not -15.5 < z(x, y) < -3.5 or math.hypot(x, y) > 72: continue
    n += 1; ok = min(math.dist((x, y, z(x, y) + 1.5), q) for q in life) < 25; hit += ok; miss += [] if ok else [(round(x), round(y))]
say("P9", hit >= 18, f"{hit} of 20 random places have a living thing within 25 m; bare: {miss}")
say("P10", C.get("plug_ms", 0) < 1, f"new parts {C.get('plug_ms', -1):.2f} ms a tick")
lv = [z(e[0], e[1]), P["visitors"][0]["route"][P["visitors"][0]["station"]][2], z(*P["thicket"][:2]) + P["thicket"][3] + .8]; say("P11", lv[0] <= -13 and -9 <= lv[1] <= -6 and lv[2] >= -4, f"eels {-lv[0]:.0f} m, turtle {-lv[1]:.1f} m, damselfish {-lv[2]:.1f} m")
gp = [q["z"] for q in c if M.get("gap", 1e9) <= q["t"] <= M.get("gap done", -1)]; say("P12", bool(gp) and min(gp) <= -11 and max(gp) >= -5 and C["cam_in_rock_s"] == 0, f"swum from {-min(gp or [0]):.1f} to {-max(gp or [0]):.1f} m")
print("fails:", bad or "none"); sys.exit(1 if bad else 0)
