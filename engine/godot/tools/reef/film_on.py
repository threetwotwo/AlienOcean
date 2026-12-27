#!/usr/bin/env python3
"""film_on.py 0.1.0 (small sea life thread, 27 Dec 2026): lays the thin crusts of kit/ledge_film.py on the ledges they were grown on. A crust fits one rock only, so it takes that rock's own "at"; two growths take turns, so that two ledges near each other never wear the same patches.
usage: film_on.py scene.json out.json VERSION [--near x,y,radius] [--most 99]      run in engine/godot; prints for each ledge how much of its crust lies on the open rock (what the sand covers is not seen); a ledge whose crust would touch bare sand gets none (blockout/rooted.py asks the same)"""
import argparse, json, os, re, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, "kit"), os.path.join(HERE, "../blockout")]
from carpet import sand
from perch import points
from nest import put, DIR
import rooted
START = [0, 3, 7, 14, 24]


def main():
    q = argparse.ArgumentParser(); q.add_argument("scene"); q.add_argument("out"); q.add_argument("version"); q.add_argument("--near"); q.add_argument("--most", type=int, default=99); o = q.parse_args(); s = json.load(open(o.scene)); near = [float(v) for v in o.near.split(",")] if o.near else None
    s["reef"] = [r for r in s["reef"] if "creeperfilm" not in r["file"]]; laid = []; top = rooted.tops(s, sand)
    for x in s["stones"]:
        m = re.fullmatch(r"v8_head_ledge_(\w+)", x["piece"]); M = np.array(x["at"], float).reshape(3, 4)
        if not m or near and np.hypot(*(M[:2, 3] - near[:2])) > near[2]: continue
        kinds = sorted(f for f in os.listdir(DIR) if re.fullmatch(r"kf_kit_creeperfilm_%s_\d_%s\.glb" % (m[1], o.version), f))
        if not kinds or len(laid) >= o.most: continue
        far = {k: min([np.linalg.norm(p - M[:, 3]) for f, p in laid if f == k], default=1e3) for k in kinds}; k = max(kinds, key=far.get); P = points(DIR + k) @ M[:, :3].T + M[:, 3]; a, b = rooted.bare(P, sand, top)
        if a > .012 and b > .3 or (P[:, 2] > sand(P)).mean() < .8: print("none on the ledge at %s: its crust would touch %.2f m2 of sand" % (M[:, 3].round(1).tolist(), a)); continue
        put(s, DIR + k, START, M[:, :3], M[:, 3]); laid.append((k, M[:, 3])); print("%s on the ledge at %s, open %.0f %%" % (k, M[:, 3].round(1).tolist(), 100 * (P[:, 2] > sand(P)).mean()))
    json.dump(s, open(o.out, "w"))


if __name__ == "__main__": main()
