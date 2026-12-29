"""python shut_in.py GIRL.glb OUT.glb      how shut in a place of her face is, set right at her brows and on the rim of her lower lip (29 Dec 2026); after folds.py and brows.py, 1 s, as often as you like
Brows: blue on her skin first meant `dull and dark` (brows, lashes); since folds.py it says how shut in a place is, and look/girl_light.gdshader takes nine tenths of the light away there. So her brown brows were drawn black, as if they lay between her lips.
Now the blue of a brow is SHUT; the lashes keep theirs, they are meant to be black.
Lip: the rim of the lower lip stands in the open (green 1), the next row of points, half a millimetre further in, lay in full dark (0). The step ran along the triangles, so towards the corners of her mouth her lip had dark crumbs. That row is RIM now: the dark begins behind it, under the upper lip."""
import sys
import numpy as np
from scipy.spatial import cKDTree
from bodyfile import Body
SHUT = .30; RIM = .62
def main(src, out):
    b = Body(src)
    for name in ("girl_skin_LOD0", "girl_skin_LOD1"):
        pr = b.prim(name); P, N, C = b.get(pr, "POSITION"), b.get(pr, "NORMAL"), b.get(pr, "COLOR_0").copy(); top = 255. if C.dtype == np.uint8 else 65535. if C.dtype == np.uint16 else 1.; put = lambda v: np.round(v * top) if top > 1 else v
        on = (C[:, 1] < .02 * top) & (P[:, 1] > 1.460) & (P[:, 1] < 1.492) & (P[:, 2] < -.13) & (np.abs(P[:, 0]) > .02) & ((C[:, 2] > .98 * top) | (np.abs(C[:, 2] / top - SHUT) < .01)); C[on, 2] = put(SHUT)
        lip = (np.abs(P[:, 0]) < .034) & (P[:, 1] > 1.318) & (P[:, 1] < 1.334) & (P[:, 2] < -.150); rim = lip & (C[:, 1] > .85 * top) & (N[:, 1] > .25) & (N[:, 2] < -.2); inn = np.where(lip & (C[:, 1] < (RIM + .01) * top) & (C[:, 0] > .5 * top) & (N[:, 1] > .45))[0]
        d, _ = cKDTree(P[rim]).query(P[inn]); w = inn[d < .0030]; C[w, 1] = put(RIM); b.put(pr, "COLOR_0", C); print(name, "points of her brows", int(on.sum()), "of the lip's rim", len(w))
    b.write(out)
if __name__ == "__main__": main(*sys.argv[1:3])
