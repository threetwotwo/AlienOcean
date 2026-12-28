"""finish.py 0.1.0 (giant tree thread, 27 Dec 2026): a grown giant (<name>.npz of grandmother.py ...) painted, thinned and written for the game.
usage: finish.py <in.npz> <out folder> [near triangles, 900000] [--look out.npz]      needs meshoptimizer, embreex, trimesh
Paint: every strand has its own lean of the giant's colour; hollows are deep in the coral's own hue (traced), backs and growing ends pale; `new` = how much an end still grows: the night glow lives there (alpha).
Out: <name>.partNN.raw (near, in blocks), <name>_shade.raw, <name>_col.raw: the form tools/blockout/coral_trees_bake.gd reads."""
import sys, os, struct, time, json
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cords
from grow import sand_at, rock_at, over
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import connected_components
srgb = lambda s: ((np.array([int(s[i:i + 2], 16) for i in (1, 3, 5)]) / 255 + .055) / 1.055) ** 2.4
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
PAINT = dict(deep="#54204e", live="#ba5264", tip="#ee8878", lean=["#a83a6c", "#d85a55", "#e08a4e", "#9c3272", "#8450a0", "#e39a50"], old=["#5f3974", "#6a3664", "#4d4386", "#783a5a", "#563369"], young=["#e8702a", "#f29a2a", "#e4602c", "#f4a834"], heart=["#c49ae0", "#9a94e2"])      # the old wood dark (violet, plum, indigo, wine), what climbs it bright (apricot, gold, coral, honey; rose beside the violet was raw meat): light on dark tells its age, one tone for both read as veins in flesh. wine, coral, apricot, raspberry, mauve, ochre: old wood as many strands of one family of colours. (One pink all over read as flesh in the game, 27 Dec)
KIN = {"sisters": [      # two that stand together are painted each in her own colours (z: who_of), so that nobody takes one for the other's copy
    dict(PAINT, old=["#5b51a2", "#4e6096", "#6958aa", "#4b558a"], young=["#e39434", "#e8aa48", "#d98a3a"], live="#b0668e", tip="#f0b98a", lean=["#c98a5a", "#d9a05a", "#8450a0", "#6f5ab0", "#e0a86a"]),      # the elder: indigo and slate wood, gold strands, a crown that pales to apricot (a step lighter than she looks near: twenty metres of water make dark wood plain blue)
    dict(PAINT, old=["#86457e", "#96496f", "#79406d", "#8d5089"], young=["#ee8a3c", "#f29c48", "#e87a3a"], live="#c4566a", tip="#f08c86", lean=["#b83a6a", "#d85a55", "#9c3272", "#c84a6a", "#e07a5a"])]}      # the younger: plum and wine wood, apricot and coral strands, a coral red crown

def links(F, n):
    e = np.vstack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); A = coo_matrix((np.ones(2 * len(e), "f4"), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n)).tocsr(); A.data[:] = 1; return A
def normals(V, F): n = np.zeros((len(V), 3)); q = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); [np.add.at(n, F[:, k], q) for k in range(3)]; return (n / (np.linalg.norm(n, axis=1)[:, None] + 1e-12)).astype("f4")
def whole(V, F, keep=.002):      # only what hangs together: crumbs go
    c = connected_components(links(F, len(V)), directed=False)[1]; n = np.bincount(c[F[:, 0]]); big = n > keep * len(F); print("pieces", (n > 0).sum(), "kept", big.sum(), "largest", n.max(), "crumbs", n[~big].sum()); return F[big[c[F[:, 0]]]]
def closed(F):      # a triangle that hangs on the skin by one edge (thinning leaves one now and then where three strands meet) goes
    for _ in range(3):
        e = np.sort(np.stack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]], 1), 2) @ [1 << 32, 1]; u, i, c = np.unique(e, return_inverse=True, return_counts=True); loose = (c[i.reshape(e.shape)] == 1).sum(1) >= 2
        if not loose.any(): break
        F = F[~loose]
    E = np.vstack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); _, i, c = np.unique(np.sort(E, 1) @ [1 << 32, 1], return_inverse=True, return_counts=True); to = {}; new = []
    for a, b in E[c[i.ravel()] == 1]: to.setdefault(int(a), []).append(int(b))
    for a in list(to):      # and the pinholes of a few edges: each closed by a fan (where two of them share a point, one after the other)
        walk = [a]
        while to.get(walk[-1]):
            b = to[walk[-1]].pop()
            if b in walk: k = walk.index(b); loop = walk[k:]; walk = walk[:k + 1]; new += [[loop[0], loop[j + 1], loop[j]] for j in range(1, len(loop) - 1)] if len(loop) < 40 else []
            else: walk.append(b)
    print("pinholes closed with", len(new), "triangles"); return np.vstack([F, np.array(new, F.dtype)]) if new else F
def tight(V, F, *more): u, f = np.unique(F, return_inverse=True); return (V[u], f.reshape(-1, 3), *[m[u] for m in more])
def thin(V, F, N, n, normal=.35, extra=None, extra_w=.25, lock=None, err=1.):      # meshoptimizer's own library, called with its types spelled out (its Python wrapper hands the error over as an int); lock: 1 = this point stays where it is. -> triangles, how far off (m)
    import ctypes as ct; from meshoptimizer._loader import lib; f = lib.meshopt_simplifyWithAttributes; f.restype = ct.c_size_t; z, p = ct.c_size_t, ct.c_void_p; f.argtypes = [p, p, z, p, z, z, p, z, p, z, p, z, ct.c_float, ct.c_uint, p]
    V, I = np.ascontiguousarray(V, "f4"), np.ascontiguousarray(F, "u4").ravel(); A = np.ascontiguousarray(N if extra is None else np.c_[N, extra], "f4"); W = np.r_[np.full(3, normal), np.full(A.shape[1] - 3, extra_w)].astype("f4"); out = np.zeros_like(I); e = np.zeros(1, "f4"); L = None if lock is None else np.ascontiguousarray(lock, "u1")
    k = f(out.ctypes.data, I.ctypes.data, len(I), V.ctypes.data, len(V), 12, A.ctypes.data, 4 * A.shape[1], W.ctypes.data, A.shape[1], None if L is None else L.ctypes.data, int(n) * 3, err, 0, e.ctypes.data); return out[:k].reshape(-1, 3).astype("i8"), float(e[0]) * np.ptp(V, 0).max()
def meets(z, V, F):      # 1 on the points round the line where the skin goes under the stone or the sand: thinned like the rest, that line became straight cuts and teeth a hand long, which the eye finds before anything else down there
    m = np.zeros(len(V), "u1"); low = np.flatnonzero(V[:, 1] < 1.6); q = over(V[low], tuple(z["stand"])) if "stand" in z else None
    if q is None: return m
    d = np.full(len(V), 9.); d[low] = q[0]; t = d[F]; m[F[(t.min(1) < 0) & (t.max(1) > 0)]] = 1; return m
def hollow(V, N, F, rays=40, far=2.5, seed=1):      # how much of the open water a point does not see within `far` m: 0 open .. 1 buried
    from embreex import rtcore_scene; from embreex.mesh_construction import TriangleMesh
    s = rtcore_scene.EmbreeScene(); TriangleMesh(s, V.astype("f4")[F]); g = np.random.default_rng(seed); out = np.zeros(len(V), "f4"); o = (V + N * .012).astype("f4")
    for k in range(rays): d = g.normal(size=(len(V), 3)); d = N + d / np.linalg.norm(d, axis=1)[:, None] * .98; d /= np.linalg.norm(d, axis=1)[:, None] + 1e-9; l = s.run(o, d.astype("f4"), query="DISTANCE"); out += np.where((l >= 0) & (l < far), 1 - l / far, 0)
    return out / rays

def calm(P, cell, seed):      # calm noise 0..1 in space, about .5
    from scipy.ndimage import map_coordinates
    g = np.random.default_rng(seed).random((48, 48, 48)).astype("f4"); return np.clip(.5 + 1.5 * (map_coordinates(g, (P / cell).T, order=3, mode="grid-wrap") - .5), 0, 1)
def one_strand(F, W, n, rounds=6):      # which strand a point belongs to, without speckle, and each triangle on one strand: points on a border come twice. -> triangles, the points' old numbers, their strands
    A = links(F, n); W = W.copy(); r = np.repeat(np.arange(n), np.diff(A.indptr))
    for _ in range(rounds):
        k = r.astype(np.int64) * (W.max() + 1) + W[A.indices]; u, c = np.unique(k, return_counts=True); who, w = u // (W.max() + 1), u % (W.max() + 1); o = np.lexsort((-c, who)); first = o[np.r_[True, np.diff(who[o]) > 0]]; m = c[first] * 2 > np.diff(A.indptr)[who[first]]; W[who[first][m]] = w[first][m]
    t = W[F]; own = np.where(t[:, 1] == t[:, 2], t[:, 1], t[:, 0]); key = F.astype(np.int64) * (W.max() + 1) + own[:, None]; u, f = np.unique(key, return_inverse=True); return f.reshape(-1, 3), (u // (W.max() + 1)).astype(int), (u % (W.max() + 1)).astype(int)
def inside(V, F, N, near_v, near_n, least=.025, most=.09):      # the coarser form that throws the shadow, drawn in under the skin: where it stood above it, its flat faces lay as dark squares on the wood
    from scipy.spatial import cKDTree
    t = cKDTree(near_v); b = np.array([[1, 0, 0], [0, 1, 0], [0, 0, 1], [1, 1, 0], [0, 1, 1], [1, 0, 1], [1, 1, 1]], float); b /= b.sum(1)[:, None]; need = np.full(len(V), least)
    for w in b: p = (V[F] * w[None, :, None]).sum(1); i = t.query(p, workers=-1)[1]; up = ((p - near_v[i]) * near_n[i]).sum(1) + least; [np.maximum.at(need, F[:, k], up) for k in range(3) if w[k] > 0]
    return V - N * np.clip(need, least, most)[:, None]
def from_border(F, was, V, far=.16):      # 0 where two strands meet, 1 from so many m on: there their lines run out, instead of ending as if cut
    from scipy.spatial import cKDTree
    twice = np.bincount(was)[was] > 1; d = cKDTree(V[was[twice]]).query(V[was], workers=-1, distance_upper_bound=far)[0]; return np.clip(d / far, 0, 1)
def hollow_of(z, V):      # how far inside her wall a point lies (m, < 0 outside), and the way out from the middle there; a giant without a room: nothing is
    if 'room' not in z: return np.full(len(V), -9.), V[:, [0, 2]] * 0
    r = z['room']; m, w = np.stack([np.interp(V[:, 1], r[:, 0], r[:, k]) for k in (1, 2)], 1), np.interp(V[:, 1], r[:, 0], r[:, 3]); q = V[:, [0, 2]] - m; d = np.hypot(*q.T); return w - d, q / (d[:, None] + 1e-6)
def edge_of(z, F, W):      # 1 on the young strands, 0 on the wood, read off the full skin, where one step is 5 cm: thinned first, their colour ran out over a hand's width
    A = links(F, len(W)); A = diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)).astype('f4') @ A; c = (z['tag_of'][W] == 4).astype('f4')
    for _ in range(2): c = A @ c
    return step(.40, .60, c).astype('f4')
def paint(z, V, N, F, W, on, P=PAINT, seed=3):
    """-> colour (linear), how much still grows, how deep it lies, how many polyps stand open"""
    tag, kin = z["tag_of"][W], z["kin_of"]; tips = z["tips"]; d, i = cKDTree(tips[:, :3]).query(V, workers=-1); new = np.where(tag == 2, step(2.0, .7, d / tips[i, 3]), 0) + .30 * step(1.1, .1, d); new = np.clip(new, 0, 1)
    ao = hollow(V, N, F); g = np.random.default_rng(seed); n = len(kin); lean = np.array([srgb(c) for c in P["lean"]]); tone = lambda m, a: g.dirichlet(np.full(len(lean), a), m) @ lean; family = tone(kin.max() + 2, .18); w = .70 * family[kin] + .20 * tone(n, .25) + .10 * srgb(P["live"]); y = V[:, 1]; first = np.array([srgb(c) for c in P['old']]); gone = g.dirichlet(np.full(len(first), .25), n) @ first; pick = g.integers(len(P['young']), size=kin.max() + 2); second, third = (np.array([srgb(c) for c in P['young']])[(pick + k) % len(P['young'])][kin] for k in (0, 1)); light = g.uniform(.80, 1.18, n) * g.uniform(.86, 1.12, kin.max() + 2)[kin]
    A = links(F, len(V)); A = diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)).astype("f4") @ A; aged = (np.isin(tag, (0, 3)) * (.50 + .50 * step(14., 5.0, y)))[:, None]; climb = on.astype('f8'); C = w[W] * (1 - aged) + (.12 * w[W] + .78 * gone[W]) * aged; C = C * light[W][:, None] * np.where(tag == 1, .84, 1.)[:, None]      # (its branches a little darker than their living ends)
    for _ in range(6): C = .4 * C + .6 * (A @ C)
    q = step(.35, .65, calm(V, 1.6, 12))[:, None]; Y = (second[W] * (1 - .5 * q) + third[W] * .5 * q) * light[W][:, None]; on = climb[:, None]      # the climbers' own paint, with an edge as clean as the skin can hold
    sure = (tag == 4)[:, None]
    for _ in range(4): Y = np.where(sure, Y, (A @ (Y * sure)) / np.maximum(A @ sure.astype('f8'), 1e-6)); sure = sure | ((A @ sure.astype('f8')) > 0)
    C = C * (1 - on) + Y * on
    bow = ((A @ V - V) * N).sum(1)
    for _ in range(3): bow = A @ bow
    back = np.clip(-bow / (np.std(bow) + 1e-9), -1.5, 1.5) / 1.5      # + on the backs of the folds, - in their valleys
    m = (np.clip(ao * 1.5 - .12, 0, 1) ** .9 * .88)[:, None]; C = C * (1 - m) + srgb(P["deep"]) * (.55 + .45 * C / (C.mean(1)[:, None] + .02) * .7) * m; C *= (1 + .20 * back)[:, None]; t = (step(.15, 1., new) * .85)[:, None]; own = family[kin[W]]; own = own / own.max(1)[:, None]; C = C * (1 - t) + (srgb(P["tip"]) * (.62 + .38 * own)) * t * (1 - .45 * ao)[:, None]      # (each crown pales toward its own tone)
    a_ = A.tocoo(); same = np.abs(climb[a_.row] - climb[a_.col]) < .34; A2 = coo_matrix((a_.data * same, (a_.row, a_.col)), A.shape).tocsr(); A2 = diags(1 / np.maximum(np.asarray(A2.sum(1)).ravel(), 1e-6)).astype('f4') @ A2; lone = np.asarray(A2.sum(1)).ravel() < .5      # softened on either side of a climber's edge, not across it: across it the edge read as sprayed on
    C = np.where(lone[:, None], C, .5 * C + .5 * (A2 @ C)); C = .5 * C + .5 * (A @ C)      # (once across it all the same: without, the edge showed the triangles' teeth)
    in_, out = hollow_of(z, V); top = z['room'][-1, 0] if 'room' in z else 0.; room = step(.05, .5, in_) * step(top, top - 1.5, y) * step(.05, -.4, (N[:, [0, 2]] * out).sum(1))      # (over the young strands too: a red one on the dark wall was a strap)
    for _ in range(5): room = .4 * room + .6 * (A @ room)
    q = step(.25, .75, calm(V, 2.2, 9))[:, None]; C = C * (1 - .92 * room[:, None]) + (srgb(P['heart'][0]) * (1 - q) + srgb(P['heart'][1]) * q) * ((1 + .22 * back) * (1 - .30 * ao) * (.85 - .40 * step(3., 5.5, y)) * room)[:, None]      # where her heart rotted out a young pale skin has grown over the wound, lilac to periwinkle, one calm tone (peach looked like skin, sea green beside it like smeared paint): dark outside, light within; and the shade in there is the water's alone, not painted in twice
    if 'stand' in z:      # and where a root goes under, the sand lies on it: grains in its folds and on its back, thinner the higher (with a clean edge it lay on the sand like something put down)
        g_ = sand_at(tuple(z['stand']))(V[:, 0], V[:, 2]); up = y - g_; bed = rock_at(tuple(z['stand'])); stone = 0. if bed is None else bed(V[:, 0], V[:, 2])[1]      # (on her rock no sand lies on her)
        dust = step(.19, .07, up + .22 * (calm(V, .55, 21) - .5) + .20 * (calm(V, .13, 22) - .5) - .05 * N[:, 1]) * np.clip(.20 + .90 * N[:, 1] - .3 * back, 0, 1) * np.isin(tag, (0, 3, 4)) * (1 - room) * (1 - stone) * (.5 if bed is not None else 1); C = C * (1 - .85 * dust[:, None]) + srgb(P.get('sand', '#c6c08a')) * .85 * dust[:, None]; bare = 1 - dust; rim = stone * np.isin(tag, (0, 3, 4)) * step(.085, .015, up + .05 * (calm(V, .16, 23) - .5)) * step(.0, .5, N[:, 1] + .6) if bed is not None else 0 * y      # where her skin creeps out over the stone it is young: a paler thin edge, thick with polyps
        C = C * (1 - .42 * rim[:, None]) + (.45 * srgb(P["tip"]) + .55 * np.clip(C * 2.1, 0, 1)) * .42 * rim[:, None]
    else: bare, rim = 1., 0 * y
    for _ in range(4): climb = .4 * climb + .6 * (A @ climb)
    cover = np.clip(.34 + .40 * back + .22 * N[:, 1] + .55 * np.exp(-d / .5) - 1.1 * np.clip(ao - .25, 0, 1), 0, 1); crowd = .62 * calm(V, .75, 5) + .38 * calm(V, .30, 6); cover = np.clip(1.25 * cover, 0, 1) * step(.47, .59, crowd + .16 * (cover - .4))      # crowds with bare wood between them: the same ones are drawn on the skin and stand on it as bodies
    cover = np.maximum(cover, .85 * step(.35, .8, new) * np.clip(1.2 - 2 * ao, 0, 1))      # and all over the living heads
    cover = np.maximum(cover, climb * np.clip(.55 + .35 * back, 0, .9) * np.clip(1.3 - 2 * ao, 0, 1) * step(.36, .5, crowd))      # and along the backs of the climbers
    cover = np.maximum(cover, .9 * step(.5, .9, room) * step(.44, .56, crowd))      # in her room they open too: there they are the light
    cover = np.maximum(cover, .8 * rim * step(.35, .55, crowd))
    for _ in range(2): cover = A @ (cover * bare)
    return np.clip(C, 0, 1), np.maximum(new, .5 * climb), np.maximum(ao, .8 * room), cover      # (her whole room counts as deep: there the shader lets the polyps be the light)
def polyps(z, V, F, N, C, cover, seed=4, each=.0011):
    """where the open polyps stand: crowds where `cover` is high, none in the hollows, never closer than they are wide. -> place, way out, size (m), paint, turn of its own"""
    from numba import njit
    g = np.random.default_rng(seed); T = V[F]; ar = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) / 2; k = g.choice(len(F), int(ar.sum() / each), p=ar / ar.sum()); w = np.sqrt(g.random(len(k))); u = g.random(len(k)); b = np.c_[1 - w, w * (1 - u), w * u]; at = lambda Q: (Q[F[k]] * b[..., None]).sum(1); P = at(V); c = (cover[F[k]] * b).sum(1)
    keep = g.random(len(k)) < c * np.where(P[:, 1] > 9, .12, 1.); P, k, b, c = P[keep], k[keep], b[keep], c[keep]; low = np.flatnonzero(P[:, 1] < 1.6); q = over(P[low], tuple(z["stand"])) if "stand" in z else None
    if q is not None: keep = np.ones(len(P), bool); keep[low] = q[0] > .004; P, k, b, c = P[keep], k[keep], b[keep], c[keep]      # (none on skin that lies under the stone: they stood out through the bare rock)
    R = .0055 + .0205 * g.random(len(P)) ** 1.6 * np.clip(1.5 * c - .15, .1, 1.1) ** 1.3; pairs = cKDTree(P).query_pairs(.044, output_type="ndarray"); d = np.linalg.norm(P[pairs[:, 0]] - P[pairs[:, 1]], axis=1); pairs = pairs[d < .86 * (R[pairs[:, 0]] + R[pairs[:, 1]])]
    @njit
    def drop(n, E):
        gone = np.zeros(n, np.bool_)
        for i in range(len(E)):
            if not gone[E[i, 0]]: gone[E[i, 1]] = True
        return gone
    s = ~drop(len(P), pairs[np.lexsort((pairs[:, 1], pairs[:, 0]))]); P, k, b, R = P[s], k[s], b[s], R[s]; n = at(N); n /= np.linalg.norm(n, axis=1)[:, None]; in_, out = hollow_of(z, P); inside = (in_ > .3) & (P[:, 1] < (z['room'][-1, 0] - 1. if 'room' in z else 0.)) & ((n[:, [0, 2]] * out).sum(1) < 0); return P, n, R, at(C), g.random(len(P)) * .99 + inside      # (its whole part: 1 in the dark of her room)
def raw(f, V, N, C, a, F, uv=None, own=None): open(f, "wb").write(struct.pack("<ii", len(V), F.size) + V.astype("<f4").tobytes() + N.astype("<f4").tobytes() + np.c_[np.sqrt(np.clip(C, 0, 1)), a].astype("<f4").tobytes() + F.astype("<i4")[:, ::-1].tobytes() + (b"" if uv is None else uv.astype("<f4").tobytes()) + (b"" if own is None else own.astype("<f4").tobytes()))
def lighter(z, V, F, N, W, near, say=print):
    """the full skin with about `near` triangles, nearly half of them where she swims, below 4.6 m; where it meets the ground it keeps its line. -> points, triangles, ways out, strands, what is young"""
    mid = V[F].mean(1); near_ = mid[:, 1] < 4.6; edge = np.zeros(len(V), "u1"); q = np.zeros(len(V), "u1"); np.bitwise_or.at(q, F.ravel(), np.repeat(np.where(near_, 1, 2), 3).astype("u1")); edge[q == 3] = 1; on = edge_of(z, F, W); low = F[near_]; foot = 0 * edge
    if "stand" in z and rock_at(tuple(z["stand"])) is not None: low = thin(V, low, N, 1000, normal=.02, lock=edge, err=.004 / np.ptp(V, 0).max())[0]; foot = meets(z, V, low); say("where she meets the ground", int(foot.sum()), "points kept")      # (first everything as light as 4 mm allow, then the line stays as it is)
    parts = [thin(V, f_, N, near * k, extra=on[:, None], extra_w=1.0, lock=edge | foot) for f_, k in ((low, .44), (F[~near_], .56))]; f1 = closed(np.vstack([p[0] for p in parts])); V1, F1, N1, W1, on1 = tight(V, f1, N, W, on); say("near", len(V1), len(F1), "off by", *["%.3f" % p[1] for p in parts], "m, low and high"); return V1, F1, N1, W1, on1
if __name__ == "__main__":
    f, out = sys.argv[1:3]; near = int(sys.argv[3]) if len(sys.argv) > 3 and sys.argv[3].isdigit() else 900000; os.makedirs(out, exist_ok=True); name = os.path.basename(f)[:-4]; t0 = time.time(); z = dict(np.load(f)); say = lambda *a: print(round(time.time() - t0, 1), *a, flush=True)
    V, F, N, W, S = z["V"], z["F"], z["N"], z["W"], z["S"]; F = whole(V, F); V, F, N, W, S = tight(V, F, N, W, S); N = normals(V, F); say("skin", len(V), len(F)); V1, F1, N1, W1, on1 = lighter(z, V, F, N, W, near, say)
    C, new, ao, cover = paint(z, V1, N1, F1, W1, on1, KIN[name][0] if name in KIN else PAINT)
    if name in KIN: A = links(F1, len(V1)); A = diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)).astype("f4") @ A; q = (z["who_of"][W1] == 1).astype("f8"); [q := .4 * q + .6 * (A @ q) for _ in range(4)]; C = C * (1 - q[:, None]) + paint(z, V1, N1, F1, W1, on1, KIN[name][1])[0] * q[:, None]
    say("paint", C.mean(0).round(3), "hollow", ao.mean().round(3))
    knob = z["tag_of"] == 2; F9, was, W9 = one_strand(F1, np.where(knob[W1], int(np.argmax(knob)), W1), len(V1)); own = np.c_[cords.in_strand(z, V1[was], W9), np.random.default_rng(9).integers(0, 60, len(z["tag_of"]))[W9] + .98 * from_border(F9, was, V1)]; say("strands", len(V1), "->", len(was), "points")      # each strand's own lines start elsewhere
    for old in os.listdir(out): os.remove(os.path.join(out, old)) if old.startswith(name + ".part") else None
    cell = 9.; mid = V1[F1].mean(1); k = np.floor((mid - V1.min(0)) / [cell, 99, cell]).astype(int); k = k[:, 0] * 100 + k[:, 2]; sizes = []      # in blocks 9 m wide: what is far off or behind her costs little; their edges stay put when Godot thins them (it locks open borders), so no gap opens
    for j, q in enumerate(sorted(set(k))): v, f_, n_, c_, a_, u_, s_ = tight(V1[was], F9[k == q], N1[was], C[was], new[was], np.c_[cover, ao][was], own); raw(os.path.join(out, "%s.part%02d.raw" % (name, j)), v, n_, c_, a_, f_, u_, s_); sizes.append(len(f_))
    say("blocks", len(sizes), "largest", max(sizes)); q = polyps(z, V1, F1, N1, C, cover); open(os.path.join(out, name + "_polyps.bin"), "wb").write(struct.pack("<i", len(q[0])) + np.c_[q[0], q[1], q[2], np.sqrt(np.clip(q[3], 0, 1)), q[4]].astype("<f4").tobytes()); say("polyps", len(q[0])); f2, e = thin(V1, F1, N1, 120000, .05); V2, F2, N2 = tight(V1, f2, N1); say("shade", len(F2), "off by %.3f m" % e); S2 = inside(V2, F2, N2, V1, N1)
    raw(os.path.join(out, name + "_shade.raw"), S2, N2, np.ones((len(V2), 3)), np.zeros(len(V2)), F2); f3, e = thin(V2, F2, N2, 26000, .05); V3, F3, N3 = tight(V2, f3, N2); say("solid", len(F3), "off by %.3f m" % e); raw(os.path.join(out, name + "_col.raw"), V3, N3, np.ones((len(V3), 3)), np.zeros(len(V3)), F3)
    if "--look" in sys.argv: np.savez(sys.argv[sys.argv.index("--look") + 1], V=V1, F=F1, N=N1, C=C, W=W1, new=new, ao=ao, cover=cover)
