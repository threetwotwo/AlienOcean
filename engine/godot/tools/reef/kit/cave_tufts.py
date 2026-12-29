#!/usr/bin/env python3
"""cave_tufts.py 0.1.0 (small sea life thread, 28 Dec 2026; Gary's frame of a real dive, "real life dive."): soft red tufts with real height, in the gaps round a heap of rocks.
In that frame the red growth stands in the gaps between boulders and on their flanks, its outline is a haze of fine threads, and the pale tops, which the swell and the grazers keep clean, are bare. So it grows here by how sheltered a place is,
which way it faces and how much light comes there. Every plume is an arm of look/soft_life.gdshader (PLUME): it keeps its length, sways with the water and lets light through; its fine hairs are drawn, not built.
usage (in engine/godot): cave_tufts.py <rocks.json> <folder with vol.f16 + vol.json> <profile.json> <out.tufts> [--at x,y,r] [--plumes 14000] [--clear x,y,z,dx,dy,long;...] [--eyes x,y,z;...]      --eyes: the views the place is made for; what they see gets most of the plumes"""
import base64, json, os, sys
import numpy as np
HERE = os.environ.get("KIT") or os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, ".."), os.path.join(HERE, "../../blockout")]
import trimesh
from scipy.spatial import cKDTree
from trimesh.ray.ray_pyembree import RayMeshIntersector
from scipy.ndimage import map_coordinates
from finger_cushion import step
from ledge_film import noise
from cave_moss import rock, LIFT, Z_UP

DEEP, BODY, TIP = np.array([.15, .085, .085]), np.array([.30, .19, .18]), np.array([.45, .325, .285])      # sRGB: brick red, dark between the threads, paler and warmer where light comes through the ends
SHARE, THICK = .34, 1.75      # of its plumes that are left from afar, and how much wider those are


def ground(profile):
    r = json.load(open(profile)); g = r["ground"]; z = np.frombuffer(base64.b64decode(open(os.path.join(os.path.dirname(profile), os.path.basename(g["file"]))).read()), "<i2").reshape(g["ny"], g["nx"]) / 100.
    return lambda p: map_coordinates(z, [(p[:, 1] - g["y0"]) / g["cell"], (p[:, 0] - g["x0"]) / g["cell"]], order=1, mode="nearest")



def seen(rays, p, n, eyes):      # which of these places she can see from any of these points ("x,y,z;x,y,z")
    out = np.zeros(len(p), bool)
    for e in [np.array(list(map(float, q.split(",")))) for q in filter(None, eyes.split(";"))]:
        w = e - p; l = np.linalg.norm(w, axis=1); w /= l[:, None]; at = np.flatnonzero((w * n).sum(1) > .08); i, ri = rays.intersects_location(p[at] + .02 * n[at], w[at], multiple_hits=False)[:2]
        far = np.full(len(at), 1e9); far[ri] = np.linalg.norm(i - p[at][ri], axis=1); out[at[far > l[at] - .3]] = True
    return out


if __name__ == "__main__":
    a = sys.argv[1:]; opt = {k: a[a.index(k) + 1] for k in ("--at", "--plumes", "--clear", "--eyes") if k in a}; src, light, prof, out = a[:4]; X, Y, R = map(float, opt.get("--at", "20.2,-23.4,5.5").split(",")); many = int(opt.get("--plumes", 14000)); g = np.random.default_rng(4)
    D = json.load(open(src)); H = {}; V, F, o = [], [], 0; own = []
    for r in D["stones"] + D["rubble"]:
        for m in ([r["at"]] if not isinstance(r["at"][0], list) else r["at"]):
            M = np.array(m).reshape(3, 4)
            small = isinstance(r["at"][0], list) or np.linalg.norm(M[:, 0]) < .6
            if small and np.hypot(M[0, 3] - X, M[1, 3] - Y) > R + 3: continue
            v, _, _, f = H.setdefault(r["piece"], rock(r["piece"])); V.append(v @ M[:, :3].T + M[:, 3]); F.append(f + o); own.append(np.full(len(f), small)); o += len(v)
    V, F, own = np.concatenate(V), np.concatenate(F), np.concatenate(own); rays = RayMeshIntersector(trimesh.Trimesh(V, F, process=False)); T = V[F]; mid = T.mean(1); near = own & (np.hypot(mid[:, 0] - X, mid[:, 1] - Y) < R); T = T[near]
    c = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); area = np.linalg.norm(c, axis=1) / 2; n_ = c / np.maximum(2 * area, 1e-12)[:, None]; k = g.choice(len(T), 400000, p=area / area.sum()); u = np.sqrt(g.random(len(k))); w = g.random(len(k)); p = T[k, 0] * (1 - u)[:, None] + T[k, 1] * (u * (1 - w))[:, None] + T[k, 2] * (u * w)[:, None]; n = n_[k]
    sand = ground(prof); high = p[:, 2] - sand(p); ok = (high > .05) & (high < 2.6) & (n[:, 2] > -.35) & (n[:, 2] < .93); p, n, high = p[ok], n[ok], high[ok]; N0 = len(k); free = np.ones(len(p), bool); _, ri, ti = rays.intersects_location(p + .012 * n, n, multiple_hits=False); w = V[F[ti]]; free[ri] = (np.cross(w[:, 1] - w[:, 0], w[:, 2] - w[:, 0]) * n[ri]).sum(1) < 0      # not inside another stone: the way out would meet that stone's skin from behind
    for b in filter(None, opt.get("--clear", "").split(";")):      # where a shark sleeps nothing stands up
        x, y, z, dx, dy, long = map(float, b.split(",")); c_, u_ = np.array([x, y, z]), np.array([dx, dy, 0.]); e = p - c_; e -= np.clip(e @ u_, -long / 2, long / 2)[:, None] * u_; free &= np.linalg.norm(e, axis=1) > .5
    p, n, high = p[free], n[free], high[free]
    hit = np.zeros(len(p)); d = g.normal(size=(26, 3)); d /= np.linalg.norm(d, axis=1)[:, None]
    for q in d:      # how shut in it is: the share of the ways out that end at a stone or the sand within half a metre
        e = np.where((n @ q)[:, None] > 0, q, -q); loc = np.full(len(p), 9.); i, ri = rays.intersects_location(p + .015 * n, e, multiple_hits=False)[:2]; loc[ri] = np.linalg.norm(i - p[ri], axis=1); fall = np.where(e[:, 2] < -.05, high / np.maximum(-e[:, 2], .05), 9.); hit += np.minimum(loc, fall) < .5
    hit /= len(d); J = json.load(open(os.path.join(light, "vol.json"))); gx, gy, gz = J["n"]; vol = np.fromfile(os.path.join(light, "vol.f16"), "<f2").reshape(6, gy, gz, gx, 4).astype("f4"); at = p + .9 * n; q = [(at[:, 2] + LIFT - J["org"][1]) / J["up"], (-at[:, 1] - J["org"][2]) / J["across"], (at[:, 0] - J["org"][0]) / J["across"]]
    E = np.log10(np.maximum(map_coordinates((vol[..., :3] @ [.2, .6, .2]).mean(0), q, order=1) / np.maximum(map_coordinates(vol[0, ..., 3], q, order=1), .05), 1e-3)); wide, clump = noise(g, 1.1)(p), noise(g, .22)(p)
    gap = step(.16, .42, hit) * step(.95, .75, hit); flank = step(.90, .55, n[:, 2]) * step(-.35, .05, n[:, 2]); dim = step(1.2, 1.7, E); full = gap * flank * dim * step(-.35, .35, .7 * wide + .5 * clump + .9 * (gap - .5)); full = full * (.25 + .75 * step(-.5, .6, clump))
    print("points", len(p), "shut in", np.percentile(hit, [10, 50, 90]).round(2), "light", np.percentile(E, [10, 50, 90]).round(2), "takes %.1f %%" % (100 * (full > .3).mean()))
    if "--eyes" in opt: v = seen(rays, p, n, opt["--eyes"]); soft = step(.10, .30, hit) * step(1.0, .85, hit) * flank * dim * step(-.30, .25, .7 * wide + .5 * clump + .9 * (gap - .3)); full = np.where(v, np.maximum(full, np.where(soft > .08, soft, 0)), full); print('seen from there %.0f %%' % (100 * v.mean()))
    best = full ** 2 * area.sum() / N0      # (so many square metres of rock each point stands for)
    print("growth covers %.1f m2 of %.0f" % (((full > .3) * area.sum() / N0).sum(), area.sum()))
    q = cKDTree(p[full > .3]); alone = q.query_ball_point(p, .17, return_length=True); alone = alone * (area.sum() / N0) / (np.pi * .17 ** 2); full = np.where(alone > .22, full, 0)      # a bush or nothing: a lone plume on a bare face looks spilt there
    k = g.choice(len(p), many, p=(q := np.where(full > .12, best * (np.where(v, 2.5, 1.) if "--eyes" in opt else 1.), 0)) / q.sum()); p, n, full, clump, alone = p[k], n[k], full[k], clump[k], alone[k]; N = len(p); q = g.normal(size=(N, 3)) * .006; p = p + q - (q * n).sum(1)[:, None] * n
    mean = np.zeros((N, 3)); tree = cKDTree(p); near_ = tree.query_ball_point(p, .16); inner = np.array([len(q) for q in near_]) / 1.; mean = np.array([p[q].mean(0) + .0 for q in near_]); rim = np.linalg.norm(p - mean, axis=1) / .16      # where in its bush: 0 in the middle, toward 1 at the rim
    crowd = np.clip(inner / np.percentile(inner, 80), 0, 1); L = (.060 + .10 * crowd * step(.1, .8, full)) * g.uniform(.6, 1.3, N); up = np.array([0, 0, 1.]); away = (p - mean) / np.maximum(np.linalg.norm(p - mean, axis=1), 1e-4)[:, None] * np.clip(rim, 0, .6)[:, None]
    foot = n + .30 * up + .4 * away + .35 * g.normal(size=(N, 3)); tip = .45 * n + .50 * up + .9 * away + .55 * g.normal(size=(N, 3)); puff = .55 * n + .45 * up + .9 * away; puff = (puff / np.linalg.norm(puff, axis=1)[:, None]) @ Z_UP
    def lean(v): v = v @ Z_UP; v = v / np.linalg.norm(v, axis=1)[:, None]; m = np.arccos(np.clip(v[:, 1], -1, 1)); h = np.maximum(np.hypot(v[:, 0], v[:, 2]), 1e-6); return np.c_[v[:, 0] / h, v[:, 2] / h] * np.minimum(m, 1.9)[:, None]
    root = (p - .008 * n) @ Z_UP; root[:, 1] += LIFT; A, B = lean(foot), lean(tip); half = np.minimum(L * g.uniform(.18, .32, N), .038); tone = g.uniform(-.09, .09, N) + .10 * clump; ph = .3 * g.uniform(0, 6.28, N) + 1.5 * clump; turn = g.uniform(0, np.pi, N); num = g.random(N)      # (neighbours sway nearly together)
    vert = np.zeros((N, 6, 27), "<f4")      # place 3, how open 1, colour 3, 1, custom 0 to 2 (12), rank, slope, across, its number, the way out of its bush 3
    def bend(h):
        o = np.zeros((N, 3))
        for x, w_ in zip(h * np.array([.0694, .33, .67, .9306]), [.1739, .3261, .3261, .1739]): b = A + (B - A) * x; m = np.hypot(*b.T); o += w_ * h * L[:, None] * np.c_[b[:, 0] * np.sinc(m / np.pi), np.cos(m), b[:, 1] * np.sinc(m / np.pi)]
        return o
    for i, h in enumerate([0., .5, 1.]):
        lit = np.clip(h * (.55 + .45 * np.clip(rim * 1.6, 0, 1)) + .25 * (1 - crowd), 0, 1)[:, None]; col = DEEP + (BODY - DEEP) * np.minimum(1, 1.7 * lit) + (TIP - BODY) * np.maximum(0, 2 * lit - 1); col = np.clip(col * (1 + tone[:, None] * [1., .8, .7]), 0, 1); q = root + bend(h)
        for j, side in enumerate((-1, 1)): t = vert[:, 2 * i + j]; t[:, :3] = q; t[:, 3] = .22 + .78 * lit[:, 0]; t[:, 4:7] = col; t[:, 8:11] = root; t[:, 11] = h; t[:, 12:14] = A; t[:, 14:16] = B; t[:, 16] = L; t[:, 17] = ph; t[:, 18] = np.cos(turn) * half * side; t[:, 19] = np.sin(turn) * half * side; t[:, 20] = (np.arange(N) + .5) / N; t[:, 22] = side; t[:, 23] = num; t[:, 24:27] = puff
    f = [[0, 2, 1], [1, 2, 3], [2, 4, 3], [3, 4, 5]]
    np.r_[np.array([N, 6, 27, len(f)], "<f4"), np.array(f, "<f4").ravel(), vert.ravel()].astype("<f4").tofile(out)
    print("plumes %d, triangles near %d, far %d, length %.0f to %.0f mm" % (N, N * len(f), int(N * SHARE) * len(f), *(1000 * np.percentile(L, [5, 95]))))
