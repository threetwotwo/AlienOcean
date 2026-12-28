#!/usr/bin/env python3
"""Grows the sky's small cast of cloud bodies (sky thread, 28 Dec 2026): assets/sky/cloud_cast.bin.gz

A cumulus is the trail of warm air that rose through it. So each body here is grown the way it comes about: thermals leave the
warm ground one after another, each rises along the lean of the wind, swells as it takes in air, and throws smaller turrets out of
its upper skin, those smaller ones again; what has sunk below the height where water condenses is no cloud, so the base is flat.
Nothing is placed by hand: a kind is six numbers (KINDS), a body is a kind and a seed.

File: uint8, BODIES bodies of N x NY x N points (x fastest, then z slices, y the rows), one after the other along z; 128 = the skin,
more = inside; one step = RANGE / 127 of the body's width. look/sky_map.glsl reads it. Run: python3 tools/sky/grow_clouds.py
"""
import gzip, os, sys
import numpy as np

N, NY = 96, 64
RANGE = 0.14
# A few big swells carry the shape and the small heads gather on what still rises, the crown; flanks and foot stay plain (STYLE.md: few big soft masses, detail at the edge).
# kind: swells beside the lead, how far they stand apart, size of the lead and of the least, how high the lead climbs (x width), lean of the wind
KINDS = {
    "humilis":   dict(n=5, spread=.36, r=(.075, .135), top=(.03, .11), lean=.06),
    "mediocris": dict(n=7, spread=.37, r=(.070, .125), top=(.03, .27), lean=.08),
    "congestus": dict(n=10, spread=.42, r=(.075, .135), top=(.05, .46), lean=.10),
    "fractus":   dict(n=10, spread=.38, r=(.035, .085), top=(.04, .14), narrow=.5, lean=.25),
}
BODIES = [("humilis", 13), ("humilis", 19), ("mediocris", 29), ("mediocris", 23), ("mediocris", 28), ("congestus", 4), ("congestus", 24), ("fractus", 4)]
ASPECT = {"humilis": .42, "mediocris": .54, "congestus": .86, "fractus": .36}      # the box's height over its width


def grow(kind, seed):
    k = KINDS[kind]; g = np.random.default_rng(seed); balls = []; a0 = g.uniform(0, 2 * np.pi)
    lean = np.array([np.cos(a0), np.sin(a0)]) * k["lean"]; long_ = np.array([np.cos(a0), np.sin(a0)]); cross = np.array([-long_[1], long_[0]])
    lead = g.uniform(-.16, .16)                                           # the lead stands off the middle of a long foot, the others step down from it to both sides
    for i in range(k["n"] + 1):
        if i == 0: foot, w = lead * long_, 0.0
        else:
            side = 1 if (i % 2) == (seed % 2) else -1; out = (i + 1) // 2 / ((k["n"] + 1) // 2)
            foot = lead * long_ + side * long_ * k["spread"] * (.12 + .88 * out ** 1.2) * g.uniform(.8, 1.1) + cross * g.normal(0, .12 if kind == "humilis" else .09); w = min((.04 if i == 1 else .20) + .78 * out * g.uniform(.7, 1.05), 1.0)
        r0 = k["r"][1] + (k["r"][0] - k["r"][1]) * w; top = k["top"][1] + (k["top"][0] - k["top"][1]) * w
        if i > 0: top *= g.uniform(.78, 1.05)
        y = 0.0
        while True:                                                       # the thermal climbs, one swell on the other, and keeps its round head
            q = y / max(k["top"][1], 1e-3); r = r0 * (1.0 - .22 * min(y / max(top, 1e-3), 1.0)) * g.uniform(.9, 1.1)
            at = foot + lean * q + g.normal(0, .22 * r, 2); balls.append((at[0], y + .2 * r, at[1], r, 0, min((y + .02) / (top + .02), 1.0) * (1.0 - .35 * w)))
            if y >= top: break
            y = min(y + r * g.uniform(.7, .95), top) if top - y > .35 * r else top + 1e-6
    # heads: the crown of a swell that still climbs throws smaller ones, those once more; a flank that has stopped rising throws hardly any
    level = balls[:]
    for gen, (num, lo, hi, least) in enumerate([(12, .38, .62, .022), (8, .38, .58, .012)]):
        nxt = []
        for (x, y, z, r, _, rise) in level:
            for _i in range(num):
                v = g.normal(size=3); v[1] = abs(v[1]) * (.6 + rise) + .15 * rise; v /= np.linalg.norm(v)
                if g.random() > rise * (.45 + .55 * v[1]) * 2.0: continue
                rr = r * g.uniform(lo, hi)
                if rr < least: continue
                p = np.array([x, y, z]) + v * (r - .30 * rr); nxt.append((p[0], p[1], p[2], rr, gen + 1, rise * (.35 + .65 * max(v[1], 0))))
        balls += nxt; level = nxt
    return np.array(balls, np.float32)[:, :5]


def grow_scrap(kind, seed):
    """A torn scrap under a storm: many small thermals, no lead."""
    k = KINDS[kind]; g = np.random.default_rng(seed); balls = []
    lean_a = g.uniform(0, 2 * np.pi); lean = np.array([np.cos(lean_a), np.sin(lean_a)]) * k["lean"]
    stretch = g.uniform(.5, .8); turn = g.uniform(0, np.pi)
    # the strongest thermal stands off the middle, the others gather round it: one head, no row of equals
    head = g.uniform(-.17, .17, 2)
    for i in range(k["n"]):
        w = (i / (k["n"] - 1)) ** .8 if i else 0.0                       # 0 the strongest, 1 the weakest and farthest out
        a = g.uniform(0, 2 * np.pi); d = k["spread"] * (w if i != 1 else g.uniform(.4, .6)) * g.uniform(.75, 1.05)      # (the second one stands well aside: two heads, never a cone)
        p = np.array([np.cos(a) * d, np.sin(a) * d * stretch]); c, s = np.cos(turn), np.sin(turn)
        foot = head + np.array([p[0] * c - p[1] * s, p[0] * s + p[1] * c])
        r0 = k["r"][1] + (k["r"][0] - k["r"][1]) * w; top = (k["top"][1] + (k["top"][0] - k["top"][1]) * w ** 1.05) * (g.uniform(.5, 1.12) if i > 1 else (1.0, g.uniform(.72, .95))[i])
        y = 0.0
        while True:                                                       # the thermal climbs, one swell on the other
            q = min(y / max(k["top"][1], 1e-3), 1.0)
            r = r0 * (1.0 - k["narrow"] * min(y / max(top, 1e-3), 1.0) ** 2.4) * g.uniform(.86, 1.1)
            at = foot + lean * q + g.normal(0, .16 * r, 2)
            balls.append((at[0], y + .25 * r, at[1], r, 0))
            if y >= top: break
            y += r * g.uniform(.55, .8)
    # turrets: every swell throws smaller ones out of its upper, outer skin; those again
    level = [b for b in balls]
    for gen, (num, lo, hi) in enumerate([(7, .42, .62), (5, .38, .56)]):
        nxt = []
        for (x, y, z, r, _) in level:
            for _i in range(num):
                v = g.normal(size=3); v[1] = abs(v[1]) * .9 + .1; v /= np.linalg.norm(v)
                rr = r * g.uniform(lo, hi); p = np.array([x, y, z]) + v * (r - .22 * rr)
                if rr < .012: continue
                nxt.append((p[0], p[1], p[2], rr, gen + 1))
        balls += nxt; level = nxt
    return np.array(balls, np.float32)


def noise3(p, seed):
    """Smooth noise 0..1 at points p (..., 3)."""
    lat = np.random.default_rng(seed).random((16, 16, 16), np.float32); i = np.floor(p).astype(int); f = (p - i).astype(np.float32); f = f * f * (3 - 2 * f); out = 0
    for c in np.ndindex(2, 2, 2):
        w = 1.0
        for a in range(3): w = w * (f[..., a] if c[a] else 1 - f[..., a])
        out = out + w * lat[tuple((i[..., a] + c[a]) % 16 for a in range(3))]
    return out


def stirred(x, y, z, seed):
    """The air a cloud stands in is never still: it pulls every swell out of round, the large turns most, the small ones a little. The foot stays level."""
    p = np.stack([x, y, z], -1) + 3.0; d = np.zeros(p.shape, np.float32)
    for o, (freq, amp) in enumerate([(2.3, .20), (5.0, .095), (10.5, .040)]):
        for a in range(3): d[..., a] += amp * (noise3(p * freq, seed * 31 + o * 7 + a) - .5)
    d[..., 1] *= .8 * np.clip((y - .05) / .15, 0, 1)
    return x + d[..., 0], y + d[..., 1], z + d[..., 2]


def body(kind, seed):
    b = (grow_scrap if kind == "fractus" else grow)(kind, seed); hy = ASPECT[kind]
    # fit the box: width 1 with a rim for the soft edge, the base at a rim's height
    lo = (b[:, [0, 2]] - b[:, 3:4]).min(0); hi = (b[:, [0, 2]] + b[:, 3:4]).max(0); mid = (lo + hi) / 2
    rim = .06 if kind == "fractus" else .115      # (room for what the air pulls out and for the wisps)
    s = min((1 - 2 * rim) / (hi - lo).max(), (hy - .05 - rim) / (b[:, 1] + b[:, 3]).max())
    b[:, 0] = (b[:, 0] - mid[0]) * s; b[:, 2] = (b[:, 2] - mid[1]) * s; b[:, 1] = b[:, 1] * s + .05; b[:, 3] *= s
    X = (np.arange(N, dtype=np.float32) + .5) / N - .5; Y = (np.arange(NY, dtype=np.float32) + .5) / NY * hy
    # soft unions, one for each size: swells melt into one another, heads keep their crease
    zz, yy, xx = np.meshgrid(X, Y, X, indexing="ij"); yy0 = yy; part = []
    if kind != "fractus": xx, yy, zz = stirred(xx, yy, zz, seed)
    for gen, K in ([(None, 170.0)] if kind == "fractus" else [(0, 60.0), (1, 170.0), (2, 260.0)]):
        acc = np.zeros(xx.shape, np.float32)
        for x, y, z, r, _ in (b if gen is None else b[b[:, 4] == gen]):
            m = r + .14
            m += 0.0 if kind == "fractus" else .12
            i0, i1 = np.searchsorted(X, [x - m, x + m]); k0, k1 = np.searchsorted(X, [z - m, z + m]); j0, j1 = np.searchsorted(Y, [y - m, y + m])
            if i0 >= i1 or j0 >= j1 or k0 >= k1: continue
            sl = np.s_[k0:k1, j0:j1, i0:i1]
            acc[sl] += np.exp(-K * (np.sqrt((xx[sl] - x) ** 2 + (yy[sl] - y) ** 2 + (zz[sl] - z) ** 2) - r))
        part.append(np.log(np.maximum(acc, np.exp(-K * RANGE))) / K)
    f = part[0]                                                            # > 0 inside
    for q in part[1:]: f = np.logaddexp(f * 220, q * 220) / 220
    base = yy0 - .055                                                       # the condensation level, with a soft lip
    f = -np.logaddexp(-f * 60, -base * 60) / 60
    q = np.clip(f / RANGE * 127 + 128, 0, 255).astype(np.uint8)
    print("%-10s seed %-3d balls %-5d filled %4.1f %%  top %.2f of %.2f" % (kind, seed, len(b), 100 * (q > 128).mean(), (b[:, 1] + b[:, 3]).max(), hy))
    return q


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "../../assets/sky/cloud_cast.bin.gz")
    v = np.concatenate([body(*b) for b in BODIES], 0)
    with open(out, "wb") as f: f.write(gzip.compress(v.tobytes(), 9, mtime=0))
    print(v.shape, os.path.getsize(out) // 1024, "KB; aspects", [ASPECT[b[0]] for b in BODIES])
