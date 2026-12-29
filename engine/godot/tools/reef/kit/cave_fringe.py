#!/usr/bin/env python3
"""cave_fringe.py 0.1.0 (caves thread, 29 Dec 2026; Gary: "Moss work?"): moss that hangs in strands from the rim of a cave's opening, where daylight comes past the stone from behind.
It grows where the light says so: on faces that look sideways or down, close to a free way up to the surface, thick at the lip and gone two or three metres in. Every strand is a plume of look/soft_life.gdshader, as in cave_tufts.py, so it sways, keeps its length and glows when the sun is behind it.
usage (in engine/godot): cave_fringe.py <rocks.json> <folder with vol.f16 + vol.json> <out.tufts> --hole x,y,z [--reach 5] [--strands 9000] [--lawn x,y,z,r[,how many]] [--ground profile.json, so none stands under the sand]      --lawn: short soft tufts on the lit tops round that place too, so a mossy stone has a furred outline and not a painted one"""
import json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, ".."), os.path.join(HERE, "../../blockout")]
import trimesh
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree
from trimesh.ray.ray_pyembree import RayMeshIntersector
from finger_cushion import step
from ledge_film import noise
from cave_moss import rock, LIFT, Z_UP
from cave_tufts import ground
DEEP, BODY, TIP = np.array([.085, .090, .055]), np.array([.225, .220, .110]), np.array([.40, .385, .190])      # sRGB: olive, nearly black at the root, yellower where light comes through the ends

if __name__ == "__main__":
    a = sys.argv[1:]; opt = {k: a[a.index(k) + 1] for k in ("--hole", "--reach", "--strands", "--lawn", "--ground") if k in a}; src, light, out = a[:3]; C = np.array(list(map(float, opt["--hole"].split(",")))); reach = float(opt.get("--reach", 5)); many = int(opt.get("--strands", 9000)); g = np.random.default_rng(11)
    H, V, F, o = {}, [], [], 0
    for s in json.load(open(src))["stones"]:
        if "drip" in s["piece"]: continue
        M = np.array(s["at"]).reshape(3, 4); v, _, _, f = H.setdefault(s["piece"], rock(s["piece"])); V.append(v @ M[:, :3].T + M[:, 3]); F.append(f + o); o += len(v)
    for s in json.load(open(src)).get("rubble", []):      # the stones jammed in the opening carry it too
        if s.get("role") == "jammed":
            for m in s["at"]: M = np.array(m).reshape(3, 4); v, _, _, f = H.setdefault(s["piece"], rock(s["piece"])); V.append(v @ M[:, :3].T + M[:, 3]); F.append(f + o); o += len(v)
    V, F = np.concatenate(V), np.concatenate(F); rays = RayMeshIntersector(trimesh.Trimesh(V, F, process=False)); T = V[F]; mid = T.mean(1); T = T[(np.hypot(*(mid[:, :2] - C[:2]).T) < reach) & (np.abs(mid[:, 2] - C[2] + 2.5) < 4.5)]
    c = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); area = np.linalg.norm(c, axis=1) / 2; k = g.choice(len(T), 300000, p=area / area.sum()); u, w = np.sqrt(g.random(len(k))), g.random(len(k)); p = T[k, 0] * (1 - u)[:, None] + T[k, 1] * (u * (1 - w))[:, None] + T[k, 2] * (u * w)[:, None]; n = c[k] / np.maximum(2 * area[k], 1e-12)[:, None]
    def free(q, d): return ~rays.intersects_any(q, np.tile(d, (len(q), 1)).astype("f8"))
    q = p + .05 * n; ok = n[:, 2] < .45; p, n, q = p[ok], n[ok], q[ok]
    down = np.full(len(p), 9.); i, ri = rays.intersects_location(q, np.tile([0, 0, -1.], (len(q), 1)), multiple_hits=False)[:2]; down[ri] = np.linalg.norm(i - q[ri], axis=1)      # room to hang
    lip = np.zeros(len(p))
    for k in range(16):      # how near a free way up is: a step out of .25 to .9 m from here, then straight to the surface
        t = 2 * np.pi * k / 16; d = np.array([np.cos(t), np.sin(t), 0.])
        for r, w_ in ((.25, 1.), (.55, .75), (.95, .45)):
            e = q + r * d; out_ = (n @ d) > -.3; lip = np.maximum(lip, w_ * (free(e, [0, 0, 1.]) & out_))
            if r < .5: h = np.full(len(e), 99.); i, ri = rays.intersects_location(e, np.tile([0, 0, 1.], (len(e), 1)), multiple_hits=False)[:2]; h[ri] = i[:, 2] - e[ri, 2]; lip = np.maximum(lip, .7 * ((h > 1.2) & out_ & free(q, d)))      # the lip of a ledge that the opening lights
    J = json.load(open(os.path.join(light, "vol.json"))); gx, gy, gz = J["n"]; vol = np.fromfile(os.path.join(light, "vol.f16"), "<f2").reshape(6, gy, gz, gx, 4).astype("f4"); at = p + .9 * n; co = [(at[:, 2] + LIFT - J["org"][1]) / J["up"], (-at[:, 1] - J["org"][2]) / J["across"], (at[:, 0] - J["org"][0]) / J["across"]]
    E = np.log10(np.maximum(map_coordinates((vol[..., :3] @ [.2, .6, .2]).mean(0), co, order=1, mode="nearest") / np.maximum(map_coordinates(vol[0, ..., 3], co, order=1, mode="nearest"), .05), 1e-3)); wide, clump = noise(g, 1.4)(p), noise(g, .24)(p)
    full = lip * step(2.0, 2.8, E) * step(.45, .0, n[:, 2]) * step(.25, .7, down) * step(-.45, .45, .8 * wide + .6 * clump); print("points", len(p), "at the lip %.0f %%, grows %.0f %%" % (100 * (lip > .4).mean(), 100 * (full > .2).mean()), "light", np.percentile(E, [10, 50, 90]).round(2))
    keep = (p, n, full, clump, down, np.zeros(len(p), bool))
    k = g.choice(len(p), many, p=full ** 1.2 / (full ** 1.2).sum()); p, n, full, clump, down, low = (q[k] for q in keep)
    if "--lawn" in opt:      # what faces up and gets light, in cushions; between stones and on the shaded side it thins out
        q = list(map(float, opt["--lawn"].split(","))); X, r, much = np.array(q[:3]), q[3], int(q[4]) if len(q) > 4 else 12000; T = V[F]; mid = T.mean(1); T = T[np.linalg.norm(mid - X, axis=1) < r]; c = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); area = np.linalg.norm(c, axis=1) / 2
        k = g.choice(len(T), 200000, p=area / area.sum()); u, w = np.sqrt(g.random(len(k))), g.random(len(k)); P = T[k, 0] * (1 - u)[:, None] + T[k, 1] * (u * (1 - w))[:, None] + T[k, 2] * (u * w)[:, None]; m = c[k] / np.maximum(2 * area[k], 1e-12)[:, None]; at = P + .9 * m
        E = np.log10(np.maximum(map_coordinates((vol[..., :3] @ [.2, .6, .2]).mean(0), [(at[:, 2] + LIFT - J["org"][1]) / J["up"], (-at[:, 1] - J["org"][2]) / J["across"], (at[:, 0] - J["org"][0]) / J["across"]], order=1, mode="nearest") / np.maximum(map_coordinates(vol[0, ..., 3], [(at[:, 2] + LIFT - J["org"][1]) / J["up"], (-at[:, 1] - J["org"][2]) / J["across"], (at[:, 0] - J["org"][0]) / J["across"]], order=1, mode="nearest"), .05), 1e-3))
        over = np.full(len(P), 9.); i, ri = rays.intersects_location(P + .02 * m, m, multiple_hits=False)[:2]; over[ri] = np.linalg.norm(i - P[ri], axis=1)      # (a cave has a roof: only what lies close over it shuts it in)
        if "--ground" in opt: over[P[:, 2] < ground(opt["--ground"])(P) + .03] = 0
        a_, b_ = noise(g, .75)(P), noise(g, .16)(P); full_ = step(2.1, 2.7, E) * step(.05, .55, m[:, 2]) * step(-.30, .45, .7 * a_ + .6 * b_) * (over > .25); k = g.choice(len(P), much, p=full_ / full_.sum())
        p, n, full, clump, down, low = np.r_[p, P[k]], np.r_[n, m[k]], np.r_[full, full_[k]], np.r_[clump, b_[k]], np.r_[down, np.full(much, 9.)], np.r_[low, np.ones(much, bool)]; mix_ = g.permutation(len(p)); p, n, full, clump, down, low = (q[mix_] for q in (p, n, full, clump, down, low)); print("lawn: %d tufts, it grows on %.0f %% there" % (much, 100 * (full_ > .3).mean()))
    N = len(p); p = p + g.normal(size=(N, 3)) * .006
    lone = noise(g, .5)(p); L = np.minimum((.12 + .42 * full * step(-.5, .7, clump + .5 * lone)) * g.uniform(.45, 1.25, N), .8 * down); side = n * [1, 1, 0]; L = np.where(low, (.016 + .030 * full * step(-.3, .8, clump)) * g.uniform(.6, 1.4, N), L)
    foot = .8 * n + .25 * g.normal(size=(N, 3)) + [0, 0, -.35]; tip = .10 * side + .16 * g.normal(size=(N, 3)) + [0, 0, -1.]; up = low[:, None]; foot = np.where(up, n + .35 * g.normal(size=(N, 3)), foot); tip = np.where(up, .7 * n + .5 * g.normal(size=(N, 3)) + [.25, -.15, .15], tip); puff = side * .8 + [0, 0, -.35] + .15 * g.normal(size=(N, 3)); puff = np.where(up, n + .25 * g.normal(size=(N, 3)), puff); puff = (puff / np.linalg.norm(puff, axis=1)[:, None]) @ Z_UP
    def lean(v): v = v @ Z_UP; v = v / np.linalg.norm(v, axis=1)[:, None]; m = np.arccos(np.clip(v[:, 1], -1, 1)); h = np.maximum(np.hypot(v[:, 0], v[:, 2]), 1e-6); return np.c_[v[:, 0] / h, v[:, 2] / h] * m[:, None]
    root = (p - .01 * n) @ Z_UP; root[:, 1] += LIFT; B = lean(tip); A = lean(foot); A = B / np.maximum(np.linalg.norm(B, axis=1), 1e-6)[:, None] * np.linalg.norm(A, axis=1)[:, None]      # (first and last lean go round the same side, or the strand would turn over itself)
    half = np.where(low, L * g.uniform(.16, .26, N), np.clip(L * g.uniform(.020, .040, N), .004, .010)); tone = g.uniform(-.14, .14, N) + .14 * clump - .10 * low; ph = .3 * g.uniform(0, 6.28, N) + 1.5 * clump; turn = g.uniform(0, np.pi, N); num = g.random(N); rows = 5; W = []
    vert = np.zeros((N, 2 * rows, 27), "<f4")
    def bend(h):
        o = np.zeros((N, 3))
        for x, w_ in zip(h * np.array([.0694, .33, .67, .9306]), [.1739, .3261, .3261, .1739]): b = A + (B - A) * x; m = np.hypot(*b.T); o += w_ * h * L[:, None] * np.c_[b[:, 0] * np.sinc(m / np.pi), np.cos(m), b[:, 1] * np.sinc(m / np.pi)]
        return o
    for i in range(rows):
        h = i / (rows - 1); lit = np.full(N, h ** .8)[:, None]; col = DEEP + (BODY - DEEP) * np.minimum(1, 1.9 * lit) + (TIP - BODY) * np.where(low, .35, 1.)[:, None] * np.maximum(0, 2 * lit - 1); col = np.clip(col * (1 + tone[:, None]), 0, 1); q = root + bend(h)
        for j, s in enumerate((-1, 1)): t = vert[:, 2 * i + j]; t[:, :3] = q; t[:, 3] = .25 + .75 * h; t[:, 4:7] = col; t[:, 8:11] = root; t[:, 11] = h; t[:, 12:14] = A; t[:, 14:16] = B; t[:, 16] = L; t[:, 17] = ph; t[:, 18] = np.cos(turn) * half * s; t[:, 19] = np.sin(turn) * half * s; t[:, 20] = (np.arange(N) + .5) / N; t[:, 22] = s; t[:, 23] = num; t[:, 24:27] = puff
    f = [q for i in range(rows - 1) for q in ([2 * i, 2 * i + 2, 2 * i + 1], [2 * i + 1, 2 * i + 2, 2 * i + 3])]
    np.r_[np.array([N, 2 * rows, 27, len(f)], "<f4"), np.array(f, "<f4").ravel(), vert.ravel()].astype("<f4").tofile(out); print("strands %d, triangles %d, length %.0f to %.0f mm; heights %.1f to %.1f" % (N, N * len(f), *(1000 * np.percentile(L, [5, 95])), *np.percentile(p[:, 2], [2, 98])))
