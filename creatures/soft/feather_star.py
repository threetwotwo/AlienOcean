#!/usr/bin/env python3
"""feather_star.py 0.5.0 (reef thread, 26 Dec 2026; Gary: "Feel free to create more species"): feather stars (Comatulida) for the soft life of a reef (adapters/godot/soft_life.gd).
Built as the animal is: a small cup that holds on with hooked claws, and 10 to 20 long arms held out into the water, a crown wider across the current than along it; each arm sweeps up and its end curls. Along both sides of every arm stands a row of fine
side branches in an open V: together they are the net it holds into the current. An arm bends as an anemone's does (creatures/soft/soft_life.py: two leans, its length kept), and its side branches ride
on it, so water and passing fish move the whole feather. Three animals, 50 to 65 cm across: a = a wide fan, b = many arms, a deeper bowl, c = younger, fewer arms. (0.1.0 was 30 cm with its arms curled in: too small to read from 5 m, and it seemed to hover.)
usage: feather_star.py OUT [gold_a ...]   -> OUT/feather_star_<paint>_<a b c>/{soft,soft_LOD1,soft_LOD2,soft_close}.glb
Vertex layout: soft_life.py write(); the slope of a side branch's blade is 10 + the bearing of its face round the arm (soft_life.gdshader 0.6.0).
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from soft_life import A, curve, dirs, mix, rgb, ss, turn_to, write

# n arms, len (m), r its thickness at the cup (radius), out/curl = lean at the foot and at the end (rad from upright, minus = in over the cup), flat = how much of the crown is left along the current: 1 a bowl, 0 a fan, wild = how far single arms differ, pin = its longest side branch (m), vee = how far both rows rise toward the mouth's side (rad)
STARS = {"a": dict(n=20, len=.385, r=.0044, out=1.42, curl=-.62, flat=.62, wild=.50, pin=.042, vee=.36, seed=3), "b": dict(n=21, len=.350, r=.0041, out=1.50, curl=-.95, flat=.80, wild=.45, pin=.037, vee=.42, seed=8), "c": dict(n=15, len=.300, r=.0040, out=1.36, curl=-.40, flat=.66, wild=.55, pin=.036, vee=.36, seed=15)}
PAINTS = {"gold": dict(axis=("#5a2412", "#9a4a18"), pin=("#b8600f", "#e89a1c", "#ffe9a6"), cup="#30100a", root="#5c1c0a"), "wine": dict(axis=("#2c0c1c", "#5c1830"), pin=("#5e1230", "#941f42", "#ffd2c2"), cup="#1e0812", root="#3a0a1c")}
LOD = [(44, 12, 3, 1.75), (24, 8, 3, 4.0), (8, 5, 3, 9.)]      # pairs of side branches an arm, rings and sides of the arm (0 = the blades alone), how much wider a blade is than the finest
CLOSE = (92, 18, 5, .75)
DEEP = lambda h: 1 - ss(h, .10, .62)      # an arm is deep in colour at its root and wears its bright one toward the tip only: else a crown melts into one patch and reads as a flower from 3 m
# from afar it stays a star: a coarser level keeps the arms whose rank is below SHARE, and all of it is SIZE as thick; the finer level turns into that before it hands over (soft_life.gd `share` and `size`, size there = from one level to the next)
SHARE, SIZE = [1., .58, .40], [1., 1.30, 1.60]


def build(name, lod, way="gold"):
    PAINT = PAINTS[way]; o = STARS[name]; g = np.random.default_rng(o["seed"]); pairs, nr, ns, wide = CLOSE if lod == "close" else LOD[lod]; share, thick = (1., 1.) if lod == "close" else (SHARE[lod], SIZE[lod]); rank = 0.; V = {q: [] for q in ("p", "n", "root", "h", "foot", "tip", "L", "ph", "ox", "oz", "slope", "col", "open", "rank", "axis")}; F = []; nv = 0
    ax0, ax1, p0, p1, p2 = (rgb(q) for q in PAINT["axis"] + PAINT["pin"]); deep = rgb(PAINT["root"])
    def put(tri, root, h, foot, tip, L, ph, ox, oz, slope, col, open_):      # places and normals are worked out from the arm here, as the shader does
        nonlocal nv; ox, oz = ox * thick, oz * thick; c = len(h); fo, ti = np.repeat(foot[None], c, 0), np.repeat(tip[None], c, 0); t = dirs(fo + (ti - fo) * h[:, None]); r = np.hypot(ox, oz) + 1e-9; X = root + curve(fo, ti, np.full(c, L), h) + turn_to(t, ox, oz)
        N = np.where((slope > 5)[:, None], turn_to(t, np.cos(slope - 10), np.sin(slope - 10)), turn_to(t, ox / r, oz / r) - t * np.where(slope > 5, 0, slope)[:, None]); N /= np.linalg.norm(N, axis=1)[:, None]
        for q, v, w in (("p", X, 3), ("n", N, 3), ("root", root, 3), ("h", h, 0), ("foot", foot, 2), ("tip", tip, 2), ("L", L, 0), ("ph", ph, 0), ("ox", ox, 0), ("oz", oz, 0), ("slope", slope, 0), ("col", col, 3), ("open", open_, 0), ("rank", rank, 0), ("axis", 0., 2)): V[q].append(np.broadcast_to(np.asarray(v, float), (c, w) if w else (c,)))
        F.append(np.asarray(tri) + nv); nv += c
    def tube(root, foot, tip, L, ph, rad, nr_, ns_, col, open_):
        h = np.repeat(np.linspace(0, 1, nr_), ns_); th = np.tile(np.arange(ns_) / ns_ * 2 * np.pi, nr_); r = rad(h); i = np.arange(nr_ * ns_).reshape(nr_, ns_); j = np.roll(i, -1, 1); a, b, c, d = i[:-1], i[1:], j[1:], j[:-1]
        put(np.concatenate([np.stack([a, b, c], -1).reshape(-1, 3), np.stack([a, c, d], -1).reshape(-1, 3)]), root, h, foot, tip, L, ph, r * np.cos(th), r * np.sin(th), np.gradient(rad(np.linspace(0, 1, nr_)), L / (nr_ - 1)).repeat(ns_), col(h), open_(h))
    n = o["n"]; up = A([0, .046, 0]); turn = g.uniform(0, 6.28); lazy = g.uniform(0, 6.28)
    order = [0]      # which arms stay longest: always the one farthest from those already there, so the crown stays round
    while len(order) < n: order.append(max((q for q in range(n) if q not in order), key=lambda q: (min(min((q - j) % n, (j - q) % n) for j in order), -q)))
    for k in range(n):
        an = turn + (k + g.uniform(-.28, .28)) / n * 2 * np.pi; e = A([np.cos(an), np.sin(an)]); side = A([-e[1], e[0]]); w = g.normal(size=4); L = o["len"] * g.uniform(.82, 1.10); down = .30 * np.cos(an - lazy)      # to one side the crown hangs lower
        fan = A([1, o["flat"]]); foot = fan * e * (o["out"] + .16 * w[0] + .5 * down) + side * .16 * w[1]; tip = A([1, o["flat"] ** .5]) * e * (o["curl"] + o["wild"] * w[2] + down + (1.5 if g.random() < .22 else 0)) + side * .55 * w[3] * o["wild"] / .4; root = up + A([e[0], .15, e[1]]) * .010; ph = 6.2832 * ((k / n * 1.5) % 1); tone = 1 + .10 * g.normal(); gb = np.random.default_rng(1000 * o["seed"] + k)      # (the side branches draw from their own numbers, so the arms are the same at every level)
        rad = lambda h: o["r"] * (1 - .72 * h) + 1e-5; band = lambda h: .5 + .5 * np.sin(h * 2 * np.pi * L / .036 + ph)      # joints lighter and darker every 3 to 4 cm
        rank = (order.index(k) + .5) / n
        if rank >= share: continue
        if ns: tube(root, foot, tip, L, ph, rad, nr, ns, lambda h: np.clip(mix(mix(ax0, ax1, (.25 + .75 * band(h))[:, None]), deep * .7, .75 * DEEP(h)[:, None]) * tone, 0, 1), lambda h: .22 + .73 * ss(h, 0, .6))
        hs = .035 + .955 * (np.arange(pairs) + .5) / pairs; hs = np.repeat(hs, 2); sg = np.tile([-1., 1.], pairs); hs = hs + sg * .23 / pairs + gb.normal(size=len(hs)) * .06 / pairs      # left and right take turns
        ln = o["pin"] * ss(hs, -.02, .16) * (1 - .62 * ss(hs, .45, 1.)) * gb.uniform(.88, 1.08, len(hs)); vee = o["vee"] + gb.normal(size=len(hs)) * .09; d = np.cos(vee)[:, None] * sg[:, None] * side - np.sin(vee)[:, None] * e      # both rows rise on the inner side
        ww = .00215 * wide * (1 - .35 * hs); lead = .62 * ln / L; tb = band(hs) * .35
        for m, (h0, l, q, wm, ld, b) in enumerate(zip(hs, ln, d, ww, lead, tb)):      # a blade: foot, two pairs of shoulders, a blunt end; seen from both faces
            hh = A([h0, h0 + ld * .30 - wm / L, h0 + ld * .30 + wm / L, h0 + ld * .86 - .8 * wm / L + min(.06 * ld, .4 * wm / L), h0 + ld * .86 + .8 * wm / L - min(.06 * ld, .4 * wm / L), h0 + ld]); f = A([.03, .38, .38, .82, .82, 1.]) * l; mid = p1 * (1 - b) + p0 * b; end = mix(mid, p2, .55); w_ = float(DEEP(h0)); col = np.stack([mix(p0, p1, .2), mid, mid, end, end, p2]); col = mix(col, deep * A([.6, .8, .8, 1.2, 1.2, 1.7])[:, None], .93 * w_) * tone; an_ = np.arctan2(q[1], q[0]); op = (.22 + .78 * ss(np.full(6, h0), 0, .6)) * A([.6, .8, .8, .95, .95, 1.])
            for s_ in (1, -1):
                if lod == 2 and len(hh) == 6: hh, f, col, op = hh[[0, 1, 2, 5]], f[[0, 1, 2, 5]] * A([1, 1.5, 1.5, 1]), col[[0, 1, 2, 4]], op[[0, 1, 2, 5]]
                T = [[0, 1, 2], [1, 3, 2]] if len(hh) == 4 else [[0, 1, 2], [1, 3, 2], [2, 3, 4], [3, 5, 4]]; put(T if s_ > 0 else [t[::-1] for t in T], root, hh, foot, tip, L, ph, f * q[0], f * q[1], np.full(len(hh), 10 + an_ + s_ * np.pi / 2), np.clip(col, 0, 1), op)
    rank = 0.; cup = rgb(PAINT["cup"]); m = 10 if lod in (0, "close") else 6      # the cup, a low dome; then the claws that hold on
    tube(A([0, .020, 0]), A([0., 0.]), A([0., 0.]), .032, 0., lambda h: .0190 * np.sqrt(np.clip(1 - (2 * h - 1) ** 2, 0, 1)) + 1e-5, 6 if m > 6 else 4, m, lambda h: np.repeat(cup[None], len(h), 0), lambda h: .3 + .5 * h)
    for k in range(16):
        rank = (k + .5) / 16 + .001
        an = k * 2.39996; e = A([np.cos(an), np.sin(an)]); lean, end, long = 1.05 + .20 * g.normal(), 3.1 + .25 * g.normal(), .100 * g.uniform(.8, 1.2)
        if rank >= share: continue
        tube(A([e[0] * .013, .030, e[1] * .013]), e * lean, e * end, long, 0., lambda h: .0042 * (1 - .6 * h) + 1e-5, {"close": 7, 0: 5, 1: 4, 2: 3}[lod], 3, lambda h: np.repeat((cup * .5 + ax1 * .45)[None], len(h), 0).clip(0, 1), lambda h: np.full(len(h), .45))
    V = {q: np.concatenate(v) for q, v in V.items()}; V["tri"] = np.concatenate(F)
    f = np.cross(V["p"][V["tri"][:, 1]] - V["p"][V["tri"][:, 0]], V["p"][V["tri"][:, 2]] - V["p"][V["tri"][:, 0]]); w = np.linalg.norm(f, axis=1); good = float(w[(f * V["n"][V["tri"]].sum(1)).sum(1) > 0].sum() / w.sum()); assert good > .97, "only %.2f of the skin faces outward" % good
    return V


if __name__ == "__main__":
    for q in sys.argv[2:] or ["%s_%s" % (w, s) for w in PAINTS for s in STARS]:
        way, s = q.split("_"); nm = "feather_star_" + q; os.makedirs(os.path.join(sys.argv[1], nm), exist_ok=True)
        for i in (0, 1, 2, "close"): V = build(s, i, way); write(os.path.join(sys.argv[1], nm, "soft%s.glb" % ("_close" if i == "close" else "" if i == 0 else "_LOD%d" % i)), V, nm); print(nm, i, len(V["tri"]), "triangles", "size", np.ptp(V["p"], 0).round(3))
