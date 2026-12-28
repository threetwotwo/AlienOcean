"""python seam.py IN.glb OUT.glb      the seam between her jacket and its knitted band holds the padding (28 Dec 2026). Two seconds.

What was wrong: seen from the side while she swims, the blue tape over that seam ended in a ragged point near her belly. Tape and lower edge of the jacket were two to three times as loose as the band they are sewn to
(COLOR.a: 0.55 beside 0.22), and four centimetres up the cloth is wholly loose: when the padding sank forward it rolled over the tape. A sewn edge cannot leave the band. Now tape and edge are as loose as the band beside them,
and the padding gets its own looseness back over the next SOFT metres."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bodyfile import Body, pieces
SEAM, SOFT = .7225, .055      # the tape's middle, m over the ground in her made pose

def ring(P, c):      # the tape: a closed ring, thinner than a centimetre, wider than her hips
    for k in np.unique(c):
        q = P[c == k]
        if np.ptp(q[:, 1]) < .010 and abs(q[:, 1].mean() - SEAM) < .006 and np.ptp(q[:, 0]) > .3: return k
def band(P, c):      # the knitted band under it
    for k in np.unique(c):
        q = P[c == k]
        if np.ptp(q[:, 0]) > .3 and .66 < q[:, 1].min() and SEAM < q[:, 1].max() < SEAM + .012 and np.ptp(q[:, 1]) > .03: return k
way = lambda P: np.arctan2(P[:, 0], P[:, 2] - .01)

if __name__ == "__main__":
    b = Body(sys.argv[1])
    for name in ("girl_suit_LOD0", "girl_suit_LOD1"):
        pr = b.prim(name); P = b.get(pr, "POSITION").astype(float); c = pieces(P, b.tris(pr))[1]; t, k = ring(P, c), band(P, c); assert t is not None and k is not None, name
        C = b.get(pr, "COLOR_0").copy(); one = 1. if C.dtype.kind == "f" else np.iinfo(C.dtype).max; own = C[:, 3] / one; up = (c == k) & (P[:, 1] > .705); a = np.linspace(-np.pi, np.pi, 73); w = np.exp(-((np.angle(np.exp(1j * (a[:, None] - way(P[up]))))) / .12) ** 2) + 1e-12
        held = np.interp(way(P), a, (w * own[up]).sum(1) / w.sum(1)); s = np.clip((P[:, 1] - SEAM) / SOFT, 0, 1); s = s * s * (3 - 2 * s); s[c == t] = 0; m = (P[:, 1] > .7165) & (P[:, 1] < SEAM + SOFT) & (c != k) & (own > held)
        new = own.copy(); new[m] = held[m] + (own[m] - held[m]) * s[m]; C[:, 3] = new if one == 1. else (new * one + .5).astype(C.dtype); b.put(pr, "COLOR_0", C)
        e = (c == t) & (np.abs(way(P)) > 2.2); print("%s: %d points, tape in front %.2f -> %.2f, band there %.2f" % (name, (np.abs(new - own) > .004).sum(), own[e].mean(), new[e].mean(), held[e].mean()))
    b.write(sys.argv[2])
