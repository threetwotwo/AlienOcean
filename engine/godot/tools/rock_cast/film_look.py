#!/usr/bin/env python3
"""Look at a film of way_film.gd without watching it (whole-way thread, 2 Jan 2027).
film_look.py sheet DIR OUT.jpg [fps 24] [from s] [to s]   one picture a second, twelve to a sheet (OUT_0.jpg, OUT_1.jpg ...)
film_look.py jumps DIR [fps 24]                           places where one picture differs from the last far more than its
                                                          neighbours do, or its whole brightness steps: a blink of the light, a part that pops
"""
import glob, re, sys
import numpy as np
from PIL import Image

def pictures(d):
    return [(int(re.search(r"f_(\d+)\.", f)[1]), f) for f in sorted(glob.glob(d + "/f_*.jpg"))]

def sheet(d, out, fps=24, a=0, b=1e9):
    sel = [q for q in pictures(d) if q[0] % int(fps) == 0 and float(a) <= q[0] / float(fps) < float(b)]
    for k in range(0, len(sel), 12):
        im = Image.new("RGB", (1920, 1440))
        for i, (_, f) in enumerate(sel[k:k + 12]):
            im.paste(Image.open(f).resize((640, 360)), (i % 3 * 640, i // 3 * 360))
        name = "%s_%d.jpg" % (out.removesuffix(".jpg"), k // 12); im.save(name, quality=88); print(name, "from second %.1f" % (sel[k][0] / float(fps)))

def jumps(d, fps=24):
    last, pairs = None, []
    for n, f in pictures(d):
        a = np.asarray(Image.open(f).convert("L").resize((96, 54)), float)
        if last and n - last[0] == 1:
            pairs.append((n, np.abs(a - last[1]).mean(), a.mean() - last[1].mean()))
        last = (n, a)
    for k, (n, c, l) in enumerate(pairs):
        near = pairs[max(0, k - 6):k] + pairs[k + 1:k + 7]
        uc, ul = np.median([q[1] for q in near]), np.median([q[2] for q in near])
        if c > 2.2 * uc + .8 or abs(l - ul) > 4:
            print("picture %04d, second %.2f: change %.1f (neighbours %.1f), brightness %+.1f (neighbours %+.1f)" % (n, n / float(fps), c, uc, l, ul))
    print(len(pairs), "pairs looked at")

if __name__ == "__main__":
    {"sheet": sheet, "jumps": jumps}[sys.argv[1]](*sys.argv[2:])
