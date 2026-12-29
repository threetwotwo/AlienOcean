#!/usr/bin/env python3
"""Grow the stars 0.2.0 (sky thread, 29 Dec 2026): one list of all the stars of the night, as nature hands them out: few bright, very many faint, by one law, never three kinds of them.

After real night photos (plans/look/night_dec29/PHOTOS.md): they show 100 to 250 stars where our first night showed 10. More of them stand where the Milky Way is bright and few in front of its
dust; some hang together in clusters; the bright ones lean to blue or amber, the faint ones are nearly white. The sea animals (world_dress/sky/figures.json) are told by their stars alone.
Out: assets/sky/stars.bin.gz, float32 x 4 a star: direction in the sky's own axes (octahedral x, y), light, colour (r + 256 g + 65536 b, each of 255 / 1.6). Drawn by adapters/godot/star_field.gd.
Usage: python3 grow_stars.py milky_way.webp.bin figures.json OUT.bin.gz [--n 60000] [--seed 3]
"""
import argparse, gzip, io, json, math
import numpy as np
from PIL import Image
POLE = np.array([0.46, -0.30, 0.83]); CORE = np.array([1.0, 0.4, 0.0]); B_MAX = math.radians(42.0); WIDE = 256
COLOURS = {"b": (0.70, 0.86, 1.34), "w": (0.95, 0.99, 1.10), "g": (1.28, 1.02, 0.62), "a": (1.46, 0.90, 0.44), "r": (1.38, 0.76, 0.72)}
unit = lambda v: v / np.linalg.norm(v, axis=-1, keepdims=True)

def figure_stars(f):      # as StarField.frame_of and star_of
    at = unit(np.array(f["at"], float)); r = unit(np.cross([0, 0, 1.0] if abs(at[2]) < .95 else [1.0, 0, 0], at)); u = np.cross(at, r); t = math.radians(f["turn"]); k = math.tan(math.radians(f["wide"] * .5))
    a, b = r * math.cos(t) + u * math.sin(t), u * math.cos(t) - r * math.sin(t)
    return [(unit(at + a * s[0] * k + b * s[1] * k), 3.0 * 10 ** (-0.25 * (s[2] - 0.45)), COLOURS[s[3]]) for s in f["stars"]]      # a little brighter than their neighbours, so the eye joins them itself

if __name__ == "__main__":
    a = argparse.ArgumentParser(); a.add_argument("milky"); a.add_argument("figures"); a.add_argument("out"); a.add_argument("--n", type=int, default=60000); a.add_argument("--seed", type=int, default=3); a.add_argument("--leaders", type=int, default=170); a = a.parse_args()
    rng = np.random.default_rng(a.seed); im = np.asarray(Image.open(io.BytesIO(open(a.milky, "rb").read())).convert("RGB").resize((1536, 358), Image.BOX), float) / 255; im = (im ** 2 @ [.2126, .7152, .0722]) * 2.2
    p = unit(POLE); c = unit(CORE - p * (CORE @ p)); y = np.cross(p, c)
    def bright(d):
        b = np.arcsin(np.clip(d @ p, -1, 1)); l = np.arctan2(d @ y, d @ c); q = im[np.clip(((.5 - b / (2 * B_MAX)) * 358).astype(int), 0, 357), ((.5 - l / (2 * math.pi)) * 1536).astype(int) % 1536]; return np.where(np.abs(b) < B_MAX, q, 0)
    figs = [s for f in json.load(open(a.figures))["figures"].values() for s in figure_stars(f)]
    D = [s[0] for s in figs]; Y = [s[1] for s in figs]; C = [s[2] for s in figs]; own = np.array(D)
    # clusters: some young and blue in the band, a few old and gold off it
    for i in range(34):
        while True:
            m = unit(rng.standard_normal(3))
            if rng.random() < .06 + 1.6 * bright(m[None])[0] and np.max(own @ m) < math.cos(math.radians(4)): break
        n = int(rng.integers(14, 70)); w = math.radians(rng.uniform(.5, 1.7)); young = rng.random() < .7; dd = unit(m + rng.standard_normal((n, 3)) * w * (.35 + .65 * rng.random((n, 1)))); l = .10 * (1 - rng.random(n)) ** (-1 / 1.25)
        for d, q in zip(dd, l): D.append(d); Y.append(min(q, 1.1)); C.append(COLOURS["b" if young else "g"] if q > .2 else COLOURS["w"])
    # 0.2.0: no even sprinkle: crowds, chains and almost empty places (Gary on round 3: refine it to 10/10; our own note 3). Low waves over the sphere, two sizes
    W = [(unit(rng.standard_normal(3)) * f, rng.uniform(0, 2 * math.pi), g) for f, g, m in ((6.0, 1.0, 14), (17.0, .75, 22)) for _ in range(m)]
    def crowd(d): return np.exp(.62 * sum(g * np.sin(d @ w * 1.0 + q) for w, q, g in W) / math.sqrt(14 / 2 + 22 * .5625 / 2) * 1.55)
    n = a.n - len(D); got = []
    while sum(map(len, got)) < n: d = unit(rng.standard_normal((400000, 3))); got.append(d[rng.random(len(d)) < (.045 + .26 * np.clip(bright(d), 0, 2)) * np.clip(crowd(d), .08, 4.0)])
    d = np.vstack(got)[:n]
    l = .072 * (1 - rng.random(n)) ** (-1 / 1.62); l = np.where(l > 7.5, 7.5 * rng.uniform(.5, 1, n), l)
    # a very bright one never stands in a figure or beside another very bright one. The leaders (over 4.6) are few, far from each other, and a clear step brighter than the next
    lead = rng.permutation(n)[:a.leaders]; l = np.where(l > 3.0, rng.uniform(1.2, 3.0, n), l); l[lead] = rng.uniform(5.0, 8.5, len(lead)); big = np.flatnonzero(l > 1.5); kept = [own]; far = lambda v, L, g: np.max(L @ v) < math.cos(math.radians(g))
    for i in big[np.argsort(-l[big])]:
        g = 13 if l[i] > 4.6 else 3.2
        if not all(far(d[i], K, g) for K in kept): l[i] = rng.uniform(.08, .5); continue
        kept.append(d[i][None])
    t = rng.random(n); k = np.array([COLOURS[q] for q in "bbbbwwggar"])[rng.integers(0, 10, n)]; pale = np.clip(np.where(l > .8, t * .22, np.where(l > .25, .20 + t * .45, .45 + t * .45)), 0, 1)[:, None]; k = k * (1 - pale) + pale
    D = np.vstack([np.array(D), d]); Y = np.concatenate([Y, l]); C = np.vstack([np.array(C), k])
    o = D / np.abs(D).sum(1, keepdims=True); s = np.where(o[:, :2] >= 0, 1.0, -1.0); xy = np.where(o[:, 2:3] >= 0, o[:, :2], (1 - np.abs(o[:, 1::-1])) * s)
    q = np.clip(C / 1.6 * 255 + .5, 0, 255).astype(int); out = np.column_stack([xy, Y, q[:, 0] + 256 * q[:, 1] + 65536 * q[:, 2]]).astype(np.float32); H = -(-len(out) // WIDE); out = np.vstack([out, np.zeros((H * WIDE - len(out), 4), np.float32)])
    open(a.out, "wb").write(gzip.compress(out.tobytes(), 9, mtime=0)); print(len(D), "stars,", len(figs), "in figures; brighter than 1:", int((Y > 1).sum()), " leaders:", int((Y > 4.6).sum()), " fainter than .15:", int((Y < .15).sum()), "| %d x %d" % (WIDE, H))
