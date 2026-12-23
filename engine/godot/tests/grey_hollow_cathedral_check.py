#!/usr/bin/env python3
"""Measures two runs of the grey hollow Cathedral against sandboxes/grey_hollow_cathedral/PASS.md. Usage: grey_hollow_cathedral_check.py calm.json rushed.json [sculpt.npz]"""
import base64, gzip, json, os, sys
import numpy as np
from rest_rule import measure
from scipy.spatial import cKDTree
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sandboxes", "grey_hollow_cathedral"); P = json.load(open(os.path.join(D, "profile.json"))); FOOT = -39.5
C, R = (json.load(open(a)) for a in sys.argv[1:3]); fails = []; KEY = ["t", "x", "y", "z", "v", "seen", "kinds", "st", "trust", "_", "sky", "step"]
rows = [dict(zip(KEY, r)) for r in C["rows"]]; MC, MR = ({k: t for t, k in q["marks"]} for q in (C, R))
def steps(q):                                      # the largest change of light within 3 s of swimming (Gary 23:03Z "Transitions are important yes")
    r = [(a[0], max(a[9], .02)) for a in q["rows"] if a[0] > 3]; w = (0, 0)
    for i, (t, l) in enumerate(r):
        j = next((b for u, b in r[i:i + 40] if u >= t + 3), None)
        if j: w = max(w, (max(l, j) / min(l, j), t))
    return w
def say(k, ok, text): fails.append(k) if not ok else None; print(k, "PASS" if ok else "FAIL", text)
def rock(f):
    raw = gzip.decompress(base64.b64decode(open(os.path.join(D, f)).read())); nv, nt = np.frombuffer(raw[:8], "<i4"); return np.frombuffer(raw[8:8 + nv * 6], "<i2").reshape(-1, 3) * .01, np.frombuffer(raw[8 + nv * 9:], "<u2").reshape(-1, 3).astype(int)
(so, st), (ho, ht) = rock("sculpt.b64"), rock("hall.b64"); T = np.concatenate([so[st], ho[ht]]); E1, E2 = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
def hit(a, b):                                     # share of the way from a to b before the first rock (1 = clear)
    a = np.array(a, float) + [0, 0, FOOT]; d = np.array(b, float) + [0, 0, FOOT] - a; h = np.cross(d, E2); det = (E1 * h).sum(1); f = np.where(abs(det) > 1e-9, 1 / np.where(abs(det) > 1e-9, det, 1), 0); s = a - T[:, 0]; u = f * (s * h).sum(1); q = np.cross(s, E1); v = f * (q @ d); t = f * (E2 * q).sum(1)
    m = (u >= 0) & (v >= 0) & (u + v <= 1) & (t > .002) & (f != 0); return float(min(t[m].min() if m.any() else 9, 9))
if len(sys.argv) > 3:
    q = np.load(sys.argv[3]); p, t = q["p"].astype(float), q["i"].astype(int); p = p + [0, 0, FOOT]; area = lambda a, b: float(np.linalg.norm(np.cross(a[b[:, 1]] - a[b[:, 0]], a[b[:, 2]] - a[b[:, 0]]), axis=1).sum() * .5); r = np.random.default_rng(1); w = r.dirichlet([1, 1, 1], len(t) * 160)[:, :, None]
    # the cut is measured without the underside, which lies in the sand
    far = cKDTree((p[t].repeat(160, 0) * w).sum(1)).query(so)[0]; kept = (cKDTree(p).query(so)[0] < .02).mean(); lie = lambda a, b: b[~((a[b][:, :, 2].max(1) < FOOT + .5) & (abs(np.cross(a[b[:, 1]] - a[b[:, 0]], a[b[:, 2]] - a[b[:, 0]])[:, 2]) > .8 * np.linalg.norm(np.cross(a[b[:, 1]] - a[b[:, 0]], a[b[:, 2]] - a[b[:, 0]]), axis=1)))]; cut = 1 - area(so, lie(so, st)) / area(p, lie(p, t)); say("H1", cut <= .05 and far.max() < .25, f"{cut * 100:.1f} % of the face cut away; {kept * 100:.0f} % of the points are the sculpt's own, the rest lie on its cut edges (furthest from its face {far.max():.2f} m, the measure's own grain)")
inside = MC["out again"] - MC["in"]; late = [k for q in (C, R) for t, k in q["marks"] if "late" in k]; low = [min(a[3] for a in q["rows"]) - FOOT for q in (C, R)]; say("H2", "done" in MC and "done" in MR and not late and low[0] < -9 and low[1] < -4, f"both visitors came in by the tall gate, went down ({low[0]:.0f} and {low[1]:.0f} m under the sand) and out by the low one; stops never reached: {len(late)}")
big = P["stars"][0]; ray = lambda z: (big[0] + .155 * (big[2] - FOOT - z), big[1] + .189 * (big[2] - FOOT - z), z); seat = ray(-11.0); tall = hit(seat, (-16.5, 10.8, 30)) * 45 + 2; wide = [(hit((-12, 11, -8), (-12 + 40 * c, 11 + 40 * s_, -8)) + hit((-12, 11, -8), (-12 - 40 * c, 11 - 40 * s_, -8))) * 40 for c, s_ in ((1, 0), (.7, .7), (0, 1), (.7, -.7))]; say("H3", tall >= 20 and max(wide) >= 13.5, f"{tall:.0f} m from the floor to the roof, {min(wide):.0f} to {max(wide):.0f} m across; the door is 4.5 m")
say("H4", inside >= 60 and MR["out again"] - MR["in"] <= 60, f"calm {inside:.0f} s inside, rushed {MR['out again'] - MR['in']:.0f} s")
k = [r["kinds"] <= 1 for r in rows if MC["in"] + 3 < r["t"] < MC["out again"]]; say("H5", np.mean(k) >= .9 and not P["items"], f"one kind or none in sight {np.mean(k) * 100:.0f} % of the time inside")
see = {"the light, where she comes in": hit((-6.5, 4.5, -5.5), ray(-6.0)) >= 1, "the pale place, where she comes in": hit((-6.5, 4.5, -5.5), ray(-11.0)) >= 1, "open sea, from the pale place": hit(seat, ray(40.0)) >= 1, "from the ledge the pale place": hit((.8, 13.8, -7.6), ray(-11.0)) >= .97, "from the ledge the light": hit((.8, 13.8, -7.6), ray(-5.0)) >= 1, "the far wall, where she comes in": hit((-6.5, 4.5, -5.5), (-6.5 - 26, 4.5 + 18, -9)) * 31.8 >= 18}
say("H6", all(see.values()), f"in clear sight: {see}")
bad = sum(.1 for q in (C, R) for t, k in q["marks"] if "rock" in k and t > .5); say("H7", max(C["stuck_s"], R["stuck_s"]) <= 2 and bad <= 1, f"stuck {max(C['stuck_s'], R['stuck_s']):.1f} s, rock before the camera {bad:.1f} s in both runs")
big_ = [steps(q) for q in (C, R)]; say("H9", max(b[0] for b in big_) <= 2.05, "largest change of light within 3 s: " + ", ".join(f"{b[0]:.1f} times at {b[1]:.0f} s" for b in big_))
m_ = measure(C); say("H10", m_["share"] >= .7, f"calm {m_['share'] * 100:.0f} % of the visit")
say("H8", C["plug_ms"] < 1, f"new parts {C['plug_ms']:.2f} ms a tick"); print("fails:", fails); sys.exit(1 if fails else 0)
