#!/usr/bin/env python3
"""Measures two runs of the grey low way against sandboxes/grey_low_way/PASS.md. Usage: grey_low_way_check.py calm.json rushed.json"""
import base64, gzip, json, math, os, sys
import numpy as np
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sandboxes", "grey_low_way"); P = json.load(open(os.path.join(D, "profile.json")))
C, R = (json.load(open(a)) for a in sys.argv[1:3]); fails = []
KEY = ["t", "x", "y", "z", "v", "seen", "sharks", "sweepers", "ray_state", "ray_trust", "sky", "step"]
rows = [dict(zip(KEY, r)) for r in C["rows"]]; MC, MR = ({k: t for t, k in q["marks"]} for q in (C, R)); ev = lambda q, k: [e for e in q["events"] if e[1] == k]
def say(k, ok, text): fails.append(k) if not ok else None; print(k, "PASS" if ok else "FAIL", text)
def rock(f):
    raw = gzip.decompress(base64.b64decode(open(os.path.join(D, f)).read())); nv, nt = np.frombuffer(raw[:8], "<i4"); return (np.frombuffer(raw[8:8 + nv * 6], "<i2").reshape(-1, 3) * .01)[np.frombuffer(raw[8 + nv * 9:], "<u2").reshape(-1, 3)]
T = np.vstack([rock(q[1]["file"]) for q in P["shapes"] if q[0] == "rock"]); E1, E2 = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
g = P["ground"]; G = np.frombuffer(base64.b64decode(open(os.path.join(D, g["file"])).read()), "<i2").reshape(g["ny"], g["nx"]) * .01
def clear(a, b):                                   # neither rock nor ground between two points
    a = np.asarray(a, float); d = np.asarray(b, float) - a; h = np.cross(d, E2); det = (E1 * h).sum(1); ok = abs(det) > 1e-9; f = np.where(ok, 1 / np.where(ok, det, 1), 0)
    s = a - T[:, 0]; u = f * (s * h).sum(1); q = np.cross(s, E1); v = f * (q @ d); t = f * (E2 * q).sum(1)
    if (ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > .002) & (t < .998)).any(): return False
    w = a + np.linspace(.01, .99, 80)[:, None] * d; i, j = np.clip((w[:, 0] - g["x0"]).round().astype(int), 0, g["nx"] - 1), np.clip((w[:, 1] - g["y0"]).round().astype(int), 0, g["ny"] - 1); return bool((w[:, 2] > G[j, i] - .3).all())
mid, way = (113, 16, -15), P["gate"]; near = [q for c in P["colonies"] for q in c["at"][:1] if math.hypot(q[0] - way[0], q[1] - way[1]) < 7]
say("L1", clear(mid, way) and math.dist(mid, way) >= 12 and near, f"clear line to the gate over {math.dist(mid, way):.0f} m; {len(near)} colony beside it")
a, b = MR["cave door"] - MR["crack"], MR["top"] - MR["cave door"]; say("L2", 15 <= a <= 40 and 40 <= b <= 90, f"without stops: crack to the cave's door {a:.0f} s, door to the Chimney's top {b:.0f} s; the calm visit takes {MC['top'] - MC['crack']:.0f} s for both")
door, seat, beam = (33.5, -22.2, -15.6), P["seat"], P["beam"]; s2 = seat
say("L3", clear(door, beam) and all(clear(s2, q) for q in (beam, P["door_in"], P["door_out"])), f"door sees the beam {clear(door, beam)}; seat sees beam {clear(s2, beam)}, way in {clear(s2, P['door_in'])}, way out {clear(s2, P['door_out'])}")
kinds = {e[2].split("/")[0] for e in ev(C, "clip")}; rk = ev(R, "clip"); say("L4", len(kinds) >= 4 and len(ev(C, "sample")) >= 1 and len(rk) <= 1, f"calm: {len(ev(C, 'clip'))} clips of {sorted(kinds)}, {len(ev(C, 'sample'))} taken; rushed: {len(rk)} clips")
worst, at, last = 0, 0, rows[0]["t"]
for r in rows:
    if r["seen"]: last = r["t"]
    elif r["t"] - last > worst: worst, at = r["t"] - last, r["t"]
say("L5", worst <= 12, f"longest stretch with nothing alive on screen {worst:.1f} s, ending at {at:.0f} s")
lowest = min(q[2] for c in P["colonies"] if c["kind"] == "rest" for q in c["at"]); light = max(q[2] for c in P["colonies"] if c["kind"] == "roof" for q in c["at"]); say("L6", lowest <= -17 and -12 <= seat[2] <= -9 and light > -8, f"sleepers at {lowest:.0f} m, the seat at {seat[2]:.0f}, sweepers up to {light:.1f}")
say("L7", max(C["stuck_s"], R["stuck_s"]) <= 2 and C["cam_in_rock_s"] + R["cam_in_rock_s"] <= .5, f"stuck {max(C['stuck_s'], R['stuck_s']):.1f} s, rock before the camera {C['cam_in_rock_s'] + R['cam_in_rock_s']:.1f} s")
ins = [r["sky"] for r in rows if MC["in"] + 2 < r["t"] < MC["out"]]; top = [r["sky"] for r in rows if r["t"] > MC["top"] + 1.5]; say("L8", np.median(ins) < .35 and max(top) > .85, f"sky over what she looks at: {np.median(ins):.2f} in the cave (up to {max(ins):.2f}), {max(top):.2f} at the Chimney's top")
al = np.array(P["along"]); out = [q for q in P["line"] if abs((np.array(q[:2]) - P["cave_at"][:2]) @ al) > 19 and math.dist(q[:2], P["chimney"][:2]) > 10]; o = [clear((q[0], q[1], q[2] + 1.5), (q[0], q[1], -.2)) for q in out]; far = max(min(math.dist(q[:2], p[:2]) for p, y in zip(out, o) if y) for q in out); say("L9", np.mean(o) >= .8 and far <= 10, f"{sum(o)} of {len(o)} places along the crack are open to the surface, and nowhere is she more than {far:.0f} m from one")
def wide(q, h):                                     # free width across the crack, h over its floor
    k = min(range(1, len(P["line"]) - 1), key=lambda i: math.dist(P["line"][i][:2], q[:2])); d = np.array(P["line"][k + 1][:2]) - np.array(P["line"][k - 1][:2]); d /= np.hypot(*d); n = np.array([-d[1], d[0]]); w = 0
    for s_ in (-1, 1):
        for r_ in np.arange(.25, 9, .25):
            if not clear((*q[:2], q[2] + h), (*(np.array(q[:2]) + n * s_ * r_), q[2] + h)): break
        w += r_
    return w
def inside(p):                                      # within a rock (one jammed overhead): an odd number of walls straight up
    h = np.cross([0, 0, 1.0], E2); det = (E1 * h).sum(1); ok = abs(det) > 1e-9; f = np.where(ok, 1 / np.where(ok, det, 1), 0); s = np.array([p[0] + .013, p[1] + .007, p[2]]) - T[:, 0]
    u = f * (s * h).sum(1); q = np.cross(s, E1); v = f * q[:, 2]; t = f * (E2 * q).sum(1); return int((ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 0)).sum()) % 2 == 1
W = [wide(q, h) for q in P["narrows"] for h in (2, 5) if not inside((*q[:2], q[2] + h))]; say("L11", max(W) <= 4.6 and min(W) >= 2.4, f"the narrows are {min(W):.1f} to {max(W):.1f} m wide over {math.dist(P['narrows'][0], P['narrows'][-1]):.0f} m")
sand = [q for q in P["ground"]["trail"] if math.dist(q[:2], mid[:2]) > 2 and q[0] > way[0] - 1 and q[0] < 116]; o = [clear(mid, (q[0], q[1], G[int(round(q[1] - g["y0"])), int(round(q[0] - g["x0"]))] + .6)) for q in sand]; say("L12", np.mean(o) >= .8, f"{sum(o)} of {len(o)} places on the pale sand between her and the gate are in sight")
# what kind of space she is in on the way from the cave to the Chimney: under a roof, tight (under 6 m across), wide (over 10 m) or between; the rushed run, once every half second
KR = [dict(zip(KEY, r)) for r in R["rows"]]; kinds_, t0, run, worst, at = [], None, None, 0, 0
for r in KR:
    if not MR["out"] <= r["t"] <= MR["chimney"] or (kinds_ and r["t"] - kinds_[-1][0] < .5): continue
    p = (r["x"], r["y"], r["z"]); w = wide(p, .0); k = "roof" if not clear(p, (p[0], p[1], -.2)) else "tight" if w < 6 else "wide" if w > 10 else "between"; kinds_.append((r["t"], k, round(w, 1)))
for t, k, _ in kinds_:
    if k != run: run, t0 = k, t
    if t - t0 > worst: worst, at = t - t0, t
if "-v" in sys.argv: print(kinds_)
seq = [k for i, (_, k, _) in enumerate(kinds_) if i == 0 or kinds_[i - 1][1] != k]; it = iter(seq); order = all(k in it for k in ("tight", "wide", "tight", "roof", "wide")); say("L13", worst <= 6 and order, f"from the cave to the Chimney without stops {MR['chimney'] - MR['out']:.0f} s, longest in one kind of space {worst:.1f} s; in turn: {', '.join(seq)}")
th = P["throat"]; f = lambda q, h: (q[0], q[1], q[2] + h); a, b = clear(P["bowl"], f(th[0], 2)), clear(f(th[-1], 2.4), P["chimney_door"]); say("L14", a and b, f"the dark door is in sight from the hollow {a} ({math.dist(P['bowl'][:2], th[0][:2]):.0f} m), the Chimney's door from the end of the dark {b} ({math.dist(th[-1][:2], P['chimney_door'][:2]):.0f} m)")
say("L10", C["plug_ms"] < 1, f"new parts {C['plug_ms']:.2f} ms a tick"); print(f"visit {C['secs'] / 60:.1f} min; fails:", fails); sys.exit(1 if fails else 0)
