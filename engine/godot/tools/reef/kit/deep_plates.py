#!/usr/bin/env python3
"""deep_plates.py 0.5.0 (hero corals thread, 26 Dec 2026; garden lead, 27 Dec): finished ribbed plates (hero_plate.py) in a deeper paint, all levels, same shapes. The mint ones were pale all over, so in the sun they burnt out to one
flat lime sheet without a rib to be seen (two blind critics and the garden's lead). A scene cannot darken them (ReefCell.own_light stops at .6), and the coat of fuzz only gives way where the paint in its light lies
well under .4 (coral_life coral_fuzz_paint), so most of the plate has to be dark in the file.
Old paint tells where a place lies: grooves dark, ribs lighter, this year's rim lightest. Here those three part further, the rim gets narrower, and the plate deepens toward its stem. Dead patches stay grey, only darker (HEALED 0):
on the largest plate by her way out that read as a brown stain or a hole (blind critic, 27 Dec). HEALED 1 = the living skin has grown back over the patch: the plate's own green, its height and shade stay.
usage: deep_plates.py <in dir> <piece> <out dir> <new piece> <way> [healed 0..1]
"""
import os, sys
import numpy as np
from dye import Glb, srgb
#              groove     rib        old rim    this year's rim
WAYS = {"sea": ("#0f4540", "#2c8074", "#5fae98", "#b4dcc4"),
        "shade": ("#15524b", "#5cae9f", "#88c6b2", "#b4dcc4"),    # for walls no sun reaches: there "sea" sank into black. Ribs more than twice as light in the file, for about a third on the screen; the rim is the same
        "half": ("#11423b", "#2d6e65", "#549485", "#99beac"),     # between "sea" and "sun", for a plate seen from its sunny AND its shaded side ("sun" read as mud from the shade)
        "sun": ("#113734", "#2f5e59", "#4e7f77", "#86a99c")}     # for a plate that lies in the full pool of sun: half as light, greyer (there "sea" still glowed neon mint)

def deep(V, C, way, healed=0.0):
    top = C.max(1); alive = np.clip((1 - C.min(1) / np.maximum(top, 1e-4) - .22) / .14, 0, 1)[:, None]; T = np.array([srgb(h) for h in WAYS[way]]); x = [.30, .47, .60, .76]
    alive = np.maximum(alive, healed); new = np.stack([np.interp(top, x, T[:, k]) for k in range(3)], 1); r = np.hypot(V[:, 0], V[:, 2]); q = np.clip((r - .08) / .34, 0, 1); low = {"shade": .70, "half": .68}.get(way, .52); stem = (low + (1 - low) * q * q * (3 - 2 * q))[:, None]
    return (new * alive + C * [.52, .60, .56] * (1 - alive)) * stem

if __name__ == "__main__":
    src, old, out, name, way = sys.argv[1:6]; healed = float(sys.argv[6]) if len(sys.argv) > 6 else 0.0; os.makedirs(out, exist_ok=True)
    for l in ("", "_l1", "_l2", "_l3", "_l4"):
        g = Glb(os.path.join(src, old + l + ".glb")); a = g.mean()
        for p in g.skins():
            i = p["attributes"]["COLOR_0"]; c = g.get(i); assert c.dtype == np.dtype("<u2"); c[:, :3] = np.clip(deep(g.get(p["attributes"]["POSITION"]).astype(float), g.paint(p), way, healed), 0, 1) * 65535 + .5; g.j["accessors"][i].pop("min", None); g.j["accessors"][i].pop("max", None)
        g.save(os.path.join(out, name + l + ".glb"), old, name); print(name + l, "mean lightness %.3f, was %.3f" % (g.mean(), a))
