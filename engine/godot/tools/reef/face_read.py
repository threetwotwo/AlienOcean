#!/usr/bin/env python3
"""face_read.py 0.2.0 (reef life, 22 Dec 2026): do families of coral READ as families from where a swimmer looks?
v101 passed the 3-D cluster numbers (patch_stats.py) and still lost: on steep faces the picture was one lump at even spacing. This measures the picture: every
colony a camera sees is a disc on the screen (its drawn width, hidden ones left out by a ray to the rock); discs whose edges are nearer than LINK x the larger one's
width, at about the same distance, are one group.
  alone   share of seen colonies (over MINPX wide at 1080 lines) in no group: dots
  led     share of groups of 3+ whose biggest is >= 1.6 x the next: the eye finds a leader
  rest    clear rock from a group to the nearest other group / that group's own width: rest between groups
  even    Clark-Evans ratio of nearest-neighbour distances on one rock face (1 = random, > 1.2 = evenly dotted, < 0.8 = clustered)
  (last line, per camera) the share of the frame living grown coral covers, discs counted once where they overlap
usage: face_read.py <skin.json> <cams.json> <grow.json>[:<dropped.json>] ...      cams: {name: [at, look, vfov]} in layout metres
"""
import json, math, sys
import numpy as np, trimesh
import cam_vis
LINK, MINPX, GROUND = 0.3, 14, {"halimeda", "turtle_grass", "seagrass"}

def load(arg):
    g, *d = arg.split(":"); G = json.load(open(g)); dr = {tuple(x[:2]) for x in json.load(open(d[0]))} if d else set()
    return [r for c in G["cells"] for i, r in enumerate(G["cells"][c]) if r[7] > 0 and (c, i) not in dr and r[0] not in GROUND]

def view(rock, cam, rows):
    at, lk, fov = cam; e = cam_vis.skin(*at); f = cam_vis.skin(*lk) - e; f /= np.linalg.norm(f)
    r = np.cross(f, [0, 0, 1]); r /= np.linalg.norm(r); u = np.cross(r, f); t = math.tan(math.radians(fov / 2))
    p = np.array([x[1:4] for x in rows], float); n = np.array([x[4:7] for x in rows], float); D = 2 * cam_vis.DS * np.array([x[7] for x in rows], float)
    c = p + n * (0.3 * D)[:, None]; v = c - e; z = v @ f; k = (z > 0.4) & (z < 14)
    sx, sy = np.where(k, v @ r / np.maximum(z, .1), 9) / t, np.where(k, v @ u / np.maximum(z, .1), 9) / t; px = D / np.maximum(z, .1) / t * 540
    k &= (abs(sx) < 16 / 9) & (abs(sy) < 1) & (px >= MINPX); I = np.nonzero(k)[0]
    if len(I) == 0: return None
    d = np.linalg.norm(v[I], axis=1); loc, ri, _ = rock.ray.intersects_location(np.repeat(e[None], len(I), 0), v[I] / d[:, None], multiple_hits=False)
    hit = np.full(len(I), np.inf); hit[ri] = np.linalg.norm(loc - e, axis=1); I = I[hit > d - 0.35 * D[I]]
    return np.stack([sx[I] * 540, sy[I] * 540, px[I], z[I]], 1), n[I]

def groups(S):
    N = len(S); par = list(range(N)); find = lambda i: i if par[i] == i else find(par[i])
    d = np.hypot(S[:, None, 0] - S[None, :, 0], S[:, None, 1] - S[None, :, 1]); gap = d - (S[:, None, 2] + S[None, :, 2]) / 2
    ok = (gap < LINK * np.maximum(S[:, None, 2], S[None, :, 2])) & (abs(S[:, None, 3] - S[None, :, 3]) < 1.2)
    for i, j in zip(*np.nonzero(np.triu(ok, 1))): par[find(i)] = find(j)
    return np.array([find(i) for i in range(N)]), gap, d

def area(q):      # share of the 16:9 frame under grown colonies, on a 4 px raster
    if q is None: return 0.0
    X, Y = np.meshgrid(np.arange(-958, 960, 4), np.arange(-538, 540, 4)); m = np.zeros(X.shape, bool)
    for x, y, d, _ in q[0]: m |= (X - x) ** 2 + (Y - y) ** 2 < d * d / 4
    return float(m.mean())

def main(skin, cams, *grows):
    S = json.load(open(skin)); P = np.array(S["pos"], float).reshape(-1, 3); rock = trimesh.Trimesh(P, np.array(S["idx"]).reshape(-1, 3), process=False); C = json.load(open(cams))
    for g in grows:
        rows = load(g); cov = {}; seen = alone = 0; led = []; rest = []; ev = []; big = []
        for cn, c in C.items():
            q = view(rock, c, rows); cov[cn] = area(q)
            if q is None or len(q[0]) < 4: continue
            s, n = q; L, gap, d = groups(s); u, m = np.unique(L, return_counts=True); seen += len(s); alone += (m == 1).sum()
            for a in u[m >= 3]: w = np.sort(s[L == a, 2])[::-1]; led.append(w[0] / w[1] >= 1.6); big.append(w[0])
            for a in u:
                o = L != a
                if o.any(): i = L == a; ex = max(np.ptp(s[i, 0]), np.ptp(s[i, 1])) + s[i, 2].max(); rest.append(max(0, gap[i][:, o].min()) / ex)
            np.fill_diagonal(d, 1e9)
            for sec in range(4):     # one face = seats turned the same quarter, in one view
                i = np.nonzero((np.floor((np.arctan2(n[:, 1], n[:, 0]) + np.pi) / (np.pi / 2)).astype(int) % 4 == sec) & (n[:, 2] < .6))[0]
                if len(i) >= 6: A = max(np.ptp(s[i, 0]) * np.ptp(s[i, 1]), 1); ev.append((d[np.ix_(i, i)].min(1).mean() / (0.5 * math.sqrt(A / len(i))), len(i)))
        e = np.array(ev) if ev else np.zeros((1, 2)) + 1
        print("%-14s seen %4d  alone %.2f  groups3+ %3d  led %.2f  leader px %.0f  rest %.2f  even %.2f" % (g.split("/")[-1].split(":")[0][5:-5], seen, alone / seen, len(led), np.mean(led), np.median(big), np.median(rest), (e[:, 0] * e[:, 1]).sum() / e[:, 1].sum()))
        print("   cover of the frame, %: " + "  ".join("%s %.1f" % (k, 100 * v) for k, v in cov.items()))
if __name__ == "__main__": main(*sys.argv[1:])
