#!/usr/bin/env python3
"""Measures two runs of the grey home caves against sandboxes/grey_home_caves/PASS.md. Usage: grey_home_caves_check.py calm.json rushed.json"""
import base64, gzip, json, math, os, sys
import numpy as np
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sandboxes", "grey_home_caves"); P = json.load(open(os.path.join(D, "profile.json")))
C, R = (json.load(open(a)) for a in sys.argv[1:3]); fails = []
KEY = ["t", "x", "y", "z", "v", "seen", "sharks", "trust", "turtle_state", "turtle_trust", "sky", "step"]
rows, fast = ([dict(zip(KEY, r)) for r in q["rows"]] for q in (C, R)); MC, MR = ({k: t for t, k in q["marks"]} for q in (C, R)); ev = lambda q, k: [e for e in q["events"] if e[1] == k]
def say(k, ok, text): fails.append(k) if not ok else None; print(k, "PASS" if ok else "FAIL", text)
tri = []
for kind, a, _, _ in P["shapes"]:
    if kind != "rock": continue
    raw = gzip.decompress(base64.b64decode(open(os.path.join(D, a["file"])).read())); nv, nt = np.frombuffer(raw[:8], "<i4"); V = np.frombuffer(raw[8:8 + nv * 6], "<i2").reshape(-1, 3) * .01; tri.append(V[np.frombuffer(raw[8 + nv * 9:], "<u2").reshape(-1, 3)])
T = np.concatenate(tri); E1, E2 = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]; g = P["ground"]; G = np.frombuffer(base64.b64decode(open(os.path.join(D, g["file"])).read()), "<i2").reshape(g["ny"], g["nx"]) * .01
def clear(a, b):                                   # neither rock nor ground between two points
    a = np.asarray(a, float); d = np.asarray(b, float) - a; h = np.cross(d, E2); det = (E1 * h).sum(1); ok = abs(det) > 1e-9; f = np.where(ok, 1 / np.where(ok, det, 1), 0)
    s = a - T[:, 0]; u = f * (s * h).sum(1); q = np.cross(s, E1); v = f * (q @ d); t = f * (E2 * q).sum(1)
    if (ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > .002) & (t < .998)).any(): return False
    w = a + np.linspace(.01, .99, 80)[:, None] * d; i, j = np.clip((w[:, 0] - g["x0"]).round().astype(int), 0, g["nx"] - 1), np.clip((w[:, 1] - g["y0"]).round().astype(int), 0, g["ny"] - 1)
    h = G[j, i]; over = (w[:, 2] > h)[h > -300]; return len(over) == 0 or bool(over.all() or not over.any())      # the reef's ground lies over the caves: only going through it counts
ROOMS = [("entrance", "gallery"), ("gallery", "skylight"), ("skylight", "sand"), ("sand", "black"), ("glow", "squeeze")]
per = {a: [r for r in rows if MC[a] <= r["t"] < MC[b]] for a, b in ROOMS}; hgt = {a: (min(r["z"] for r in q), max(r["z"] for r in q)) for a, q in per.items()}; stay = {a: MC[b] - MC[a] for a, b in ROOMS}
say("H1", all(b - a >= 4 for a, b in hgt.values()) and sum(b - a >= 6 for a, b in hgt.values()) >= 3, "heights she swims in each room: " + ", ".join(f"{k} {a:.0f} to {b:.0f} m" for k, (a, b) in hgt.items()))
say("H2", all(v >= 30 for v in stay.values()), "time in each room: " + ", ".join(f"{k} {v:.0f} s" for k, v in stay.items()))
def sky(a, b, f=np.median): q = [r["sky"] for r in rows if MC[a] + 1 < r["t"] < MC[b]]; return float(f(q)) if q else -1
s = {"skylight, top of the cone": sky("top", "top done", np.max), "sand": sky("sand", "black"), "black": sky("black", "glow", np.max), "glow": sky("glow", "squeeze", np.max), "gallery": sky("gallery", "skylight")}
say("H3", s["skylight, top of the cone"] >= .5 and s["black"] <= .02 and s["glow"] <= .02 and s["gallery"] <= .3, "sky over what she looks at: " + ", ".join(f"{k} {v:.2f}" for k, v in s.items()))
a, b = MR["ledge"] - MR["entrance"], MC["ledge"] - MC["mouth"]; say("H4", a <= 130 and 270 <= b <= 480, f"rushed from the first room to the ledge {a:.0f} s; calm from the mouth to the ledge {b / 60:.1f} min")
dark = [r["trust"] for r in fast if MR["glow"] <= r["t"] < MR["squeeze"]]; say("H5", MC["lit"] - MC["still"] <= 25 and max(dark) < .5, f"she is still: the roof is lit after {MC['lit'] - MC['still']:.0f} s; for the rushed visitor it never trusts more than {max(dark):.2f}")
L = P["rooms"]["ledge"]; eye = (51, -27.5, -22); say("H6", clear(eye, P["beam"]), f"from the ledge's edge the beam {math.dist(eye, P['beam']):.0f} m away is in clear sight: {clear(eye, P['beam'])}")
worst, at, last = 0, 0, rows[0]["t"]
for r in rows:
    if r["seen"]: last = r["t"]
    elif MC["entrance"] < r["t"] < MC["ledge"] and r["t"] - max(last, MC["entrance"]) > worst: worst, at = r["t"] - max(last, MC["entrance"]), r["t"]
say("H7", worst <= 14, f"longest stretch inside with nothing alive on screen {worst:.1f} s, ending at {at:.0f} s")
bad = sum(.1 for q in (C, R) for t, k in q["marks"] if "rock" in k and t > .5); say("H8", max(C["stuck_s"], R["stuck_s"]) <= 2 and bad <= 1.0, f"stuck {max(C['stuck_s'], R['stuck_s']):.1f} s, rock before the camera {bad:.1f} s in both runs")
top = P["cone_top"]; up = [clear((top[0] + x, top[1] + y, top[2] + 1), (top[0] + x * .5 - 0, top[1] + y * .5, -.2)) for x, y in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1))]; ring = [r for r in rows if MC["skylight"] <= r["t"] < MC["top"]]; o = [clear((r["x"], r["y"], r["z"]), (top[0], top[1], top[2] + 2.5)) for r in ring[::20]]
say("H9", all(up) and np.mean(o) >= .7, f"from the cone's top she can leave to the surface, {sum(up)} of 5 lines free; the light over the cone is in sight from {np.mean(o) * 100:.0f} % of her round")
kinds = {e[2].split("/")[0] for e in ev(C, "clip")}; rk = ev(R, "clip"); say("H10", len(kinds) >= 5 and len(ev(C, "sample")) >= 1 and len(rk) <= 1, f"calm: {len(ev(C, 'clip'))} clips of {sorted(kinds)}, {len(ev(C, 'sample'))} taken; rushed: {len(rk)} clips")
door = {"gallery": (-116, 21.5, -19), "skylight": (-79, 43.5, -21), "sand": (-45, 35, -20.5), "glow": (-9, -9, -22.5)}; star = {"gallery": (*P["columns"][2][:2], None), "skylight": (top[0], top[1], top[2] + 2), "sand": (-31, 20, -20), "glow": (6, -20, -17)}; star["gallery"] = (star["gallery"][0] - 3.2, star["gallery"][1] - 2, -19)
v = {k: clear(door[k], star[k]) for k in door}; say("H11", all(v.values()), f"what the room is for is in clear sight from its door: {v}")
say("H12", C["plug_ms"] < 1, f"new parts {C['plug_ms']:.2f} ms a tick"); print(f"visit {C['secs'] / 60:.1f} min; fails:", fails); sys.exit(1 if fails else 0)
