#!/usr/bin/env python3
"""Measures two runs of the grey edge against sandboxes/grey_edge/PASS.md. Usage: grey_edge_check.py calm.json rushed.json"""
import base64, gzip, json, math, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rest_rule import BUSY, calm_in, measure
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sandboxes", "grey_edge"); P = json.load(open(os.path.join(D, "profile.json")))
C, R = (json.load(open(a)) for a in sys.argv[1:3]); fails = []
KEY = ["t", "x", "y", "z", "v", "seen", "sharks", "sweepers", "whale", "trust", "sky", "step"]
rows = [dict(zip(KEY, r)) for r in C["rows"]]; MC, MR = ({k: t for t, k in q["marks"]} for q in (C, R)); ev = lambda q, k: [e for e in q["events"] if e[1] == k]
def say(k, ok, text): fails.append(k) if not ok else None; print(k, "PASS" if ok else "FAIL", text)
def rock(f):
    raw = gzip.decompress(base64.b64decode(open(os.path.join(D, f)).read())); nv, nt = np.frombuffer(raw[:8], "<i4"); return (np.frombuffer(raw[8:8 + nv * 6], "<i2").reshape(-1, 3) * .01)[np.frombuffer(raw[8 + nv * 9:], "<u2").reshape(-1, 3)]
T = np.vstack([rock(q[1]["file"]) for q in P["shapes"] if q[0] == "rock"]); E1, E2 = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
g = P["ground"]; G = np.frombuffer(base64.b64decode(open(os.path.join(D, g["file"])).read()), "<i2").reshape(g["ny"], g["nx"]) * .01
def reach(a, d, far):                              # how far one can see from a along d (a unit vector), `far` at most
    a, d = np.asarray(a, float), np.asarray(d, float); h = np.cross(d, E2); det = (E1 * h).sum(1); ok = abs(det) > 1e-9; f = np.where(ok, 1 / np.where(ok, det, 1), 0)
    s = a - T[:, 0]; u = f * (s * h).sum(1); q = np.cross(s, E1); v = f * (q @ d); t = f * (E2 * q).sum(1); m = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > .01); best = min(far, t[m].min()) if m.any() else far
    w = np.arange(.25, best, .25); p = a + w[:, None] * d; i, j = np.clip((p[:, 0] - g["x0"]).round().astype(int), 0, g["nx"] - 1), np.clip((p[:, 1] - g["y0"]).round().astype(int), 0, g["ny"] - 1); low = p[:, 2] < G[j, i] - .3; return float(w[low.argmax()]) if low.any() else float(best)
def clear(a, b): d = np.asarray(b, float) - np.asarray(a, float); n = np.linalg.norm(d); return reach(a, d / n, n) > n - .3
st = P["stones"]; hop = [math.dist(a[:2], b[:2]) for a, b in zip([P["spawn"]["at"]] + st, st + [P["gap"]])]; s_ = [clear((a[0] - 6, (a[1] + b[1]) / 2, a[2] + 1.0), (b[0] + 4.6, b[1], b[2] + 1)) for a, b in zip(st, st[1:])]
say("E1", all(s_) and max(hop[1:]) <= 30, f"the next stone is in clear sight from {sum(s_)} of {len(s_)}, {max(hop[1:]):.0f} m apart at most; the gate from the gap {clear(P['gap'], P['gate'])}")
a, b = MR["gate"] - MR["slide"], MR["out"] - MR["edge"]; say("E2", 30 <= a <= 60 and 30 <= b <= 75, f"without stops: slide to gate {a:.0f} s, edge to the shaft's top {b:.0f} s; the calm visit {C['secs'] / 60:.1f} min")
e = P["tongue_end"]; az = np.radians(np.arange(180 - 60, 180 + 61, 10)); o = [reach(e, (math.cos(q), math.sin(q), 0), 60) for q in az]; dn = [reach((e[0] - d, e[1], e[2]), (0, 0, -1), 60) for d in (4, 6, 8)]; say("E3", min(o) >= 55 and min(dn) >= 25, f"from the end of the tongue open water for {min(o):.0f} m or more over 120 degrees, and {min(dn):.0f} m or more under her a stroke further out")
say("E4", not clear(e, P["hollow"]) and not clear(P["gate"], P["hollow"]) and clear(P["curtain"], P["hollow"]), f"the hollow is hidden from the gate {not clear(P['gate'], P['hollow'])} and the tongue {not clear(e, P['hollow'])}, in sight from behind the falling sand {clear(P['curtain'], P['hollow'])}")
def round_(p): return [2 * min(reach(p, (math.cos(q), math.sin(q), 0), 6) for q in (h, h + math.pi)) for h in np.radians(np.arange(0, 180, 22.5))]
sh = [min(round_(p)) for p in P["shaft"][1:]]; see = clear((-24, 7.5, -18.0), (P["shaft"][0][0], P["shaft"][0][1], -23.5)); say("E5", min(sh) >= 4.2 and np.median(sh) >= 5.0 and see and clear(P["shaft"][-1], P["shaft"][0]), f"the shaft is {min(sh):.1f} m across at its narrowest, {np.median(sh):.1f} m usually; its top is seen on the way to the gate {see}")
w = P["window"][1]; gt = (P["gate"][0], P["gate"][1] + 2, P["gate"][2] - 1); a, b, c = clear(w, gt), clear((w[0] - 2.5, *w[1:]), P["whale"]), reach(w, (0, 0, 1), 9); say("E6", a and b and c <= 4, f"from the window she sees the gate {a} and the whale's way {b}; rock {c:.1f} m over her")
kinds = {q[2].split("/")[0] for q in ev(C, "clip")}; rk = ev(R, "clip"); say("E7", len(kinds) >= 5 and "humpback" in kinds and len(ev(C, "sample")) >= 1 and len(rk) <= 2 and not any("turning" in q[2] for q in rk), f"calm: {len(ev(C, 'clip'))} clips of {sorted(kinds)}, {len(ev(C, 'sample'))} taken; rushed: {len(rk)} clips")
worst, at, last = 0, 0, rows[0]["t"]
for r in rows:
    if r["seen"]: last = r["t"]
    elif r["t"] - last > worst: worst, at = r["t"] - last, r["t"]
down = calm_in(C, MC["top done"], MC["curtain"]); sill = calm_in(C, MC["gate"], MC["edge done"]); m_ = measure(C)
say("E8", worst <= 30 and down >= 12 and sill >= 12 and m_["longest_busy"] <= BUSY, f"white space: {calm_in(C, 0, MC['gate']):.0f} s down the slide, {sill:.0f} s at the edge (blue water, then one whale), {down:.0f} s down the wall; longest busy stretch {m_['longest_busy']:.0f} s; {100 * m_['share']:.0f} % of the visit is calm; longest with nothing alive at all {worst:.0f} s")
say("E9", max(C["stuck_s"], R["stuck_s"]) <= 2 and C["cam_in_rock_s"] + R["cam_in_rock_s"] <= .5, f"stuck {max(C['stuck_s'], R['stuck_s']):.1f} s, rock before the camera {C['cam_in_rock_s'] + R['cam_in_rock_s']:.1f} s")
sky = lambda a, b: [r["sky"] for r in rows if a < r["t"] < b]; h_ = sky(MC["hollow"] + 2, MC["bench done"]); t_ = sky(MC["top"], MC["top done"]); say("E10", np.median(h_) < .3 and max(t_) > .85, f"sky over what she looks at: {np.median(h_):.2f} in the hollow, {max(t_):.2f} on top of the Arch")
zs = [r["z"] for r in rows if r["t"] > MC["gate"]]; ups = 0; ref = zs[0]; way = 0
for v in zs:
    if way >= 0 and v < ref - 6: ups += 1; way = -1; ref = v
    elif way <= 0 and v > ref + 6: ups += 1; way = 1; ref = v
    elif (way > 0 and v > ref) or (way < 0 and v < ref): ref = v
say("E11", max(zs) - min(zs) >= 40 and ups >= 3, f"she swims between {min(zs):.0f} and {max(zs):.0f} m, {ups} climbs and dives of 6 m or more after the gate")
say("E12", C["plug_ms"] < 1, f"new parts {C['plug_ms']:.2f} ms a tick"); say("E13", 0 <= C["depth_off"] < .1, f"the water knows how deep the floor is: off by {C['depth_off']:.2f} m at most"); print(f"visit {C['secs'] / 60:.1f} min; fails:", fails); sys.exit(1 if fails else 0)
