#!/usr/bin/env python3
"""nest.py 0.1.1 (reef thread, 26 Dec 2026): places for giant clams and mushroom corals in a picture's scene.
  clams      in a free pocket of the rock between corals: the flattest open stone that has corals on most sides, sunk a quarter of its height, its long lips turned across the slope
  mushrooms  a family of five to nine on the sand along a stone's foot, thrown together by the waves: largest in the middle, some leaning on a neighbour, thinning out to one side
usage: nest.py scene.json out.json VERSION [--near x,y,radius] [--clams 1] [--families 2] [--clam_paint cobalt] [--family_paint jade: plum ones read as pink pebbles from 6 m]     run in engine/godot; adds them to "reef" and prints each place
"""
import argparse, json, os, sys
import numpy as np
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from carpet import stone, sand, normals
from perch import points
DIR = "assets/world/lagoon_keyframe/style_nemo/"; CLAM = {"a": .46, "b": .33, "c": .58}; DISC = {"a": .115, "b": .085, "c": .140}


def frame(up, turn, k): up = up / np.linalg.norm(up); u = np.cross([np.cos(turn), np.sin(turn), 0], up); u /= np.linalg.norm(u); return np.c_[u, np.cross(up, u), up] * k


def put(s, file, start, M, p):      # one more colony of a file; a file has one row
    r = next((r for r in s["reef"] if r["file"] == file), None)
    if r is None: r = {"file": file, "start": start, "solid": True, "to": 0, "at": [], "light": []}; s["reef"].append(r)
    r["at"].append(np.c_[M, p].round(5).ravel().tolist()); r["light"].append(.75)


def main():
    q = argparse.ArgumentParser(); q.add_argument("scene"); q.add_argument("out"); q.add_argument("version"); q.add_argument("--near"); q.add_argument("--clams", type=int, default=1); q.add_argument("--families", type=int, default=2); q.add_argument("--clam_paint", default="cobalt"); q.add_argument("--family_paint", default="jade"); q.add_argument("--seed", type=int, default=1); o = q.parse_args()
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
        if r < .13: score.append(-9); continue
        b = C[T.query_ball_point(R[k], .75)]; a = np.arctan2(b[:, 1] - R[k, 1], b[:, 0] - R[k, 0]); sides = len(np.unique((a * 8 / 6.2832).astype(int))) / 8 if len(b) else 0; flat = N[K.query_ball_point(R[k], .2)].mean(0); score.append(min(r, .30) * 3 + sides + np.linalg.norm(flat) + .5 * flat[2] - (1 if len(b) and (b[np.hypot(b[:, 0] - R[k, 0], b[:, 1] - R[k, 1]) < .2, 2] > R[k, 2] + .1).any() else 0))      # open above it
    got = []
    for k in np.argsort(-np.array(score)):
        if len(got) == o.clams or score[k] < 0: break
        p = R[i[k]]
        if any(np.linalg.norm(p - h) < 6 for h in got): continue
        up = N[K.query_ball_point(p, .2)].mean(0) + [0, 0, .5]; shape = "b" if d[k] < .2 else "a" if d[k] < .27 else "c"; size = min(1.15, max(.85, 2.3 * d[k] / CLAM[shape])); M = frame(up, np.arctan2(up[1], up[0]) + g.normal(0, .35), size); put(s, DIR + "kf_kit_clam_%s_%s_%s.glb" % (o.clam_paint, shape, o.version), [0, 2.4, 5, 10, 16], M, p - M[:, 2] * CLAM[shape] * .16); got.append(p); print("clam", shape, p.round(2), "free %.2f m" % d[k], "size %.2f" % size)
    # mushroom families
    foot = np.where(inside(R) & (np.abs(R[:, 2] - ground) < .04))[0]; tries = []
    for k in g.choice(foot, min(len(foot), 1500), replace=False) if len(foot) else []:
        out = N[k] * [1, 1, 0]; c = R[k] + out / (np.linalg.norm(out) + 1e-6) * .38; c[2] = sand(c[None])[0]; r = min(T.query(c)[0], K.query(c)[0]); tries.append((min(r, .36), g.random(), c, out))
    tries.sort(key=lambda t: (-round(t[0], 1), t[1])); got = []
    for r, _, c, out in tries:
        if len(got) == o.families or r < .2: break
        if any(np.linalg.norm(c - h) < 1.6 for h in got): continue
        n = int(g.integers(5, 10)); a0 = np.arctan2(out[1], out[0]) + 1.571; set_ = []
        for j in range(400):
            if len(set_) == n: break
            sh = "c" if not set_ else str(g.choice(["a", "a", "b", "c"] if len(set_) < 4 else ["a", "b", "b"])); w = .11 + .05 * len(set_); u, v = g.normal(0, w), g.normal(0, w * .6); p = c + [np.cos(a0) * u - np.sin(a0) * v, np.sin(a0) * u + np.cos(a0) * v, 0] if set_ else c.copy(); k = g.uniform(.85, 1.12); p[2] = sand(p[None])[0]; e = DISC[sh] * k
            gaps = [np.linalg.norm(p[:2] - h[0][:2]) / (e + h[1]) for h in set_]
            if (gaps and (min(gaps) < .80 or min(gaps) > 1.25)) or T.query(p)[0] < e * .9 or K.query(p)[0] < e * .7: continue
            lean = np.zeros(3)
            if gaps and min(gaps) < .97: h = set_[int(np.argmin(gaps))]; lean = (h[0] - p) / np.linalg.norm(h[0] - p); lean = -lean * .38; p[2] += .16 * e      # this one lies on its neighbour's rim
            set_.append((p, e, sh, k, frame(np.r_[g.normal(0, .07, 2), 1] + lean * [1, 1, 0], g.uniform(0, 6.28), k)))
        if len(set_) < 5: continue
        for p, e, sh, k, M in set_: put(s, DIR + "kf_kit_mushroom_%s_%s_%s.glb" % (o.family_paint, sh, o.version), [0, 1.6, 3.2, 6, 10], M, p - [0, 0, .008 + .10 * e])      # settled into the sand
        got.append(c); print("mushrooms", len(set_), c.round(2))
    json.dump(s, open(o.out, "w"))


if __name__ == "__main__": main()
