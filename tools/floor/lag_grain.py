#!/usr/bin/env python3
"""The coarse shell sand's own pieces, as one tile (lagoon floor thread, 23 Dec 2026): engine/godot/look/lag_grain.png, 0.8 m wide, repeats.

Where the current sorts the sand it leaves broken shell of 5 to 20 mm. A share painted on the mesh says HOW MUCH of it lies there; this tile says WHERE a piece
lies when the share is not all: R = each piece's rank (even from 0 to 1), so "rank < share" covers exactly that share; G = the piece's own tone (0.5 = the mean),
B = how far inside its piece a point lies (0 at the rim, 1 on its back), so a piece can be round and the sand shows between two (27 Dec: flat pieces edge to edge read as cut paper from a metre);
so far away, where the tile runs out, the ground keeps the same colour. Pieces settle one by one, the big ones first, the small ones into the gaps between.

  python3 tools/floor/lag_grain.py [out.png]
"""
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

N, SIDE = 1024, 0.8                                   # pixels, metres
rng = np.random.default_rng(5); pts, rad = np.zeros((0, 2)), np.zeros(0)
for r, tries in ((.010, 900), (.007, 5000), (.0048, 16000), (.0032, 40000)):      # half the size of a piece, how often one tries to settle
    p = rng.random((tries, 2)) * SIDE; keep = []
    if len(pts):
        t = cKDTree(pts, boxsize=SIDE); d, i = t.query(p, k=min(6, len(pts))); p = p[(d > .8 * (rad[i] + r)).all(1)]
    t = cKDTree(p, boxsize=SIDE); taken = np.zeros(len(p), bool)
    for k, near in enumerate(t.query_ball_point(p, 1.6 * r)):
        if not taken[k]: keep.append(k); taken[near] = True
    pts = np.concatenate([pts, p[keep]]); rad = np.concatenate([rad, np.full(len(keep), r)])
g = (np.arange(N) + .5) / N * SIDE; X, Y = np.meshgrid(g, g); q = np.c_[X.ravel(), Y.ravel()]
w = [gaussian_filter(np.random.default_rng(7 + k).normal(size=(N, N)), 3.2, mode='wrap') for k in (0, 1)]; q = (q + np.stack([.0007 * x / x.std() for x in w], -1).reshape(-1, 2)) % SIDE      # broken shell has no ruler-straight sides
d, i = cKDTree(pts, boxsize=SIDE).query(q, k=8); k = np.sort(d - rad[i], 1); own = i[np.arange(len(q)), np.argmin(d - rad[i], 1)]; body = np.clip((k[:, 1] - k[:, 0]) / (2.4 * rad[own]), 0, 1); body = np.sqrt(1 - (1 - body) ** 2)      # a piece reaches as far as its size lets it
# pieces lie in loose companies: rank follows a slow field a very little (more, and they read as stains), then is spread even over the AREA
slow = gaussian_filter(np.random.default_rng(6).normal(size=(64, 64)), 3, mode='wrap'); slow /= slow.std()
c = (pts / SIDE * 64).astype(int) % 64; s = .12 * slow[c[:, 1], c[:, 0]] + rng.normal(size=len(pts))
area = np.bincount(own, minlength=len(pts)).astype(float); o = np.argsort(s); rank = np.empty(len(pts)); rank[o] = (np.cumsum(area[o]) - .5 * area[o]) / area.sum()
tone = np.clip(.5 + .26 * rng.normal(size=len(pts)), .02, .98); tone += .5 - (tone * area).sum() / area.sum()
im = np.stack([rank[own], tone[own], body], -1).reshape(N, N, 3)
out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../engine/godot/look/lag_grain.png')
Image.fromarray((im * 255).round().astype('uint8')).save(out)
print('%s: %d pieces, share at rank .25/.5/.75: %s, mean tone %.3f' % (out, len(pts), [round(float((im[..., 0] < x).mean()), 3) for x in (.25, .5, .75)], im[..., 1].mean()))
