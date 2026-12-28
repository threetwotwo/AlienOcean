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
# kind: thermals, how wide they stand apart, size of the first, how high it climbs (x width), how it narrows, lean of the wind
KINDS = {
    "humilis":   dict(n=15, spread=.44, r=(.045, .10), top=(.03, .17), narrow=.35, lean=.10),
    "mediocris": dict(n=22, spread=.46, r=(.045, .105), top=(.04, .30), narrow=.45, lean=.10),
    "congestus": dict(n=30, spread=.46, r=(.05, .12), top=(.08, .58), narrow=.50, lean=.10),
    "fractus":   dict(n=10, spread=.38, r=(.035, .085), top=(.04, .14), narrow=.5, lean=.25),
}
BODIES = [("humilis", 3), ("humilis", 11), ("mediocris", 5), ("mediocris", 21), ("mediocris", 34), ("congestus", 8), ("congestus", 19), ("fractus", 4)]
ASPECT = {"humilis": .42, "mediocris": .54, "congestus": .86, "fractus": .36}      # the box's height over its width


def grow(kind, seed):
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
    for gen, (num, lo, hi) in enumerate([(6, .50, .74), (3, .46, .66)]):
        nxt = []
        for (x, y, z, r, _) in level:
            for _i in range(num):
                v = g.normal(size=3); v[1] = abs(v[1]) * .9 + .1; v /= np.linalg.norm(v)
                rr = r * g.uniform(lo, hi); p = np.array([x, y, z]) + v * (r - .22 * rr)
                if rr < .024: continue                                        # smaller than this it is grit, not a turret (STYLE.md: few big soft masses)
                nxt.append((p[0], p[1], p[2], rr, gen + 1))
        balls += nxt; level = nxt
    return np.array(balls, np.float32)


def body(kind, seed):
    b = grow(kind, seed); hy = ASPECT[kind]
    # fit the box: width 1 with a rim for the soft edge, the base at a rim's height
    lo = (b[:, [0, 2]] - b[:, 3:4]).min(0); hi = (b[:, [0, 2]] + b[:, 3:4]).max(0); mid = (lo + hi) / 2
    s = min((1 - 2 * .06) / (hi - lo).max(), (hy - .10) / (b[:, 1] + b[:, 3]).max())
    b[:, 0] = (b[:, 0] - mid[0]) * s; b[:, 2] = (b[:, 2] - mid[1]) * s; b[:, 1] = b[:, 1] * s + .05; b[:, 3] *= s
    X = (np.arange(N, dtype=np.float32) + .5) / N - .5; Y = (np.arange(NY, dtype=np.float32) + .5) / NY * hy
    # a soft union: exp sums over the balls, sharper where the balls are small, so big swells melt and small turrets stay round
    zz, yy, xx = np.meshgrid(X, Y, X, indexing="ij"); acc = np.zeros(xx.shape, np.float32); K = 105.0
    for x, y, z, r, gen in b:
        m = r + .10
        i0, i1 = np.searchsorted(X, [x - m, x + m]); k0, k1 = np.searchsorted(X, [z - m, z + m]); j0, j1 = np.searchsorted(Y, [y - m, y + m])
        if i0 >= i1 or j0 >= j1 or k0 >= k1: continue
        sl = np.s_[k0:k1, j0:j1, i0:i1]
        d = np.sqrt((xx[sl] - x) ** 2 + (yy[sl] - y) ** 2 + (zz[sl] - z) ** 2) - r
        acc[sl] += np.exp(-K * d)
    f = np.log(np.maximum(acc, 1e-9)) / K                                  # > 0 inside
    base = yy - .055                                                       # the condensation level, with a soft lip
    f = -np.logaddexp(-f * 60, -base * 60) / 60
    q = np.clip(f / RANGE * 127 + 128, 0, 255).astype(np.uint8)
    print("%-10s seed %-3d balls %-5d filled %4.1f %%  top %.2f of %.2f" % (kind, seed, len(b), 100 * (q > 128).mean(), (b[:, 1] + b[:, 3]).max(), hy))
    return q


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "../../assets/sky/cloud_cast.bin.gz")
    v = np.concatenate([body(*b) for b in BODIES], 0)
    with open(out, "wb") as f: f.write(gzip.compress(v.tobytes(), 9, mtime=0))
    print(v.shape, os.path.getsize(out) // 1024, "KB; aspects", [ASPECT[b[0]] for b in BODIES])
