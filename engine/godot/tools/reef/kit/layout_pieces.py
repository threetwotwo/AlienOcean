#!/usr/bin/env python3
"""layout_pieces.py 0.1.0: the hand-placed corals of the lagoon layout grown by the coral kit, under the names the manifest uses (kf_<kind>_<n>_<version>.glb).
Quiet pieces on purpose: a layout has a few leads, and these stand beside them (plans/look/STYLE.md "Cast"). Checks as kit_export.py: silhouette of every level against the fine skin.
usage: layout_pieces.py <out dir> [piece ...]
"""
import os, sys
import numpy as np
import coral_kit as K, kit_export as X
# piece -> grower, tone, seed, form. Replaces: kf_brain_2_v77 (a smooth mint mound), kf_table_5_v68_ct and kf_table_c4_ct (pale green plates without edge or stalk)
PIECES = {"kf_brain_2_v113": (K.valley, "moss", 111, dict(R=.40, H=.34)), "kf_table_5_v113": (K.table, "rose", 21, dict(R=.47, H=.21)), "kf_table_c4_v113": (K.table, "lilac", 22, dict(R=.32, H=.18))}
if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); bad = 0
    for name in sys.argv[2:] or PIECES:
        f, tone, seed, form = PIECES[name]; V, F, C = f(np.random.default_rng(seed), tone, 0, **form); N = K.normals(V, F); T = X.cKDTree(V); cups = f.__name__; new = np.ones(len(V)) if cups == "valley" else K.finish.new
        v, q = X.fast_simplification.simplify(V.astype("f4"), F, target_count=12000, agg=5)[:2]; i = T.query(v, k=3)[1]; nn = N[i].mean(1); nn /= np.linalg.norm(nn, axis=1)[:, None]; o = X.overlap(X.shape(V, F, 1.0), X.shape(v.astype(float), q, 1.0)); bad += o < .95
        uv, near = X.cups(cups, new[i[:, 0]]); X.glb(os.path.join(out, name + ".glb"), name, v, q, nn, C[i].mean(1)[:, :3], X.fast_simplification.simplify(V.astype("f4"), F, target_count=400)[:2], uv, near)
        print("%s %-18s %6d tris  silhouette %.3f (>= 0.95) from 1 m  %s m" % ("PASS" if o >= .95 else "FAIL", name, len(q), o, " x ".join("%.2f" % s for s in np.ptp(V, axis=0))))
    sys.exit(bad > 0)
