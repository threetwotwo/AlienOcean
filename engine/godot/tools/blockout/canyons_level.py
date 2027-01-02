#!/usr/bin/env python3
"""Writes the Canyons as a finished place (sandboxes/canyons): the grey low way (low_way_level.py) with real layered rock on the walls of its canyon, sand, light and corals.
The aim is the locked picture plans/look/dream_dec22/keyframes/giant_ray.jpg. The walls stand where the open world map has them; ledges, shade and overhangs are ledge_rock.py's.
Usage: canyons_level.py <world.npz> <raw folder> <folder with low.json> [the picture's pack: plans/look/dream_dec22/canyons_pack, its mesh.tar unpacked]      then coral_trees_bake.gd <raw folder> <assets/world/canyons>. Needs numpy, scipy, scikit-image, bpy."""
import base64, json, math, os, struct, sys
from multiprocessing import get_context
import numpy as np
from scipy.ndimage import binary_dilation, distance_transform_edt, gaussian_filter, label, map_coordinates, maximum_filter, zoom
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes
HERE = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ledge_rock as LR, picture_corals as PC, picture_walls as PW
C = .25; MID = (240, -112); CAN = (36, 196, -14, 56)      # the canyon's box, from the middle: x0, x1, y0, y1
WAY = [(60, 26), (76, 26), (86, 22), (102, 15.2), (116, 16), (126, 15.6), (138, 16.4), (147, 13.5), (157, 11.3), (165, 12.5), (174, 14.3), (179, 12), (184, 9.5), (190, 12), (196, 16)]      # her way through it, from the gate's end out to the deep
BLOCK = 24.0      # m: one piece of wall

def paint(P, N, open_):      # reef rock: lilac stone, pale and warm where light lies on it, rose and violet crusts in patches, olive turf on the tops, plum in the shade
    n = lambda lam, s, k=1.0: LR.noise3(P[:, 0], P[:, 1], P[:, 2] * k, lam, s); st = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))[:, None]
    up = N[:, 2]; mix = lambda a, b, t: a * (1 - t) + np.array(b) * t
    c = np.tile([.26, .19, .275], (len(P), 1)) * (1 + .16 * n(.9, 1)[:, None] + .10 * n(3.5, 2, 2)[:, None])
    c = mix(c, (.48, .39, .38), st(.35, .95, up) * .85); c = mix(c, (.40, .14, .22), st(.35, .95, n(2.2, 3) + .35 * n(.6, 4)) * .45); c = mix(c, (.25, .15, .36), st(.55, .95, n(2.7, 5) + .35 * n(.6, 6)) * .45)
    c = mix(c, (.24, .23, .10), st(.25, .8, n(1.9, 7) + .4 * n(.5, 8)) * st(.3, .8, up) * .7); c = mix(c, (.12, .085, .13), st(.62, .20, open_) * .8); return np.clip(c, .01, .9)

def skin_down(v, t, keep):   # fewer triangles where the stone is flat
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True); m = bpy.data.meshes.new("m"); m.vertices.add(len(v)); m.vertices.foreach_set("co", v.ravel().astype("f4")); m.loops.add(t.size); m.loops.foreach_set("vertex_index", t.ravel().astype("i4")); m.polygons.add(len(t)); m.polygons.foreach_set("loop_start", np.arange(len(t)) * 3); m.polygons.foreach_set("loop_total", np.full(len(t), 3)); m.update()
    o = bpy.data.objects.new("m", m); bpy.context.scene.collection.objects.link(o); d = o.modifiers.new("d", "DECIMATE"); d.ratio = keep; d.use_collapse_triangulate = True; e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    V = np.empty(len(e.vertices) * 3, "f4"); e.vertices.foreach_get("co", V); e.calc_loop_triangles(); T = np.empty(len(e.loop_triangles) * 3, "i4"); e.loop_triangles.foreach_get("vertices", T); return V.reshape(-1, 3), T.reshape(-1, 3)

def raw(path, V, N, K, T):   # x east, y north, z up -> Godot's; colour as it is
    g = lambda a: np.c_[a[:, 0], a[:, 2], -a[:, 1]].astype("<f4"); F = T[:, ::-1].astype("<i4"); open(path, "wb").write(struct.pack("<ii", len(V), F.size) + g(V).tobytes() + g(N).tobytes() + (K if K.shape[1] == 4 else np.c_[K, np.ones(len(K))]).astype("<f4").tobytes() + F.tobytes())

KINDS = {"wall": [("fan", (10, 3, 14)), ("wall_plates", (4, 6)), ("fan", (3, 10))], "sun": [("staghorn", (6, 1, 4)), ("table", (4, 7, 6)), ("finger", (7, 5, 4)), ("staghorn", (4, 6)), ("brain", (6, 3)), ("soft_tree", (7, 10)), ("leather", (7, 6, 3)), ("staghorn", (5, 9))], "lip": [("wall_plates", (4, 6)), ("table", (2, 4)), ("leather", (14, 7))], "shade": [("fan", (10, 6)), ("fan", (14, 10)), ("soft_tree", (10, 14, 3)), ("tubes", (4, 6))], "pool": [("soft_tree", (11, 3)), ("leather", (2, 6, 11)), ("soft_tree", (7, 14)), ("wall_plates", (4, 6)), ("leather", (3, 5))]}      # kind, tones it may wear (look/coral_tones.gdshaderinc, from 1)
def plant(v, t, N, op, sky, way, floor, dim, taken, seed=5):      # one kind and colour to a stretch of ledge, thick in its middle and thin at its edge; bushes and tables in the sun, plates on the lips, fans where the wall leans over; the faces between stay bare
    LIB = json.load(open(os.path.join(HERE, "assets", "world", "reef", "lib_garden8", "library.json")))["meshes"]; have = {f.rsplit("_l", 1)[0] for f in os.listdir(os.path.join(HERE, "assets", "world", "reef", "lib_garden8", "meshes"))}; by = {}
    for k, e in LIB.items():
        if k in have and k.endswith("_v0"): by.setdefault((e["kind"], e["tilt"]), []).append((k, e["D"]))
    r = np.random.default_rng(seed); m = v[t].mean(1); ar = np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1); n = N[t].mean(1); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9; o = op[t].mean(1); near = way.query(m)[0]
    ok = np.flatnonzero((np.linalg.norm(m - PW.EYE, axis=1) > 5 if len(taken) > 1 else True) & (near < 17) & (m[:, 2] < -3.2) & (m[:, 2] > floor(m[:, 0], m[:, 1]) + .15)); i = r.choice(ok, 90000, p=ar[ok] / ar[ok].sum()); P, Q, O, lit = m[i], n[i], o[i], .45 + .55 * sky[t[i]].mean(1); pool = (np.hypot(P[:, 0] - 18.1, P[:, 1] + 18.5) < 5.5) & (P[:, 2] < -14); lit[pool] = 1; tree = cKDTree(P); done = np.empty((0, 4)); life = []; free = cKDTree(taken).query(P)[0] > 1.3
    use = np.where((Q[:, 2] > .7) & (O > .40), 0, np.where((Q[:, 2] > .2) & (O > .55), 1, np.where((Q[:, 2] > -.55) & (O > .2), 2, 3)))
    dark = dim(P); dark[pool] = 1e-6; use[(dark > 0) & (use < 3)] = 2; use[pool & (use < 3)] = 4      # under a cave's opening stands its brightest garden, of kinds that can do without sun; under a roof only what lives in shade
    flat = Q[:, 2] > .55; edge = tree.query_ball_point(P, .9); rim = np.array([flat[e].any() and (~flat[e]).any() for e in edge]) | (P[:, 2] < floor(P[:, 0], P[:, 1]) + 1.1)      # where a ledge turns down: that is where most of them stand, and at the wall's foot
    order = r.permutation(len(P)); order = order[np.argsort(~(rim | flat)[order] * r.uniform(0, 1, len(P)) + np.clip(near[i][order] - 9, 0, 20) / 9, kind="stable")]; n_wall = 0
    for c in order:
        if use[c] == 3 or not free[c] or r.random() < dark[c]: continue
        wall = not (rim[c] or flat[c])
        if wall and (n_wall > 900 or r.random() < .65): continue
        n_wall += wall; kd, tones = (lambda L: L[r.integers(len(L))])(KINDS["wall" if wall and use[c] < 2 else ("sun", "lip", "shade", "", "pool")[use[c]]]); tone = int(tones[r.integers(len(tones))]); R = r.uniform(1.5, 2.8) if wall else r.uniform(1.5, 3.6); q = [j for j in tree.query_ball_point(P[c], R) if use[j] == use[c] and free[j] and (wall or rim[j] or flat[j])]; big = r.uniform(1.2, 2.2) * (1.5 if kd == "fan" else 1)
        if len(done) and (np.hypot(*(done[:, :3] - P[c]).T[:2]) + 2 * abs(done[:, 2] - P[c][2]) < done[:, 3] + R * (1.1 if wall else .5)).any(): continue
        done = np.r_[done, [[*P[c], R]]]
        if r.random() < .16: continue      # bare
        mine = []; new = []
        def put(j, kd, tone, size, gap):
            if kd == "tubes": kd, size = ("tubes", min(size, .8)) if Q[j, 2] > .5 else ("fan", size)      # tubes stand up; big ones lying out of a wall look wrong
            z = 0 if Q[j, 2] > .86 else 45 if Q[j, 2] > .38 else 90; L = by.get((kd, z)) or by.get((kd, 45)); L = sorted(L, key=lambda a: abs(math.log(size / a[1])))[:2]; k, D = L[r.integers(len(L))]; size = min(size, (2.3 if kd == "fan" else 1.8) * D); size = min(size, .8) if len(taken) > 1 and P[j, 0] > 103 else size      # among the picture's own corals only small ones fill in
            if any(np.linalg.norm(P[j] - a) < gap * (size + b) for a, b in mine) or way.query(P[j])[0] < 1.6 + .5 * size: return False
            mine.append((P[j], size)); new.append([k, [round(float(a), 2) for a in P[j] - .03 * Q[j]], [round(float(a), 2) for a in Q[j]], round(size / D, 3), tone, round(float(r.uniform(.8, 1.0) * lit[j] * (.7 if kd == "leather" else 1)), 2)]); return True
        if len(q) and dark[c] == 0 and r.random() < (.5 if rim[c] else .2): put(c, *[("fan", 10), ("fan", 3), ("fan", 14), ("table", 4), ("table", 2)][r.integers(5)], r.uniform(2.0, 2.9), .3)      # one that breaks the outline
        for j in r.permutation(q)[:260]: f = np.linalg.norm(P[j] - P[c]) / R; put(j, kd, tone, float(np.clip(big * (1 - .65 * f) * np.exp(r.normal(0, .42)), .3, 3.0)), .17 if wall else .25)      # crowded, large in the middle, small at the edge
        kd2, tones2 = (lambda L: L[r.integers(len(L))])(KINDS[("sun", "lip", "shade", "", "pool")[use[c]]]); tone2 = int(tones2[r.integers(len(tones2))])
        for j in r.permutation(q)[:40]: put(j, kd2, tone2, float(np.clip(r.uniform(.25, .6), .22, 1)), .22)      # and small ones of another kind in the gaps
        if len(new) >= (9 if wall else 5): life += new
        if len(life) > 13700 - len(taken): break
    return life

def low_way(world, line):      # the grey level's own rooms (gate, narrows, First Cave, Chimney, the lone rock, the dark door) as fields, in this level's metres
    import tempfile, low_way_level as LW
    got = []; keep = LW.mesh; LW.mesh = lambda s, o: (got.append((s, np.array(o, float))), keep(s, o))[1]; out = tempfile.mkdtemp(); sys.argv = ["", world, line, out]; LW.grey_rock.WALL = 3.0; LW.main(); return [(s.astype("f4"), o - [*MID, 0]) for s, o in got], out      # its sand runs further under the walls: they are worn back here

def hang(F, big, X, Y, zs, free, seed, n=95):      # stone that dripped from the roof when the sea stood lower: in groups, long in the corners, short over her way, a few grown down to the floor as columns
    r = np.random.default_rng(seed); w = int(2.2 / C); put = 0; homes = r.uniform([X.min(), Y.min()], [X.max(), Y.max()], (26, 2))
    for _ in range(n * 6):
        p = homes[r.integers(26)] + r.normal(0, 1.5, 2); a, b = int((p[0] - X[0, 0]) / C), int((p[1] - Y[0, 0]) / C)
        if put >= n or not (w < a < X.shape[0] - w and w < b < X.shape[1] - w): continue
        k = np.flatnonzero(big[a, b] < 0); k = max(np.split(k, np.flatnonzero(np.diff(k) > 1) + 1), key=len)
        if len(k) < 16 or k[-1] > len(zs) - 8: continue      # open water with a roof over it
        top, foot = zs[k[-1]], zs[k[0]]; f = free[a, b]; L = min(r.uniform(.8, 2.4) if f < 2.6 else abs(r.normal(0, 2.6)) + 1.2, top - foot - 3.6 if f < 3.4 else 99); col = f > 4.2 and r.random() < .13
        if L < .6: continue
        L = top - foot + .5 if col else min(L, .75 * (top - foot)); r0 = r.uniform(.32, .6) + .07 * L; s = (slice(a - w, a + w), slice(b - w, b + w)); d = np.hypot(X[s] - p[0], Y[s] - p[1])[..., None]; t = (zs - (top - L)) / L
        an = np.arctan2(Y[s] - p[1], X[s] - p[0])[..., None]; R = r0 * (np.clip(t, 0, 1.3) ** .75 if not col else .5 + 2.2 * np.abs(t - .45) ** 2.2) * (1 + .13 * np.sin(5 * an + p[1] + .5 * zs) + .07 * np.sin(9 * an - zs)) + .03 * np.sin(zs * 3.1 + p[0]); body = np.where((t > 0) & (zs < top + 1.2), R - d, -9); F[s] = np.where(body > -1, LR.either(F[s], body, .35), F[s]); put += 1
    return put

def dress(S, o, room, way, hall=False):       # the same rock in beds: a room gets wider, and narrower only away from her way; a free rock may grow ledges
    big = zoom(S, 2, order=1); k = [(n - 1) * .5 / (m - 1) for n, m in zip(S.shape, big.shape)]; ax = [o[i] + np.arange(big.shape[i]) * k[i] for i in range(3)]; X, Y = np.meshgrid(ax[0], ax[1], indexing="ij"); big = gaussian_filter(big, 1.0)
    if room: big = gaussian_filter(((distance_transform_edt(big > 0) - distance_transform_edt(big <= 0)) * C).astype("f4"), .8)      # true metres to the wall
    F = LR.layered(lambda i: big[..., i], X, Y, ax[2], LR.bedding(-28, 1, 5), 11, *((.9, .75, .8) if hall else (.45, .5, .45) if room else (.6, .7, .5)), block=3.4, lost=.18 if hall else .06); X3, Y3, Z3 = np.meshgrid(*ax, indexing="ij"); F = F + .05 * LR.noise3(X3, Y3, Z3 * 1.8, 1.6, 3) + .03 * LR.noise3(X3, Y3, Z3 * 2.2, .6, 4)
    if room:
        free = cKDTree(way).query(np.c_[X.ravel(), Y.ravel()])[0].reshape(X.shape); low_ = np.broadcast_to(ax[2] < -18.1, big.shape)      # on the hall's floor lies sand, no slabs
        F = np.minimum(np.maximum(F, big - (.75 if hall else .55) * maximum_filter(big, 9)), big + np.where(low_ & hall, -.1, np.clip((free - 3.0) * .7, .15, 1.8 if hall else .5)[..., None]))      # a thin roof keeps its heart
        if hall: print("hanging stones", hang(F, big, X, Y, ax[2], free, 21))
    F[[0, -1]] = -1; F[:, [0, -1]] = -1; F[:, :, [0, -1]] = -1; lab, _ = label(F > 0); size = np.bincount(lab.ravel()); size[0] = 0; return np.where((size * C ** 3 > 6)[lab] | (F <= 0), F, -.2), o, np.array(k)

def at_once(f, jobs):      # f over the jobs in forked copies of this program, one a job
    global _f, _jobs; _f, _jobs = f, jobs
    with get_context("fork").Pool(min(4, len(jobs))) as p: return p.map(_one, range(len(jobs)), 1)
def _one(i): return _f(_jobs[i])

def main():
    world, RAW, src = sys.argv[1:4]; pack = sys.argv[4] if len(sys.argv) > 4 else None; rooms, LOW_G = low_way(world, os.path.join(src, "low.json")); Zin = np.load(world)["Zin"].astype(float); os.makedirs(RAW, exist_ok=True); LOW = os.path.join(HERE, "sandboxes", "grey_low_way"); p = json.load(open(os.path.join(LOW, "profile.json"))); g = p["ground"]
    old = np.frombuffer(base64.b64decode(open(os.path.join(LOW_G, "ground.b64")).read()), "<i2").reshape(g["ny"], g["nx"]) / 100.0; x0, y0 = g["x0"], g["y0"]; nx = 201 - x0
    G = Zin[y0 + MID[1] + 460:y0 + MID[1] + 460 + g["ny"], x0 + MID[0] + 640:x0 + MID[0] + 640 + nx].copy(); G[:, :g["nx"]] = old      # the grey level's ground, and the map's past its east end
    # ---- the walls
    a, b, c, d = CAN; pad = 8; sub = G[c - pad - y0:d + pad - y0, a - pad - x0:min(b + pad - x0, nx)]; xs, ys, zs = np.arange(a, b, C), np.arange(c, d, C), np.arange(-27, -.2, C); X, Y = np.meshgrid(xs, ys, indexing="ij")
    f, lv = LR.wall_field(sub, a - pad, c - pad, X, Y, zs)
    def D(k): t = np.clip((zs[k] - lv[0]) / (lv[1] - lv[0]), 0, len(lv) - 1.001); i = int(t); return f[i] * (1 - t + i) + f[i + 1] * (t - i)
    F = LR.layered(D, X, Y, zs, [q for q in LR.bedding(-28, 1, 5, (.8, 1.7), (.42, .6)) if q[0] < -7] + [(-6.2, -3.6, 1), (-3.9, 1, 1)], 7, 1.15, 1.25, block=3.6); line = np.array([q[:2] for q in p["line"][:13]] , float); W = [np.array(WAY, float), line[np.argsort(-line[:, 0])]]
    q = np.vstack([np.linspace(u, v, 40) for w in W for u, v in zip(w[:-1], w[1:])]); wide = np.r_[np.full(40 * (len(W[0]) - 1), 3.6), np.full(40 * (len(W[1]) - 1), 2.7)]; dw, j = cKDTree(q).query(np.c_[X.ravel(), Y.ravel()]); dw, wide = dw.reshape(X.shape), wide[j].reshape(X.shape)
    top = map_coordinates(gaussian_filter(sub, 1), [Y - c + pad, X - a + pad], order=1, mode="nearest")
    for k, z in enumerate(zs): F[..., k] = LR.both(F[..., k], dw - wide - .16 * (z + 20), .6)
    print('fallen slabs', LR.fallen(F, X, Y, zs, lambda x, y: float(map_coordinates(sub, [[y - c + pad], [x - a + pad]], order=1)[0]), dw - wide, 22, 3))
    for i in range(0, len(xs), 40):
        s = slice(i, i + 40); sh = F[s].shape; X3, Y3, Z3 = np.broadcast_to(X[s][..., None], sh), np.broadcast_to(Y[s][..., None], sh), np.broadcast_to(zs, sh)
        F[s] = np.minimum(F[s] + .06 * LR.noise3(X3, Y3, Z3 * 1.8, 1.6, 3) + .03 * LR.noise3(X3, Y3, Z3 * 2.2, .6, 4), np.maximum(top[s], -3)[..., None] + 1.0 - Z3)
    # ---- where the locked picture was taken stand the picture's own walls (Gary 24 Dec: "putting assets from blender frames"); these here close the canyon behind them
    pic = at_once(lambda _: PW.together(xs, ys, zs), [0])[0];      # (numba only in the copies: once its threads run here, a forked copy would hang)
    mid = np.interp(xs, [q_[0] for q_ in WAY], [q_[1] for q_ in WAY]); lim = PW.behind(pic, xs, ys, zs, mid)
    for i in range(0, len(xs), 40): F[i:i + 40] = LR.both(F[i:i + 40], lim[i:i + 40], .8)
    F[..., -1] = -1; lab, _ = label(F > 0); size = np.bincount(lab.ravel()); size[0] = 0; F = np.where((size * C ** 3 > 40)[lab] | (F <= 0), F, -.2); o = np.array([a, c, zs[0]])
    # ---- its sand runs on under the walls, and behind them the ground stays inside the rock
    core, at_ = distance_transform_edt(sub > -17.5, return_indices=True); low = gaussian_filter(sub[at_[0], at_[1]], 2); ln_ = np.vstack([np.linspace(a_, b_, 9) for a_, b_ in zip(line[:-1], line[1:])]); path, pi_ = [q_.reshape(sub.shape) for q_ in cKDTree(ln_).query(np.c_[[m.ravel() for m in np.meshgrid(np.arange(sub.shape[1]) + a - pad, np.arange(sub.shape[0]) + c - pad)]].T)]
    new = np.where(core <= 0, gaussian_filter(np.minimum(sub, low), 1.5), np.where(core < 6.5, low + .12 * core, np.minimum(sub - 2.2, -3))); kz = np.clip(((new - zs[0]) / C).astype(int) + 4, 0, len(zs) - 1); gx, gy = np.meshgrid(np.arange(sub.shape[1]) + a - pad, np.arange(sub.shape[0]) + c - pad); ix, iy = np.clip((gx - a) / C, 0, len(xs) - 1).astype(int), np.clip((gy - c) / C, 0, len(ys) - 1).astype(int)
    bare = binary_dilation(F[ix, iy, kz] <= 0, iterations=2); new = np.where((core > 0) & bare, np.minimum(new, low + .4), new)      # no ground shows where no rock covers it
    hl = map_coordinates(gaussian_filter(sub, 1), [ln_[pi_, 1] - c + pad, ln_[pi_, 0] - a + pad], order=1, mode="nearest"); new = np.where((path < 9) & (sub > -17.5) | (path < 7), np.maximum(np.minimum(new, low + .4), hl - .62 * np.maximum(path - 2.4, 0)), new)      # the sand that runs out of the crack lies as sand lies, 32 degrees at most;
    inner = np.zeros(sub.shape, bool); inner[pad:-pad, pad:sub.shape[1]] = True; G[c - pad - y0:d + pad - y0, a - pad - x0:a - pad - x0 + sub.shape[1]] = np.where(inner, new, sub)
    gx, gy = np.meshgrid(np.arange(nx) + x0, np.arange(g["ny"]) + y0); u, v_ = -(gx - 18) * .96 + (gy + 19) * .29, (gx - 18) * .29 + (gy + 19) * .96; G = np.where((u / 11.5) ** 2 + (v_ / 13) ** 2 < 1, np.minimum(G, -19.7), G)      # the First Cave's sand lies flat to its walls
    px, py = PW.ORIGIN[1] - gy, gx - PW.ORIGIN[0]; wy = np.interp(gx, [q_[0] for q_ in WAY], [q_[1] for q_ in WAY]); w_ = np.clip((13 - np.abs(gy - wy)) / 3, 0, 1) * np.clip((py + 15) / 5, 0, 1) * np.clip((76 - py) / 6, 0, 1); G = G * (1 - w_) + (PW.ORIGIN[2] + at_once(lambda _: PW.sand(px.astype(float), py.astype(float)), [0])[0]) * w_      # and its sand
    ground = lambda x, y: map_coordinates(G, [np.asarray(y) - y0, np.asarray(x) - x0], order=1, mode="nearest")
    # ---- every body walked over, the hidden parts dropped, painted, cut in pieces
    room_way = np.vstack([np.linspace(a_[:2], b_[:2], 9) for a_, b_ in zip(p["line"][:-1], p["line"][1:])] + [np.linspace(p["cave_at"][:2], p["seat"][:2], 12), np.array(p["chimney"][:2])[None]])
    bodies = [("wall", F, o, np.full(3, C))] + at_once(lambda q: ("room%d" % q[0], *dress(*q[1], q[0] in (1, 2, 4, 5), room_way, q[0] == 2)), list(enumerate(rooms))) + at_once(lambda n_: ("pic" + n_, *PW.grown(n_)), list(PW.WALLS)); parts = []; allv = [[], [], [], [], []]; k0 = 0
    for f in os.listdir(RAW): os.remove(os.path.join(RAW, f))
    go, gc = np.array([x0, y0, -28.0]), .5; box = np.zeros((int(nx / gc), int(g["ny"] / gc), 56), bool)      # everything solid, half a metre a cell: what stands between a stone and the sky
    for _, F, o, cell in bodies:
        lo = np.maximum(np.ceil((o - go) / gc).astype(int), 0); hi = np.minimum(np.floor((o + cell * (np.array(F.shape) - 1) - go) / gc).astype(int) + 1, box.shape); j_ = [np.round((go[k] + np.arange(lo[k], hi[k]) * gc - o[k]) / cell[k]).astype(int) for k in range(3)]; box[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]] |= F[np.ix_(*j_)] > 0
    gz = ground(*np.meshgrid(x0 + np.arange(box.shape[0]) * gc, y0 + np.arange(box.shape[1]) * gc, indexing="ij")); box |= (go[2] + np.arange(56) * gc)[None, None] < gz[..., None] - .3
    def skin(b):
        name, F, o, cell = b; names = []
        v, t, _, _ = marching_cubes(F, 0.0, spacing=tuple(cell)); v = v + o; t = t[:, ::-1]; m = v[t].mean(1); t = t[m[:, 2] > ground(m[:, 0], m[:, 1]) - .5]; use = np.unique(t); inv = np.zeros(len(v), int); inv[use] = np.arange(len(use)); v, t = v[use], inv[t]; n0 = len(t)
        pw = name[3:] if name[:3] == "pic" else None; full = (cKDTree(v), PW.paint(pw, v, t)) if pw else None; v, t = skin_down(v, t, PW.WALLS[pw][7] if pw else .5); I = ((v - o) / cell).T; smooth = gaussian_filter(F, .5 if pw else .7); N = -np.c_[[map_coordinates(np.gradient(smooth, cell[k], axis=k), I, order=1, mode="nearest") for k in range(3)]].T; N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
        f_ = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); t = t if (f_ * N[t].mean(1)).sum() > 0 else t[:, ::-1]
        op = map_coordinates(LR.shade_of(F, cell[0]), I, order=1, mode="nearest"); some = np.random.default_rng(1).choice(len(v), min(len(v), 45000), replace=False); sky = LR.sky_seen(v[some], N[some], box, go, gc); dd, ii = cKDTree(v[some]).query(v, k=4); wd = 1 / (dd + .1) ** 2; sky = (sky[ii] * wd).sum(1) / wd.sum(1); sandy = (lambda q: q * q * (3 - 2 * q))(np.clip(1 - (v[:, 2] - ground(v[:, 0], v[:, 1]) + .22 * LR.noise3(*v.T, 1.4, 21)) / .7, 0, 1))[:, None] * .8; K = np.c_[(full[1][full[0].query(v, k=4)[1]].mean(1) if pw else paint(v, N, op)) * (1 - sandy) + np.array([.55, .49, .41]) * sandy, sky]      # sand dust lies on the foot of the rock
        m = v[t].mean(1); key = np.floor(m[:, 0] / BLOCK).astype(int) * 100 + np.floor(m[:, 1] / BLOCK).astype(int)
        for i, k in enumerate(np.unique(key)):
            q_ = t[key == k]; use, r = np.unique(q_, return_inverse=True); nm = "%s_%02d" % (name, i); raw(os.path.join(RAW, nm + ".raw"), v[use], N[use], K[use], r.reshape(-1, 3)); names.append(nm)
            vc, tc = skin_down(v[use], r.reshape(-1, 3), .25 if not pw else .1); raw(os.path.join(RAW, nm + "_col.raw"), vc, np.zeros_like(vc), np.zeros_like(vc), tc)
            nc = N[use][cKDTree(v[use]).query(vc)[1]]; raw(os.path.join(RAW, nm + "_shade.raw"), vc - nc * .22, nc, np.zeros_like(vc), tc)      # its shadow comes from a slimmer copy, so no stone shades its own face in spots
        return name, names, n0, v, t, N, op, sky
    for name, names, n0, v, t, N, op, sky in at_once(skin, bodies):
        parts += names
        for l_, a_ in zip(allv, (v, t + k0, N, op, sky)): l_.append(a_)
        k0 += len(v); print(name, n0, "->", len(t), "triangles")
    v, t, N, op, sky = [np.concatenate(l_) for l_ in allv]
    np.savez(os.path.join(RAW, "walls.npz"), v=v, t=t, n=N, open=op, sky=sky)
    ln = np.array(p["line"], float); ln = np.vstack([np.linspace(a_, b_, 9) for a_, b_ in zip(ln[:-1], ln[1:])]); wz = np.vstack([np.c_[q, ground(q[:, 0], q[:, 1]) + 2.5], np.c_[ln[:, :2], ground(ln[:, 0], ln[:, 1]) + 2.2]])
    dim = lambda P: np.maximum(np.clip(1.25 - np.hypot((P[:, 0] - 18) / 15, (P[:, 1] + 19) / 11), 0, .25) * np.clip(1.6 + (P[:, 2] + 19) / 16, 1, 2.2), .5 * (np.hypot(P[:, 0] + 73, P[:, 1] - 3.6) < 9))
    near_ = cKDTree(v); seen_ = lambda P: .45 + .55 * sky[near_.query(P, k=5)[1]].mean(1)
    pic_life = PC.feet(PC.rows(pack, PW.to_level, seen_), v, N, seen_) if pack else []
    if pack: PC.kit(pack, RAW, skin_down, at_once)      # every coral where the picture has it, and between and behind them the level's own
    life = pic_life + plant(v, t, N, op, sky, cKDTree(np.vstack([wz, wz + [0, 0, 2.5]])), ground, dim, np.array([q_[1] for q_ in pic_life] or [[0, 0, 99]], float)); r = np.random.default_rng(9)
    for s_ in p["shapes"]:      # the bushes the small fish live in: real ones where the grey ones stood
        if s_[0] != "coral": continue
        x, y = s_[2][:2]; R = s_[1]["r"]
        for n_, (d_, k_) in enumerate([(0, 1.0)] + [(R * r.uniform(.6, .95), r.uniform(.5, .8)) for _ in range(5)]): h_ = r.uniform(0, 6.28); a_, b_ = x + d_ * math.cos(h_), y + d_ * math.sin(h_); life.append(["staghorn_t0_c1_v%d" % (n_ % 2), [round(float(a_), 2), round(float(b_), 2), round(float(ground([a_], [b_])[0]) - .03, 2)], [0, 0, 1], round(1.5 * R * k_, 3), 6 if s_[1]["seed"] % 2 else 4, .9])
    out = os.path.join(HERE, "sandboxes", "canyons"); os.makedirs(out, exist_ok=True); open(os.path.join(out, "ground.b64"), "w").write(base64.b64encode(np.round(G * 100).astype("<i2").tobytes()).decode())
    json.dump({"schema": "sandbox-profile/1", "level": "kit-level/1", "id": "canyons", "swimmer": "girl", "companion": "atlas", "bodies": {"chromis": {"body": "damsel", "species": "sergeant_damselfish", "label": "Sergeant damselfish", "fish": {"long": 0.14, "turn": 0.9}}, "damselfish": {"body": "damsel", "species": "sergeant_damselfish", "label": "Sergeant damselfish", "fish": {"long": 0.14, "turn": 0.9}}}, "hour": 14.6, "base": "res://sandboxes/grey_low_way/profile.json", "light": "canyons", "light_grid": "res://assets/world/canyons/light.res", "note": "The Canyons as a real place: layered rock, sand, light and corals. Written by tools/blockout/canyons_level.py; edit that, not this.",
               "visitors": [{**q_, "route": [[144, 14, -14], [136, 19, -12]] + q_["route"][1:]} for q_ in p["visitors"]],      # the ray comes in slantwise, so she sees its wings; head on it was a dark bar
               "skins": {"ground": "sand"}, "doors": [{"at": [146.0, 17.5, -15.0], "r": 6.0, "to": "res://sandboxes/calm_garden/calm_garden.tscn", "arrive": {"at": [106, 60, -13.8], "yaw": 236}}], "shapes": [s_ for s_ in p["shapes"] if s_[0] not in ("rock", "coral")], "cave": {**p["cave"], "deep": .3, "dark": .08, "pools": [{**p["cave"]["pools"][0], "k": .17}] + p["cave"]["pools"][1:]}, "ground": {"file": "../canyons/ground.b64", "nx": nx, "ny": g["ny"], "x0": x0, "y0": y0, "cell": 1.0}, "ledges": {"dir": "res://assets/world/canyons", "hue": 1.3, "parts": parts}, "forest": {"dir": "res://assets/world/canyons", "trees": [], "life": life, "fine": 1.3, "own_glow": 0.5, "skin": 1.0, "shade_m": 9}}, open(os.path.join(out, "profile.json"), "w"), separators=(",", ":"))
    print(len(t), "triangles in", len(parts), "pieces;", len(life), "corals")

if __name__ == "__main__": main()
