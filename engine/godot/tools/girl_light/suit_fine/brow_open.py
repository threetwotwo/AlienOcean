"""python brow_open.py GIRL.glb OUT.glb      her brows are hair in the open (29 Dec 2026); after brows.py, 1 s, as often as you like
Blue on her skin first meant `dull and dark` (brows, lashes); since folds.py it says how shut in a place is, and look/girl_light.gdshader takes nine tenths of the light away there. So her brown brows were drawn black, as if they lay between her lips.
Now the blue of a brow is SHUT; the lashes keep theirs, they are meant to be black."""
import sys
import numpy as np
from bodyfile import Body
SHUT = .30
def main(src, out):
    b = Body(src)
    for name in ("girl_skin_LOD0", "girl_skin_LOD1"):
        pr = b.prim(name); P, C = b.get(pr, "POSITION"), b.get(pr, "COLOR_0").copy(); top = 255. if C.dtype == np.uint8 else 65535. if C.dtype == np.uint16 else 1.
        on = (C[:, 1] < .02 * top) & (P[:, 1] > 1.460) & (P[:, 1] < 1.492) & (P[:, 2] < -.13) & (np.abs(P[:, 0]) > .02) & ((C[:, 2] > .98 * top) | (np.abs(C[:, 2] / top - SHUT) < .01)); C[on, 2] = np.round(SHUT * top) if top > 1 else SHUT; b.put(pr, "COLOR_0", C); print(name, "points of her brows", int(on.sum()))
    b.write(out)
if __name__ == "__main__": main(*sys.argv[1:3])
