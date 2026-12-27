"""finish.py 0.1.0 (giant tree thread, 27 Dec 2026): a grown giant (<name>.npz of grandmother.py ...) painted, thinned and written for the game.
usage: finish.py <in.npz> <out folder> [near triangles, 900000] [--look out.npz]      needs meshoptimizer, embreex, trimesh
Paint: every strand has its own lean of the giant's colour; hollows are deep in the coral's own hue (traced), backs and growing ends pale; `new` = how much an end still grows: the night glow lives there (alpha).
Out: <name>.partNN.raw (near, in blocks), <name>_shade.raw, <name>_col.raw: the form tools/blockout/coral_trees_bake.gd reads."""
import sys, os, struct, time, json
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cords
from grow import sand_at, rock_at
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import connected_components
srgb = lambda s: ((np.array([int(s[i:i + 2], 16) for i in (1, 3, 5)]) / 255 + .055) / 1.055) ** 2.4
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
PAINT = dict(deep="#54204e", live="#ba5264", tip="#ee8878", lean=["#a83a6c", "#d85a55", "#e08a4e", "#9c3272", "#8450a0", "#e39a50"], old=["#5f3974", "#6a3664", "#4d4386", "#783a5a", "#563369"], young=["#e8702a", "#f29a2a", "#e4602c", "#f4a834"], heart=["#c49ae0", "#9a94e2"])      # the old wood dark (violet, plum, indigo, wine), what climbs it bright (apricot, gold, coral, honey; rose beside the violet was raw meat): light on dark tells its age, one tone for both read as veins in flesh. wine, coral, apricot, raspberry, mauve, ochre: old wood as many strands of one family of colours. (One pink all over read as flesh in the game, 27 Dec)
ROCKS = {k: f for k in ("sisters",) for f in [os.path.join(os.path.dirname(os.path.abspath(__file__)), k + "_rocks.npz")] if os.path.exists(f)}      # half-buried rocks a giant's roots lie on: there no sand gathers on them
KIN = {"sisters": [      # two that stand together are painted each in her own colours (z: who_of), so that nobody takes one for the other's copy
    dict(PAINT, sandy=.6, sand="#b0a273", old=["#5b51a2", "#4e6096", "#6958aa", "#4b558a"], young=["#e39434", "#e8aa48", "#d98a3a"], net_old="#8a5a3c", net_tip="#f7dc98", live="#b0668e", tip="#f0b98a", lean=["#c98a5a", "#d9a05a", "#8450a0", "#6f5ab0", "#e0a86a"]),      # the elder: indigo and slate wood, gold strands, a crown that pales to apricot (a step lighter than she looks near: twenty metres of water make dark wood plain blue)
    dict(PAINT, sandy=.6, sand="#b0a273", old=["#6c4070", "#79455f", "#60395c", "#724a78"], young=["#ee8a3c", "#f29c48", "#e87a3a"], net_old="#8a4438", net_tip="#fbc49a", live="#c4566a", tip="#f08c86", lean=["#b83a6a", "#d85a55", "#9c3272", "#c84a6a", "#e07a5a"])]}      # the younger: plum and wine wood, apricot and coral strands, a coral red crown

def links(F, n):
    e = np.vstack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); A = coo_matrix((np.ones(2 * len(e), "f4"), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n)).tocsr(); A.data[:] = 1; return A
def normals(V, F): n = np.zeros((len(V), 3)); q = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); [np.add.at(n, F[:, k], q) for k in range(3)]; return (n / (np.linalg.norm(n, axis=1)[:, None] + 1e-12)).astype("f4")
def whole(V, F, keep=.002, stay=None):      # only what hangs together: crumbs go, but for what is meant to lie alone (stay)
    c = connected_components(links(F, len(V)), directed=False)[1]; n = np.bincount(c[F[:, 0]], minlength=c.max() + 1); big = n > keep * len(F)
    if stay is not None and stay.any(): big |= (np.bincount(c[stay], minlength=len(big)) > 0) & (n > .0004 * len(F))
    print("pieces", (n > 0).sum(), "kept", big.sum(), "largest", n.max(), "crumbs", n[~big].sum()); return F[big[c[F[:, 0]]]]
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
def hollow(V, N, F, rays=40, far=2.5, seed=1, more=None, sharp=False):      # how much of the open water a point does not see within `far` m: 0 open .. 1 buried
    from embreex import rtcore_scene; from embreex.mesh_construction import TriangleMesh
    s = rtcore_scene.EmbreeScene(); TriangleMesh(s, V.astype("f4")[F] if more is None else more); g = np.random.default_rng(seed); out = np.zeros(len(V), "f4"); o = (V + N * .012).astype("f4")
    for k in range(rays): d = g.normal(size=(len(V), 3)); d = N + d / np.linalg.norm(d, axis=1)[:, None] * .98; d /= np.linalg.norm(d, axis=1)[:, None] + 1e-9; l = s.run(o, d.astype("f4"), query="DISTANCE"); out += np.where((l >= 0) & (l < far), 1. if sharp else 1 - l / far, 0)
    return out / rays

def dusk(z, V, F, N, more=None, rays=192, out_m=.9, seed=3):
    """how dark it is inside her small homes, 0 .. 1. A hole swallows the light: a place in it gets only what falls through its mouth (r 0.17 m: a third at 25 cm, a twentieth at the back). `hollow` measures over 2.5 m, the light of the level over 0.5 m: neither knows a hole of 30 cm, and what is deep the skin lights up (her great room), so its back wall stood there like a lit disc"""
    dark = np.zeros(len(V))
    for k in z:
        if not k.startswith("home_"): continue
        m, w, r, deep = z[k][:3], z[k][3:6], z[k][6], z[k][7]; t = np.clip(-(V - m) @ w, 0, deep); near = step(3.0, 2.2, np.linalg.norm(V - m + t[:, None] * w, axis=1) / r); q = np.where(near > 0)[0]
        open_ = 1 - hollow(V[q], N[q], None, rays, out_m, seed, more=V[F].astype("f4") if more is None else more, sharp=True); lit = np.clip(open_ / .62, 0, 1) ** 2; dark[q] = np.maximum(dark[q], near[q] * (1 - lit))
    if dark.any():
        A = links(F, len(V)); A = diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)).astype("f4") @ A
        for _ in range(2): dark = .5 * dark + .5 * (A @ dark)
    return dark

def ends_of(z, V, F, N, W, bare):      # where bare wood broke across its grain, 0 .. 1: it shows the ends of its fibres there, not their length
    out = np.zeros(len(V))
    if "sat" not in z or not (bare > .3).any(): return out
    for c in np.unique(W[bare > .3]): q = np.where((W == c) & (bare > .02))[0]; a, b = z["sat"][c], z["sat"][c + 1]; t = z["sT"][a:b][cKDTree(z["sP"][a:b]).query(V[q])[1]]; out[q] = 1 - step(.45, .90, np.sqrt(np.clip(1 - (t * N[q]).sum(1) ** 2, 0, 1)))
    A = links(F, len(V)); A = diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)).astype("f4") @ A
    for _ in range(3): out = .4 * out + .6 * (A @ out)
    return out * step(.02, .30, bare)

def calm(P, cell, seed):      # calm noise 0..1 in space, about .5
    from scipy.ndimage import map_coordinates
    g = np.random.default_rng(seed).random((48, 48, 48)).astype("f4"); return np.clip(.5 + 1.5 * (map_coordinates(g, (P / cell).T, order=3, mode="grid-wrap") - .5), 0, 1)
def one_strand(F, W, n, rounds=6):      # which strand a point belongs to, without speckle, and each triangle on one strand: points on a border come twice. -> triangles, the points' numbers in grown(...), their strands
    A = links(F, n); W = W.copy(); r = np.repeat(np.arange(n), np.diff(A.indptr))
    for _ in range(rounds):
        k = r.astype(np.int64) * (W.max() + 1) + W[A.indices]; u, c = np.unique(k, return_counts=True); who, w = u // (W.max() + 1), u % (W.max() + 1); o = np.lexsort((-c, who)); first = o[np.r_[True, np.diff(who[o]) > 0]]; m = c[first] * 2 > np.diff(A.indptr)[who[first]]; W[who[first][m]] = w[first][m]
    t = W[F]; one = (t[:, 0] == t[:, 1]) & (t[:, 1] == t[:, 2]); three = (t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2]); two = ~one & ~three      # a triangle between two strands is cut where they meet, half way (given whole to one of them, the bark of each ended in a row of paper teeth)
    T = F[two]; o = np.where(t[two, 1] == t[two, 2], 0, np.where(t[two, 0] == t[two, 2], 1, 2)); k = np.arange(len(T)); a, b, c = T[k, o], T[k, (o + 1) % 3], T[k, (o + 2) % 3]; Q = F[three]; e = np.sort(np.vstack([np.c_[a, b], np.c_[a, c], Q[:, [0, 1]], Q[:, [1, 2]], Q[:, [2, 0]]]), 1); e, at = np.unique(e, axis=0, return_inverse=True); at = at.ravel() + n; m, q = len(T), len(Q); ab, ac = at[:m], at[m:2 * m]; m0, m1, m2 = at[2 * m:2 * m + q], at[2 * m + q:2 * m + 2 * q], at[2 * m + 2 * q:]; g = np.arange(q) + n + len(e)
    F2 = np.vstack([F[one], np.c_[a, ab, ac], np.c_[ab, b, c], np.c_[ab, c, ac], *[np.c_[x, y, z_] for x, y, z_ in ((Q[:, 0], m0, g), (Q[:, 0], g, m2), (Q[:, 1], m1, g), (Q[:, 1], g, m0), (Q[:, 2], m2, g), (Q[:, 2], g, m1))]]); own = np.r_[t[one, 0], W[a], W[b], W[b], *[t[three, i_] for i_ in (0, 0, 1, 1, 2, 2)]]; more = np.vstack([np.c_[e, e[:, :1]], Q]).astype(int); w = np.vstack([np.tile([.5, .5, 0.], (len(e), 1)), np.full((q, 3), 1 / 3)])
    grown = lambda A: np.concatenate([A, (A[more] * w.reshape(w.shape + (1,) * (A.ndim - 1))).sum(1).astype(A.dtype)])      # what the points know, for the new ones too
    key = F2.astype(np.int64) * (W.max() + 1) + own[:, None]; u, f = np.unique(key, return_inverse=True); return f.reshape(-1, 3), (u // (W.max() + 1)).astype(int), (u % (W.max() + 1)).astype(int), grown
def inside(V, F, N, near_v, near_n, least=.045, most=.11):      # the coarser form that throws the shadow, drawn in under the skin: where it stood above it, its flat faces lay as dark squares on the wood (and less than 4 cm under it the sun, falling along a rounding, drew a fringe of fine teeth)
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
def paint(z, V, N, F, W, on, P=PAINT, seed=3, ao=None):
    """-> colour (linear), how much still grows, how deep it lies, how many polyps stand open"""
    tag, kin = z["tag_of"][W], z["kin_of"]; tips = z["tips"]; d, i = cKDTree(tips[:, :3]).query(V, workers=-1); new = np.where(tag == 2, step(2.0, .7, d / tips[i, 3]), 0) + .30 * step(1.1, .1, d); new = np.clip(new, 0, 1)
    ao = hollow(V, N, F) if ao is None else ao; g = np.random.default_rng(seed); n = len(kin); lean = np.array([srgb(c) for c in P["lean"]]); tone = lambda m, a: g.dirichlet(np.full(len(lean), a), m) @ lean; family = tone(kin.max() + 2, .18); w = .70 * family[kin] + .20 * tone(n, .25) + .10 * srgb(P["live"]); y = V[:, 1]; first = np.array([srgb(c) for c in P['old']]); gone = g.dirichlet(np.full(len(first), .25), n) @ first; pick = g.integers(len(P['young']), size=kin.max() + 2); second, third = (np.array([srgb(c) for c in P['young']])[(pick + k) % len(P['young'])][kin] for k in (0, 1)); light = g.uniform(.80, 1.18, n) * g.uniform(.86, 1.12, kin.max() + 2)[kin]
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
        g_ = sand_at(tuple(z['stand']))(V[:, 0], V[:, 2]); up = y - g_; stone = rock_at(tuple(z['stand']), ROCKS[name_])[1](V[:, 0], V[:, 2]) if (name_ := z.get('name_')) in ROCKS else -np.ones(len(V)); dust = step(.19, .07, up + .22 * (calm(V, .55, 21) - .5) + .20 * (calm(V, .13, 22) - .5) - .05 * N[:, 1]) * np.clip(.20 + .90 * N[:, 1] - .3 * back, 0, 1) * np.isin(tag, (0, 3, 4)) * (1 - room) * step(.05, -.02, stone); m_ = P.get('sandy', .85) * dust[:, None]; z['dust'] = dust; C = C * (1 - m_) + srgb(P.get('sand', '#c6c08a')) * m_; bare = 1 - dust
    else: bare = 1.
    for _ in range(4): climb = .4 * climb + .6 * (A @ climb)
    cover = np.clip(.34 + .40 * back + .22 * N[:, 1] + .55 * np.exp(-d / .5) - 1.1 * np.clip(ao - .25, 0, 1), 0, 1); crowd = .62 * calm(V, .75, 5) + .38 * calm(V, .30, 6); cover = np.clip(1.25 * cover, 0, 1) * step(.47, .59, crowd + .16 * (cover - .4))      # crowds with bare wood between them: the same ones are drawn on the skin and stand on it as bodies
    cover = np.maximum(cover, .85 * step(.35, .8, new) * np.clip(1.2 - 2 * ao, 0, 1))      # and all over the living heads
    cover = np.maximum(cover, climb * np.clip(.55 + .35 * back, 0, .9) * np.clip(1.3 - 2 * ao, 0, 1) * step(.36, .5, crowd))      # and along the backs of the climbers
    cover = np.maximum(cover, .9 * step(.5, .9, room) * step(.44, .56, crowd))      # in her room they open too: there they are the light
    for _ in range(2): cover = A @ (cover * bare)
    return np.clip(C, 0, 1), np.maximum(new, .5 * climb), np.maximum(ao, .8 * room), cover      # (her whole room counts as deep: there the shader lets the polyps be the light)
def polyps(z, V, F, N, C, cover, seed=4, each=.0011, night=None):
    """where the open polyps stand: crowds where `cover` is high, none in the hollows, never closer than they are wide. -> place, way out, size (m), paint, turn of its own"""
    from numba import njit
    g = np.random.default_rng(seed); T = V[F]; ar = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) / 2; k = g.choice(len(F), int(ar.sum() / each), p=ar / ar.sum()); w = np.sqrt(g.random(len(k))); u = g.random(len(k)); b = np.c_[1 - w, w * (1 - u), w * u]; at = lambda Q: (Q[F[k]] * b[..., None]).sum(1); P = at(V); c = (cover[F[k]] * b).sum(1)
    keep = g.random(len(k)) < c * np.where(P[:, 1] > 9, .12, 1.); P, k, b, c = P[keep], k[keep], b[keep], c[keep]; R = .0055 + .0205 * g.random(len(P)) ** 1.6 * np.clip(1.5 * c - .15, .1, 1.1) ** 1.3; pairs = cKDTree(P).query_pairs(.044, output_type="ndarray"); d = np.linalg.norm(P[pairs[:, 0]] - P[pairs[:, 1]], axis=1); pairs = pairs[d < .86 * (R[pairs[:, 0]] + R[pairs[:, 1]])]
    @njit
    def drop(n, E):
        gone = np.zeros(n, np.bool_)
        for i in range(len(E)):
            if not gone[E[i, 0]]: gone[E[i, 1]] = True
        return gone
    s = ~drop(len(P), pairs[np.lexsort((pairs[:, 1], pairs[:, 0]))]); P, k, b, R = P[s], k[s], b[s], R[s]; n = at(N); n /= np.linalg.norm(n, axis=1)[:, None]; in_, out = hollow_of(z, P); inside = (in_ > .3) & (P[:, 1] < (z['room'][-1, 0] - 1. if 'room' in z else 0.)) & ((n[:, [0, 2]] * out).sum(1) < 0); own = g.random(len(P)) * .99 + inside; e = np.ones(len(P), bool) if night is None else at(night[:, None])[:, 0] < .35; return P[e], n[e], R[e], at(C)[e], own[e]      # (its whole part: 1 in the dark of her room)
def marks(z, V, N, ao, tag, W):
    """what else her skin tells. -> crust: how much of it stony red algae have taken (old wood, half shade, in colonies of their own); bare: wood without living skin, pale (rubbed smooth by fish that pass, torn, died back); lawn: where one fish keeps a turf"""
    old = np.isin(tag, (0, 3)); d = lambda q: np.linalg.norm(V - q[:3], axis=1); grain = calm(V, .16, 41); crust = old * step(.56, .76, .72 * calm(V, 1.9, 33) + .28 * calm(V, .6, 34)) * (.25 + .75 * step(7., 1.5, V[:, 1])) * step(10., 7.5, V[:, 1]) * step(.04, .34, ao + .16 * (.25 - N[:, 1])); bare = np.zeros(len(V)); lawn = np.zeros(len(V))
    for k in z:
        if k.startswith("at_rubbed"): q = z[k]; e = (V - q[:3]) / [1.2 * q[3], .92 * q[3], 1.25 * q[3]]; bare = np.maximum(bare, step(1.25, .55, np.linalg.norm(e, axis=1) + .30 * (calm(V, .30, 42) - .5)))
        if k == "at_broken_limb": bare = np.maximum(bare, old * step(.62, .30, d(z[k]) + .22 * (grain - .5)))
        if k == "at_lawn": lawn = step(1.0, .82, d(z[k]) / z[k][3] + .34 * (calm(V, .42, 43) - .5)) * step(.45, .70, N[:, 1])
        if k == "at_cup": lawn = np.where(d(z[k]) < 0, 1, lawn)
    if "dead" in z:
        for q in z["dead"]: bare = np.maximum(bare, step(1.0, .80, d(q) / q[3] + .25 * (calm(V, .5, 44) - .5)))
    if "lips" in z:      # a strand that died: bare from lip to lip, its edge ragged; the limb that lies on the sand is bare all over, but for what has settled on it since
        from sisters import beside; lip = np.isin(W, z["lips"])
        for k in z:
            if k.startswith("strip_"): bare = np.maximum(bare, step(1.03, .93, beside(z[k], V) + .20 * (calm(V, .22, 45) - .5)) * ~lip * old)
        crust = crust * np.isin(W, z["downed"])      # (on the living wood the crusts were panes of tinted glass, once the bark had its furrows)
        bare = np.maximum(bare, np.isin(W, z["downed"]) * (1 - .35 * step(.52, .70, calm(V, .8, 46)) * step(.0, .5, N[:, 1])))
    for k in ("at_broken_limb", "at_knot", "at_cup"):      # none inside a home: a rose patch in a dark hole is a tongue
        if k in z: crust = crust * step(.8, 1.3, d(z[k]) / max(3 * z[k][3], .6))
    y = V[:, 1]; bark = old * step(13., 7., y) * (.62 + .38 * step(7., 2., y)) * (.68 + .32 * step(.38, .60, calm(V, 1.6, 47)))      # how far the bark of an old strand has torn open: most at her foot, not yet in her crown, less on what grew over a wound
    if "lips" in z: bark = bark * np.where(lip, .35, 1)
    return crust * (1 - bare) * (1 - lawn), bare, lawn, bark * (1 - lawn)
def laid(z, V, F, N):
    """the young net's lines (sisters.py net) laid on her final, thinned skin as tubes: every centimetre of it is asked, so no strand drowns in a fold"""
    import veins
    d = cKDTree(z["nX"]).query(V[F].mean(1), workers=-1, distance_upper_bound=.22)[0]; f = F[d < 1]; T = V[f]; ar = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) / 2; g = np.random.default_rng(8); f = np.repeat(f, np.maximum(1, np.ceil(ar / 1.2e-4)).astype(int), axis=0); b = g.dirichlet((1, 1, 1), len(f))[..., None]; P = (V[f] * b).sum(1); n = (N[f] * b).sum(1); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9
    at = np.r_[0, np.cumsum(z["nl"][:, 0])]; L = [(z["nX"][a:b_].astype(float), z["nr"][a:b_].astype(float), z["ny"][a:b_].astype(float), int(q[1]), z["nn"][a:b_].astype(float), int(q[2])) for a, b_, q in zip(at[:-1], at[1:], z["nl"])]; parts = [veins.tubes([l for l, q in zip(L, z["nl"]) if q[3] == k], P, n, None, ask=700) for k in (0, 1)]; k0 = len(z["tV"]); n0 = k0
    for q, a in ((0, "tV"), (2, "tN"), (3, "tO"), (4, "tr"), (5, "ty"), (6, "ts")): z[a] = np.concatenate([z[a], *[p[q].astype(z[a].dtype) for p in parts]])
    for w, p in enumerate(parts): z["tF"] = np.vstack([z["tF"], p[1] + n0]); n0 += len(p[0]); z["tw"] = np.r_[z["tw"], np.full(len(p[0]), w)]; z["tk"] = np.r_[z["tk"], np.zeros(len(p[0]), int)]
def on_rock(V, F, t, tF, stand, file, stay):
    """what of her roots lies within the rocks at her feet goes (a root goes in at a rock's top and must not come out again as a peg under its brow), and what is then left there without a hold; the net with it. V, F her skin; t, tF the net"""
    G, R = rock_at(stand, file); k = np.arange(-17, 17, .06); X, Z = (a.ravel() for a in np.meshgrid(k, k)); r = R(X, Z); m = r > .02; X, Z, r = X[m], Z[m], r[m]; g = G(X, Z); e = np.max([np.maximum(g - G(X + a, Z + b), 0) for a, b in ((.06, 0), (-.06, 0), (0, .06), (0, -.06))], 0); n = 1 + np.minimum(e / .06, 30).astype(int); i = np.repeat(np.arange(len(X)), n); q = np.arange(len(i)) - np.repeat(np.cumsum(n) - n, n); face = cKDTree(np.c_[X[i], g[i] - q * .06, Z[i]])      # the rocks' faces as points, steep ones filled down
    def deep(P, by): d = np.zeros(len(P), bool); j = np.flatnonzero((P[:, 1] < 3) & (R(P[:, 0], P[:, 2]) > .02)); j = j[P[j, 1] < G(P[j, 0], P[j, 2])]; d[j] = face.query(P[j], workers=-1)[0] > by; return d
    a = deep(V, .08); F1 = F[~a[F].all(1)]; out = F1[~deep(V, .02)[F1].any(1)]; c = connected_components(links(out, len(V)), directed=False)[1]; u = np.unique(c[out[:, 0]]); near = np.zeros(len(V), bool); near[out.ravel()] = True; lone = []      # (what hangs together only within the stone is loose to the eye: crumbs of a root on a boulder)
    for q in u: p = V[near & (c == q)]; lone += [q] if p[:, 1].max() < 3 and not stay[near & (c == q)].any() else []
    F1 = F1[~np.isin(c[F1], lone).any(1)]; c = connected_components(links(F1, len(V)), directed=False)[1]; F1 = F1[np.bincount(c[F1[:, 0]], minlength=len(V))[c[F1[:, 0]]] > 400]; near[:] = False; near[F1.ravel()] = True; b = ~near[cKDTree(V).query(t, workers=-1)[1]] | deep(t, .07); print("in the rocks: gone", len(F) - len(F1), "of the skin,", len(lone), "loose pieces,", int(b[tF].all(1).sum()), "of the net"); return F1, tF[~b[tF].any(1)]
def fine(z, V1, C1, KIN_):
    """the net on her bark and the twigs of her crown (veins.py), painted: old strands have taken on the wood's own dark tone, young ones are gold or coral, ends pale; a twig begins in its branch's own colour. -> V, F, N, colour, how young, polyps, depth, own measure, crust, bare"""
    V, F, N, y, who, kind, seed, own = (z[k] for k in ("tV", "tF", "tN", "ty", "tw", "tk", "ts", "tO")); out = np.zeros((len(V), 3)); g = np.random.default_rng(12); near = C1[cKDTree(V1).query(V, workers=-1)[1]]; bare = np.zeros(len(V))
    for w, P in enumerate(KIN_):
        m = (who == w) & (kind == 0); young = np.array([srgb(c) for c in P["young"]])[seed[m] % len(P["young"])]; old = np.array([srgb(c) for c in P["old"]])[seed[m] % len(P["old"])] * .30 + srgb(P["net_old"]) * .70; t = step(.10, .70, y[m])[:, None]; e = step(.76, 1., y[m])[:, None]; out[m] = (old * (1 - t) + young * t) * (1 - e) + srgb(P["net_tip"]) * e
        m = (who == w) & (kind == 1); t = step(.05, .55, y[m])[:, None]; e = step(.60, 1., y[m])[:, None]; tone = np.array([srgb(c) for c in P["lean"]]); live = .55 * srgb(P["live"]) + .45 * tone[(seed[m] * 7) % len(tone)]; out[m] = (near[m] * (1 - t) + live * t) * (1 - e) + srgb(P["tip"]) * e
    if "dead" in z:
        for q in z["dead"]: bare = np.maximum(bare, (np.linalg.norm(V - q[:3], axis=1) < q[3] * 1.05) * (y < .01))
    return V, F, N, out, y, kind, own, bare
BONE = "#b4aca4"      # wood that lost its skin
def raw(f, V, N, C, a, F, uv=None, own=None, uv2=None): open(f, "wb").write(struct.pack("<ii", len(V), F.size) + V.astype("<f4").tobytes() + N.astype("<f4").tobytes() + np.c_[np.sqrt(np.clip(C, 0, 1)), a].astype("<f4").tobytes() + F.astype("<i4")[:, ::-1].tobytes() + (b"" if uv is None else uv.astype("<f4").tobytes()) + (b"" if own is None else own.astype("<f4").tobytes()) + (b"" if uv2 is None else uv2.astype("<f4").tobytes()))

if __name__ == "__main__":
    f, out = sys.argv[1:3]; near = int(sys.argv[3]) if len(sys.argv) > 3 and sys.argv[3].isdigit() else 900000; os.makedirs(out, exist_ok=True); name = os.path.basename(f)[:-4]; t0 = time.time(); z = dict(np.load(f)); z['name_'] = name; say = lambda *a: print(round(time.time() - t0, 1), *a, flush=True)
    V, F, N, W, S = z["V"], z["F"], z["N"], z["W"], z["S"]; F = whole(V, F, stay=np.isin(W, z["downed"]) if "downed" in z else None); V, F, N, W, S = tight(V, F, N, W, S); N = normals(V, F); say("skin", len(V), len(F)); mid = V[F].mean(1); near_ = mid[:, 1] < 4.6; fell = np.isin(W[F[:, 0]], z["downed"]) if "downed" in z else np.zeros(len(F), bool); edge = np.zeros(len(V), "u1"); q = np.zeros(len(V), "u1"); np.bitwise_or.at(q, F.ravel(), np.repeat(np.where(near_, 1, 2), 3).astype("u1")); edge[q == 3] = 1; on = edge_of(z, F, W); parts = [thin(V, F[m], N, near * k, extra=on[:, None], extra_w=1.0, lock=edge) for m, k in ((near_ & ~fell, .44), (~near_ & ~fell, .56), (fell, .034)) if m.any()]; f1 = closed(np.vstack([p[0] for p in parts])); V1, F1, N1, W1, on1 = tight(V, f1, N, W, on); say("near", len(V1), len(F1), "off by", *["%.3f" % p[1] for p in parts], "m, low and high")      # nearly half of the triangles where she swims, below 4.6 m; and what lies on the sand has its own share, or its broken end is a lump
    if "nX" in z: laid(z, V1, F1, N1); say("net on the skin", int((z["tk"] == 0).sum()), "points")
    if name in ROCKS and "tV" in z: F1, z["tF"] = on_rock(V1, F1, z["tV"], z["tF"], tuple(z["stand"]), ROCKS[name], np.isin(W1, z["downed"]) if "downed" in z else np.zeros(len(V1), bool)); V1, F1, N1, W1, on1 = tight(V1, F1, N1, W1, on1)
    ao0, seen = (hollow(V1, N1, F1, more=np.vstack([V1[F1], z["tV"][z["tF"]]]).astype("f4")), hollow(V1, N1, F1)) if "tV" in z else (None, None); C, new, ao, cover = paint(z, V1, N1, F1, W1, on1, KIN[name][0] if name in KIN else PAINT, ao=ao0)
    if name in KIN: A = links(F1, len(V1)); A = diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)).astype("f4") @ A; q = (z["who_of"][W1] == 1).astype("f8"); [q := .4 * q + .6 * (A @ q) for _ in range(4)]; C = C * (1 - q[:, None]) + paint(z, V1, N1, F1, W1, on1, KIN[name][1], ao=ao0)[0] * q[:, None]
    crust, bare, lawn, bark = marks(z, V1, N1, ao, z["tag_of"][W1], W1); C = C * (1 - .96 * bare[:, None]) + srgb(BONE) * (.88 + .12 * C / (C.mean(1)[:, None] + .02)) * (1 - .6 * ao)[:, None] * .96 * bare[:, None]; C = C * (1 - .8 * lawn[:, None]) + srgb("#4d6230") * .8 * lawn[:, None]; new = new * (1 - bare); cover = cover * (1 - bare) * (1 - lawn) * (1 - .6 * crust)
    if "downed" in z: q = np.isin(W1, z["downed"]) * bare; w = step(.30, .72, calm(V1, .7, 47) + .22 * N1[:, 1]); C = C * (1 - .34 * q[:, None]) * (1 - .42 * (q * w)[:, None]) + srgb("#5d6142") * .42 * (q * w)[:, None]      # what lies on the sand for years weathers dark and grows a film of green; clean and pale it was a bone
    if name in KIN: q = (.75 * z['dust'] * bare)[:, None]; C = C * (1 - q) + srgb(KIN[name][0]['sand']) * q      # sand lies on dead wood as on living
    night = dusk(z, V1, F1, N1, None if "tV" not in z else np.vstack([V1[F1], z["tV"][z["tF"]]]).astype("f4"))
    if night.any(): C = C * (1 - .97 * night[:, None]) * (1 - np.array([.62, .28, 0.]) * np.sqrt(night)[:, None]); deep = ao if seen is None else seen; seen = deep * (1 - night) + np.minimum(deep, .42) * night; say("dark homes", int((night > .5).sum()), "points")      # (what light comes in there is the water's, blue: brown and rose it was a throat; and deep no longer: there the shader lights the polyps)
    say("paint", C.mean(0).round(3), "hollow", ao.mean().round(3))
    knob = z["tag_of"] == 2; F9, was, W9, grown = one_strand(F1, np.where(knob[W1], int(np.argmax(knob)), W1), len(V1)); G = lambda A: grown(np.asarray(A, float))[was]; own = np.c_[cords.in_strand(z, G(V1), W9), np.random.default_rng(9).integers(0, 60, len(z["tag_of"]))[W9] + .98 * from_border(F9, was, grown(V1.astype(float)))]; say("strands", len(V1), "->", len(was), "points")      # each strand's own lines start elsewhere
    V9, N9, C9, a9, uv9, uw9 = G(V1), G(N1), G(C), G(new), G(np.c_[cover * (1 - night), ao if seen is None else seen]), G(np.c_[np.where((torn := ends_of(z, V1, F1, N1, W1, bare)) > .03, -torn, crust), np.where(bare > .02, bare, -bark * (1 - .8 * crust))])      # (bark goes below nought, and so do the ends of broken fibres: a tree without them stays as she is)
    if "tV" in z:      # the net and the twigs join her skin
        v, f_, n_, c_, y_, k_, o_, b_ = fine(z, V1, C, KIN[name]); d_ = hollow(v, n_, f_, 24, more=np.vstack([V1[F1], v[f_]]).astype("f4")); m = (np.clip(d_ * 1.5 - .12, 0, 1) ** .9 * .80)[:, None]; c_ = c_ * (1 - m) + srgb(PAINT["deep"]) * .8 * m; c_ = np.where(b_[:, None] > 0, srgb(BONE) * (1 - .5 * d_[:, None]), c_); F9 = np.vstack([F9, f_ + len(V9)]); V9 = np.vstack([V9, v]); N9 = np.vstack([N9, n_]); C9 = np.vstack([C9, c_]); a9 = np.r_[a9, np.where(k_ == 1, step(.0, .60, y_) * (1 - b_), .22 + .78 * step(.05, .72, y_))]; uv9 = np.vstack([uv9, np.c_[np.where(k_ == 1, .40 + .5 * y_, .26 + .55 * y_) * (1 - b_), np.where(k_ == 1, d_, np.minimum(d_, .45))]]); uw9 = np.vstack([uw9, np.c_[0 * b_, b_]]); own = np.vstack([own, np.c_[o_, np.random.default_rng(9).integers(0, 60, z["ts"].max() + 1)[z["ts"]] + .98]]); say("net and twigs", len(f_))
    for old in os.listdir(out): os.remove(os.path.join(out, old)) if old.startswith(name + ".part") else None
    cell = 9.; mid = V9[F9].mean(1); k = np.floor((mid - V1.min(0)) / [cell, 99, cell]).astype(int); k = k[:, 0] * 100 + k[:, 2]; sizes = []      # in blocks 9 m wide: what is far off or behind her costs little; their edges stay put when Godot thins them (it locks open borders), so no gap opens
    for j, q in enumerate(sorted(set(k))): v, f_, n_, c_, a_, u_, s_, w_ = tight(V9, F9[k == q], N9, C9, a9, uv9, own, uw9); raw(os.path.join(out, "%s.part%02d.raw" % (name, j)), v, n_, c_, a_, f_, u_, s_, w_); sizes.append(len(f_))
    say("blocks", len(sizes), "largest", max(sizes)); q = polyps(z, V1, F1, N1, C, cover, night=night); open(os.path.join(out, name + "_polyps.bin"), "wb").write(struct.pack("<i", len(q[0])) + np.c_[q[0], q[1], q[2], np.sqrt(np.clip(q[3], 0, 1)), q[4]].astype("<f4").tobytes()); say("polyps", len(q[0])); f2, e = thin(V1, F1, N1, 120000, .05); V2, F2, N2 = tight(V1, f2, N1); say("shade", len(F2), "off by %.3f m" % e); S2 = inside(V2, F2, N2, V1, N1)
    if "hV" in z: Sh, Nh, Fh = np.vstack([S2, z["hV"]]), np.vstack([N2, z["hN"]]), np.vstack([F2, z["hF"] + len(S2)])
    else: Sh, Nh, Fh = S2, N2, F2
    raw(os.path.join(out, name + "_shade.raw"), Sh, Nh, np.ones((len(Sh), 3)), np.zeros(len(Sh)), Fh); f3, e = thin(V2, F2, N2, 26000, .05); V3, F3, N3 = tight(V2, f3, N2); say("solid", len(F3), "off by %.3f m" % e); raw(os.path.join(out, name + "_col.raw"), V3, N3, np.ones((len(V3), 3)), np.zeros(len(V3)), F3)
    if "--look" in sys.argv: np.savez(sys.argv[sys.argv.index("--look") + 1], V=V1, F=F1, N=N1, C=C, W=W1, new=new, ao=ao, cover=cover, crust=crust, bare=bare, lawn=lawn, V9=V9, F9=F9, C9=C9)
