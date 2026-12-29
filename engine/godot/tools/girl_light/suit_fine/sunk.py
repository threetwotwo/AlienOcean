"""The panel under each arm lies lower than the padding round it (29 Dec 2026). What was wrong: it was only drawn on her jacket; cloth and panel lay at one level, so it read as a sticker with a hard edge.
Now the padding rolls down to the panel's seam (top.py lies(), the same rise and fall its relief is written with) and the body itself takes that over. make.py does it to a new suit; alone:
  GIRL=SRC/ python sunk.py GAME/girl.glb OUT.glb       on the girl.glb in the game; SRC: the folder make.py was given. Half a minute. Once only: it finds the panel by where its points lie, and stops where they have moved already."""
import sys
import numpy as np
from scipy.spatial import cKDTree
from bodyfile import Body, pieces, split
from sheet import *
import panel, top
FINE = .0045      # m: round the seam no side of a triangle is longer

def of_panel(P):      # w, r, how fast each rises, known or not, which way is out of the cloth, for both panels; where each point lies
    d, i = cKDTree(M["POSITION"].astype(float)).query(P, workers=-1); hit = d < 1e-5; return np.concatenate([np.where(hit[:, None], np.c_[M["KNIT%d" % k][i][:, :5], M["UP%d" % k][i]], 0) for k in (0, 1)], 1), hit
def outside(K):      # mm outside the seam of the nearer panel; 999 where nothing is known of it
    o = np.full(len(K), 999.)
    for k in (0, 1): w, r, _, _, on = K[:, 8 * k:8 * k + 5].T; q = top.seam(k, w, r / panel.FAR)[0]; o = np.where((on > .999) & (np.abs(q) < np.abs(o)), q, o)
    return o
def sunk(b, name, k=1., finer=True):
    pr = b.prim(name); K, hit = of_panel(b.get(pr, "POSITION").astype(float)); near = np.abs(outside(K)) < top.FADE; assert near.sum() > 100 and hit.mean() > .5, "the panel is not where it was: has this file been here before?"
    b.j["accessors"].append(dict(componentType=5126, type="VEC4")); b.data[len(b.j["accessors"]) - 1] = K.astype(np.float64); pr["attributes"]["KNIT"] = len(b.j["accessors"]) - 1; n0 = len(K)      # goes along for a moment, so that new points know their place too
    for _ in range(2 if finer else 0):
        P, I, o = b.get(pr, "POSITION").astype(float), b.tris(pr), outside(b.get(pr, "KNIT")); band = (o > -7) & (o < 16); e = np.stack([np.linalg.norm(P[I[:, q]] - P[I[:, (q + 1) % 3]], axis=1) for q in range(3)], 1).max(1); big = np.zeros(len(P), bool); big[I[(e > FINE) & band[I].all(1)]] = True
        if big.any(): split(b, pr, lambda P, c: big & band, .0005)
    P, K = b.get(pr, "POSITION").astype(float), b.get(pr, "KNIT"); key, T = pieces(P, b.tris(pr))[0], b.tris(pr); T = key[T]; n = key.max() + 1; o = np.full(n, 999.); np.minimum.at(o, key, outside(K)); u = np.where((K[:, 4] > .999)[:, None], K[:, 5:8], K[:, 13:16]); s = np.zeros((n, 3)); np.add.at(s, key, u); s /= np.bincount(key)[:, None]
    for _ in range(3):      # the way down is the same for a whole piece of cloth
        q, c = s.copy(), np.ones(n); [(np.add.at(q, T[:, j], s[T[:, (j + 1) % 3]] + s[T[:, (j + 2) % 3]]), np.add.at(c, T[:, j], 2.)) for j in range(3)]; s = q / c[:, None]
    n, o = s[key], o[key]
    h = np.where(o < top.FADE, top.lies(np.minimum(o, top.FADE)), 0) * k; b.put(pr, "POSITION", (P + n * h[:, None] * 1e-3).astype("<f4")); i = pr["attributes"].pop("KNIT"); b.j["accessors"].pop(i); del b.data[i]
    print("%s: panel %.1f to %.1f mm, %d points more, %d triangles" % (name, h.min(), h.max(), len(P) - n0, len(b.tris(pr))))
def both(b): sunk(b, "girl_suit_LOD0"); sunk(b, "girl_suit_LOD1", .8, False)

if __name__ == "__main__": b = Body(sys.argv[1]); both(b); b.write(sys.argv[2])
