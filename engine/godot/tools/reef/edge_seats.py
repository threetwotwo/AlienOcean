#!/usr/bin/env python3
"""edge_seats.py 0.2.0 (small sea life thread, 27 Dec 2026): seats for creepers (kit/creeper.py), the low corals that grow over the seam where a stone dips into the sand.
A seat is good when the crust lies ON the ground everywhere: the piece's own foot line is laid over stone and sand together and may stand off by no more than its skirt covers. At least --rock of its foot has stone under it (.9 since the garden's lead seated them: a tongue on the sand is what Gary objects to; corals never grow from bare sand), its middle always; it keeps clear of the corals that stand there.
usage: edge_seats.py scene.json out.json VERSION --near x,y,radius [--set l_rose,m_rose,s_teal] [--rock .9] [--seed 1]      run in engine/godot; adds them to "reef" in this order, each beside the last if there is room, and prints every seat
"""
import argparse, json, os, sys
import numpy as np
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, "kit")]
from carpet import stone, sand, normals
from perch import points
from nest import put, DIR
from creeper import SHAPES, ground
START = {"s": [0, 1.6, 3.5, 7, 11], "m": [0, 2.2, 4.8, 9.5, 15], "l": [0, 3, 6.5, 12, 20]}; SKIRT = .075      # m a foot may stand off the ground


def main():
    q = argparse.ArgumentParser(); q.add_argument("scene"); q.add_argument("out"); q.add_argument("version"); q.add_argument("--near", required=True); q.add_argument("--set", default="l_rose,m_rose,s_rose"); q.add_argument("--rock", type=float, default=.9); q.add_argument("--seed", type=int, default=1); o = q.parse_args()
    s = json.load(open(o.scene)); g = np.random.default_rng(o.seed); near = np.array([float(x) for x in o.near.split(",")]); inside = lambda P, more=0: np.hypot(P[:, 0] - near[0], P[:, 1] - near[1]) < near[2] + more; mesh, C, R, N = {}, [], [], []
    for x in s["reef"]:
        for m in x["at"]:
            M = np.array(m).reshape(3, 4)
            if np.hypot(*(M[:2, 3] - near[:2])) > near[2] + 3: continue
            f = x["file"].replace(".glb", "_l2.glb"); P = mesh.setdefault(f, points(f if os.path.exists(f) else x["file"])); C.append(P @ M[:, :3].T + M[:, 3])
    for x in s["stones"]: V, F = stone(x["piece"], x["at"]); k = inside(V, 1.5); n = normals(V, F); R.append(V[k]); N.append(n[k])
    C = np.concatenate(C) if C else np.zeros((1, 3)) - 99; R, N = np.concatenate(R), np.concatenate(N); K = cKDTree(R); T = cKDTree(C); floor = sand(R); high = R[:, 2] - floor; got = []
    for n_, name in enumerate(o.set.split(",")):
        sh, paint = name.split("_"); W = SHAPES[sh]["W"]; f = DIR + "kf_kit_creeper_%s_%s_%s.glb" % (paint, sh, o.version); P = points(f); foot = P[np.argsort(P[:, 2])]; h = P[:, 2] - ground(P[:, 0], SHAPES[sh]); E = P[np.abs(h) < .012]; E = E[g.permutation(len(E))[:160]]; best = None      # E = the line where the crust should meet the ground
        i = np.where(inside(R) & (high > .10 * W) & (high < .62 * W) & (N[:, 2] > .42) & (N[:, 2] < .97))[0]; i = g.choice(i, min(len(i), 1400), replace=False) if len(i) else []
        for k in i:
            p = R[k]; up = N[K.query_ball_point(p, .32 * W)].mean(0); up /= np.linalg.norm(up)
            if not .39 < up[2] < .97: continue      # it is grown for 20 to 60 degrees
            down = np.array([0, 0, -1.]) + up * up[2]; down /= np.linalg.norm(down) + 1e-9; a = g.normal(0, .3); u = down * np.cos(a) + np.cross(up, down) * np.sin(a); M = np.c_[u, np.cross(up, u), up] * g.uniform(.92, 1.08); at = p - up * .008; Q = E @ M.T + at
            j = K.query(Q)[1]; rock = ((Q - R[j]) * N[j]).sum(1); low = Q[:, 2] - sand(Q); off = np.minimum(rock, low); on = (rock < low + .02).mean()
            if on < o.rock or np.percentile(off, 97) > SKIRT or off.min() < -.45 * W: continue
            B = P[::7] @ M.T + at; free = T.query(B)[0]; busy = (free < .03).mean()
            if busy > .04: continue
            side = min([np.linalg.norm(at - b) / (.42 * (W + w)) for b, w in got], default=1)
            if side < .75: continue
            c = np.abs(off).mean() / W + 1.5 * busy + .10 * abs(np.degrees(np.arccos(up[2])) - 40) / 20 + .25 * min(max(side - 1, 0), 3) - .15 * (low < .03).any()
            if best is None or c < best[0]: best = (c, M, at, on, np.percentile(off, 97), up)
        if best is None: print(name, "no seat"); continue
        c, M, at, on, off, up = best; put(s, f, START[sh], M, at); got.append((at, W)); T = cKDTree(np.r_[T.data, P @ M.T + at]); print(name, "at", at.round(2), "slope %.0f" % np.degrees(np.arccos(up[2])), "stone under %.0f %% of its foot," % (100 * on), "stands off %.0f mm at most" % (1000 * off))
    json.dump(s, open(o.out, "w"))


if __name__ == "__main__": main()
