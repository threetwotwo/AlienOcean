#!/usr/bin/env python3
"""ledge_film.py 0.2.0 (small sea life thread, 27 Dec 2026; the garden's lead: "the low thin crust in ONE dull colour for the bare tops of the ledges, very flat, so that the brown rock looks lived on without another bright spot"): the thin stony crust that covers most bare rock on a living reef (as crustose algae and young Porites do).
How it grows: from a few settled spots on a ledge's own flat tops it creeps outward over the real rock, slower where the face steepens and where the ground is poor, so every patch has its own bays and stays on its bed. It is 1 to 2 cm thick, a little swollen at its living rim, and goes into the rock at its edge.
It is grown ON one rock and fits only that one: in scene.json it takes the very same "at" as the ledge it lies on (reef/film_on.py puts it there).
usage: ledge_film.py <out dir> <version> <scene.json> [a2_1 a2_2 b2_1 ...]    (the scene tells where sand lies on the ledges; rock and growth) -> kf_kit_creeperfilm_<rock>_<growth>_<version>.glb, four coarser levels, one or two solid blocks for each great patch in the first"""
import json, os, sys
import numpy as np
from scipy import ndimage, sparse
from scipy.sparse import csgraph
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, "..")]
import coral_kit as K, solid as SO
import finger_cushion as FC
from finger_cushion import paint, step
from carpet import sand, stone

ROCK = {"a2": "v8_head_ledge_a2", "b2": "v8_head_ledge_b2"}
GROW = {"a2_1": dict(seed=3, n=5), "a2_2": dict(seed=11, n=5), "b2_1": dict(seed=7, n=7)}      # n = great patches; each has three or four small ones near it that settled later
TONES = ("#37302f", "#7b6d6c", "#bdb2a8")      # low parts, body, living rim: a dull greyish plum near the rock's own lightness
DEAD = "#5a5442"      # turf on old crust, near the rock's own brown
TRIS = (16000, 6000, 2200, 800, 300); FINE = .0095; LOW = .10      # triangles per level; mesh on the rock (m); no growth lower than this over the ledge's zero line (m): sand lies there


def noise(g, w, n=9): k, p = g.normal(size=(n, 3)), g.uniform(0, 6.28, n); k = k / np.linalg.norm(k, axis=1)[:, None] * 6.28 / w * g.uniform(.6, 1.4, (n, 1)); return lambda q: np.sin(q @ k.T + p).sum(-1) / n ** .5


def split(V, F, h):      # halves long edges until none is longer than h: a mesh without gaps stays one
    while True:
        E = np.sort(F[:, [0, 1, 1, 2, 2, 0]].reshape(-1, 2), 1); e, i = np.unique(E, axis=0, return_inverse=True); i = i.reshape(-1, 3); far = np.linalg.norm(V[e[:, 0]] - V[e[:, 1]], axis=1) > h
        if not far.any(): return V, F
        new = np.full(len(e), -1); new[far] = len(V) + np.arange(far.sum()); V = np.r_[V, (V[e[far, 0]] + V[e[far, 1]]) / 2]; m = new[i]; k = (m >= 0).sum(1); out = [F[k == 0]]
        f, q = F[k == 3], m[k == 3]; out += [np.c_[f[:, 0], q[:, 0], q[:, 2]], np.c_[q[:, 0], f[:, 1], q[:, 1]], np.c_[q[:, 2], q[:, 1], f[:, 2]], q]
        for s in range(3):
            w = np.roll(np.arange(3), -s); f, q = F[:, w], m[:, w]; one = (k == 1) & (q[:, 0] >= 0); out += [np.c_[f[one, 0], q[one, 0], f[one, 2]], np.c_[q[one, 0], f[one, 1], f[one, 2]]]
            two = (k == 2) & (q[:, 2] < 0); out += [np.c_[q[two, 0], f[two, 1], q[two, 1]], np.c_[f[two, 0], q[two, 0], q[two, 1]], np.c_[f[two, 0], q[two, 1], f[two, 2]]]
        F = np.concatenate(out)


def over_sand(rock, V, scene):      # how high each point of the rock stands over the drawn sand (m), in the second lowest of all its places in the scene: a crust keeps to the tops that stay clear of sand
    s = json.load(open(scene)); H = []
    for x in s["stones"]:
        if x["piece"] == rock: M = np.array(x["at"], float).reshape(3, 4); P = np.c_[V[:, 0], -V[:, 2], V[:, 1]] @ M[:, :3].T + M[:, 3]; H.append(P[:, 2] - sand(P))
    return np.sort(H, 0)[min(1, len(H) - 1)] if H else V[:, 1] - LOW + .11


def grow(name, scene):
    o = GROW[name]; g = np.random.default_rng(o["seed"]); V, F = stone(ROCK[name.split("_")[0]], [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0]); V = np.c_[V[:, 0], V[:, 2], -V[:, 1]]; N = K.normals(V, F)      # the rock in the file's own frame, y up
    near = (N[F][:, :, 1].mean(1) > .45) & (V[F][:, :, 1].min(1) > LOW - .05); used = np.unique(F[near]); at = np.full(len(V), -1); at[used] = np.arange(len(used)); V, F = split(V[used], at[F[near]], FINE); N = K.normals(V, F); n = len(V)
    E = np.unique(np.sort(F[:, [0, 1, 1, 2, 2, 0]].reshape(-1, 2), 1), axis=0); A = sparse.csr_matrix((np.ones(2 * len(E)), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(n, n)); A = sparse.diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A
    S, M = V.copy(), N.copy()
    for _ in range(14): S = .4 * S + .6 * (A @ S); M = .4 * M + .6 * (A @ M)
    M /= np.linalg.norm(M, axis=1)[:, None]; rim_ = np.zeros(n, bool); c = np.unique(np.sort(F[:, [0, 1, 1, 2, 2, 0]].reshape(-1, 2), 1), axis=0, return_counts=True); rim_[c[0][c[1] == 1].ravel()] = True
    good = step(.66, .90, M[:, 1]) * step(LOW, LOW + .08, V[:, 1]) * step(.09, .13, over_sand(ROCK[name.split('_')[0]], V, scene)); a, b = noise(g, .42), noise(g, .13); pace = np.exp(.60 * a(V) + .35 * b(V)) * (.05 + good) ** 1.3; pace[rim_] = 1e-3      # how fast it creeps
    m = (pace[E[:, 0]] + pace[E[:, 1]]) / 2; W = np.linalg.norm(V[E[:, 0]] - V[E[:, 1]], axis=1) / m; G = sparse.csr_matrix((np.r_[W, W], (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(n, n))
    room = np.where(good * step(-.6, .6, a(V)) > .6)[0]; spots = [g.choice(room)]
    while len(spots) < o["n"]:      # settled spots stand apart, on good ground
        q = g.choice(room, 40); d = np.min([np.linalg.norm(V[q] - V[s], axis=1) for s in spots], 0); spots.append(q[(np.minimum(d, 1.1) + .25 * g.random(40)).argmax()])
    size = list(np.geomspace(.50, .20, o["n"]))      # (the first spot lies on the best ground)
    for s_ in list(spots):
        q = np.where((np.abs(np.linalg.norm(V - V[s_], axis=1) - .48) < .20) & (good > .3))[0]
        for t in g.choice(q, min(len(q), int(g.integers(3, 5))), replace=False): spots.append(t); size.append(g.choice([.05, .08, .13]))
    size = np.array(size); D = np.max([s_ - csgraph.dijkstra(G, indices=s) for s, s_ in zip(spots, size)], 0); D = (D - .16 * np.clip(noise(g, .20)(V) - .75, 0, 1)) * np.clip(pace, .2, 1)      # how far inside the living rim, about in metres
    D = .5 * D + .5 * (A @ D); keep = (D[F] > -.012).any(1) & ~rim_[F].any(1); used = np.unique(F[keep]); at = np.full(n, -1); at[used] = np.arange(len(used)); F = at[F[keep]]; V, S, M, D = V[used], S[used], M[used], D[used]
    # Its face is a rough sheet with a few growth ridges behind the rim and knobs only here and there, in clusters, from pea to walnut (0.2.0; Gary, 26 Dec: "like one of those 3d models of Microscopic cell organisms": even knobs side by side were cells)
    c = noise(g, .10), noise(g, .22), noise(g, .028), noise(g, .016), noise(g, .30); tone = .5 + .33 * c[0](V) + .30 * c[1](V); hard = step(.35, 1.1, c[0](V) + .5 * c[1](V)); m = int(260 * len(V) / 20000); q = V[g.choice(len(V), m, p=(hard + .03) / (hard + .03).sum(), replace=False)]; r = np.clip(.007 * np.exp(.55 * g.normal(size=m)), .005, .024)
    lump = np.zeros(len(V)); T_ = cKDTree(V)
    for a_, r_ in zip(q, r): k = T_.query_ball_point(a_, r_ * 1.5); x = np.linalg.norm((V[k] - a_) * [1, .6, 1], axis=1) / (r_ * (1 + .22 * c[2](V[k]))); lump[k] = np.maximum(lump[k], np.clip(1 - x ** 2, 0, 1) ** .6 * r_ / .014)
    band = np.sin(2 * np.pi * D / .034 + 1.6 * c[0](V)) * np.exp(-((D - .05) / .05) ** 2); rough = .6 * c[2](V) + .5 * c[3](V); dead = step(.25, .60, .8 * c[4](V) + .25 * c[2](V)) * step(.03, .07, D)      # dead: old parts that turf has taken back
    edge = step(-.004, .016, D); lip = np.exp(-((D - .020) / .012) ** 2)
    h = -.016 + edge * (.021 + .005 * lip + (.010 * lump + .0022 * band + .0016 * rough) * step(.004, .03, D) - .006 * dead); up = ((V - S) * M).sum(1); T = S + M * np.maximum(h + .35 * np.clip(up, 0, None) + .65 * np.clip(up, -.02, 0), np.where(edge > .9, up + .004, -9))[:, None]; B = S - M * .045      # hollows fill, small bumps show through softly
    e = F[:, [0, 1, 1, 2, 2, 0]].reshape(-1, 2); u, i, k = np.unique(np.sort(e, 1), axis=0, return_index=True, return_counts=True); e = e[i[k == 1]]; n = len(V)
    F2 = np.r_[F, F[:, ::-1] + n, np.c_[e[:, 1], e[:, 0], e[:, 0] + n], np.c_[e[:, 1], e[:, 0] + n, e[:, 1] + n]]; P = np.r_[T, B]; N = K.normals(P, F2); v = np.clip(.40 + .16 * lump + .30 * lip + .10 * band + .10 * rough + .45 * (tone - .5), 0, 1) * (.3 + .7 * edge)
    return P, F2, N, np.r_[v, np.zeros(n)], np.r_[.5 * edge, np.zeros(n)], np.r_[dead, np.zeros(n)]


def parts(P):      # a block or two for each patch
    q = np.unique((P / .05).round().astype(int), axis=0) * .05; pairs = cKDTree(q).query_pairs(.09, output_type="ndarray"); l = csgraph.connected_components(sparse.coo_matrix((np.ones(len(pairs)), pairs.T), shape=(len(q), len(q))), directed=False)[1]; w = l[cKDTree(q).query(P)[1]]
    return [b for k in np.unique(w) if np.ptp(P[w == k], 0).max() > .35 for b in ONE(P[w == k])]


if __name__ == "__main__":
    out, ver, scene = sys.argv[1:4]; os.makedirs(out, exist_ok=True); ONE = SO.blocks; SO.blocks = parts
    def matt(name, new): u, near = cups(name, new); u[:, 0] = -1; return u, near      # stony and dry: with the corals' velvet a flat crust looked like meat
    cups, FC.X.cups = FC.X.cups, matt
    for q in sys.argv[4:] or GROW:
        V, F, N, v, new, dead = grow(q, scene); C = paint(V, v, TONES); C += .8 * dead[:, None] * (K.srgb(DEAD) * (.7 + .8 * v[:, None]) - C); print(q, FC.write(out, "kf_kit_creeperfilm_%s_%s" % (q, ver), V, F, N, C, new, [min(t, int(len(F) * f)) for t, f in zip(TRIS, (.9, .4, .15, .05, .02))], .30, .15), flush=True)
