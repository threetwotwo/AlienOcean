#!/usr/bin/env python3
"""tube_sponge.py 0.4.0 (reef thread, then small sea life thread, 26 Dec 2026; the garden's lead: a tube sponge "grown as one body"): tube sponges (Aplysina) of five to seven tubes that stand in one knobbly crust.
Built as the animal is: it first creeps over the stone as a crust, then sends up its chimneys, the oldest the tallest; they shoulder each other aside, so all lean out and bend up again, and every mouth looks a little outward.
0.2.0: the crust is a skin 3 to 4 cm thick in the tubes' own colour with an uneven edge. The first one was a hump of 9 cm with a round outline and a brown foot: two blind judges saw a mushroom and a brown disc.
The crust goes on 22 cm below its own middle, so it closes on a rounded or sloping stone, where the older tubes (coral_kit.py tubes: a slim foot, made for flat ground) went into the slope one by one and looked cut off.
usage: tube_sponge.py <out dir> <version> [a_violet ...]    (shapes a b c for slopes up to about 25 degrees, bsteep for 30 to 45: its +x points downhill; paints violet, gold) -> kf_kit_tubes_<paint>_<shape>_<version>.glb, four coarser levels, solid blocks in the first
"""
import os, sys
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import coral_kit as K, kit_export as X, solid as SO

SHAPES = {"a": dict(tall=(.90, .62, .52, .43, .37, .33), R=.066, lean=.30, seed=5), "b": dict(tall=(.84, .70, .45, .38, .31), R=.071, lean=.38, seed=14), "bsteep": dict(tall=(.84, .70, .45, .38, .31), R=.071, lean=.30, seed=14, slope=38), "c": dict(tall=(.88, .58, .54, .44, .40, .35, .30), R=.060, lean=.34, seed=23)}      # each tube's length (m), the leader first; its half width; how far the outer ones lean (rad)
PAINT = {"violet": dict(foot=(.26, .12, .44), body=(.50, .27, .72), lip=(.90, .78, .84), hole=(.05, .02, .10)), "gold": dict(foot=(.52, .29, .055), body=(.74, .47, .12), lip=(.99, .87, .55), hole=(.09, .03, .01))}      # linear
GRID = ((44, 52, 5, 6), (16, 15, 4, 4), (9, 7, 2, 2), (6, 4, 1, 1), (5, 2, 1, 1)); CRUST = ((96, 22), (48, 12), (22, 6), (12, 4), (8, 3))      # per level: round a tube, up it, over its lip, down inside; round the crust, across it
DEEP = .22      # m the crust reaches below its middle
ROUND = .80      # m, how round a stone the crust lies on without a gap: flatter ones only take in its edge
ss = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
unit = lambda v: v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12)


def places(o, g):      # where each tube stands: the leader first, each next one as near as its neighbours let it
    P = [np.zeros(2)]; r = [o["R"] * (.80 + .32 * (h / .9)) for h in o["tall"]]
    for i in range(1, len(r)):
        best = None
        for a in g.uniform(0, 2 * np.pi, 60):
            for d in np.arange(.05, .5, .006):
                p = d * np.array([np.cos(a), np.sin(a)])
                if all(np.linalg.norm(p - q) > .98 * (r[i] + r[j]) for j, q in enumerate(P)): break
            c = d + .10 * np.linalg.norm(p + .6 * np.mean(P, 0)) + g.uniform(0, .035)
            if best is None or c < best[0]: best = (c, p)
        P.append(best[1])
    P = np.array(P); return P - .5 * P.mean(0), np.array(r)


def grow(name, way, lv=0):
    o = SHAPES[name]; g = np.random.default_rng(o["seed"]); at, rad = places(o, g); ns, no, nl, ni = GRID[lv]; k = {n: np.array(v) for n, v in PAINT[way].items()}; m = lambda A, B, w: A + (B - A) * np.clip(w, 0, 1)[..., None]
    V, F, C = [], [], []; nv = 0; mid = at.mean(0); wide = max(np.linalg.norm(at - mid, axis=1) + rad)
    def add(p, c, f): nonlocal nv; V.append(p); C.append(c); F.append(np.asarray(f) + nv); nv += len(p)
    def closed(p, c):      # rings of points -> a body closed at both ends
        a, b = p.shape[:2]; i = np.arange(a * b).reshape(a, b); j = np.roll(i, -1, 1); A, B, D, E = i[:-1].ravel(), i[1:].ravel(), j[1:].ravel(), j[:-1].ravel(); n = a * b; q = np.r_[p.reshape(-1, 3), p[0].mean(0)[None], p[-1].mean(0)[None]]; f = np.r_[np.c_[A, B, D], np.c_[A, D, E], np.c_[np.full(b, n), i[0], j[0]], np.c_[np.full(b, n + 1), j[-1], i[-1]]]
        if np.einsum("ij,ij->i", q[f[:, 0]] - q[n], np.cross(q[f[:, 1]] - q[n], q[f[:, 2]] - q[n])).sum() < 0: f = f[:, ::-1]
        add(q, np.r_[c.reshape(-1, 3), c[0].mean(0)[None], c[-1].mean(0)[None]], f)
    # a steep one stands on a face that falls toward +x: its foot lies along the face, its tubes start square to it and bend up to the light
    t0 = np.radians(o.get("slope", 0)); turn = np.array([[np.cos(t0), np.sin(t0), 0], [-np.sin(t0), np.cos(t0), 0], [0, 0, 1]]); lay = lambda p, y: turn @ [p[0], y, p[1]]
    for i, (p, r, L) in enumerate(zip(at, rad, o["tall"])):
        ph = g.uniform(0, 6.28, 6); w1, w2, tone, knob = g.uniform(.8, 1.2, 4); out = p - mid; far = np.linalg.norm(out) / wide; a = np.arctan2(out[1], out[0]) + g.uniform(-.35, .35) if far > .12 else g.uniform(0, 6.28); lean = o["lean"] * (.55 + 1.05 * far) * w1; e = np.array([np.cos(a), 0, np.sin(a)]); side = np.array([-np.sin(a), 0, np.cos(a)]); up = np.array([0, 1., 0])
        # the way it grew: out from its neighbours, then up again, a slow sway to one side
        th = lambda s: lean * (1.45 - 1.75 * s + 1.0 * s ** 3); yaw = lambda s: .55 * np.sin(2.6 * s + ph[0]); S = np.linspace(0, 1, 60); T = np.cos(th(S))[:, None] * up + np.sin(th(S))[:, None] * (np.cos(yaw(S))[:, None] * e + np.sin(yaw(S))[:, None] * side); T = unit(T + (1.5 * np.sin(t0) * np.exp(-(S * L / (1.6 * r)) ** 2))[:, None] * turn[:, 1]) if t0 else T; W = np.r_[np.zeros((1, 3)), np.cumsum((T[1:] + T[:-1]) / 2, 0)] * (L + .06) / 59 + lay(p, -.06)
        s = np.linspace(0, 1, no) ** (1 if no < 8 else .92); lip = np.linspace(0, np.pi, nl + 1)[1:]; deep = min(.62, .26 / L); inn = np.linspace(0, 1, ni + 1)[1:]; roll = .20 * r      # rings: up the outside, over the rolled lip, down inside
        S_ = np.r_[s, np.ones(nl), 1 - deep * inn]; body = .62 + .54 * ss(s, .0, .92) + .055 * np.sin(s * L / r * 1.25 + ph[1]) + .035 * np.sin(s * L / r * 2.7 + ph[2]) - .06 * ss(s, .90, 1.); base = .95 * np.exp(-(np.clip(s * (L + .06) - .06, 0, 9) / (.85 * r)) ** 2)      # wider toward the mouth; its foot spreads into the crust
        top = body[-1] * r; R_ = np.r_[(body + base) * r, top - roll * (1 - np.cos(lip)) * .95 , (top - 1.9 * roll) * (1 - .30 * inn)]; Up = np.r_[np.zeros(no), roll * np.sin(lip) * .9, np.zeros(ni)]; Z = np.r_[np.zeros(no), np.zeros(nl), np.ones(ni)]
        ang = np.arange(ns) / ns * 2 * np.pi; O = np.stack([np.interp(S_, S, W[:, q]) for q in range(3)], 1); D = unit(np.stack([np.interp(S_, S, T[:, q]) for q in range(3)], 1)); U = unit(e - D * (D @ e)[:, None]); Q = np.cross(D, U); rr = np.repeat(R_[:, None], ns, 1); t_ = S_[:, None]; A = ang[None]
        ribs = np.sin(13 * A + 1.6 * np.sin(t_ * L / r * .7 + ph[3]) + ph[4]) * .022 * (lv < 2); lump = (np.sin(3 * A + ph[5] + t_ * L / r * .9) * np.sin(t_ * L / r * 1.9 + ph[2]) * .040 + np.sin(5 * A + ph[1] - t_ * L / r * 1.3) * np.sin(t_ * L / r * 3.1 + 2 * A) * .026) * knob; rr = rr * (1 + np.where(Z[:, None] > 0, .4, 1.) * (lump + ribs) * ss(t_, .02, .15)) * (1 + .05 * np.sin(2 * A + ph[3]))
        # its hide: broken ridges and warts, no two alike, and a colour that wears unevenly (0.3.1; Gary, 26 Dec: "like ... Microscopic cell organisms": smooth tubes of one colour)
        kk = np.random.default_rng(o["seed"] * 31 + i).normal(size=(12, 3)); hx, hy = np.cos(A), np.sin(A); hz = t_ * L / r * .5; n1 = sum(np.sin(3.2 * (u[0] * hx + u[1] * hy + u[2] * hz) + 9 * u[2]) for u in kk[:6]) / 2.4; n2 = sum(np.sin(7.5 * (u[0] * hx + u[1] * hy + .8 * u[2] * hz) + 9 * u[0]) for u in kk[6:]) / 2.4
        hide = (np.clip(n2, 0, 1.5) * .050 + .030 * n1) * (lv < 3) * ss(t_, .04, .2) * np.where(Z[:, None] > 0, .3, 1.); rr = rr * (1 + hide)
        ask = (-.36 * np.cos(A - .25 * w2) + .07 * np.sin(3 * A + ph[4]) + .05 * np.sin(2 * A + ph[0])) * r * np.r_[ss(s, 1 - 2.4 * r / L, 1.), np.ones(nl), 1 - ss(inn, 0, .5)][:, None]      # the mouth looks outward and is never quite level
        P = O[:, None] + D[:, None] * (Up[:, None] + ask)[..., None] + rr[..., None] * (np.cos(A)[..., None] * U[:, None] + np.sin(A)[..., None] * Q[:, None])
        h = t_ * L; c = m(np.broadcast_to(k["foot"], P.shape), k["body"], ss(h + .03 * np.sin(2 * A + ph[1]), .00, .24 + .30 * L) * np.ones_like(A)); c = m(c, .55 * k["body"] + .45 * k["lip"], ss(t_, .50, 1.0) * np.ones_like(A) * (.65 + .35 * L / .9)); c = c * ((1 + 2.2 * lump + 2.6 * ribs + 4.5 * hide + .10 * n1) * (.92 + .16 * (tone - .8) / .4))[..., None]
        z = np.r_[np.zeros(no - 1), .55, np.sin(np.clip(lip, 0, np.pi * .62)) * .5 + .5, 1 - ss(inn, .0, .34)][:, None] * np.ones_like(A); c = m(c, k["lip"], z * np.where(Z[:, None] > 0, .8, 1)); c = m(c, k["hole"], (Z[:, None] > 0) * ss(np.r_[np.zeros(no + nl), inn][:, None], .0, .22) * np.ones_like(A)); closed(P, c)
    # the crust: a skin 3 to 4 cm thick that hugs the tubes' feet and runs out over the stone in uneven lobes; it falls away as a rounded stone does (ROUND) and its edge rounds over and goes straight down into the rock
    n, mm = CRUST[lv]; A, T = np.meshgrid(np.arange(n) / n * 2 * np.pi, np.linspace(0, 1, mm + 1)[1:], indexing="ij"); a_ = np.arange(192) / 192 * 2 * np.pi; d_ = np.stack([np.cos(a_), np.sin(a_)], -1); q1 = g.uniform(0, 6.28, 6)
    c_, s_ = (at - mid) @ d_.T, np.abs((at - mid)[:, :1] * d_[:, 1] - (at - mid)[:, 1:] * d_[:, 0]); R1 = rad[:, None] * 1.75; hull = np.max(np.where(s_ < R1, c_ + np.sqrt(np.clip(R1 ** 2 - s_ ** 2, 0, None)), 0), 0); hull = ndimage.gaussian_filter1d(np.maximum(hull, .6 * hull.mean()), 5, mode="wrap")
    hull *= 1.03 + .11 * np.sin(2 * a_ + q1[0]) + .10 * np.sin(3 * a_ + q1[1]) + .08 * np.sin(5 * a_ + q1[2]) + .05 * np.sin(9 * a_ + q1[3]) + .035 * np.sin(14 * a_ + q1[4]); hull = np.interp(A[:, 0], np.r_[a_, 6.2832], np.r_[hull, hull[0]])
    kt = [0, .30, .60, .78, .86, .92, 1.]; rr = np.interp(T, kt, [0, .45, .84, .985, 1.02, 1.0, .75]) * hull[:, None]; y = np.interp(T, kt, [.036, .036, .033, .020, -.004, -.05, -DEEP]) - rr ** 2 / (2 * ROUND); W = np.stack([rr * np.cos(A) + mid[0], y, rr * np.sin(A) + mid[1]], -1)
    a, d = g.uniform(0, 6.28, 150), np.sqrt(g.uniform(.03, 1.0, 150)); hh = np.interp(a, np.r_[A[:, 0], 6.2832], np.r_[hull, hull[0]]) * d; pts = np.stack([hh * np.cos(a) + mid[0], .034 - hh ** 2 / (2 * ROUND), hh * np.sin(a) + mid[1]], -1); size = g.uniform(.016, .036, 150); dd, ii = cKDTree(pts).query(W.reshape(-1, 3), k=3); dome = np.sqrt(np.clip(1 - (dd / size[ii]) ** 2, 0, 1)) * size[ii]; dome = dome.max(1).reshape(A.shape) * (T < .9)
    flat = np.stack([np.cos(A) * .3, np.full(A.shape, .95), np.sin(A) * .3], -1); P = W + flat * (dome * .55)[..., None]; near = np.min([np.hypot(P[..., 0] - q[0], P[..., 2] - q[1]) / r for q, r in zip(at, rad)], 0); c = m(np.broadcast_to(k["foot"], P.shape), k["body"], .42 + .58 * dome / .036) * (.62 + .38 * ss(near, .9, 1.7))[..., None] * (.70 + .30 * (1 - ss(T, .80, .97)))[..., None]; P = P @ turn.T; closed(np.swapaxes(P, 0, 1), np.swapaxes(c, 0, 1))
    V = np.concatenate(V); F = np.concatenate(F); return V, F, K.normals(V, F), np.clip(np.concatenate(C), 0, 1)


if __name__ == "__main__":
    out, ver = sys.argv[1:3]; os.makedirs(out, exist_ok=True)
    for q in sys.argv[3:] or ["%s_%s" % (s, w) for s in SHAPES for w in PAINT]:
        s, way = q.split("_"); row = []
        for lv in range(5):
            V, F, N, C = grow(s, way, lv); nm = "kf_kit_tubes_%s_%s_%s" % (way, s, ver) + ("_l%d" % lv if lv else ""); path = os.path.join(out, nm + ".glb"); X.glb(path, nm, V, F, N, np.c_[C, np.full(len(V), .5)], None); row.append(len(F))
            if lv == 0: j, B = SO.load(path); bl = SO.blocks(SO.verts(j, B)); open(path, "wb").write(SO.add(j, B, nm, bl)); size = np.ptp(V, 0).round(2)
        print(q, "size", size, "triangles", row, "solid blocks", len(bl), flush=True)
