#!/usr/bin/env python3
"""hang_together.py 0.2.0 (garden picture thread, 27 Dec 2026): turns or lifts a coral until what shows of it is one body. A coral pressed into a rock comes out again on the other side of it: a few arms here, a tip there, bare stone between.
From 3 m and zoomed in that reads as litter, not as a coral (blind critic: about a third of all its finds). loose_bits.py finds single tips; this also finds whole loose groups and CHIPS (a cushion of fingers sunk so deep that only
the finger tips stick out of the rock, one by one: 130 of them on 27 Dec), and mends all three.
What shows (whole triangles out of the rock, over the sand) falls into pieces of one skin; pieces less than GAP apart read as one. LOOSE is the share of the skin that shows outside the largest such group and that no neighbour touches either.
Tried in order of the least change: turns round its own stem, lifts of 3 to 18 cm along the rock's normal, 4 cm deeper. A seat counts when loose is under GOOD, no tip is alone, at most FEW chips show and half its foot is held. What finds none is printed as LEFT: look at it, or take it out.
After it: feet_check.py for feet that a lift laid bare (then this once more), rooted.py --seen, sand_bank.py.
usage: hang_together.py scene.json [--near 8] [--most .06] [--out new.json]      in engine/godot, 60 to 90 s for 1,200 corals; without --out it only lists"""
import argparse, json, os, sys, time
import numpy as np
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__))]
import rooted as R, coarse_seen as C, loose_bits as B
GOOD, TIP, GAP, TOUCH, HELD, CHIP, FEW = .02, .05, .06, .05, .5, .03, 4; FIXED = ("plate", "shelf", "tubes", "whip")      # these were laid by hand or grown for their rock
TURNS = (0, 12, -12, 25, -25, 45, -45, 75, -75, 110, -110, 150, -150, 180); LIFTS = (0, .03, -.04, .06, .10, .14, .18); SKIN, WHOLE = {}, {}


def skin(path):      # the coral's second level, its double points joined: points, triangles, their areas at scale 1
    if path not in SKIN:
        p = os.path.join(R.GODOT, path.replace("res://", "")); p = next(q for q in (p.replace(".glb", "_l1.glb"), p) if os.path.exists(q)); V, F = C.read(p)[:2]
        _, i, w = np.unique((V / 1e-4).round().astype(np.int64), axis=0, return_index=True, return_inverse=True); X = V[i].astype(float); G = w.ravel()[np.array(F).reshape(-1, 3)]; T = X[G]
        SKIN[path] = X, G, .5 * np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1)
    return SKIN[path]


def turned(M, deg, up=0.0): a = np.radians(deg); return np.c_[M[:, :3] @ np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1.0]]), M[:, 3] + up]


class Reef:
    def __init__(self, s, sand, line, near):
        self.T, self.sand, self.all = R.rock(s, sand), sand, []; cloud, own = [], []
        for e in R.corals(s):
            for i, m in enumerate(e["at"]):
                M = np.array(m, float).reshape(3, 4); d = float(np.linalg.norm(line - M[:, 3], axis=1).min())
                if d < near + 3: W, o = self.shows(e["file"], M); v = W[o]; own.append(np.full(len(v), len(self.all))); cloud.append(v); self.all.append((e, i, M, d))
        self.tree, self.own = cKDTree(np.concatenate(cloud)), np.concatenate(own)

    def shows(self, path, M): W = skin(path)[0] @ M[:, :3].T + M[:, 3]; q, j = self.T[0].query(W); return W, ((np.einsum("ij,ij->i", W - self.T[0].data[j], self.T[1][j]) > .004) | (q > .6)) & (W[:, 2] > self.sand(W))

    def loose(self, k, path, M):
        _, G, area = skin(path); W, out = self.shows(path, M); f = out[G].all(1); H = G[f]
        if len(H) < 20: return 1.0
        v, h = np.unique(H, return_inverse=True); h = h.reshape(-1, 3); c = B.joined(h, len(v)); P = W[v]; far = cKDTree(P).query_pairs(GAP, output_type="ndarray"); far = far[c[far[:, 0]] != c[far[:, 1]]]
        n = c.max() + 1; c = connected_components(coo_matrix((np.ones(len(far)), (c[far[:, 0]], c[far[:, 1]])), (n, n)), directed=False)[1][c]; a = np.bincount(c[h[:, 0]], area[f]); off = 0
        for u in np.flatnonzero(a > .004 * a.sum()):
            if u == a.argmax(): continue
            q = P[c == u]; d, i = self.tree.query(q[::max(1, len(q) // 60)], k=8, distance_upper_bound=TOUCH); near = np.isfinite(d); off += a[u] * ((near & (self.own[np.where(near, i, 0)] != k)).any(1).mean() < .15)
        return off / a.sum()

    def chips(self, path, M):      # pieces of skin that show, each under CHIP of all that shows; less as many as the whole coral has by itself
        X, G, area = skin(path); W, out = self.shows(path, M); n = []
        for H, a in ((G[out[G].all(1)], area[out[G].all(1)]),) + (() if path in WHOLE else ((G, area),)):
            if not len(H): n.append(0); continue
            v, h = np.unique(H, return_inverse=True); h = h.reshape(-1, 3); b = np.bincount(B.joined(h, len(v))[h[:, 0]], a); n.append(int(((b > 0) & (b < CHIP * b.sum())).sum()))
        if len(n) > 1: WHOLE[path] = n[1]
        return n[0] - WHOLE[path]

    def tips(self, path, M): V, F, _ = B.parts(path); return sum(w for w, _, _ in B.tips(V, F, M, self.T, self.sand) if w > .035)

    def better(self, k):
        e, i, M, _ = self.all[k]; j = self.T[0].query_ball_point(M[:, 3], .3) or [self.T[0].query(M[:, 3])[1]]; out = self.T[1][j].mean(0); out /= np.linalg.norm(out); foot = R.foot(skin(e["file"])[0])
        for up, deg in sorted(((u, d) for u in LIFTS for d in TURNS), key=lambda q: 4 * abs(q[0]) + abs(q[1]) / 400):
            A = turned(M, deg, out * up)
            if self.chips(e["file"], A) <= FEW and self.tips(e["file"], A) < TIP and self.loose(k, e["file"], A) < GOOD and R.held(self.T, foot @ A[:, :3].T + A[:, 3])[0].mean() >= HELD: return A, up, deg


if __name__ == "__main__":
    a = argparse.ArgumentParser(); a.add_argument("scene"); a.add_argument("--near", type=float, default=8); a.add_argument("--most", type=float, default=.06); a.add_argument("--out"); a = a.parse_args(); t0 = time.time()
    s = json.load(open(a.scene)); box = os.path.dirname(a.scene); prof = json.load(open(os.path.join(box, "profile.json"))); reef = Reef(s, R.g.Sand(box, prof["ground"]), C.way(prof["ways"]), a.near); bad = []; left = 0
    for k, (e, i, M, d) in enumerate(reef.all):
        if d < a.near and not any(q in os.path.basename(e["file"]) for q in FIXED):
            l, t, c = reef.loose(k, e["file"], M), reef.tips(e["file"], M), 0 if "fan" in e["file"] else reef.chips(e["file"], M)
            if l > a.most or t > TIP or c > 1.5 * FEW: bad.append((l + t + c / 60, l, t, c, k))
    print("%d of %d corals show loose bits, %.0f s" % (len(bad), len(reef.all), time.time() - t0), flush=True)
    for _, l, t, c, k in sorted(bad, reverse=True):
        e, i, M, d = reef.all[k]; name = "%-34s %3d %-24s %.1f m, loose %.2f, tips %.2f m, chips %d" % (os.path.basename(e["file"])[:-4], i, M[:, 3].round(2).tolist(), d, l, t, c); b = reef.better(k) if a.out else None
        if b: e["at"][i] = b[0].reshape(-1).round(5).tolist(); print("ok  ", name, "-> up %.0f cm, turned %d" % (100 * b[1], b[2]), flush=True)
        else: left += 1; print("LEFT", name, flush=True)
    if a.out: json.dump(s, open(a.out, "w"), separators=(",", ":"))
    print("HANG TOGETHER %d left, %.0f s" % (left, time.time() - t0)); sys.exit(1 if left else 0)
