#!/usr/bin/env python3
"""stone_tile.py 0.1.0 (rock cast, 28 Dec 2026): the close-up grain of bare stone, T_Rock_Stone_{BC,ORM}.png (1024 px, seamless), for rocks with stone_skin.py's maps.
Every living rock draws Rock_Living close by: soft round bodies, a hand's width of cells, right for a reef head and wrong for stone ("dark pits of one size spread evenly", caves thread; "stretched dark pits", two judges, 28 Dec 2026). Stone is grain: fine, uneven in strength, a chip here and there.
usage: stone_tile.py <worldtex folder>        BC = its light and dark round .5, ORM blue = its height (reef tiles' own layout)
"""
import os, sys
import numpy as np
from PIL import Image
n = 1024; rng = np.random.default_rng(5); k = np.hypot(*np.meshgrid(np.fft.fftfreq(n, 1 / n), np.fft.fftfreq(n, 1 / n)))
def band(lo, hi, p): a = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * np.where((k >= lo) & (k <= hi), np.maximum(k, 1) ** -p, 0)).real; return a / a.std()
strong = np.clip(0.55 + 0.35 * band(1, 4, 0.5), 0.15, 1.2); grain = band(14, 380, 1.15); lumps = band(4, 22, 0.8); c = band(10, 60, 0.6); chip = np.clip((c - 2.1) / 0.9, 0, 1) * (strong > 0.6)
h = 0.55 * lumps * 0.5 + 0.75 * grain * strong - 1.1 * chip; h = (h - h.mean()) / h.std(); b = 0.5 + 0.042 * h + 0.018 * band(2, 9, 0.6) - 0.05 * chip; b += 0.5 - b.mean(); o = np.stack([np.ones_like(h), np.full_like(h, 0.5), np.clip(0.5 + 0.14 * h, 0, 1)], -1)
save = lambda a, t: Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(sys.argv[1], 'T_Rock_Stone_%s.png' % t)); save(np.repeat(b[..., None], 3, -1), 'BC'); save(o, 'ORM'); print('mean %.3f, spread %.3f' % (b.mean(), b.std()))
