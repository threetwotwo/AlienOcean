#!/usr/bin/env python3
"""heal_patch.py 0.1.0 (garden picture thread, 27 Dec 2026): grows a green plate's own colour over its old dead patch, on a FINISHED piece, all levels, same shape. Zoomed in, a grey brown patch with a hard edge on a
deep green plate reads as a stain or a hole (blind critic, 27 Dec). For plates whose pale paint is still in the store use deep_plates.py "healed" instead; this one is for plates painted in one go (hero_plate.py).
A patch = points clearly redder than the plate's middle colour and darker than its pale rim. They take the plate's own hue, their light and dark is stretched to the plate's, the edge is soft.
usage: heal_patch.py <dir> <piece> <out dir> <new piece>"""
import os, sys
import numpy as np
from scipy.spatial import cKDTree
from dye import Glb
RED, PALE, LIGHT = .5, .26, np.array([.3, .6, .1])


def heal(P, c, mid):
    red = np.log((c[:, 0] + .004) / (c[:, 1] + .004)) - mid; old = (red > RED) & (c[:, 1] < PALE); own = red < .12
    if old.sum() < 5: return c, 0.0
    w = np.clip((old[cKDTree(P).query(P, k=min(24, len(P)))[1]].mean(1) - .15) / .35, 0, 1)[:, None]; y = c @ LIGHT; a, b = np.quantile(y[old], [.1, .9]), np.quantile(y[own], [.1, .9])
    return c * (1 - w) + w * np.interp(y, a, b)[:, None] * np.median(c[own] / y[own][:, None], 0), float(old.mean())


if __name__ == "__main__":
    src, old, out, name = sys.argv[1:5]; os.makedirs(out, exist_ok=True); mid = None
    for l in ("", "_l1", "_l2", "_l3", "_l4"):
        g = Glb(os.path.join(src, old + l + ".glb"))
        for p in g.skins():
            i = p["attributes"]["COLOR_0"]; C = g.get(i); assert C.dtype == np.dtype("<u2"); c = C[:, :3].astype(float) / 65535
            if mid is None: mid = float(np.median(np.log((c[:, 0] + .004) / (c[:, 1] + .004))))
            new, share = heal(g.get(p["attributes"]["POSITION"]).astype(float), c, mid); C[:, :3] = np.clip(new, 0, 1) * 65535 + .5; g.j["accessors"][i].pop("min", None); g.j["accessors"][i].pop("max", None); print(name + l, "patch %.1f %%" % (100 * share))
        g.save(os.path.join(out, name + l + ".glb"), old, name)
