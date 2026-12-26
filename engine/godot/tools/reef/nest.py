#!/usr/bin/env python3
"""nest.py 0.2.0 (reef thread, 26 Dec 2026): places for giant clams and mushroom corals in a picture's scene.
  clams      in a free pocket of the rock between corals: the flattest open stone that has corals on most sides, its lower third in the rock, one to a view, its long lips turned across the slope
  mushrooms  a family of five to eight in the corner between a stone's foot and the sand: one large old disc leaning on the stone, small ones thrown round it, tilted and part sunk, dead coral sticks between them
usage: nest.py scene.json out.json VERSION [--near x,y,radius] [--clams 1] [--families 2] [--clam_paint violet] [--family_paint jade: plum ones read as pink pebbles from 6 m]     run in engine/godot; adds them to "reef" and prints each place
"""
import argparse, json, os, sys
import numpy as np
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from carpet import stone, sand, normals
from perch import points
DIR = "assets/world/lagoon_keyframe/style_nemo/"; CLAM = {"a": .60, "b": .55, "c": .63}; DISC = {"a": .098, "b": .070, "c": .172}


def frame(up, turn, k): up = up / np.linalg.norm(up); u = np.cross([np.cos(turn), np.sin(turn), 0], up); u /= np.linalg.norm(u); return np.c_[u, np.cross(up, u), up] * k


def put(s, file, start, M, p):      # one more colony of a file; a file has one row
    r = next((r for r in s["reef"] if r["file"] == file), None)
    if r is None: r = {"file": file, "start": start, "solid": True, "to": 0, "at": [], "light": []}; s["reef"].append(r)
    r["at"].append(np.c_[M, p].round(5).ravel().tolist())
    if "light" in r: r["light"].append(.75)


def main():
    q = argparse.ArgumentParser(); q.add_argument("scene"); q.add_argument("out"); q.add_argument("version", help="version of the clams"); q.add_argument("--near"); q.add_argument("--clams", type=int, default=1); q.add_argument("--families", type=int, default=2); q.add_argument("--clam_paint", default="violet"); q.add_argument("--family_paint", default="jade"); q.add_argument("--discs", default="v253", help="version of the mushroom corals"); q.add_argument("--stick", type=float, nargs=2, default=(.6, 1.35)); q.add_argument("--seed", type=int, default=1); o = q.parse_args()
    s = json.load(open(o.scene)); g = np.random.default_rng(o.seed); near = np.array([float(x) for x in o.near.split(",")]) if o.near else np.array([0, 0, 60.]); inside = lambda P, more=0: np.hypot(P[:, 0] - near[0], P[:, 1] - near[1]) < near[2] + more; mesh, C = {}, []
    for x in s["reef"]:
        if not x["at"]: continue
        f = x["file"].replace(".glb", "_l2.glb"); P = mesh.setdefault(f, points(f if os.path.exists(f) else x["file"]))
        for m in x["at"]: M = np.array(m).reshape(3, 4); Q = P @ M[:, :3].T + M[:, 3]; C.append(Q[inside(Q, 2)])
    for x in s["soft"]:      # anemones, soft corals and feather stars need their room as well, with some to sway in
        P = mesh.setdefault(x["kind"], points("assets/life/soft/%s/soft_LOD2.glb" % x["kind"])) * [1.15, 1.15, 1]
        for m in x["at"]: M = np.array(m).reshape(3, 4); Q = P @ M[:, :3].T + M[:, 3]; C.append(Q[inside(Q, 2)])
    C = np.concatenate(C); T = cKDTree(C); R, N = [], []
    for x in s["stones"]: V, F = stone(x["piece"], x["at"]); n = normals(V, F); k = inside(V, 2); R.append(V[k]); N.append(n[k])
    R, N = np.concatenate(R), np.concatenate(N); K = cKDTree(R); ground = sand(R)
    # clams
    i = np.where(inside(R) & (N[:, 2] > .55) & (R[:, 2] > ground + .15))[0]; i = g.choice(i, min(len(i), 6000), replace=False); d = T.query(R[i])[0]; score = []
    for k, r in zip(i, d):
        if r < .19: score.append(-9); continue
        b = C[T.query_ball_point(R[k], .75)]; a = np.arctan2(b[:, 1] - R[k, 1], b[:, 0] - R[k, 0]); sides = len(np.unique((a * 8 / 6.2832).astype(int))) / 8 if len(b) else 0; flat = N[K.query_ball_point(R[k], .2)].mean(0); score.append(min(r, .30) * 3 + sides + np.linalg.norm(flat) + .5 * flat[2] - (1 if len(b) and (b[np.hypot(b[:, 0] - R[k, 0], b[:, 1] - R[k, 1]) < .2, 2] > R[k, 2] + .1).any() else 0))      # open above it
    got = []
    for k in np.argsort(-np.array(score)):
        if len(got) == o.clams or score[k] < 0: break
        p = R[i[k]]
        if any(np.linalg.norm(p - h) < 6 for h in got): continue
        up = N[K.query_ball_point(p, .2)].mean(0) + [0, 0, .5]; shape = "acb"[len(got) % 3]; size = min(1.06, max(.90, 2.3 * d[k] / CLAM[shape])); M = frame(up, np.arctan2(up[1], up[0]) + g.normal(0, .35), size); put(s, DIR + "kf_kit_clam_%s_%s_%s.glb" % (o.clam_paint, shape, o.version), [0, 2.4, 5, 10, 16], M, p - M[:, 2] * CLAM[shape] * .06); got.append(p); print("clam", shape, p.round(2), "free %.2f m" % d[k], "size %.2f" % size)
    # mushroom families: where a stone meets the sand, never out on the open sand
    foot = np.where(inside(R) & (np.abs(R[:, 2] - ground) < .05))[0]; tries = []
    for k in g.choice(foot, min(len(foot), 1500), replace=False) if len(foot) else []:
        out = N[K.query_ball_point(R[k], .15)].mean(0) * [1, 1, 0]; out = out / (np.linalg.norm(out) + 1e-6); c = R[k] + out * .09; c[2] = sand(c[None])[0]; q_ = c + out * .16; r = min(T.query(c + [0, 0, .06])[0], T.query(q_)[0], K.query(q_)[0] + .12); tries.append((min(r, .36), g.random(), c, out))
    tries.sort(key=lambda t: (-round(t[0], 1), t[1])); got = []; rubble = [r for r in s["reef"] if "thicket_rubble" in r["file"]]
    for r, _, c, out in tries:
        if len(got) == o.families or r < .2: break
        if any(np.linalg.norm(c - h) < 1.6 for h in got): continue
        n = int(g.integers(5, 9)); a0 = np.arctan2(out[1], out[0]) + 1.571; set_ = []; flat = lambda d: np.array([np.cos(a0) * d[0] - np.sin(a0) * d[1], np.sin(a0) * d[0] + np.cos(a0) * d[1], 0])
        for j in range(500):      # one large old one against the stone, the small ones thrown round its foot
            if len(set_) == n: break
            sh = "c" if not set_ else "a" if len(set_) in (1, 4) else "b"; k = g.uniform(.95, 1.05) if not set_ else g.uniform(.78, 1.08); e = DISC[sh] * k; p = c.copy() if not set_ else c + flat((g.normal(0, .15 + .02 * len(set_)), -abs(g.normal(.03, .11)))); p[2] = sand(p[None])[0]
            gaps = [np.linalg.norm(p[:2] - h[0][:2]) / (e + h[1]) for h in set_]
            if (gaps and (min(gaps) < .72 or min(gaps) > 1.4)) or T.query(p + [0, 0, .02])[0] < e * .8 or (set_ and K.query(p)[0] < e * .5): continue
            lean = out * g.uniform(.45, .65) if not set_ else out * g.uniform(-.1, .35) + np.r_[g.normal(0, .22, 2), 0]
            if gaps and min(gaps) < .95: h = set_[int(np.argmin(gaps))]; d = (p - h[0]) / np.linalg.norm(p - h[0]); lean = lean * .4 + d * [1, 1, 0] * .5; p[2] += .20 * e      # this one lies on its neighbour's rim
            set_.append((p, e, sh, k, frame(np.r_[0, 0, 1] + lean, a0 + g.normal(0, .3) if not set_ else g.uniform(0, 6.28), k)))
        if len(set_) < 5: continue
        for p, e, sh, k, M in set_: put(s, DIR + "kf_kit_mushroom_%s_%s_%s.glb" % (o.family_paint, sh, o.discs), [0, 2.0, 4.5, 9, 14], M, p - [0, 0, .12 * e])      # the low edge under the sand
        for _ in range(60 if rubble else 0):      # dead coral sticks between and round them, as the waves sweep both into the same corner
            p = c + flat((g.normal(0, .30), -abs(g.normal(.02, .15)))); p[2] = sand(p[None])[0]
            if min(np.linalg.norm(p[:2] - h[0][:2]) / h[1] for h in set_) < .75 or K.query(p)[0] < .02: continue
            q_ = rubble[int(g.integers(len(rubble)))]; put(s, q_["file"], q_["start"], frame(np.r_[g.normal(0, .25, 2), 1], g.uniform(0, 6.28), g.uniform(*o.stick)), p)
        got.append(c); print("mushrooms", len(set_), c.round(2), "open to", out.round(2))
    json.dump(s, open(o.out, "w"))


if __name__ == "__main__": main()
