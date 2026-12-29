"""python brows.py GIRL.glb OUT.glb      her brows can follow her eyes (29 Dec 2026, Gary: "Brows: should slightly trail behind where the pupils are going?"); after lids.py, 1 s, as often as you like
She had two shapes for her brows, both for a mood and for both sides at once: brow_raise lifts the outer ends most (cross, or amazed), brow_knit draws the inner ends down. Neither is a brow that rides up and down as a whole, and no mix of the two is (2 to 7 mm along one brow).
New: brow_l, brow_r = one side, the whole brow 5 mm up along the skin, with the forehead above it and less and less of the skin down to the fold of the lid; brow_aside = both 5 mm to the +x side (her right). The skin slides over the skull, it does not leave it: each point goes along its own surface, and the hairs go with the skin they lie on.
core/m04_body/brow_trail.gd says how far, look at it there. Shapes of that name already in the file are made anew."""
import sys
import numpy as np
from bodyfile import Body
from lids import NAME, looks, parts, turn
FULL = .005; ABOVE = .034; BELOW = .013; INNER = .026; OUTER = .016      # m: how far the forehead goes along, above the brow, below it, between the two, towards the temple

def main(src, out):
    b = Body(src); pr = b.prim(NAME); mesh = next(m for m in b.j["meshes"] if m["name"] == NAME); names = mesh["extras"]["targetNames"]
    P, N, I = b.get(pr, "POSITION").astype(float), b.get(pr, "NORMAL").astype(float), b.tris(pr); N /= np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]; T = {k: t for k, t in zip(names, pr["targets"])}
    up = b.data[T["brow_raise"]["POSITION"]].astype(float); c = parts(P, I); skin = np.bincount(c).argmax(); new = {}; both = np.zeros(len(P)); ss = lambda v: np.clip(v, 0, 1) ** 2 * (3 - 2 * np.clip(v, 0, 1))
    g = np.unique((P * 2e5).round().astype(np.int64), axis=0, return_inverse=True)[1].ravel(); flat = looks(P, I, g, g.max() + 1); front = P[:, 2] < P[:, 2].min() + .13; off = np.where(c != skin)[0]; brows = {}
    for side in "lr":
        s = -1. if side == "l" else 1.; hair = [k for k in np.unique(c) if k != skin and (P[c == k, 0] * s > 0).all() and up[c == k, 1].max() > .006]; assert len(hair) == 1; q = c == hair[0]; brows[side] = q
        x = P[:, 0] * s; line = np.polyfit(x[q], P[q, 1], 3); x0, x1 = x[q].min(), x[q].max(); h = P[:, 1] - np.polyval(line, np.clip(x, x0, x1)); w = ss(1 - (h - .006) / ABOVE) * ss(1 - (-h - .006) / BELOW) * ss(1 - (x0 + .004 - x) / INNER) * ss(1 - (x - x1 + .010) / OUTER) * (front & (c == skin))
        new["brow_" + side] = w; both += w
    on = np.where((c == skin) & (both > 1e-3))[0]
    for q in brows.values():      # the hairs: as the skin they lie on
        r = np.where(q)[0]; i = on[((P[r][:, None] - P[on][None]) ** 2).sum(2).argmin(1)]; flat[r] = flat[i]; both[r] = both[i]
        for k in new: new[k][r] = new[k][i]
    slide = lambda w, e: (w * FULL)[:, None] * (e - flat * (flat @ e)[:, None]); both = np.minimum(both, 1); new = {k: slide(w, np.array([0., 1, 0])) for k, w in new.items()}; new["brow_aside"] = slide(both, np.array([1., 0, 0]))
    for side, q in brows.items(): v = new["brow_" + side][q, 1] * 1e3; print("brow_%s: its hairs go %.1f to %.1f mm up" % (side, v.min(), v.max()))
    for k in list(new):
        if k in names: i = names.index(k); names.pop(i); pr["targets"].pop(i)
    g = np.unique(np.c_[(P * 2e5).round(), (N * 50).round()].astype(np.int64), axis=0, return_inverse=True)[1].ravel(); n = g.max() + 1; was = looks(P, I, g, n); view = b.j["accessors"][T["brow_raise"]["POSITION"]]["bufferView"]
    for k, d in new.items():
        on = np.zeros(n, bool); on[g[I[(np.linalg.norm(d, axis=1) > 1e-6)[I].any(1)]]] = True; v = turn(N, was, looks(P + d, I, g, n)); v /= np.maximum(np.linalg.norm(v, axis=1), 1e-9)[:, None]; t = {}
        for w, q in (("POSITION", d), ("NORMAL", np.where(on[g][:, None], v - N, 0))):
            q = q.astype("<f4"); t[w] = len(b.j["accessors"]); b.j["accessors"].append(dict(bufferView=view, componentType=5126, count=len(q), type="VEC3", **(dict(min=q.min(0).tolist(), max=q.max(0).tolist()) if w == "POSITION" else {}))); b.data[t[w]] = q
        pr["targets"].append(t); names.append(k); print("%-10s points %5d, furthest %.1f mm, turned most %.0f degrees" % (k, on[g].sum(), np.linalg.norm(d, axis=1).max() * 1e3, np.degrees(np.linalg.norm(b.data[t["NORMAL"]], axis=1).max())))
    for q in b.j["nodes"]:      # weights lists, where there are some, must be as long as the shapes
        if b.j["meshes"][q["mesh"]] is mesh and "weights" in q if "mesh" in q else False: q["weights"] = [0.] * len(names)
    if "weights" in mesh: mesh["weights"] = [0.] * len(names)
    b.write(out)

if __name__ == "__main__": main(*sys.argv[1:3])
