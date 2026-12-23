#!/usr/bin/env python3
"""Measures two runs of the grey coral trees against sandboxes/grey_trees/PASS.md. Usage: grey_trees_check.py calm.json rushed.json"""
import base64, gzip, json, math, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rest_rule import BUSY, calm_in, measure
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sandboxes", "grey_trees"); P = json.load(open(os.path.join(D, "profile.json")))
C, R = (json.load(open(a)) for a in sys.argv[1:3]); fails = []; rows = [dict(zip(["t", "x", "y", "z", "v", "seen", "light", "step"], r)) for r in C["rows"]]; MC, MR = ({k: t for t, k in q["marks"]} for q in (C, R)); ev = lambda q, k: [e for e in q["events"] if e[1] == k]
def say(k, ok, text): fails.append(k) if not ok else None; print(k, "PASS" if ok else "FAIL", text)
def rock(f):
    raw = gzip.decompress(base64.b64decode(open(os.path.join(D, f)).read())); nv, nt = np.frombuffer(raw[:8], "<i4"); return (np.frombuffer(raw[8:8 + nv * 6], "<i2").reshape(-1, 3) * .01)[np.frombuffer(raw[8 + nv * 9:], "<u2").reshape(-1, 3)]
F = {q[1]["file"]: rock(q[1]["file"]) for q in P["shapes"] if q[0] == "rock"}; T = np.vstack(list(F.values())); E1, E2 = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]; g = P["ground"]; G = np.frombuffer(base64.b64decode(open(os.path.join(D, g["file"])).read()), "<i2").reshape(g["ny"], g["nx"]) * .01
def reach(a, d, far):                              # how far one can see from a along d (a unit vector), `far` at most
    a, d = np.asarray(a, float), np.asarray(d, float); h = np.cross(d, E2); det = (E1 * h).sum(1); ok = abs(det) > 1e-9; f = np.where(ok, 1 / np.where(ok, det, 1), 0)
    s = a - T[:, 0]; u = f * (s * h).sum(1); q = np.cross(s, E1); v = f * (q @ d); t = f * (E2 * q).sum(1); m = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > .01); best = min(far, t[m].min()) if m.any() else far
    w = np.arange(.25, best, .25); p = a + w[:, None] * d; i, j = np.clip((p[:, 0] - g["x0"]).round().astype(int), 0, g["nx"] - 1), np.clip((p[:, 1] - g["y0"]).round().astype(int), 0, g["ny"] - 1); low = p[:, 2] < G[j, i] - .3; return float(w[low.argmax()]) if low.any() else float(best)
def clear(a, b, near=.3): d = np.asarray(b, float) - np.asarray(a, float); n = np.linalg.norm(d); return reach(a, d / n, n) > n - near
W = np.vstack([F["trees_a.b64"], F["trees_b.b64"]]).mean(1); W = W[W[:, 2] > -17.5]; HZ = np.zeros((g["ny"], g["nx"]), bool); HZ[np.clip((W[:, 1] - g["y0"]).round().astype(int), 0, g["ny"] - 1), np.clip((W[:, 0] - g["x0"]).round().astype(int), 0, g["nx"] - 1)] = True
def roof(x0, x1, y0, y1): return 100 * HZ[y0 - g["y0"]:y1 - g["y0"], x0 - g["x0"]:x1 - g["x0"]].mean()      # % of that ground with a crown over it
hall, way_in, way_out = roof(-40, 18, -16, 22), roof(38, 74, 2, 22), roof(-100, -62, -6, 22); say("T1", hall >= 45 and way_in < 25 and way_out < 25, f"crowns over {hall:.0f} % of the hall, {way_in:.0f} % of the way in, {way_out:.0f} % of the way out")
gp = P["gap"]; path = min(math.hypot(r["x"] - gp[0], r["y"] - gp[1]) for r in rows if r["t"] < MC["stump"]); say("T2", 5 <= P["gap_r"] <= 9 and path <= P["gap_r"], f"the gap is {P['gap_r']} m to each side; she passes {path:.1f} m from its middle before she sits")
a, b, c = MR["stump"] - MR["in"], MR["cave"] - MR["stump"], MR["out"] - MR["cave done"]; say("T3", 20 <= a <= 50 and 25 <= b <= 70 and 25 <= c <= 60, f"without stops: to the stump {a:.0f} s, on to the cave {b:.0f} s, out {c:.0f} s; the calm visit {C['secs'] / 60:.1f} min")
s = np.array(P["perch"]["at"]); q = [s + (.0 if n == 0 else 1) * np.array([1.5 * math.cos(n), 1.5 * math.sin(n), 0]) + [0, 0, 1.5] for n in [0] + list(np.arange(1, 7) * math.pi / 3)]; lv = [1.5 - reach(p, (0, 0, -1), 5) for p in q]; head = min(reach(s + [0, 0, .4], (0, 0, 1), 9), 9); eye = s + [0, 0, 1.0]; li, wi = clear(eye, P["perch"]["faces"], .8), clear(eye, (30, 9, -18))
say("T4", max(lv) - min(lv) <= .4 and head >= 2.5 and li and wi, f"the stump is level within {max(lv) - min(lv):.2f} m, {head:.1f} m free over it; sees the lit sand {li}, the way in {wi}")
cv = P["low_cave"]; hid = [not clear(p, cv) for p in (eye, (60, 13, -16), (30, 9, -18))]; seen = max(sum(clear((x, -32.5, -17.2), t, 2.6) for t in P["trunks"]) for x in (50, 53, 56)); fan = [reach((52, -32.5, -17.2), (math.sin(math.radians(q)), math.cos(math.radians(q)), .03), 30) for q in range(-50, 21, 5)]; free = 100 * np.mean(np.array(fan) > 15)
say("T5", all(hid) and seen >= 3 and free >= 45, f"the cave is hidden from {sum(hid)} of 3 places on the way; from inside it {seen} trunks show and {free:.0f} % of its window looks further than 15 m")
def wide(p, d): n = (-d[1], d[0], 0); return reach(p, n, 12) + reach(p, (-n[0], -n[1], 0), 12)
w1, w2 = wide((56.5, -27, -17.4), (0, 1)), wide(P["back"], (1, 0)); say("T6", min(w1, w2) >= 4, f"the cave's doors are {w1:.1f} and {w2:.1f} m wide")
kinds = {q[2].split("/")[0] for q in ev(C, "clip")}; say("T7", len(kinds) >= 4 and len(ev(C, "sample")) >= 1 and len(ev(R, "clip")) <= 2, f"calm: {len(ev(C, 'clip'))} clips of {sorted(kinds)}, {len(ev(C, 'sample'))} taken; rushed: {len(ev(R, 'clip'))} clips")
i_, s_, o_ = calm_in(C, 0, MC["roof"] + 4), calm_in(C, MC["roof"], MC["stump done"]), calm_in(C, MC["glide"], MC["out"]); m_ = measure(C); say("T8", min(i_, s_, o_) >= 12 and m_["longest_busy"] <= BUSY, f"calm {i_:.0f} s on the way in, {s_:.0f} s at the stump, {o_:.0f} s on the glide; longest busy stretch {m_['longest_busy']:.0f} s; {100 * m_['share']:.0f} % of the visit is calm")
say("T9", max(C["stuck_s"], R["stuck_s"]) <= 2 and C["cam_in_rock_s"] + R["cam_in_rock_s"] <= .5, f"stuck {max(C['stuck_s'], R['stuck_s']):.1f} s, something before the camera {C['cam_in_rock_s'] + R['cam_in_rock_s']:.1f} s; late: {[k for _, k in C['marks'] + R['marks'] if 'late' in k]}")
zs = [r["z"] for r in rows]; ups = way = 0; ref = zs[0]
for v in zs:
    if way >= 0 and v < ref - 6: ups += 1; way = -1; ref = v
    elif way <= 0 and v > ref + 6: ups += 1; way = 1; ref = v
    elif (way > 0 and v > ref) or (way < 0 and v < ref): ref = v
say("T10", max(zs) - min(zs) >= 14 and ups >= 2, f"she swims between {min(zs):.0f} and {max(zs):.0f} m, {ups} climbs and dives of 6 m or more")
L = np.array([r["light"] for r in rows]); tt = np.array([r["t"] for r in rows]); far = [np.searchsorted(tt, t + 3) for t in tt]; k = max(max(L[n] / L[j], L[j] / L[n]) for n, j in enumerate(far) if j < len(L) and tt[n] > 2); say("T11", k <= 2.05, f"the light under the roof changes by {k:.2f} times in 3 s at most, between {L.min():.2f} and {L.max():.2f}")
say("T12", C["plug_ms"] < 1, f"new parts {C['plug_ms']:.2f} ms a tick"); say("T13", 0 <= C["depth_off"] < .1, f"the water knows how deep the floor is: off by {C['depth_off']:.2f} m at most"); print(f"visit {C['secs'] / 60:.1f} min; fails:", fails); sys.exit(1 if fails else 0)
