#!/usr/bin/env python3
"""area_check.py 0.1.0 (reef thread, 24 Dec 2026): does colour own metres of a grown reef? (plans/look/STYLE.md, BIG CALM SHAPES.) Within 1 m of a coral about three quarters of the coral round it,
by area, is of its own colour family. Passes from .65, because the lagoon is small rocks with many borders; the same reef with its colours shuffled must fail.
usage: area_check.py <rows.json>"""
import json, sys
import numpy as np
from scipy.spatial import cKDTree
import garden_reef as G
FAMILY = {tone: family for family, tones in G.WEAR.items() for tone in tones} | {tone: family for kind in G.OWN.values() for family, tones in kind.items() for tone in tones}

def share(P, D, family, n=10 ** 6):
    tree = cKDTree(P); out = []
    for i in np.random.default_rng(1).choice(len(P), min(n, len(P)), replace=False):
        j = np.array([k for k in tree.query_ball_point(P[i], 1.0) if k != i], int)
        if len(j): w = D[j] ** 2; out.append(w[family[j] == family[i]].sum() / w.sum())
    return float(np.mean(out))

if __name__ == "__main__":
    rows = [r for c in json.load(open(sys.argv[1]))["cells"].values() for r in c if r[7] > 0]
    P = np.array([r[1:4] for r in rows]); D = np.array([r[7] for r in rows]) * G.DRAW; family = np.array([FAMILY[G.TONES[int(r[13]) - 1]] for r in rows])
    own = share(P, D, family); mixed = share(P, D, np.random.default_rng(2).permutation(family)); ok = own >= .65 > mixed
    print("%s  colour within 1 m of a coral that is its own: %.2f of %d corals (from .65), colours shuffled %.2f" % ("PASS" if ok else "FAIL", own, len(rows), mixed)); sys.exit(not ok)
