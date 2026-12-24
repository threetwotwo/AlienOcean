"""The key frames' stand-in girl, tidied: python3 standin_girl.py girl.raw. Takes out the loose crumbs at her hips (her pack's bubbles, white grains a few millimetres wide that read as snow) and
gives her dark hair the brown the locked pictures light into it. Once only per file (a tidied one is left alone). Form: .raw of tools/blockout/coral_trees_bake.gd."""
import struct, sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
for f in sys.argv[1:]:
    b = open(f, "rb").read(); n, m = struct.unpack("<ii", b[:8]); V, N = (np.frombuffer(b, "<f4", n * 3, 8 + i * n * 12).reshape(n, 3) for i in (0, 1)); C = np.frombuffer(b, "<f4", n * 4, 8 + n * 24).reshape(n, 4).copy(); T = np.frombuffer(b, "<i4", m, 8 + n * 40).reshape(-1, 3)
    one = np.unique(np.round(V, 4), axis=0, return_inverse=True)[1].ravel(); q = one[T]; k = one.max() + 1; part = connected_components(coo_matrix((np.ones(len(q) * 2), (np.r_[q[:, 0], q[:, 1]], np.r_[q[:, 1], q[:, 2]])), (k, k)), False)[1][one]
    lo, hi = np.full((part.max() + 1, 3), 9e9), np.full((part.max() + 1, 3), -9e9); np.minimum.at(lo, part, V); np.maximum.at(hi, part, V); lum = C[:, :3].mean(1); pale = np.bincount(part, lum) / np.bincount(part)
    head = V[:, 1] > V[:, 1].min() + .62 * np.ptp(V[:, 1]); crumb = ((hi - lo).max(1) < .014) & (pale > .8); crumb[np.unique(part[head])] = False
    if lum[head].min() > .007: print(f, "is tidy already"); continue
    hair = head & (lum < .05); C[hair, :3] = np.clip(C[hair, :3] * [2.9, 2.5, 2.2] + [.012, .006, .004], 0, 1); keep = ~crumb[part]; new = np.cumsum(keep) - 1; T = new[T[keep[T[:, 0]]]]
    open(f, "wb").write(struct.pack("<ii", keep.sum(), T.size) + V[keep].tobytes() + N[keep].tobytes() + C[keep].astype("<f4").tobytes() + T.astype("<i4").tobytes()); print(f, crumb.sum(), "crumbs out,", hair.sum(), "points of hair")
