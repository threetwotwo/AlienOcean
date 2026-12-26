#!/usr/bin/env python3
"""root_on.py 0.1.0 (big corals thread, 27 Dec 2026): every coral of a place that stands on sand (rooted.py) goes onto rock near it, or is named so that it gets rock or leaves.
Run it as the LAST step of a layout, after the stones and ledges stand: a coral slides to the nearest free place on a stone's face where its own foot fits, keeps its size, its turn and its light, and leans as corals on a slope do.
usage: root_on.py scene.json --out new.json [--reach .6] [--drop]      in engine/godot; --drop: what finds no rock within reach leaves the place (else it stays and is listed)"""
import argparse, json, os, sys
import numpy as np
from scipy.spatial import cKDTree
import rooted as R
g = R.g

def faces(s, sand):      # places on the stones a coral may take: over the sand, not under an overhang; with the way out of the stone, smoothed over a hand's width
    P, N = [], []; r = np.random.default_rng(1)
    for q in s["stones"]:
        m = np.array(q["at"]).reshape(3, 4); V, F = g.read_glb(os.path.join(g.PIECES, q["piece"] + ".glb"))[:2]; V = V.astype(float) @ m[:, :3].T + m[:, 3]; T = V[np.array(F).reshape(-1, 3)]; n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); a = np.linalg.norm(n, axis=1); n = g.norm(n)
        if np.einsum("ij,ij->i", T.mean(1) - V.mean(0), n) @ a < 0: n = -n
        i = r.choice(len(T), int(a.sum() / 2 / .07 ** 2), p=a / a.sum()); w = r.dirichlet([1, 1, 1], len(i)); X = (T[i] * w[:, :, None]).sum(1); k = X[:, 2] > sand(X) + .01; P.append(X[k]); N.append(n[i][k])
    P, N = np.concatenate(P), np.concatenate(N); t = cKDTree(P); N = g.norm(np.array([N[j].mean(0) for j in t.query_ball_point(P, .15)])); k = N[:, 2] > .05; return P[k], N[k]

def root(s, sand, reach=.6, zones=(), drop=False):
    """zones: [[x, y, r, reach], ...] round a new ledge the corals may come from farther off. -> what is left on sand (rows of rooted.check); s is changed in place"""
    rows, n = R.check(s, sand); rock = R.rock(s, sand); P, N = faces(s, sand); T = cKDTree(P); by = {os.path.basename(e["file"])[:-4]: e for e in s["reef"] if "/kf_" in e["file"]}
    bad = {(r["file"], r["i"]) for r in rows}; C, W = [], []
    for e in s["reef"]:
        if "/kf_" not in e["file"]: continue
        w = g.size(e["file"])[0]; nm = os.path.basename(e["file"])[:-4]
        for i, m in enumerate(e["at"]):
            if (nm, i) not in bad: m = np.array(m).reshape(3, 4); C.append(m[:, 3]); W.append(w * np.linalg.norm(m[:, 0]))
    near = lambda M: max([reach] + [q for x, y, r, q in zones if np.hypot(M[0, 3] - x, M[1, 3] - y) < r])
    moved, left, far = 0, [], []
    for r in sorted(rows, key=lambda r: -r["wide"]):      # the large ones choose first
        e = by[r["file"]]; M = np.array(e["at"][r["i"]], float).reshape(3, 4); k = np.linalg.norm(M[:, 0]); w = r["wide"]; f = os.path.join(R.GODOT, e["file"]); l = f.replace(".glb", "_l1.glb"); V = R.points(l if os.path.exists(l) else f); lo, hi = V[:, 2].min(), V[:, 2].max(); B = R.foot(V)
        j = np.array(T.query_ball_point(M[:, 3], near(M))); best = None
        if len(j):
            Q = np.array(C); q_ = P[j] - M[:, 3]; d = np.hypot(q_[:, 0], q_[:, 1]) + .3 * np.abs(q_[:, 2]); room = np.array([(np.linalg.norm(Q - p, axis=1) / (.33 * (w + np.array(W)))).min() for p in P[j]]); cost = d + 1.2 * np.clip(1 - room, 0, 1) + .5 * np.clip((.45 if w > 1 else .2) - N[j][:, 2], 0, 1)
            tried = np.zeros((0, 3))
            for q in np.argsort(cost):
                if room[q] < .62 or (len(tried) and np.linalg.norm(tried - P[j[q]], axis=1).min() < .12): continue      # not the same place forty times
                if len(tried) > 40: break
                tried = np.r_[tried, P[j[q]][None]]
                u = g.norm(.6 * N[j[q]] + .5 * np.array([0, 0, 1.])); y = g.norm(M[:, 1] - u * (M[:, 1] @ u)); A = np.c_[np.cross(y, u) * k, y * k, u * k, P[j[q]] - u * (.05 * w)]; on = R.held(rock, B @ A[:, :3].T + A[:, 3])[0].mean()
                if on >= .5: best = A; break
        if best is None: left.append(r); continue
        e["at"][r["i"]] = np.round(best.ravel(), 4).tolist(); C.append(best[:, 3]); W.append(w); moved += 1; far.append(np.linalg.norm(best[:, 3] - M[:, 3]))
    if drop:
        for nm, e in by.items():
            go = {r["i"] for r in left if r["file"] == nm}
            if go: L = len(e["at"]); keep = [i for i in range(L) if i not in go]; [e.__setitem__(q, [e[q][i] for i in keep]) for q in ("at", "light", "clump", "role") if q in e]
    print("ROOT_ON %d corals stood on sand: %d now on rock (moved %.2f m in the middle, %.2f at most), %d without rock in reach%s" % (len(rows), moved, np.median(far or [0]), max(far or [0]), len(left), ", taken out" if drop else "")); return left

def main():
    a = argparse.ArgumentParser(); a.add_argument("scene"); a.add_argument("--out", required=True); a.add_argument("--reach", type=float, default=.6); a.add_argument("--zones", type=json.loads, default=[]); a.add_argument("--drop", action="store_true"); a = a.parse_args(); s = json.load(open(a.scene))
    box = os.path.join(R.GODOT, "sandboxes", "calm_garden"); left = root(s, g.Sand(box, json.load(open(os.path.join(box, "profile.json")))["ground"]), a.reach, a.zones, a.drop); json.dump(s, open(a.out, "w"), separators=(",", ":")); json.dump(left, open(a.out.replace(".json", "_left.json"), "w"))

if __name__ == "__main__": main()
