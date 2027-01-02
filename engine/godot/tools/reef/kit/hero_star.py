#!/usr/bin/env python3
"""hero_star.py 0.4.0 (big corals thread, 27 Dec 2026; Gary: "Why don't you like the ringed coral. Does it not happen naturally"): a star coral, a dome whose skin is one ringed cup beside the other.
The dome's old rings (look/coral_macro.gdshaderinc, UV.y 3 to 4) were cut out of a grid in space: wherever the skin passed between two of its points no ring stood, so they lay scattered like stickers.
Here the cups live on the coral's own skin. It is shared out among them evenly, small ones at the foot and in the valleys, large ones on top; each cup is a fan of triangles over its own cell, and
every vertex knows where in its cup it lies: UV2 = the way from the cup's middle, length 1 at the cell's corners. The shader draws mound, rim, dish and blades from that (UV.y 7 to 8; 9 to 10 = the
cup's frame is laid off x and not off z, for skins that look along z). No cup is cut, none is missing, and they lie on the form like the heads do.
Near level: every cup's rim really stands out. Second level: flat fans. From 4.5 m on: the dome's own far levels.
usage: hero_star.py <shape_way, as b_salmon; b12 = its 12th throw; c = a very large one, 2 m> <out dir> <name> [cup m, .0185; .056 for c] [seats.json: name -> its twelve numbers in scene.json; its edge then creeps over the real stone there]"""
import json, os, sys
import numpy as np, fast_simplification
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
import coral_kit as K, kit_export as X, coral_wear as CW

RIM, RISE = .52, .24      # where in its cell a cup's rim stands, and how high over the skin (share of the cell's half width)

WAYS = {"salmon": ("#7d5a49", "#d08a5a", "#f0c593"), "peach": ("#80503f", "#d97f5c", "#f3b592"), "golden": ("#48302a", "#a96848", "#e4b08c"), "olive": ("#5b5a2f", "#a79a4e", "#d3c684")}

def stone(at, reach=2.0):
    """the rock under a seat in the garden, in the coral's own axes (metres): points close together on it and their lean. at = the coral's twelve numbers in scene.json"""
    import trimesh
    R = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../..")); m = np.array(at, float).reshape(3, 4); s = np.linalg.norm(m[:, 0]); out = []
    for r in json.load(open(R + "/sandboxes/calm_garden/scene.json"))["stones"]:
        if "near" not in r: continue
        a = np.array(r["at"], float).reshape(3, 4); f = trimesh.load(r["near"].replace("res:/", R), force="mesh"); v = np.asarray(f.vertices); v = np.c_[v[:, 0], -v[:, 2], v[:, 1]] @ a[:, :3].T + a[:, 3]; v = (v - m[:, 3]) @ m[:, :3] / s ** 2; T = v[f.faces]; T = T[np.linalg.norm(T.mean(1), axis=1) < reach]
        if len(T): out.append(T)
    T = np.concatenate(out); n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); A = np.linalg.norm(n, axis=1); n /= np.maximum(A, 1e-12)[:, None]; g = np.random.default_rng(3); i = np.repeat(np.arange(len(T)), np.ceil(A * .5 / .00012).astype(int)); u = g.uniform(size=(len(i), 2)); u = np.where(u.sum(1, keepdims=True) > 1, 1 - u, u)
    P = T[i, 0] + u[:, :1] * (T[i, 1] - T[i, 0]) + u[:, 1:] * (T[i, 2] - T[i, 0]); turn = lambda q: np.c_[q[:, 0], q[:, 2], -q[:, 1]]; return turn(P), turn(n[i])

def body(shape, way, rock=None):
    """a broad boulder that grew in a few big soft swells, wide where it meets the rock (close round heads all over made a raspberry of it, and that reads as a cell under a microscope)"""
    o = SHAPES[shape[0]]; g = np.random.default_rng(o["seed"] if len(shape) == 1 else int(shape[1:])); h = .0056 if o.get("big", 1) == 1 else .0046; S = K.Skin([-.40, -.10, -.40], [.40, .46, .40], h); X = S.axes([0, 0, 0], S.D.shape); al = np.s_[:, :, :]
    def swell(c, r, t, k):      # an egg r wide and t tall
        if "arms" in o:      # the same egg, reckoned only where it can be felt (the large grid is slow)
            i0, i1, sl = S.box(np.array(c) - r, np.array(c) + r, .10); Y = [X[a][sl] for a in range(3)]; q = np.sqrt(((Y[0] - c[0]) / r) ** 2 + ((Y[1] - c[1]) / t) ** 2 + ((Y[2] - c[2]) / r) ** 2); S.join(sl, ((q - 1) * min(r, t) * .9).astype(np.float32), k); return
        q = np.sqrt(((X[0] - c[0]) / r) ** 2 + ((X[1] - c[1]) / t) ** 2 + ((X[2] - c[2]) / r) ** 2); S.join(al, ((q - 1) * min(r, t) * .9).astype(np.float32), k)
    swell((0, .06, 0), .245, .225, .01) if 'moon' not in o or 'calm' in o else swell((0, -.01, 0), .285, .265, .01); a0 = g.uniform(0, 6.28); n = int(g.integers(*o["n"]))
    if "arms" in o:      # a very large one: two or three great shoulders of their own, each at another height, so it is a hill and not a ball
        b0 = g.uniform(0, 6.28)
        for i in range(o["arms"]): b = b0 + 6.28 * i / o["arms"] + g.uniform(-.5, .5); r = g.uniform(.125, .185); y = g.uniform(-.01, .15); swell((g.uniform(.12, .17) * np.cos(b), y, g.uniform(.12, .17) * np.sin(b)), r, r * g.uniform(.8, 1.0), .03)
        n0 = n; pts = g.normal(size=(9000, 3)) + [0, .25, 0]; pts /= np.linalg.norm(pts, axis=1, keepdims=True); pts = pts[pts[:, 1] > -.10]; grid = lambda p: S.D[tuple(np.clip(np.round((p - [-.40, -.10, -.40]) / h).astype(int), 0, np.array(S.D.shape) - 1).T)]; q = pts * 0 + [0, .06, 0]; live = np.ones(len(q), bool)
        for _ in range(160): q[live] += pts[live] * .003; live &= grid(q) < 0
        first = []; order = g.permutation(len(q))
        for i in order:      # swells on the hill's own skin, every one with room for its size
            r = o["r"][0] + (o["r"][1] - o["r"][0]) * g.uniform() ** 1.6
            if all(np.linalg.norm(q[i] - c) > .62 * (r + s) for c, s in first): first.append((q[i].copy(), r))
            if len(first) >= n0: break
        for c, r in first: swell(c - K.unit(c - [0, .04, 0]) * r * g.uniform(.50, .82), r, r * g.uniform(.88, 1.08), .022)
        n = 0
    for i in range(n): a = a0 + 2.4 * i + g.uniform(-.4, .4); e = np.arcsin(np.clip((i + .4) / n * .92, 0, 1)); r = o["r"][0] + (o["r"][1] - o["r"][0]) * g.uniform() ** (1.0 if shape[0] == "a" else 2.2); d = .235 - r + g.uniform(*o["out"]) * (1.0 if shape[0] == "a" else r); swell((d * np.cos(e) * np.cos(a), .06 + d * np.sin(e), d * np.cos(e) * np.sin(a)), r, r * g.uniform(.9, 1.1), .014)
    swell((0, -.05, 0), .265, .075, .05); S.D = np.maximum(S.D, -(X[1] + .088)).astype(np.float32)
    if rock:      # its edge creeps out over the real stone as a thin uneven sheet of the same skin, and what is far inside the stone is left away
        b = o["big"]; w = np.flatnonzero((S.D.ravel() < .15) & (S.D.ravel() > -.05)); q = np.stack([x.ravel()[w] for x in X], 1); d, i = cKDTree(rock[0] / b).query(q, distance_upper_bound=.07, workers=-1); ok = np.isfinite(d); w, q, i = w[ok], q[ok], i[ok]; up = ((q - rock[0][i] / b) * rock[1][i]).sum(1)
        out = S.D.ravel()[w] / np.clip(.026 + .024 * CW.noise(q, .11, g) + .010 * CW.noise(q, .035, g), .008, .065); sheet = np.full(S.D.size, 9.0, np.float32); sheet[w] = np.maximum(np.maximum(up - .0125 * np.clip(1.15 - out, 0, 1) ** .5, (out - 1) * .03), -up - .05); sheet = sheet.reshape(S.D.shape)
        S.join(al, sheet.astype(np.float32), .022)
    V, F = S.mesh(); V, F = K.biggest(V, F)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]
    V, W = K.relax(V, F, 8); N = K.normals(V, F); V = V + N * (.007 * CW.noise(V, .11, g, 2))[:, None]; V, W = K.relax(V, F, 3); N = K.normals(V, F); near = K.deep(S, V, .045); sky = K.deep(S, V, .10)
    up = np.clip(V[:, 1] / V[:, 1].max(), 0, 1); v = np.clip(1.5 - (1.6 if o.get("big", 1) == 1 else 2.1) * near + .25 * (N[:, 1]) + (.22 if o.get("big", 1) == 1 else .34) * CW.noise(V, .16, g) - .20 * (1 - up) ** 3, .34 if shape[0] == "a" else .46, 1)[:, None]      # hollows and foot deep, swells light
    if o.get("big", 1) > 1 or "folds" in o:      # a very large one is read from afar by its values: the crowns of its swells pale, creases and foot deep, the whole range used
        s = v[:, 0] - .9 * K.deep(S, V, .07) + .10 * N[:, 1] - .45 * np.clip(.15 - N[:, 1], 0, 1); thin = np.clip((.36 - near) / .12, 0, 1); s = s - (.9 * np.clip(1 - up / .30, 0, 1) if "folds" in o else 0); s = s - .8 * thin; lo, hi = np.percentile(s[(thin == 0) & (up > .2)], [3, 93]); s = np.clip((s - lo) / (hi - lo), 0, 1); v = (.16 + .84 * s)[:, None]
    heart, live, tip = map(K.srgb, WAYS[way]); w = np.clip((v - .62) / .38, 0, 1); v = np.maximum(v - .55 * np.clip((.045 + .03 * CW.noise(V, .10, g)[:, None] - V[:, 1:2]) / .05, 0, 1), .06); C = heart * (1 - np.minimum(v / .55, 1)) + live * np.minimum(v / .55, 1); C = C * (1 - w) + tip * w
    return dict(V=V * o.get("big", 1), F=F, N=N, C=C, v=v[:, 0], big=o.get("big", 1), moon="moon" in o, soft=o.get("calm", 1.0) if "soft" in o else 0)
SHAPES = {"a": dict(seed=6, n=(17, 22), r=(.055, .115), out=(.014, .042)), "b": dict(seed=1, n=(22, 28), r=(.052, .165), out=(.20, .50)),
          "d": dict(seed=4, n=(5, 7), r=(.13, .19), out=(.10, .26), moon=True),
  "e": dict(seed=7, n=(5, 6), r=(.13, .21), out=(.22, .44), moon=True, soft=True),
  # f: b's own calm form, its folds deep and its crowns pale, with low warm stars as true form. Tried and dropped for it: large stars all over a ball and round knobs with stars = a virus or a golf ball (three forms, 2 Jan 2027)
  "f": dict(seed=1, n=(22, 28), r=(.052, .165), out=(.20, .50), moon=True, soft=True, calm=.55, folds=True),      # d: a moon coral, rounder, its stars five centimetres wide and standing up as true form (from 2.5 m, where she passes, a cup of two is a dot)
          "c": dict(seed=1, n=(24, 32), r=(.060, .150), out=(.2, .5), arms=3, big=3.2)}      # b: swells of very uneven size, for a seat close to her way (the garden's lead, 27 Dec: even ones read as a heap of eggs)
LIVING = {"peach": (K.srgb("#a9a07c"), .55), "golden": (K.srgb("#ad9a6c"), .50)}.get      # else green
MOON = {"peach": (K.srgb("#5fae9c"), .80)}.get      # the flesh in a moon coral's large stars: cool against the warm skin, so they are read as stars from afar
GREEN = K.srgb("#8fae78"), .70      # the animal in the cup: soft green flesh in a warm skeleton, as on a great star coral

def finer(V, F):      # every triangle into four
    e = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1); u, i = np.unique(e, axis=0, return_inverse=True); a, b, c = i.reshape(3, -1) + len(V); x, y, z = F.T
    return np.concatenate([V, V[u].mean(1)]), np.concatenate([np.c_[x, a, c], np.c_[a, y, b], np.c_[c, b, z], np.c_[a, b, c]])

def cells(V, F, N, C, gap, seed=5, big=1, uneven=(.30, .16)):
    """the skin shared out: cup middles, large and small, each point of the skin with the cup nearest for its size (its lean counted, so no cup reaches across a valley). Where three cups meet lies a corner -> middles, meetings"""
    g = np.random.default_rng(seed); lum = C.sum(1); lo, hi = np.percentile(lum, [10, 80]); size = gap * np.exp(uneven[0] * CW.noise(V / big, .06, g) + (0 if big == 1 else .12 * CW.noise(V / big, .022, g)) + g.normal(0, uneven[1] if big == 1 else .15, len(V))) * (.80 + .28 * np.clip(V[:, 1] / V[:, 1].max(), 0, 1)) * (.86 + .22 * np.clip((lum - lo) / (hi - lo), 0, 1))
    P, T = finer(*finer(V, F)); tree = cKDTree(V); i = tree.query(P)[1]; n, z = N[i], size[i]; keep = P[:, 1] > V[:, 1].min() + .008 * big; LEAN = .45 * gap; Q = np.c_[P, n * LEAN]
    order = g.permutation(np.flatnonzero(keep)); T6 = cKDTree(Q[order]); dead = np.zeros(len(order), bool); pick = []
    for k in range(len(order)):      # darts: none nearer than its own size allows
        if not dead[k]: pick.append(order[k]); dead[T6.query_ball_point(Q[order[k]], .80 * z[order[k]])] = True
    S, s = Q[pick], z[pick]
    def nearest(): d, j = cKDTree(S).query(Q, k=8, workers=-1); return j[np.arange(len(j)), ((d / gap) ** 2 - .9 * (s[j] / gap / 2) ** 2).argmin(1)]      # (a large cup's border lies farther out)
    for _ in range(5): j = nearest(); w = np.bincount(j, keep, len(S))[:, None]; S = np.where(w > 0, np.stack([np.bincount(j, Q[:, a] * keep, len(S)) for a in range(6)], 1) / np.maximum(w, 1), S)
    e = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])
    for turn in range(6):
        j = nearest()
        for _ in range(8):      # a cup is one piece: a scrap of it beyond a crease goes to the cup it lies in
            same = j[e[:, 0]] == j[e[:, 1]]; q = e[same]; part = connected_components(coo_matrix((np.ones(len(q)), (q[:, 0], q[:, 1])), (len(P),) * 2), False)[1]; many = np.bincount(part); first = np.full(len(S), -1)
            o = np.argsort(many[part]); first[j[o]] = part[o]; stray = part != first[j]
            if not stray.any(): break
            q = np.concatenate([e, e[:, ::-1]]); q = q[stray[q[:, 0]] & ~stray[q[:, 1]]]; j[q[:, 0]] = j[q[:, 1]]
        t = j[T]; t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
        u, c = np.unique(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), axis=0, return_counts=True); bad = np.unique(u[c > 1, 0]); bad = bad[S[bad, 1] > 0]
        if not len(bad) or turn == 5: break      # (never take a cup away after the last sharing out: the corners still count on it)
        S, s = np.delete(S, bad, 0), np.delete(s, bad)      # a cup pinched in two makes room for its neighbours
    return S[:, :3], t

def build(z, gap, flesh, much):
    V, F, N, C = z["V"].astype(float), z["F"], z["N"].astype(float), z["C"].astype(float); S, T = cells(V, F, N, C, gap, big=z["big"]); tree = cKDTree(V)
    def on(P):      # onto the fine skin, its lean and paint averaged over the three nearest
        d, i = tree.query(P, k=3); w = 1 / (d + 1e-5); w /= w.sum(1)[:, None]; n = (N[i] * w[..., None]).sum(1); n /= np.linalg.norm(n, axis=1)[:, None]; near = N[i[:, 0]]; return P - near * ((P - V[i[:, 0]]) * near).sum(1)[:, None], n, (C[i] * w[..., None]).sum(1)
    S, Sn, Sc = on(S); D, Dn, Dc = on(S[T].mean(1)); step = [{} for _ in S]
    for t, (a, b, c) in enumerate(T):      # round each cup: from the triangle left of an edge to the one right of it
        for i, j, k in ((a, b, c), (b, c, a), (c, a, b)): step[i][j] = (t, k)
    calm = np.ones(len(S)) if z["big"] == 1 else np.clip((z["v"][tree.query(S)[1]] - .14) / .40, .15, 1); g = np.random.default_rng(8); own = np.full(len(S), much) if z["big"] == 1 else np.clip(much * (.75 + .45 * CW.noise(S, .35, g) + g.normal(0, .22, len(S))), .08, .75)      # a very large one: cups lie flatter in the creases, and patches of it have paler or duller animals
    soft = .999 if z["big"] == 1 else .74; room = np.ones(len(S)) if z["big"] == 1 else 1.05 + .20 * np.clip((z["v"][tree.query(S)[1]] - .35) / .5, 0, 1)      # a very large one: drawn three quarters as strong, and plain skin between the cups, most on the crowns (dense dark holes make people uneasy)
    out = [[] for _ in range(6)]; fine, flat, m, lost = [], [], 0, 0; wide = []
    for i, s in enumerate(step):
        if len(s) < (4 if z["big"] == 1 else 3): lost += 1; continue
        j = next(iter(s)); ring = []
        while j in s and len(ring) <= len(s): t, k = s[j]; ring.append(t); j = k; 
        ring = ring[:len(s)]
        if len(set(ring)) != len(s):      # its border is no single loop: its corners in order round its middle close it all the same
            lost += 1; ring = list({q[0] for q in s.values()})
            if z["big"] == 1 or len(ring) < 3: continue
            n = Sn[i]; A = np.cross([1.0, 0, 0] if abs(n[2]) > .70 else [0, 0, 1.0], n); d = D[ring] - S[i]; ring = [ring[q] for q in np.argsort(np.arctan2(d @ np.cross(n, A), d @ A))]
        n = Sn[i]; swap = abs(n[2]) > .70; A = K.unit(np.cross([1.0, 0, 0] if swap else [0, 0, 1.0], n)); B = np.cross(n, A); d = D[ring] - S[i]; u = np.c_[d @ A, d @ B]; l = np.linalg.norm(u, axis=1); u /= l[:, None]; R = l.mean(); k = len(ring); e = np.arange(k); f = (e + 1) % k; wide.append(R)
        nn = Sn[i] + .55 * (Dn[ring] - Sn[i]); lift = RISE * R * np.clip(R / (.5 * gap), .5, 1.2) * calm[i] * (1 if z["big"] == 1 else .70); W = room[i]
        P = [S[i][None], S[i] + RIM / W * d + nn * lift, D[ring]]; out[0] += P; out[1] += [Sn[i][None], nn / np.linalg.norm(nn, axis=1)[:, None], Dn[ring]]; out[2] += [((1 - own[i]) * Sc[i] + own[i] * flesh * Sc[i].sum() * (1 if z["big"] == 1 else .86))[None], Sc[i] + .55 * (Dc[ring] - Sc[i]), Dc[ring]]
        out[3] += [np.zeros((1, 2)), RIM * u, W * u]; out[4] += [np.tile([R / W, (9.0 if swap else 7.0) + soft], (2 * k + 1, 1))]; a, b = m + 1, m + 1 + k
        fine += [np.c_[np.full(k, m), a + e, a + f], np.c_[a + e, b + e, b + f], np.c_[a + e, b + f, a + f]]; flat += [np.c_[np.full(k, m), b + e, b + f]]; m += 2 * k + 1
    P, n, c, uv2, uv = [np.concatenate(o) for o in out[:5]]; print("STAR %d cups, %d with a broken border, cell half width mm %s" % (len(wide), lost, (np.percentile(wide, [5, 50, 95]) * 1e3).round(1))); return P, n, c, uv2, uv, np.concatenate(fine), np.concatenate(flat)

BLADES = 2      # spokes between two border points: a blade and the gap beside it
def moons(z, gap, flesh, much, soft=False):
    """the big stars of a moon coral, in the mesh: each a low mound with a round pale lip, a shallow dish of coloured flesh and blades that run over the lip. -> like build(), and for l1 and l2 the same stars with fewer corners"""
    V, F, N, C = z["V"].astype(float), z["F"], z["N"].astype(float), z["C"].astype(float); S, T = cells(V, F, N, C, gap, uneven=(.22, .09)); tree = cKDTree(V); g = np.random.default_rng(8)
    def on(P): d, i = tree.query(P, k=3); w = 1 / (d + 1e-5); w /= w.sum(1)[:, None]; n = (N[i] * w[..., None]).sum(1); n /= np.linalg.norm(n, axis=1)[:, None]; near = N[i[:, 0]]; return P - near * ((P - V[i[:, 0]]) * near).sum(1)[:, None], n, (C[i] * w[..., None]).sum(1)
    S, Sn, Sc = on(S); D, _, _ = on(S[T].mean(1)); step = [{} for _ in S]
    for t, (a, b, c) in enumerate(T):
        for i, j, k in ((a, b, c), (b, c, a), (c, a, b)): step[i][j] = (t, k)
    rings = []
    for i, s in enumerate(step):
        if len(s) < 4: continue
        j = next(iter(s)); ring = []
        while j in s and len(ring) <= len(s): t, k = s[j]; ring.append(t); j = k
        ring = ring[:len(s)]
        if len(set(ring)) == len(s): rings.append((i, ring))
    under = lambda c, top: c * min(1, top / c.max())      # below what the coral skin shows in the sun (.64), its hue kept: cut off at the top, red stops first and a peach lip turns yellow
    tint = g.normal(0, 1, (len(S), 3)); levels = []
    #            way out  height  0 wall .. 1 lip   flesh
    PROFILES = [(3, [(1.0, 0, 0, 0), (.84, .42, .10, 0), (.68, .90, .55, 0), (.57, 1.0, 1.0, 0), (.46, .82, .75, .25), (.30, .42, .20, .85), (.14, .30, .05, 1.0)]), (2, [(1.0, 0, 0, 0), (.72, .80, .45, 0), (.55, 1.0, 1.0, .05), (.32, .44, .20, .85)]), (1, [(1.0, 0, 0, 0), (.60, .95, .90, 0), (.34, .50, .25, .75)])]
    if soft:      # (soft = how strongly they stand out) two blind judges on large stars with green middles over the whole ball: a model of cells. So: low relief, the stars in the skin's own warm colours, strong in patches and nearly gone between them
        PROFILES = [(2, [(1.0, 0, 0, 0), (.66, .40, .25, 0), (.50, 1.0, 1.0, 0), (.33, .55, .15, .7), (.15, .42, 0, 1.0)]), (2, [(1.0, 0, 0, 0), (.52, .95, .95, 0), (.28, .30, .1, .8)]), (1, [(1.0, 0, 0, 0), (.50, .9, .9, 0)])]
        here = CW.noise(S, .11, g) + .35 * g.normal(size=len(S)); here = np.clip(.55 + .50 * (here - here.mean()) / here.std(), .12, 1.0)
    for cut, prof in PROFILES:
        out = [[] for _ in range(5)]; tris = []; m = 0; wide = []
        for i, ring in rings:
            q = D[ring]; e = np.roll(q, -1, 0); P = np.concatenate([(q + (e - q) * t)[:, None] for t in np.arange(cut) / cut], 1).reshape(-1, 3); P, Pn, Pc = on(P); n = Sn[i]; swap = abs(n[2]) > .70; A = K.unit(np.cross([1.0, 0, 0] if swap else [0, 0, 1.0], n)); B = np.cross(n, A)
            d = P - S[i]; u = np.c_[d @ A, d @ B]; l = np.linalg.norm(u, axis=1); R = l.mean(); wide.append(R); u /= l[:, None]; k = len(P); e = np.arange(k); f = (e + 1) % k; rim = .30 * l + .70 * 1.06 * np.percentile(l, 20); high = .46 * R * np.clip(R / (.5 * gap), .6, 1.15); base = under(Sc[i], .56) * (1 + .05 * tint[i, 0]); pale = under(base * .55 + base.max() * np.array([.62, .44, .34]), .62); own = np.clip(much + .10 * tint[i, 1], .3, .95); meat = flesh * .78 * (1.0 + .10 * tint[i, 2])
            if soft: high *= .52 * soft * (.35 + .65 * here[i]); meat = base * np.array([.98, .66, .50]); pale = under(base * .70 + base.max() * np.array([.48, .30, .21]), .62)
            pos, col, uv2 = [], [], []; blade = np.where(e % 2 == 0, 1.0, -1.0) if cut == 3 and k % 2 == 0 else np.zeros(k)
            for w, h, lip, fl in prof:
                b = blade[:, None] * (0 if w > .9 else 1); rr = (w * (rim + (l - rim) * max(0, (w - .55) / .45)) if w < .9 else l)[:, None]; on_ = (S[i] + (u[:, :1] * A + u[:, 1:] * B) * rr) if w < .9 else P
                if w < .9: sink = ((P - S[i]) @ n)[:, None] * w * w; on_ = on_ + n * sink + n * (h * high + .07 * high * b * (w < .8))
                c = base * (.34 + .58 * min(1, h * 1.2)) * (1 - lip) + pale * lip; c = c * (1 - fl * own) + meat * fl * own
                if soft: c = (base * .90 * (1 - lip) + pale * lip) * (1 - fl) + meat * fl; c = base * .94 * (1 - here[i] * (.45 + .55 * soft)) + c * here[i] * (.45 + .55 * soft)
                c = c * 1; c = np.broadcast_to(c, (k, 3)) * (1 + .13 * b * (.25 + fl))
                pos.append(on_); col.append(c if w < .9 else (Pc * .42 if not soft else Pc * min(1, .56 / Sc[i].max()) * (.92 - .14 * here[i]))); uv2.append(u * w)
            pos.append((S[i] + n * high * .36)[None]); col.append((meat * .62 * own + base * .5 * (1 - own) if not soft else base * .94 * (1 - here[i]) + meat * .95 * here[i])[None]); uv2.append(np.zeros((1, 2))); M = len(prof)
            out[0] += pos; out[2] += col; out[3] += uv2; out[4].append(np.tile([R, (9.0 if swap else 7.0) + .50], (M * k + 1, 1)))
            for a in range(M - 1): o, q_ = m + a * k, m + (a + 1) * k; tris += [np.c_[o + e, o + f, q_ + e], np.c_[o + f, q_ + f, q_ + e]]
            o = m + (M - 1) * k; tris.append(np.c_[o + e, o + f, np.full(k, m + M * k)]); m += M * k + 1
        P, c, uv2, uv = [np.concatenate(out[a]) for a in (0, 2, 3, 4)]; F_ = np.concatenate(tris); q, j = np.unique(np.round(P / 2e-5).astype(np.int64), axis=0, return_inverse=True); j = j.ravel(); a = np.cross(P[F_[:, 1]] - P[F_[:, 0]], P[F_[:, 2]] - P[F_[:, 0]]); nn = np.zeros((len(q), 3))
        if (a * on(P[F_].mean(1))[1]).sum() < 0: F_ = F_[:, ::-1]; a = -a
        for b in range(3): np.add.at(nn, j[F_[:, b]], a)
        nn = nn[j]; nn /= np.maximum(np.linalg.norm(nn, axis=1), 1e-12)[:, None]; levels.append((P, nn, np.clip(c, 0, 1), uv2, uv, F_))
    print("MOON %d stars of %d, half width mm %s" % (len(rings), len(S), (np.percentile(wide, [5, 50, 95]) * 1e3).round(1))); return levels

def only(F, *a): k, i = np.unique(F, return_inverse=True); return (i.reshape(-1, 3),) + tuple(x[k] for x in a)

if __name__ == "__main__":
    shape, out, name = sys.argv[1:4]; gap = float(sys.argv[4]) if len(sys.argv) > 4 else .0185; rock = stone(json.load(open(sys.argv[5]))[name]) if len(sys.argv) > 5 else None; z = body(*shape.split("_"), rock); os.makedirs(out, exist_ok=True); V, N, C = z["V"], z["N"], z["C"]; tree = cKDTree(V)
    from hero_export import hulls
    if z["moon"]:
        for sfx, (P, n, c, uv2, uv, F) in zip(("", "_l1", "_l2"), moons(z, gap, soft=z["soft"], *MOON(shape.split("_")[1], GREEN))):
            F = F[P[F][:, :, 1].max(1) > -.075]; f, v, nn, cc, u2, u = only(F, P, n, c, uv2, uv); X.glb(os.path.join(out, name + sfx + ".glb"), name + sfx, v, f, nn, cc, hulls(V, 4) if sfx == "" else None, u, u2); print(name + sfx, len(f), "triangles", len(v), "vertices")
        far = np.stack([np.average(c[F].mean(1), axis=0, weights=np.linalg.norm(np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]), axis=1))]); C = C * far / C.mean(0)
        for sfx, tris in (("_l3", 700), ("_l4", 120)):
            v, f = fast_simplification.simplify(V.astype("f4"), z["F"], target_count=tris, agg=5)[:2]; i = tree.query(v, k=8)[1]; nn = N[i].mean(1); nn /= np.linalg.norm(nn, axis=1)[:, None]; X.glb(os.path.join(out, name + sfx + ".glb"), name + sfx, v, f, nn, C[i].mean(1)); print(name + sfx, len(f), "triangles")
        sys.exit()
    P, n, c, uv2, uv, fine, flat = build(z, gap, *LIVING(shape.split("_")[1], GREEN)); deep = np.full(len(P), 9.0)
    if rock: d, i = cKDTree(rock[0]).query(P); deep = ((P - rock[0][i]) * rock[1][i]).sum(1)
    up = lambda F: F[deep[F].max(1) > -.025] if rock else F[P[F][:, :, 1].max(1) > -.075 * z["big"]];      # what is out of sight in the stone is left away
    for sfx, F in (("", fine), ("_l1", flat)):
        f, v, nn, cc, u2, u = only(up(F), P, n, c, uv2, uv); X.glb(os.path.join(out, name + sfx + ".glb"), name + sfx, v, f, nn, cc, hulls(V, 4) if sfx == "" else None, u, u2); print(name + sfx, len(f), "triangles", len(v), "vertices")
    for sfx, tris in (("_l2", 1600), ("_l3", 420), ("_l4", 90)) if z["big"] == 1 else (("_l2", 7000), ("_l3", 2000), ("_l4", 320)):
        v, f = fast_simplification.simplify(V.astype("f4"), z["F"], target_count=tris, agg=5)[:2]; i = tree.query(v, k=8)[1]; nn = N[i].mean(1); nn /= np.linalg.norm(nn, axis=1)[:, None]; cc = C[i].mean(1); cc = cc * (1 - .40) + cc * cc * .50 * .40      # (its paint with the cups' own shade in it: what coral_macro.gdshaderinc draws far off)
        X.glb(os.path.join(out, name + sfx + ".glb"), name + sfx, v.astype(float), f, nn, cc); print(name + sfx, len(f), "triangles")
