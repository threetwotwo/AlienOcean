"""Real layered rock on the cliffs of the Coral Trees (24 Dec 2026). The open world map's ground is a height field in sand; where it stands up as a cliff that was one smooth steep sheet of sand, and
a cliff against the light read as a blue glass spire. Here every cliff gets the Canyons' rock (ledge_rock.py), the sand runs under it, and what stood on the old steep sand moves onto the rock or goes.
Usage: forest_cliffs.py <raw folder>, after coral_trees_level.py and forest_gate.py, before coral_trees_bake.gd. Needs numpy, scipy, scikit-image, bpy."""
import base64, json, os, sys
import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, grey_opening, label, map_coordinates, zoom
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes
HERE = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ledge_rock as LR
from canyons_level import at_once, paint, raw, skin_down
C, BLOCK, STEEP, REACH = .35, 28.0, 1.15, 7.0      # m: the rock's grid, one piece; what slope is a cliff (49 degrees), how far the rock runs from one
OPEN = (20, 80, -60, -17)      # the Long Wall with its cave: rock of its own (trees_level.py), its ground was cut for it
RAW = sys.argv[1]; F_ = os.path.join(HERE, "sandboxes", "coral_trees", "profile.json"); P = json.load(open(F_)); GREY = os.path.join(HERE, "sandboxes", "grey_trees"); g = json.load(open(os.path.join(GREY, "profile.json")))["ground"]
G = np.frombuffer(base64.b64decode(open(os.path.join(GREY, "ground.b64")).read()), "<i2").reshape(g["ny"], g["nx"]) / 100.0; x0, y0, ny, nx = g["x0"], g["y0"], g["ny"], g["nx"]

def main():
    gx, gy = np.meshgrid(np.arange(nx) + x0, np.arange(ny) + y0); s = np.hypot(*np.gradient(G)); wall = (gx > OPEN[0]) & (gx < OPEN[1]) & (gy > OPEN[2]) & (gy < OPEN[3]); steep = (s > STEEP) & ~wall
    lab, n = label(steep, np.ones((3, 3))); size = np.bincount(lab.ravel()); steep &= size[lab] >= 6; near = distance_transform_edt(~steep)
    trunks = np.array([t[1][:2] for t in P["forest"]["trees"]]); tree = cKDTree(trunks).query(np.c_[gx.ravel(), gy.ravel()])[0].reshape(G.shape); free = np.minimum(np.minimum(REACH - near, tree - 3.6), np.maximum.reduce([OPEN[0] - gx, gx - OPEN[1], OPEN[2] - gy, gy - OPEN[3]]))      # no rock on a tree's foot
    xs, ys, zs = np.arange(x0, x0 + nx - 1, C), np.arange(y0, y0 + ny - 1, C), np.arange(-27, -.4, C); X, Y = np.meshgrid(xs, ys, indexing="ij"); up = lambda a: map_coordinates(a, [Y - y0, X - x0], order=1, mode="nearest").astype("f4")
    f, lv = LR.wall_field(G, x0, y0, X, Y, zs)
    def D(k): t = np.clip((zs[k] - lv[0]) / (lv[1] - lv[0]), 0, len(lv) - 1.001); i = int(t); return f[i] * (1 - t + i) + f[i + 1] * (t - i)
    F = LR.layered(D, X, Y, zs, LR.bedding(-28, 0, 5, (.9, 1.9), (.42, .65)), 7, 1.0, 1.0, block=3.8, lost=.1); room = up(gaussian_filter(free, .7)); top = up(gaussian_filter(G, 1))
    for i in range(0, len(xs), 40):
        q = slice(i, i + 40); X3, Y3, Z3 = np.broadcast_arrays(X[q][..., None], Y[q][..., None], zs[None, None])
        F[q] = LR.both(np.minimum(F[q] + .06 * LR.noise3(X3, Y3, Z3 * 1.8, 1.6, 3) + .03 * LR.noise3(X3, Y3, Z3 * 2.2, .6, 4), top[q][..., None] + .7 - Z3), np.broadcast_to(room[q][..., None], F[q].shape), .6)
    F[[0, -1]] = -1; F[:, [0, -1]] = -1; F[..., -1] = -1; lab, _ = label(F > 0); size = np.bincount(lab.ravel()); size[0] = 0; F = np.where((size * C ** 3 > 30)[lab] | (F <= 0), F, -.2); o = np.array([x0, y0, zs[0]], float)
    # ---- the sand: under the rock it stays low, so no steep sheet shows
    at_ = distance_transform_edt((near < 5) & (G > -18.5), return_indices=True)[1]; foot = gaussian_filter(G[at_[0], at_[1]], 1.5); cover = np.zeros(G.shape); tops = np.full(G.shape, -99.0)
    ix, iy = np.clip(((gx - x0) / C).round().astype(int), 0, len(xs) - 1), np.clip(((gy - y0) / C).round().astype(int), 0, len(ys) - 1); col = F[ix, iy] > 0; any_ = col.any(2); tops[any_] = zs[len(zs) - 1 - col[any_][:, ::-1].argmax(1)]
    new = np.where(any_ & (tops > G - 1.5), np.minimum(G, tops - 1.2), G); inside = distance_transform_edt(any_); new = np.where(any_ & (inside > 1) & (G > -18.5), np.minimum(new, np.maximum(foot, -21.0) + .2 * inside), new); new = np.where((near < 2.5) & ~any_ & (free > 0), np.minimum(new, foot + .3), new)
    held = np.where(any_, np.maximum(tops - 1.0, new), new); lie = held.copy(); wide = 14      # and where no rock could stand (on a tree's foot) sand lies as sand lies, 35 degrees at most, instead of a steep sheet
    for i in range(-wide, wide + 1):
        for j in range(-wide, wide + 1): a = held[max(i, 0):ny + min(i, 0), max(j, 0):nx + min(j, 0)] + .7 * np.hypot(i, j); w = lie[max(-i, 0):ny - max(i, 0), max(-j, 0):nx - max(j, 0)]; np.minimum(w, a, out=w)
    new = np.where(any_ | wall, new, np.minimum(new, lie)); new = np.where(wall, new, np.minimum(new, grey_opening(new, (3, 3)) + .3)); ti, tj = (trunks[:, 1] - y0).round().astype(int), (trunks[:, 0] - x0).round().astype(int); print("ground let down under a tree, m", np.round(np.sort((G - new)[ti, tj])[-6:], 1))
    ground = lambda x, y: map_coordinates(new, [np.asarray(y) - y0, np.asarray(x) - x0], order=1, mode="nearest")
    # ---- walked over, painted, cut in pieces: as canyons_level.py does with its walls
    v, t, _, _ = marching_cubes(F, 0.0, spacing=(C, C, C)); v = v + o; t = t[:, ::-1]; m = v[t].mean(1); t = t[m[:, 2] > ground(m[:, 0], m[:, 1]) - .5]; use, r = np.unique(t, return_inverse=True); v, t = v[use], r.reshape(-1, 3); n0 = len(t)
    key = np.floor(v[t].mean(1)[:, :2] / BLOCK).astype(int) @ [100, 1]; go, gc = np.array([x0, y0, -28.0]), .5; box = np.zeros((nx * 2, ny * 2, 56), bool)
    j_ = [np.clip(np.round((go[k] + np.arange(box.shape[k]) * gc - o[k]) / C).astype(int), 0, F.shape[k] - 1) for k in range(3)]; box = F[np.ix_(*j_)] > 0; box |= (go[2] + np.arange(56) * gc)[None, None] < ground(*np.meshgrid(x0 + np.arange(box.shape[0]) * gc, y0 + np.arange(box.shape[1]) * gc, indexing="ij"))[..., None] - .3
    smooth = gaussian_filter(F, .7); slope = [np.gradient(smooth, C, axis=k) for k in range(3)]; shade = LR.shade_of(F, C)
    def piece(k):
        use, r = np.unique(t[key == k], return_inverse=True); a, b = v[use], r.reshape(-1, 3)
        if len(b) < 300: return None
        a, b = skin_down(a, b, .42); I = ((a - o) / C).T; N = -np.c_[[map_coordinates(q, I, order=1, mode="nearest") for q in slope]].T; N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
        f_ = np.cross(a[b[:, 1]] - a[b[:, 0]], a[b[:, 2]] - a[b[:, 0]]); b = b if (f_ * N[b].mean(1)).sum() > 0 else b[:, ::-1]; some = np.random.default_rng(1).choice(len(a), min(len(a), 9000), replace=False); sky = LR.sky_seen(a[some], N[some], box, go, gc)
        dd, i = cKDTree(a[some]).query(a, k=4); w = 1 / (dd + .1) ** 2; sky = (sky[i] * w).sum(1) / w.sum(1); d = (lambda q: q * q * (3 - 2 * q))(np.clip(1 - (a[:, 2] - ground(a[:, 0], a[:, 1]) + .22 * LR.noise3(*a.T, 1.4, 21)) / .7, 0, 1))[:, None] * .8
        nm = "cliff_%d" % k; raw(os.path.join(RAW, nm + ".raw"), a, N, np.c_[paint(a, N, map_coordinates(shade, I, order=1, mode="nearest")) * (1 - d) + np.array([.55, .49, .41]) * d, sky], b)
        vc, tc = skin_down(a, b, .25); nc = N[cKDTree(a).query(vc)[1]]; raw(os.path.join(RAW, nm + "_col.raw"), vc, np.zeros_like(vc), np.zeros_like(vc), tc); raw(os.path.join(RAW, nm + "_shade.raw"), vc - nc * .22, nc, np.zeros_like(vc), tc); return nm, len(b), a[::3], N[::3]
    for q in os.listdir(RAW):
        if q.startswith("cliff_"): os.remove(os.path.join(RAW, q))
    got = [q for q in at_once(piece, list(np.unique(key))) if q]; V, N = np.concatenate([q[2] for q in got]), np.concatenate([q[3] for q in got]); near_ = cKDTree(V)
    # ---- the small life: what stood on ground that is rock now is set on the rock right over or under it, or goes
    keep, moved, gone = [], 0, 0; flat = cKDTree(V[N[:, 2] > .35][:, :2]); Vf, Nf = V[N[:, 2] > .35], N[N[:, 2] > .35]
    for q in P["forest"]["life"]:
        x, y, z = q[1]; i, j = int(round(y - y0)), int(round(x - x0)); i, j = min(max(i, 0), ny - 1), min(max(j, 0), nx - 1)
        if not any_[i, j] and abs(new[i, j] - G[i, j]) < .15 or tree[i, j] < 3.6: keep.append(q); continue
        c = [k for k in flat.query_ball_point([x, y], .9) if abs(Vf[k][2] - z) < 4]
        if not c: gone += 1; continue
        k = max(c, key=lambda k: Vf[k][2]); keep.append([q[0], [round(float(a), 2) for a in Vf[k] - .04 * Nf[k]], [round(float(a), 2) for a in Nf[k]], *q[3:]]); moved += 1
    for q in keep: q[5] = round(q[5] * .8, 2)      # the eye stands wide open here ("deep"): their paint, made for the sunny garden, comes a step down
    P["forest"]["life"] = keep; P["ledges"] = {"dir": "res://assets/world/coral_trees", "stone": "res://assets/world/canyons", "parts": [q[0] for q in got]}; P["ground"] = {**g, "file": "../coral_trees/ground.b64"}
    open(os.path.join(HERE, "sandboxes", "coral_trees", "ground.b64"), "w").write(base64.b64encode(np.round(new * 100).astype("<i2").tobytes()).decode()); json.dump(P, open(F_, "w"), separators=(",", ":"))
    print(n0, "->", sum(q[1] for q in got), "triangles in", len(got), "pieces; small life", len(keep), "kept,", moved, "of it set on the rock,", gone, "gone"); np.savez(os.path.join(RAW, "cliffs.npz"), old=G, new=new, any=any_, tops=tops)

if __name__ == "__main__": main()
