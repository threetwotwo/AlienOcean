#!/usr/bin/env python3
"""Measures two runs of the grey cathedral against sandboxes/grey_cathedral/PASS.md. Usage: grey_cathedral_check.py calm.json rushed.json"""
import base64, gzip, json, math, os, sys
import numpy as np
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sandboxes", "grey_cathedral"); P = json.load(open(os.path.join(D, "profile.json")))
C, R = (json.load(open(a)) for a in sys.argv[1:3]); fails = []
KEY = ["t", "x", "y", "z", "v", "seen", "sharks", "glow", "ray_state", "ray_trust", "ray_s", "sun", "step"]
rows = [dict(zip(KEY, r)) for r in C["rows"]]; M = {k: t for t, k in C["marks"]}; ev = lambda q, k: [e for e in q["events"] if e[1] == k]
def say(k, ok, text): fails.append(k) if not ok else None; print(k, "PASS" if ok else "FAIL", text)
raw = gzip.decompress(base64.b64decode(open(os.path.join(D, "rock.b64")).read())); nv, nt = np.frombuffer(raw[:8], "<i4")
V = np.frombuffer(raw[8:8 + nv * 6], "<i2").reshape(-1, 3) * .01; T = V[np.frombuffer(raw[8 + nv * 9:], "<u2").reshape(-1, 3)]
E1, E2 = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
def clear(a, b):                                   # nothing of the rock between two points (Moller and Trumbore, all triangles at once)
    a = np.asarray(a, float); d = np.asarray(b, float) - a; h = np.cross(d, E2); det = (E1 * h).sum(1); ok = abs(det) > 1e-9; f = np.where(ok, 1 / np.where(ok, det, 1), 0)
    s = a - T[:, 0]; u = f * (s * h).sum(1); q = np.cross(s, E1); v = f * (q @ d); t = f * (E2 * q).sum(1)
    return not (ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > .002) & (t < .998)).any()
s0 = P["spawn"]["at"]; ray0 = P["visitors"][0]["route"][0]; say("C1", rows[0]["seen"] != "" or any(r["seen"] for r in rows[:20]) and math.dist(s0, ray0) < 60, f"alive on screen in the first 2 s: {rows[0]['seen'] or next((r['seen'] for r in rows[:20] if r['seen']), '')}, the ring {math.hypot(s0[0], s0[1]) - 27:.0f} m away")
say("C2", clear((4, 18, -2.6), (4, -4, -41)) and clear((3, 9, -4), (0, -6, -42)), "straight line from the lip to the mound")
bad = C["cam_in_rock_s"] + R["cam_in_rock_s"]; say("C3", 8 <= M["hall"] - M["lip"] <= 25 and max(C["stuck_s"], R["stuck_s"]) <= 2 and bad <= .5, f"lip to hall {M['hall'] - M['lip']:.0f} s, stuck {max(C['stuck_s'], R['stuck_s']):.1f} s, rock before the camera {bad:.1f} s")
kinds = {e[2].split("/")[0] for e in ev(C, "clip")}; rk = ev(R, "clip"); say("C4", len(kinds) >= 4 and len(ev(C, "sample")) >= 1 and len(ev(C, "hold")) >= 1 and len(rk) <= 1 and not ev(R, "hold"), f"calm: {len(ev(C, 'clip'))} clips of {sorted(kinds)}, {len(ev(C, 'sample'))} taken, {len(ev(C, 'hold'))} ride; rushed: {len(rk)} clips, {len(ev(R, 'hold'))} rides")
gap, worst, at, last = 0, 0, 0, rows[0]["t"]
for r in rows:
    if r["seen"]: last = r["t"]
    elif r["t"] - last > worst: worst, at = r["t"] - last, r["t"]
say("C5", worst <= 12, f"longest stretch with nothing alive on screen {worst:.1f} s, ending at {at:.0f} s")
zs = [r["z"] for r in rows]; say("C6", min(zs) <= -42 and any(-38 <= z <= -28 for z in zs) and any(q[2] > -25 for q in P["colonies"][2]["at"]), f"she went to {min(zs):.0f} m; living lights on the roof from {max(q[2] for q in P['colonies'][2]['at']):.0f} m")
h0 = next(r for r in rows if r["t"] >= M["hall"]); see = np.array([h0["x"], h0["y"], h0["z"]]); mid = np.array([4., -2., -31.]); W = {k: np.array(v, float) for k, v in P["ways"].items()}; an = sorted(math.degrees(math.atan2(*(w - see)[1::-1])) for w in W.values()); gaps = [(b - a) % 360 for a, b in zip(an, an[1:] + an[:1])]
door = {k: next((round(float(f), 2) for f in np.linspace(1, .55, 10) if clear(see, see + (w - see) * f)), 0) for k, w in W.items()}
say("C7", min(gaps) > 60 and all(v >= .9 for v in door.values()), f"angles apart {[round(g) for g in gaps]}, share of the way to each one in clear sight {door}")
rng = np.random.default_rng(5); n, ok = 0, 0; lost = []
hole = [(0, 0, -6), (10, 6, -8), (-10, -6, -8), (6, -10, -8), (-6, 10, -8)]
while n < 30:
    p = np.array([rng.uniform(-45, 55), rng.uniform(-45, 40), rng.uniform(-42, -24)])
    if not clear(p, mid) and not clear(p, p + [0, 0, -30]) is False: continue
    if not clear(p, mid): continue                 # inside the hall: it sees the hall's middle
    n += 1; s = any(clear(p, h) for h in hole); ok += s; lost += [] if s else [tuple(np.round(p))]
say("C8", ok >= 27, f"the open hole is seen from {ok} of 30 random places; not from {[tuple(float(v) for v in q) for q in lost][:4]}")
h = ev(C, "hold"); lg = ev(C, "let_go"); d = (lg[-1][0] - h[-1][0]) if h and lg else 0; z1 = next((r["z"] for r in rows if lg and r["t"] >= lg[-1][0]), -99); say("C9", 25 <= d <= 90 and z1 > -8, f"ride {d:.0f} s, let go at {z1:.0f} m")
say("C10", C["plug_ms"] < 1, f"new parts {C['plug_ms']:.2f} ms a tick"); print(f"visit {C['secs'] / 60:.1f} min; fails:", fails); sys.exit(1 if fails else 0)
