#!/usr/bin/env python3
"""moss.py 0.2.0 (small sea life thread, 28 Dec 2026; Gary, 28 Dec: "we don't need big flashy corals for Visual cues. Utilize some smaller and subtle ones. Also the ones that looks like moss could be useful", and on the draft: "Looking pretty nice"): a quiet green growth that sits on a big rock beside an opening and tells her where the way goes on.
How it grows: spores settle where the rock faces her way, low down and near the opening; many take there, few far from it. The old ones in the middle have spread and run into each other, the young ones outside stay single small tufts, and poor ground between them stays bare rock. So the patch has no outline of its own: it thins out. (The draft was a run of ready creepers side by side; a blind judge called it "stuck on".)
Every tuft is grown ON the rock's own drawn skin, so it fits that rock at that place only: when the rock moves, run this again. One mesh for each rock, its frame the scene's own axes about the patch's middle.
On a big wall ("wall" in PLACE) it stands only where kit/wall_moss.py finds turf, so both are one growth; the wall is read from <raw folder> of --wall.
usage (in engine/godot): moss.py <stones.json> <out dir> <version> [tower arch ...] [--row row.json] [--wall <raw folder>]    -> kf_kit_creeper_moss_<rock>_<version>.glb and four coarser levels; row.json = the rows for a scene's "reef" list"""
import json, os, sys
import numpy as np
from scipy.sparse import csr_matrix, diags
from scipy.interpolate import LinearNDInterpolator
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, "..")]
sys.path.insert(0, os.path.join(HERE, "../../blockout"))
import coral_kit as K
from garden_step import read_glb
from finger_cushion import write, paint, step
from ledge_film import noise, split
from carpet import sand, stone

#        lift = paler, for a place in the shade; foot = how far above the sand it begins (m); the opening it leads to; how far the growth reaches from there (m); where she comes from; how many spores; its share of bare ground
PLACE = {"tower": dict(isle=.35, open=(51.3, 27.4, -10.2), reach=3.2, wide=1.9, steep=.02, free=None, foot=.20, lift=0, eyes=((38, 27.1, -8), (43, 28.3, -8.3), (47, 29.2, -8.3)), n=330, bare=.35, seed=5),
         "arch": dict(isle=.3, open=(81.0, 35.7, -11.4), reach=5.0, wide=1.8, steep=-.50, foot=.42, lift=.14, free=((76.8, 34.4, -11.8), 3.4), eyes=((71.5, 29, -8.9), (73.9, 31, -9), (76, 34, -9.2)), n=240, bare=.38, seed=8),
         "gap": dict(isle=.35, open=(96.2, 27.6, -10.2), reach=5.5, wide=2.3, steep=-.45, free=None, foot=.35, lift=.06, eyes=((91, 18, -8.2), (95, 19, -8.8), (97, 21, -8.8)), n=330, bare=.38, seed=12)}      # the way through the canyon wall (1 Jan 2027): on both sides of its mouth
SUN = ("#2e3325", "#5f674a", "#838b69", "#545a42")      # (as paint they are nearly grey: the corals' program makes them greener) on a wall, in its full sun (where the garden's tones came out lime) ; the fourth is its edge, as the turf round it
SOUTH = ((88, 20, -8), (94, 20, -8), (92, 17, -6))
BANK_OF = dict(wall="solid", free=None, foot=.6, lift=.12, lobe=.060, tone=SUN, crowd=(.34, 3), isle=.012, round=.62, fray=.40, big=2.3, thick=4.2, felt=0, knob=.45, eyes=SOUTH, tris=(5000, 2000, 800, 300, 120))      # few, large, thick cushions on the ledges the sun reaches, not many small ones (blind critic, 28 Dec: thin ragged patches looked like stickers, those in the shade like mould)
PLACE |= {"wall_hero": dict(BANK_OF, open=(95.7, 26.9, -7.5), reach=3.2, wide=1.25, steep=-.20, n=110, bare=.05, seed=21), "wall_block": dict(BANK_OF | dict(thick=3.2, big=1.7), open=(92.3, 24.3, -10.0), reach=2.4, wide=1.1, steep=.25, foot=.45, n=45, bare=.45, seed=22), "wall_top": dict(BANK_OF, open=(98.2, 29.3, -4.7), reach=2.6, wide=1.0, steep=.0, n=60, bare=.2, seed=24)}
WALL = {}      # the wall as read: its points, its turf
TONES = ("#2c331f", "#717c49", "#adb27a"); FOOT = "#625a3a"      # between the tufts, their body, their tips (the draft's, which Gary liked); the thin edge, near the rock's brown
TRIS = (26000, 9000, 3200, 1100, 360); START = [0, 4, 8, 14, 24]; FINE = .011; LOBE = .040; MAT = .009; ISLE = .025


BANKS = []      # the way's own sand lies over the garden's: whichever pieces the scene lays there (its "ground")
def lay_sand(scene):
    for p in json.load(open(scene)).get("ground", []): v = np.array(read_glb(os.path.join(HERE, "../../..", p["file"].replace("res://", "") if isinstance(p, dict) else p.replace("res://", "")))[0], float); BANKS.append(LinearNDInterpolator(v[:, :2], v[:, 2], fill_value=-99.))      # (read_glb gives z up already)
def floor(P): return np.maximum.reduce([sand(P)] + [b(P[:, :2]) for b in BANKS])


def near_wall(o):      # the wall's own skin round the place, and the turf on it
    import wall_moss as W
    if not WALL: _, V, N, C, F, _ = W.read(WALL_DIR, o["wall"]); WALL.update(V=V, F=F, t=W.life(V, N, C, F, floor))
    V, F, t = WALL["V"], WALL["F"], WALL["t"]; F = F[np.linalg.norm(V[F].mean(1) - np.array(o["open"]), axis=1) < o["reach"] + .8]; _, u, i = np.unique((V * 500).round().astype(np.int64), axis=0, return_index=True, return_inverse=True); f = i.ravel()[F]; f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]; k, f = np.unique(f, return_inverse=True); u = u[k]; a, f = split(V[u], f.reshape(-1, 3), .06)      # (at a broken edge the wall has a point for each side: joined, or the moss tears there)
    c = a[f].mean(1); return a, f[c[:, 2] > floor(c) + max(.05, o["foot"] - .21)], cKDTree(V[u]), t[u]


def rock(stones, o):      # the drawn skin of all stones near the opening, without what lies inside another stone or under the sand
    P0 = np.array(o["open"]); parts = []
    for x in stones:
        V, F = stone(x["piece"], x["at"]); F = F[(np.linalg.norm(V[F].mean(1) - P0, axis=1) < o["reach"] + .5)]
        if len(F): u, i = np.unique(F, return_inverse=True); parts.append(split(V[u], i.reshape(-1, 3), .06))
    out = []
    for a, (V, F) in enumerate(parts):
        c = V[F].mean(1); keep = c[:, 2] > floor(c) + max(.05, o["foot"] - .21)
        for b, (W, G) in enumerate(parts):
            if a != b: n = np.cross(W[G[:, 1]] - W[G[:, 0]], W[G[:, 2]] - W[G[:, 0]]); n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]; w = W[G].mean(1); d, i = cKDTree(w).query(c); keep &= ~((d < 1.) & (((c - w[i]) * n[i]).sum(1) < -.01))
        out.append((V, F[keep]))
    k = np.cumsum([0] + [len(v) for v, _ in out]); return np.concatenate([v for v, _ in out]), np.concatenate([f + a for (_, f), a in zip(out, k)])


def normal(V, F): n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); a = np.linalg.norm(n, axis=1); return n / np.maximum(a, 1e-12)[:, None], a / 2


def E_area(V, F): return normal(V, F)[1].sum()


def grow(name, stones):
    o = PLACE[name]; g = np.random.default_rng(o["seed"]); V, F, *turf = near_wall(o) if o.get("wall") else rock(stones, o); n, area = normal(V, F); c = V[F].mean(1); P0 = np.array(o["open"]); d = np.linalg.norm(c - P0, axis=1); high = c[:, 2] - floor(c)
    see = np.mean([np.clip(1.6 * (n * (np.array(e) - c)).sum(1) / np.linalg.norm(np.array(e) - c, axis=1), 0, 1) for e in o["eyes"]], 0)
    near = np.exp(-(d / o["wide"]) ** 2) * np.exp(-np.clip(high, 0, None) / 1.7) * see * step(o["steep"], o["steep"] + .45, n[:, 2]); near /= near.max(); patchy = noise(g, .55)(c) + .5 * noise(g, .22)(c); hollow = ((c[cKDTree(c).query(c, k=80)[1]].mean(1) - c) * n).sum(1); hollow = np.clip(hollow / (2 * np.std(hollow)), -1, 1)      # it keeps to creases and the backs of ledges, where silt and wet stay
    ground = .9 * step(-.15, .8, hollow) + .45 * step(-1.2 + 2.2 * o["bare"], -.2 + 2.2 * o["bare"], patchy)
    near = near * step(o["foot"], o["foot"] + .35, high + .12 * patchy)      # sand scours the foot bare, and not in a line
    if o["free"]: near = near * (np.linalg.norm(c - o["free"][0], axis=1) > o["free"][1])      # a stone that stays bare (the sand runs thin over it)
    if turf: q, j = turf[0].query(c, k=3); q = 1 / (q + .02); near = near * step(.12, .6, (turf[1][j] * q).sum(1) / q.sum(1)); near /= near.max()      # (never outside the turf)
    p = area * near * (.015 + ground); i = g.choice(len(F), o["n"], p=p / p.sum()); u = g.dirichlet([1, 1, 1], o["n"]); Q = (V[F[i]] * u[:, :, None]).sum(1); old = near[i] * (.3 + .7 * ground[i])      # old = settled early, in the best place
    big, thick = o.get("big", 1), o.get("thick", 1); r = big * np.clip((.045 + .10 * old ** 1.2) * np.exp(.42 * g.normal(size=len(Q))), .042, .19); tall = thick * np.clip(.20 * (r / big) ** .8 * g.uniform(.6, 1.3, len(Q)), .009, .027); keep = []
    for j in np.argsort(-r):      # a small one under a big one is not seen
        if not keep or (np.linalg.norm(Q[keep] - Q[j], axis=1) > .72 * r[keep]).all(): keep.append(j)
    Q, r, tall, ni = Q[keep], r[keep], tall[keep], n[i][keep]
    few = o.get("crowd", (.16, 3)); lone = np.array([(np.linalg.norm(Q - q, axis=1) < few[0] + r[j]).sum() < few[1] for j, q in enumerate(Q)]); Q, r, tall, ni = Q[~lone], r[~lone], tall[~lone], ni[~lone]
    if thick > 1: full = np.exp(-(np.linalg.norm(Q[:, None] - Q, axis=2) / .32) ** 2); full = full.sum(1); full = step(.25, .8, full / full.max()); tall, r = tall * (.30 + .80 * full), r * (.72 + .30 * full)      # a cushion is thick where it is old, in its middle, and runs out thin: of one height all over it had a cut edge. (Above: a crumb alone reads as a stain)
    dq, iq = cKDTree(Q).query(c, k=8); F = F[((dq - 1.6 * r[iq]) < .12).any(1)]; at = np.unique(F, return_inverse=True); V, F = split(V[at[0]], at[1].reshape(-1, 3), FINE)
    _, a, b = np.unique((V * 2e4).round().astype(np.int64), axis=0, return_index=True, return_inverse=True); V, F = V[a], b.ravel()[F]; F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]; N = K.normals(V, F)
    E = np.unique(np.sort(F[:, [0, 1, 1, 2, 2, 0]].reshape(-1, 2), 1), axis=0); m = len(V); A = csr_matrix((np.ones(2 * len(E)), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(m, m)); A = diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A; M = N.copy()
    for _ in range(40): M = .4 * M + .6 * (A @ M)
    M /= np.maximum(np.linalg.norm(M, axis=1), 1e-9)[:, None]
    f = [noise(g, w) for w in (.13, .070, .042, .020, .34)]; f = [q(V) for q in f]; dist, who = cKDTree(Q).query(V, k=10); x = dist / (r[who] * (1 + o.get("fray", 1) * (.20 * f[0] + .16 * f[1] + .07 * f[2]))[:, None]); facing = (N[:, None] * ni[who]).sum(2) > .1
    h = (np.where(facing, np.clip(1 - x ** 2, 0, 1) ** o.get("round", .75) * tall[who], 0) ** 3).sum(1) ** (1 / 3)      # where two meet a fold stays between them
    mat = (np.where(facing, np.exp(-(dist / (1.15 * r[who] + .035)) ** 2), 0)).sum(1); mat = MAT * thick ** .5 * step(.50, 1.15, mat + o.get("fray", 1) * (.34 * f[0] + .20 * f[1] + .10 * f[2] + .15 * f[4])); mat *= o.get('felt', 1); h = (h ** 3 + mat ** 3) ** (1 / 3)      # under the tufts and out past them lies a thin felt, so they rise from something
    body = step(.007, .022, h);
    s = V[g.choice(m, int(E_area(V, F) / o.get("lobe", LOBE) ** 2 * 1.3), replace=False)]; w = np.exp(.38 * g.normal(size=len(s))); bent = V + .010 * np.stack([f[2], f[1], f[2] * f[1]], 1); dl, il = cKDTree(s).query(bent, k=8); dl = dl / w[il]; o2 = np.argsort(dl, 1)[:, :2]; dl = np.take_along_axis(dl, o2, 1); wl = w[np.take_along_axis(il, o2, 1)[:, 0]]
    lobe = 1 - np.exp(-(dl[:, 1] - dl[:, 0]) * wl / (.013 * o.get("lobe", LOBE) / LOBE)); lift = g.normal(size=len(s))[np.take_along_axis(il, o2, 1)[:, 0]]      # a tuft is a crowd of soft lobes of unlike size that press on each other: broad tops, narrow folds
    knob = o.get('knob', 1); h2 = h * (1.05 - .50 * knob * (1 - lobe) + .10 * knob * lift * lobe + .16 * knob * f[1]) + body * .007 * lobe; f[2] = lobe * 2 - 1.3
    for _ in range(3): h2 = .5 * h2 + .5 * (A @ h2)
    h2 = np.where(h > 0, h2, 0); up = -.012 + 1.5 * np.clip(h, 0, .008) + np.clip(h2, 0, None)
    def isles(k): f = F[k]; q = connected_components(csr_matrix((np.ones(2 * len(f)), (f[:, [0, 1]].T.ravel(), f[:, [1, 2]].T.ravel())), shape=(m, m)), directed=False)[1][f[:, 0]]; return np.bincount(q, own[k])[q]      # the size of the island each face lies in
    own = normal(V, F)[1]; keep = (h[F] > 1e-4).any(1); keep[keep] = isles(keep) > o.get("isle", ISLE); gap = ~keep; gap[gap] = isles(gap) < .06 * o.get('felt', 1); k = np.unique(F[gap]); up[k] = np.maximum(up[k], .005 if turf else -9); F = F[keep | gap]      # islands too small to be more than a stain go; small gaps are closed (on a wall with felt, for a hole with a hard edge shows; else below the rock's skin): every rim must be drawn even from afar
    used = np.unique(F); at = np.full(m, -1); at[used] = np.arange(len(used)); F = at[F]; V, M, h, up, body = V[used], M[used], h[used], up[used], body[used]; f = [q[used] for q in f]; m = len(V)
    e = F[:, [0, 1, 1, 2, 2, 0]].reshape(-1, 2); _, i, k = np.unique(np.sort(e, 1), axis=0, return_index=True, return_counts=True); e = e[i[k == 1]]; P = np.r_[V + M * up[:, None], V - M * .035]
    F2 = np.r_[F, F[:, ::-1] + m, np.c_[e[:, 1], e[:, 0], e[:, 0] + m], np.c_[e[:, 1], e[:, 0] + m, e[:, 1] + m]]
    if turf: F2 = F      # a wall's moss is a sheet whose rim lies under the rock's skin: with a back it could not be drawn coarser than 15,000 triangles (28 Dec), and nobody sees the back
    v = np.clip(.18 + o["lift"] + .50 * np.clip(up / (.046 * thick), 0, 1) ** .8 + .20 * f[2] + .08 * f[3] + .12 * f[4] + .06 * f[0], 0, .76 + o["lift"]); C = paint(P, np.r_[v, np.zeros(m)], o.get("tone", TONES)[:3]); thin = np.r_[1 - step(.004, .048 if turf else .026, up), np.ones(m)]; C += (.95 if turf else .6) * thin[:, None] * (K.srgb(o["tone"][3] if turf else FOOT) - C)      # its thin edge takes the rock's colour
    if turf: P, C = P[:m], C[:m]
    mid = V.mean(0).round(3); q = P - mid; q = np.c_[q[:, 0], q[:, 2], -q[:, 1]]; return q, F2, K.normals(q, F2), C, np.r_[.45 * body, np.zeros(len(P) - m)], mid, Q, r


def film(stones, tufts, out, ver, side=2048):      # raised moss that ends on bare rock looks laid on: a thin film of it, in the rock's own paint, lies under it and runs out a hand or two, thinner and torn (look/rock_surface.gdshader MOSS). One small grey map a rock, .5 = bare; -> {row: map}
    from PIL import Image; import cave_moss as M; done = {}
    for i, s in enumerate(stones):
        V, _, uv, F = M.rock(s["piece"]); A = np.array(s["at"]).reshape(3, 4); P = V @ A[:, :3].T + A[:, 3]; T = cKDTree(tufts[:, :3]); c = P[F].mean(1); size = np.linalg.norm(P[F] - c[:, None], axis=2).max(1); near = T.query(c)[0] < size + .75
        if not near.any(): continue
        f, has = M.spread(uv, F[near], P.astype("f4"), side); d, k = T.query(f[has][:, :3], k=6); d = (d - .85 * tufts[k, 3]).min(1); q = f[has][:, :3].astype("f8"); g = np.random.default_rng(11)
        x = d + .16 * noise(g, .30)(q) + .09 * noise(g, .12)(q) + .05 * noise(g, .05)(q); a = .72 * step(.34, -.02, x) * step(-.05, .25, q[:, 2] - floor(q)); m = np.zeros((side, side), "f4"); m[has] = a
        if m.max() < .2: continue
        name = "film_%d_%s.png" % (i, ver); Image.fromarray((127.5 + 127.5 * m).round().astype("u1")).save(os.path.join(out, name)); done[i] = name; print("film on row %d (%s), %.1f %% of its map" % (i, s["piece"], 100 * (m > .05).mean()))
    return done


if __name__ == "__main__":
    a = sys.argv[1:]; opt = {k: a[a.index(k) + 1] for k in ("--row", "--wall") if k in a}; row = opt.get("--row"); WALL_DIR = opt.get("--wall"); a = a[:min([a.index(k) for k in opt] or [len(a)])]; scene, out, ver = a[:3]; lay_sand(scene); os.makedirs(out, exist_ok=True); stones = json.load(open(scene))["stones"]; rows, seats = [], []
    for q in a[3:] or [k for k in PLACE if WALL_DIR or "wall" not in PLACE[k]]:
        V, F, N, C, new, mid, S, r = grow(q, stones); k = len(S); name = "kf_kit_creeper_moss_%s_%s" % (q, ver); print(q, "%.1f m2," % (normal(V, F)[1].sum() / 2), "%d tufts of %.0f to %.0f cm," % (k, 200 * r.min(), 200 * r.max()), len(F), "->", write(out, name, V, F, N, C, new, [min(t, int(len(F) * s)) for t, s in zip(PLACE[q].get("tris", TRIS), (.9, .4, .15, .05, .02))], .55, .40), "middle", mid.tolist(), flush=True)
        rows.append({"file": "assets/world/lagoon_keyframe/style_nemo/%s.glb" % name, "start": START, "solid": False, "to": 0, "at": [np.c_[np.eye(3), mid].ravel().tolist()], "light": [1.0]})
        seats.append(np.c_[S, r])
    if row: json.dump(rows, open(row, "w"))
    if WALL_DIR: np.save(os.path.join(out, "seats_%s.npy" % "_".join(a[3:] or ["all"])), np.concatenate(seats))      # for wall_moss.py: the turf closes round the tufts
    print("films", film(stones, np.concatenate(seats), out, ver) if not WALL_DIR else "none: a wall has its turf")      # each into its stone's row: "film": {"map": ..., "paint": [...], "deep": [...]}
