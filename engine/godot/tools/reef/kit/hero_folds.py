#!/usr/bin/env python3
"""hero_folds.py 0.2.0 (big corals thread, 27 Dec 2026): one broad, calm coral that lies over a steep rock in overlapping folds, 2 to 3 m wide: the big simple mass a hill of small bushes lacks.
Built the way sheet corals of half shade build on walls (Agaricia, Leptoseris): a thin living crust follows the rock; from it one sheet after the other grows outward and DOWN, held at its upper edge only, its
face to the light. The farther a sheet has grown the more it lifts off the rock and waves, so its lower rim stands free over the next one, with a dark gap under it: tiles on a roof.
It grows on the REAL rock of its seat (a height map of the stone, taken with --ground), so its edge lies on the stone and no foot shows. A piece therefore belongs to one seat, stands in the scene's own
directions, and is placed with no turn and size 1.
usage: hero_folds.py --ground <scene.json> x y z nx ny nz <ground.json>      the stone round a seat, seen along the way its face looks (scene metres, z up)
       hero_folds.py <out dir> <shape_way> <name> <ground.json>              writes <name>.glb and _l1 .. _l4 with their start distances (<name>.json) and <name>.npz
"""
import json, os, sys
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
import fast_simplification
HERE = os.path.dirname(os.path.abspath(__file__))

# each fold: where it is held (right, up on the wall, m), half width, how far it reaches, the way it grows (degrees from straight down, + = to the right), how far its rim lifts off the rock (m)
SHAPES = {"a": dict(seed=5, folds=[(-.20, .38, .84, .88, 4, .30), (-.60, .80, .52, .50, -18, .25), (.34, .66, .50, .54, 24, .25), (.68, .10, .52, .72, 20, .25), (-.98, -.04, .36, .48, -28, .20), (.16, -.36, .58, .50, 8, .20), (.66, -.66, .30, .30, 18, .14)])}
WAYS = {"mauve": ("#3c3154", "#7f69a6", "#b8a7d6")}
H_, CRUST, DEEP = .009, .022, .10
LEVELS = ((0.0, 24000), (5.0, 16000), (10.0, 5200), (18.0, 1600), (30.0, 520))
SKY = [(np.sqrt(1 - z * z) * np.cos(2.399963 * k), np.sqrt(1 - z * z) * np.sin(2.399963 * k), z) for k in range(40) for z in [1 - 1.25 * (k + .5) / 40]]
STEP, HALF = .03, (1.8, 1.5)      # the ground's grid: right, up

def frame(n): n = np.asarray(n, float); n = n / np.linalg.norm(n); r = np.cross([0, 0, 1.0], n); r /= np.linalg.norm(r); return r, n, np.cross(n, r)      # right, out, up along the wall

def take_ground(scene, seat, n, out):
    sys.path.insert(0, os.path.join(HERE, "..", "..", "blockout")); import garden_step as g
    r, n, u = frame(n); M = np.stack([r, u, n]); nx, ny = [int(round(2 * h / STEP)) + 1 for h in HALF]; Z = np.full(nx * ny, -9.0); rng = np.random.default_rng(0)
    for q in json.load(open(scene))["stones"]:
        m = np.array(q["at"]).reshape(3, 4); V, I = g.read_glb(os.path.join(g.PIECES, q["piece"] + ".glb"))[:2]; V = (V.astype(float) @ m[:, :3].T + m[:, 3] - seat) @ M.T; T = V[np.array(I).reshape(-1, 3)]
        T = T[(np.abs(T[:, :, 0]).min(1) < HALF[0]) & (np.abs(T[:, :, 1]).min(1) < HALF[1]) & (np.abs(T[:, :, 2]).min(1) < 1.8)]
        if not len(T): continue
        area = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) / 2; i = np.repeat(np.arange(len(T)), np.ceil(area / STEP ** 2 * 24).astype(int)); w = rng.dirichlet([1, 1, 1], len(i)); P = (T[i] * w[:, :, None]).sum(1); a, b = np.round((P[:, 0] + HALF[0]) / STEP).astype(int), np.round((P[:, 1] + HALF[1]) / STEP).astype(int); k = (a >= 0) & (a < nx) & (b >= 0) & (b < ny); np.maximum.at(Z, a[k] * ny + b[k], P[k, 2])
    Z = Z.reshape(nx, ny); bad = Z < -8; j = ndimage.distance_transform_edt(bad, return_indices=True)[1]; Z = Z[tuple(j)]; json.dump(dict(seat=list(map(float, seat)), face=n.round(5).tolist(), step=STEP, half=HALF, height_mm=(Z * 1000).round().astype(int).tolist()), open(out, "w"), separators=(",", ":")); print("GROUND", Z.shape, "bare %.3f" % bad.mean(), "heights", Z.min().round(2), Z.max().round(2))

class Ground:
    def __init__(s, f): d = json.load(open(f)); s.Z = np.array(d["height_mm"]) / 1000.0; s.step, s.half, s.axes = d["step"], d["half"], frame(d["face"]); near = ndimage.gaussian_filter(ndimage.maximum_filter(s.Z, 3), .05 / s.step); s.wide = ndimage.gaussian_filter(ndimage.maximum_filter(near, 5), .15 / s.step); s.near = near      # near = the rock as the crust smooths it; wide = its form without the bumps: what a sheet follows once it is free
    def __call__(s, a, b, of="Z"): return ndimage.map_coordinates(getattr(s, of), [(np.asarray(a) + s.half[0]) / s.step, (np.asarray(b) + s.half[1]) / s.step], order=1, mode="nearest")

def fold(o, g, G):
    """One sheet as a height over the wall. -> f(a, b) = its middle's height, its half thickness, way inside its outline (m), share of its reach"""
    a0, b0, W, L, turn, lift = o; q = np.radians(turn); d, s = np.array([np.sin(q), -np.cos(q)]), np.array([np.cos(q), np.sin(q)]); ph = g.uniform(0, 6.28, 9); lob = int(g.integers(3, 5))
    def f(a, b):
        x, y = (a - a0) * s[0] + (b - b0) * s[1], (a - a0) * d[0] + (b - b0) * d[1]; y = y + .10 * L; th = np.arctan2(x / W, np.maximum(y, -9) / L); rho = np.hypot(x / W, np.where(y > 0, y / L, y / (.30 * L)))      # 0 where it is held; its outline: broad, a few big lobes, small ones between
        edge = 1 + .075 * np.sin(lob * th + ph[0]) + .040 * np.sin((2 * lob + 1) * th + ph[1]) + .012 * np.sin((4 * lob + 3) * th + ph[2]) + .06 * np.sin(th + ph[3]); u = rho / edge; c = np.clip(u, 0, 1.2)
        wave = (.034 * np.sin(lob * th * 1.5 + ph[4]) + .012 * np.sin((2 * lob + 1) * th + ph[5])) * (W / .6) * c ** 2.5
        down = np.clip(np.cos(th), -.2, 1); fr = np.clip(.45 + 1.2 * down, 0, 1); w = np.clip(c * 1.6 - .2, 0, 1) * fr; h = G(a, b, "near") * (1 - w) + G(a, b, "wide") * w - .055 * np.clip(1 - c / .30, 0, 1) - .09 * (1 - fr) * np.clip(c * 2, 0, 1) + lift * c ** 1.35 * (.45 + .55 * down) + .045 * np.clip((c - .72) / .28, 0, 1.3) ** 2 * fr + (wave + .05 * np.sin(np.pi * np.clip(c, 0, 1)) * (W / .6)) * fr; r_ = G(a, b, "near") + .012; k = np.clip(.5 + .5 * (r_ - h) / .04, 0, 1); h = h + (h * (1 - k) + r_ * k + .04 * k * (1 - k) - h) * np.clip((c - .12) / .2, 0, 1) * fr; return h, .030 - .008 * np.clip(u, 0, 1) ** 2, (1 - u) * min(W, L) * .9, u
    return f

def build(shape, way, ground):
    import coral_kit as K, coral_wear as CW, hero_staghorn as H
    o = SHAPES[shape]; g = np.random.default_rng(o["seed"]); G = Ground(ground); fs = o["folds"]; F_ = [fold(q, g, G) for q in fs]; lo = np.array([min(q[0] - 1.2 * q[2] for q in fs) - .1, 0, min(q[1] - 1.2 * q[3] for q in fs) - .1]); hi = np.array([max(q[0] + 1.2 * q[2] for q in fs) + .1, 0, max(q[1] + .45 * q[3] for q in fs) + .1])
    a, b = np.meshgrid(np.arange(lo[0], hi[0], .03), np.arange(lo[2], hi[2], .03), indexing="ij"); z = G(a, b); use = np.min([f(a, b)[3] for f in F_], 0) < 1.15; lo[1], hi[1] = z[use].min() - DEEP - .03, z[use].max() + .52
    S = K.Skin(lo, hi, H_); X, Y, Z = S.axes([0, 0, 0], S.D.shape); a, b = X[:, 0, :], Z[:, 0, :]; rock = G(a, b); slope = lambda h: np.sqrt(1 + sum(q ** 2 for q in np.gradient(h, S.h)))[:, None, :]; reach = np.min([f(a, b)[3] for f in F_], 0)
    ed = (1.0 + .05 * np.sin(9 * a + 2) * np.sin(8 * b) + .03 * np.sin(23 * a) * np.sin(21 * b + 1) - .10 - reach) * .45; k = np.clip(ed / .12, 0, 1); soft = G(a, b, "near") * k + ndimage.gaussian_filter(rock, 1.5) * (1 - k)      # the crust: under all of them, its edge runs thin on the stone
    thick = CRUST * np.clip(ed / .10, 0, 1) ** .5; S.D = np.maximum((Y - (soft + thick - .012)[:, None, :]) / slope(soft), -ed[:, None, :] * .8).astype(np.float32)
    for f in F_:
        h, t, e, u = f(a, b)      # year after year of growth: low broken ridges across the way it grew
        bend = 7.5 * u ** 1.4 + .6 * np.sin(5 * a + 3 * b) + .3 * np.sin(13 * a - 9 * b); yr = (.011 * np.abs(np.sin(np.pi * bend)) ** .7 - .007 + .004 * np.sin(38 * a + 4 * np.sin(11 * b)) * np.sin(34 * b)) * np.clip(u * 3 - .5, 0, 1)
        d = np.hypot(np.maximum(t - e, 0)[:, None, :], (Y - (h + yr)[:, None, :]) / slope(h)) - t[:, None, :]; S.join(np.s_[:, :, :], d.astype(np.float32), .022)
    S.D = np.maximum(S.D, (rock - DEEP)[:, None, :] - Y).astype(np.float32); V, F = S.mesh(); V, F = K.biggest(V, F); V, Wm = K.relax(V, F, 5); N = K.normals(V, F)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]; N = K.normals(V, F)
    M = np.stack(G.axes); at, hs = V[:, [0, 2]].T, []
    for f in F_: h, t, e, u = f(*at); hs.append((np.abs(V[:, 1] - h) - t + 9 * (e < -.03), np.clip(u, 0, 1.1)))
    D = np.stack([q[0] for q in hs], 1); near = D.argmin(1); on = np.clip(1.4 - D.min(1) / .02, 0, 1); out_ = np.stack([q[1] for q in hs], 1)[np.arange(len(V)), near] * on; face = np.clip(N[:, 1] * 1.6 + .25, 0, 1)      # on = on a sheet (0 = the crust); face = the side to the light, not its underside
    v, f_ = fast_simplification.simplify(V.astype("f4"), F, target_count=90000)[:2]; v = v.astype(float); m = K.normals(v, f_); T = cKDTree(v); q = np.array([(M @ np.array([x, y, z])) for x, y, z in SKY]); hit = np.zeros((len(v), len(q)), bool)
    for t in np.linspace(.02, .45, 16):      # how much of the open water a place sees past the coral's own sheets and the rock
        for j_ in range(len(q)): i = np.clip(np.round((v + m * .006 + q[j_] * t - S.lo) / S.h).astype(int), 0, np.array(S.D.shape) - 1); hit[:, j_] |= S.D[i[:, 0], i[:, 1], i[:, 2]] < 0
    w = np.clip(m @ q.T + .25, 0, 1); d, i = T.query(V, k=4); w_ = 1 / (d + 1e-4); sky = ((((~hit) * w).sum(1) / (w.sum(1) + 1e-6))[i] * w_).sum(1) / w_.sum(1)
    for _ in range(6): sky = .5 * sky + .5 * (Wm @ sky)
    new = np.clip((out_ - .93 - .03 * CW.noise(V, .30, g, 1)) / .07, 0, 1) * face; band = np.exp(-((out_ - .72) / .05) ** 2) + .6 * np.exp(-((out_ - .48) / .05) ** 2)
    for _ in range(3): new = .5 * new + .5 * (Wm @ new)
    L_ = V.copy()
    for _ in range(40): L_ = .5 * L_ + .5 * (Wm @ L_)
    high = ((V - L_) * N).sum(1)      # stands over its surroundings (+) or lies in a groove between two ridges (-)
    a = np.clip((.10 + .95 * np.clip((sky - .12) / .62, 0, 1)) * (.40 + .60 * face) * (.62 + .38 * np.clip(out_ * 1.2, 0, 1)) + .05 * band * face + 9.0 * np.clip(high, -.02, .012) * on + .09 * CW.noise(V, .40, g, 2), 0, 1)[:, None]
    heart, live, tip = map(K.srgb, WAYS[way]); C = heart * (1 - a) * (.45 + .55 * a) + live * a; q = (.75 * new * (.4 + .6 * np.clip(sky * 1.4, 0, 1)))[:, None]; C = C * (1 - q) + tip * q
    build.info = dict(folds=len(fs), size=np.ptp(V, axis=0).round(2).tolist()); return V @ M, F[:, ::-1], N @ M, C, a[:, 0]      # (the wall's own frame is a mirrored one)

if __name__ == "__main__":
    if sys.argv[1] == "--ground": q = list(map(float, sys.argv[3:9])); take_ground(sys.argv[2], np.array(q[:3]), np.array(q[3:]), sys.argv[9]); sys.exit()
    out, sw, name, ground = sys.argv[1:5]; os.makedirs(out, exist_ok=True); import kit_export as X, hero_staghorn as H, hero_export as HE; V, F, N, C, live = build(*sw.split("_"), ground); print("FOLDS", len(F), build.info); np.savez_compressed(os.path.join(out, name + ".npz"), V=V.astype("f4"), F=F.astype("i4"), C=C.astype("f4"))
    V, N = [q[:, [0, 2, 1]] * [1, 1, -1] for q in (V, N)]; T = cKDTree(V); rep = {}      # the files stand y up
    for l, (at, tris) in enumerate(LEVELS):
        v, f = fast_simplification.simplify(V.astype("f4"), F, target_count=tris, agg=5)[:2]; v = v.astype(float); i = T.query(v, k=3 if l < 2 else 6)[1]; n = N[i].mean(1); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9; c = C[i].mean(1); d = max(at, 1.6)
        X.glb(os.path.join(out, name + ("_l%d" % l if l else "") + ".glb"), name, v, f, n, c, HE.hulls(V, 14) if not l else None, *((np.c_[np.full(len(v), H.CUP_GAP), .60 * live[i[:, 0]]], np.c_[np.full(len(v), 1.5), np.zeros(len(v))]) if l < 2 else (None, None)))
        rep["l%d" % l] = dict(start_m=at, tris=len(f), outline=round(X.overlap(X.shape(V, F, d), X.shape(v, f, d)), 3))
    print(json.dumps(rep)); json.dump(rep, open(os.path.join(out, name + ".json"), "w"), indent=1)
