#!/usr/bin/env python3
"""Measures two runs of the grey east caves against sandboxes/grey_east_caves/PASS.md. Usage: grey_east_caves_check.py calm.json rushed.json"""
import base64, gzip, json, math, os, sys
import numpy as np
from rest_rule import BUSY, measure
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sandboxes", "grey_east_caves"); P = json.load(open(os.path.join(D, "profile.json")))
C, R = (json.load(open(a)) for a in sys.argv[1:3]); fails = []
KEY = ["t", "x", "y", "z", "v", "seen", "kinds", "ray_state", "ray_trust", "_", "sky", "step"]
rows, fast = ([dict(zip(KEY, r)) for r in q["rows"]] for q in (C, R)); MC, MR = ({k: t for t, k in q["marks"]} for q in (C, R)); ev = lambda q, k: [e for e in q["events"] if e[1] == k]
def steps(q):                                      # the largest change of light within 3 s of swimming (Gary 23:03Z "Transitions are important yes")
    r = [(a[0], max(a[9], .02)) for a in q["rows"] if a[0] > 3]; w = (0, 0)
    for i, (t, l) in enumerate(r):
        j = next((b for u, b in r[i:i + 40] if u >= t + 3), None)
        if j: w = max(w, (max(l, j) / min(l, j), t))
    return w
def say(k, ok, text): fails.append(k) if not ok else None; print(k, "PASS" if ok else "FAIL", text)
tri = []
for _, a, _, _ in P["shapes"]:
    raw = gzip.decompress(base64.b64decode(open(os.path.join(D, a["file"])).read())); nv, nt = np.frombuffer(raw[:8], "<i4"); V = np.frombuffer(raw[8:8 + nv * 6], "<i2").reshape(-1, 3) * .01; tri.append(V[np.frombuffer(raw[8 + nv * 9:], "<u2").reshape(-1, 3)])
T = np.concatenate(tri); E1, E2 = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]; g = P["ground"]; G = np.frombuffer(base64.b64decode(open(os.path.join(D, g["file"])).read()), "<i2").reshape(g["ny"], g["nx"]) * .01
def clear(a, b):                                   # neither rock nor ground between two points (as grey_home_caves_check.py)
    a = np.asarray(a, float); d = np.asarray(b, float) - a; h = np.cross(d, E2); det = (E1 * h).sum(1); ok = abs(det) > 1e-9; f = np.where(ok, 1 / np.where(ok, det, 1), 0)
    s = a - T[:, 0]; u = f * (s * h).sum(1); q = np.cross(s, E1); v = f * (q @ d); t = f * (E2 * q).sum(1)
    if (ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > .002) & (t < .998)).any(): return False
    w = a + np.linspace(.01, .99, 80)[:, None] * d; i, j = np.clip((w[:, 0] - g["x0"]).round().astype(int), 0, g["nx"] - 1), np.clip((w[:, 1] - g["y0"]).round().astype(int), 0, g["ny"] - 1)
    h = G[j, i]; over = (w[:, 2] > h)[h > -300]; return len(over) == 0 or bool(over.all() or not over.any())
ORDER = ["east", "bare 1", "lobster", "bare 2", "heads", "sleeping", "curtain", "loop", "hall", "climb", "pillars", "done"]; END = dict(zip(ORDER, ORDER[1:])); FULL = ["east", "lobster", "heads", "curtain", "pillars"]; REST = ["sleeping", "loop", "climb"]
part = lambda k: [r for r in rows if MC[k] <= r["t"] < MC[END[k]]]; stay = {k: MC[END[k]] - MC[k] for k in ORDER[:-1]}; hgt = {k: max(r["z"] for r in part(k)) - min(r["z"] for r in part(k)) for k in FULL}
say("E1", all(v >= 4 for v in hgt.values()) and sum(v >= 6 for v in hgt.values()) >= 3, "heights she swims through: " + ", ".join(f"{k} {v:.0f} m" for k, v in hgt.items()))
say("E2", all(stay[k] >= 25 for k in FULL + ["sleeping", "loop"]), "time in each room: " + ", ".join(f"{k} {stay[k]:.0f} s" for k in FULL + ["sleeping", "loop"]))
sky = {k: float(np.max([r["sky"] for r in part(k) if r["t"] > MC[k] + 1])) for k in ("heads", "pillars", "loop", "sleeping")}; mid = float(np.median([r["sky"] for r in part("loop") if MC["loop"] + 8 < r["t"] < MC["hall"] - 1]))
say("E3", sky["heads"] >= .35 and sky["pillars"] >= .35 and mid <= .02, f"most sky over what she looks at: skylight {sky['heads']:.2f}, pillars {sky['pillars']:.2f}; in the loop {mid:.2f}")
a, b = MR["pillars"] - MR["east"], MC["done"] - MC["east"]; say("E4", a <= 170 and 300 <= b <= 600, f"rushed to the pillars {a:.0f} s; calm {b / 60:.1f} min")
kin = {k: float(np.mean([r["kinds"] <= 1 for r in part(k)])) for k in REST}; busy = [e[2] for e in ev(C, "sample") + ev(C, "clip") if any(MC[k] <= e[0] < MC[END[k]] for k in REST)]
say("E5", all(stay[k] >= 20 and kin[k] >= .95 for k in REST) and not busy, "rests: " + ", ".join(f"{k} {stay[k]:.0f} s, one kind or none in sight {kin[k] * 100:.0f} %" for k in REST) + f"; taken or filmed there: {busy}")
def way(k): q = part(k); return sum(math.dist((a["x"], a["y"], a["z"]), (b["x"], b["y"], b["z"])) for a, b in zip(q, q[1:]))
gap = {k: way(k) for k in ("bare 1", "bare 2")}; say("E6", all(v >= 15 for v in gap.values()), "bare stretches between full rooms: " + ", ".join(f"{v:.0f} m" for v in gap.values()))
worst, at = 0, ""
for k in FULL:
    last = MC[k]
    for r in part(k):
        if r["seen"]: last = r["t"]
        elif r["t"] - last > worst: worst, at = r["t"] - last, k
say("E7", worst <= 14, f"longest stretch in a full room with nothing alive on screen {worst:.1f} s ({at})")
bad = sum(.1 for q in (C, R) for t, k in q["marks"] if "rock" in k and t > .5); say("E8", max(C["stuck_s"], R["stuck_s"]) <= 2 and bad <= 1.0, f"stuck {max(C['stuck_s'], R['stuck_s']):.1f} s, rock before the camera {bad:.1f} s in both runs")
up = {"skylight": clear((30.5, 71, -14.5), (29.8, 70.2, -.3)), "pillars": clear((-98, -106, -4), (-98, -106, -.3))}; say("E9", all(up.values()), f"free way up: {up}")
kinds = {e[2].split("/")[0] for e in ev(C, "clip")}; rk = ev(R, "clip"); say("E10", len(kinds) >= 4 and len(ev(C, "sample")) >= 1 and len(rk) <= 1, f"calm: {len(ev(C, 'clip'))} films of {sorted(kinds)}, {len(ev(C, 'sample'))} taken; rushed: {len(rk)} films")
tb = P["table"]; see = {"the table from the gallery's door": ((43, 87, -22), (tb[0] + 4.5, tb[1] + 3.0, tb[2] + 1.6)), "the curtain from the skylight": ((22, 72, -22), (6, 63, -22)), "the great hall's gate from the curtain": ((-1, 59, -26), (-22, 51, -28)), "the beam from the loop's foot": ((-24, 28, -42), (-65, 18.4, -36)), "the pillars from the climb": ((-97, -91, -13), (-100.5, -103, -6))}
v = {k: clear(*q) for k, q in see.items()}; say("E11", all(v.values()), f"in clear sight: {v}")
big_ = [steps(q) for q in (C, R)]; say("E13", max(b[0] for b in big_) <= 2.05, "largest change of light within 3 s: " + ", ".join(f"{b[0]:.1f} times at {b[1]:.0f} s" for b in big_))
m_ = measure(C); say("E14", m_["longest_busy"] <= BUSY and m_["share"] >= .25, f"longest busy stretch {m_['longest_busy']:.0f} s, calm {m_['share'] * 100:.0f} % of the visit")
say("E12", C["plug_ms"] < 1, f"new parts {C['plug_ms']:.2f} ms a tick"); print(f"visit {C['secs'] / 60:.1f} min; fails:", fails); sys.exit(1 if fails else 0)
