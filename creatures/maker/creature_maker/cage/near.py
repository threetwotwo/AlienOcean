"""The near level: the cage's own faces cut finer and laid on the face form (face.py), for the fish within an arm's length of the lens.

The game mesh has about 1,500 faces for a whole head, so what the form knows about lips, cheek and covers reached the game as a
normal map on a flat sheet: right at 5 m, a mask at 0.5 m. Here every skin face of the head is cut twice and the rest of the fish once,
the new vertices are placed by Catmull-Clark's rule (so rows run smooth through the old ones) and the skin is moved onto the form.
Faces keep their parents' tags and UV cell, vertices are weighted sums of the cage's own, so the coat, the skin weights and every clip
of the plain level hold on this one unchanged. The mesh stays closed: where a finer face meets a coarser one, the coarser takes the
finer one's points into its rim.
"""
import numpy as np
from scipy.sparse import csr_matrix, identity
from scipy.sparse.csgraph import dijkstra
from scipy.interpolate import RBFInterpolator
from scipy.spatial import cKDTree
from ..mesh import INNER_TAGS, SKIN_TAGS, vnormals
from ..face import SEAM
from ..form import grad
from . import eye
from . import near_mouth as MOUTH
from . import near_teeth as TEETH
from .finish import snap

OFF_FAR = 0.003     # DEFAULT (SL): a point of the near skin further off the form than this is a fault, however few they are (an angelfish's nape, 23 Dec: 30 points, 2 % SL)
REACH = (0.02, 0.008)     # DEFAULT: how far a vertex may move onto the form, first and second pass (a lip roll stands up to 1.5 % SL out of the loft)
SCAN = 12                 # DEFAULT: samples a reach on the way to the form (0.17 % SL: under the thinnest roll), then halved 14 times
LINING = 0.05             # DEFAULT: a lining goes with its rim, dying out over this depth (many times any rim's move, so it cannot fold), and the throat stays
UNDER = 0.002             # DEFAULT: how deep under the skin a lining lies at least (half its way to the rim, up to this)
SLACK = 0.12              # DEFAULT: ... and beside a gill cover's edge this share of the way to the skin's next row deeper
TOOTH_IN = 0.0015         # DEFAULT: how far behind the closed lips' seam a tooth stands
TUCK, SHUT_MAX = 0.0006, 0.012     # DEFAULTS: how far under its cover's edge the gill slit's body rim lies; a rim further off than this is no closed slit
ROUND = 0.015                      # DEFAULT (SL): the reach of `round about` there
UNDER_COVER = 0.016                # DEFAULT (SL): ... and how far in under the cover the body's skin runs on: edge on edge, a hair of the lining showed past them from behind and below as a row of dots (23 Dec); at 0.009 a deep breath still drew it out from under the cover: a black cut down the clownfish's white band for four frames (27 Dec)
UNDER_END = 0.6                    # DEFAULT: ... toward the slit's two ends never further than this share of the way to them
UNDER_DEEP = 0.001                 # DEFAULT (SL): ... and lies this much deeper there.
EDGE_FOOT = 0.006             # DEFAULT (SL): ... and so far before the cover's edge the body lies lower than the edge does
UNDER_SHADE = 0.25                 # DEFAULT: ... and wears at most this much of a fold's shade: under the shut cover nobody sees it, and lifted on a breath the cover lets the light in. In full shade it came out as a broad black band
UNDER_FROM = 0.045                 # DEFAULT (SL): ... and that skin is drawn from a strip this wide behind the slit: taken from the first row alone its scales were pulled into long fingers
EVEN = 6                  # DEFAULT: rounds of evening out folded spots at most
FOLD_REACH = 0.022         # DEFAULT (SL): how far over the skin a fold's walls are felt
FOLD_WAYS = 8              # DEFAULT: ways looked round each point
FOLD_GAIN = 5.0            # DEFAULT: the folds drawn this much deeper than the open light alone would: a pale face in even water light has no other shade
SHAPED = (0.0012, 0.008)  # DEFAULT (SL): how far skin with a shape of its own may lie out of the form, and in it (audit)
LIP_LINE = (0.55, 0.45)    # DEFAULT: the shut mouth's own line: its depth, its half width x the lips' radius (0.8 while the lips were flat; two round lips make most of it themselves, and in an open mouth the line lay along both as a dark gasket, 28 Dec)
LIP_SHUT = 1.1             # DEFAULT (the lips' radius): so far round the seam the shade is the shut mouth's alone. Painted on, it stayed as the mouth opened, and the skin inside a lip, which wears the lip's own coat as in a mirror, had it too: a grey rubber seal between a pink lip and a red gum (snapper, 28 Dec)
RIM_WAVES = (2, 4)        # DEFAULT: the orbit's rim is an ellipse (a line of this many waves at most round the eye), the rings outside it of the second
ORBIT_LEAN, ORBIT_LIP = (0.055, 0.14), (0.045, 0.15)      # DEFAULT (eye radii; under the eye, over it): how far the skin lies in over the ball, how high it stands beside it: a soft brow over the eye, next to nothing under it.
                          # (One height and one width all round, first try 27 Dec, was a rubber ring: a porthole)
ORBIT_CREST, ORBIT_OUT = (1.05, 1.17), (1.30, 1.85)      # DEFAULT (eye radii from the eye's middle; under, over): where it stands highest, where the head's own skin goes on
ORBIT_FOLD = (0.0, 0.035, 1.45, 0.13)      # DEFAULT (eye radii): the fold between that skin and the forehead: its depth under and over the eye, where it lies, its half width
ORBIT_NOTCH = (0.045, 0.45)      # DEFAULT: how much further out (eye radii) the opening runs toward the snout, low (never past the clear eye's own foot: there one looked in behind it, clownfish, 27 Dec), and over what turn (radians): a living eye's opening is no circle, it has a corner there (snappers, butterflyfish)
BROW = dict(over=0.3, high=0.15, turn=0.0)      # DEFAULT (eye radii, eye radii, degrees), read only where a record names a brow (record.eye.brow): how far its edge lies down over the ball, how thick it stands on it, how its edge rises toward the snout
BROW_EVEN = 0.4         # DEFAULT (eye radii): the way the head falls away under a brow is read this evenly: point by point it pinched the brow where a horn's foot rises beside it
BROW_CORNER, BROW_FROM, BROW_CREST = 8, (0.3, 0.9), 1.12      # DEFAULT: how tight the nearly straight edge of a brow turns into the round of the eye (a power), over what part of the turn it rises to its height (sine over its own line), how near its edge it stands highest (eye radii)
ORBIT_SEAT = 0.02         # DEFAULT (eye radii): the skin's edge lies this far over the clear eye
BALL_FALL = 2.5           # DEFAULT: past the clear eye's foot the skin over it comes down no steeper than this (height per radius)
LEVEL = 0.08              # DEFAULT: skin within this height of the rim (eye radii) lies level with it (a head's flat side)
TURRET = (0.1, 0.4)       # DEFAULT: an eye's turret: from this height over the clear eye's foot its wall is let out round it, and how far down (eye radii)
WALL = 0.2                # NUM: a point is the socket's wall from this share of its floor ring on (the rim itself has .16 of it, the first row under it .31)
EYE_KEEP = 1.12           # DEFAULT: nothing inside this many eye radii of the eye's axis moves: the orbit's rim and its patch fit the eyeball


def _split(V, faces, uv, tags, cut):
    """one round of cuts: the faces in `cut` into quads, their neighbours taking the new edge points in.
    -> (weights new x old, faces, uv, tags, parent face)."""
    ef = {}
    for k, f in enumerate(faces):
        for a, b in zip(f, f[1:] + f[:1]): ef.setdefault((a, b) if a < b else (b, a), []).append(k)
    skin = lambda k: tags[k] in SKIN_TAGS
    hard = {e for e, ks in ef.items() if len(ks) != 2 or skin(ks[0]) != skin(ks[1])}      # an opening's rim is a curve of its own: skin and lining share it
    n = len(V); row, col, val = [], [], []
    def add(r, terms):
        for c, w in terms: row.append(r); col.append(c); val.append(w)
    mean = lambda k, w: [(v, w / len(faces[k])) for v in faces[k]]
    fc, ep = {}, {}
    for k in sorted(cut): fc[k] = n; add(n, mean(k, 1.0)); n += 1
    for e, ks in ef.items():
        if any(k in cut for k in ks):
            ep[e] = n; add(n, [(v, 0.5) for v in e] if e in hard else [(v, 0.25) for v in e] + mean(ks[0], 0.25) + mean(ks[1], 0.25)); n += 1
    around, rim = {}, {}
    for k in cut:
        for v in faces[k]: around.setdefault(v, []).append(k)
    ring = {}
    for e in ef:
        for a, b in (e, e[::-1]):
            ring.setdefault(a, []).append(b)
            if e in hard: rim.setdefault(a, []).append(b)
    for v in range(len(V)):
        ks, nb = around.get(v, []), ring.get(v, [])
        if v in rim: add(v, [(v, 0.75), (rim[v][0], 0.125), (rim[v][1], 0.125)] if len(rim[v]) == 2 else [(v, 1.0)])
        elif ks and len(ks) == len(nb):          # a smooth vertex whose every face is cut
            m = len(ks); add(v, [(v, (m - 2) / m)] + [(b, 1 / m ** 2) for b in nb])
            for k in ks: add(v, mean(k, 1 / m ** 2))
        else: add(v, [(v, 1.0)])
    F2, U2, T2, up = [], [], [], []
    for k, f in enumerate(faces):
        q = np.asarray(uv[k], float); m = len(f); es = [tuple(sorted((f[i], f[(i + 1) % m]))) for i in range(m)]; mid = (q + np.roll(q, -1, 0)) / 2
        if k in cut:
            c = q.mean(0)
            for i in range(m): F2.append([f[i], ep[es[i]], fc[k], ep[es[i - 1]]]); U2.append(np.array([q[i], mid[i], c, mid[i - 1]])); T2.append(tags[k]); up.append(k)
        else:
            g, h = [], []
            for i in range(m):
                g.append(f[i]); h.append(q[i])
                if es[i] in ep: g.append(ep[es[i]]); h.append(mid[i])
            F2.append(g); U2.append(np.array(h)); T2.append(tags[k]); up.append(k)
    return csr_matrix((val, (row, col)), shape=(n, len(V))), F2, U2, T2, np.array(up)


def _rims(faces, tags, inner):
    """the closed loops of edges the skin shares with a lining (inner = its tag)."""
    kinds, nb = {}, {}
    for f, t in zip(faces, tags):
        for a, b in zip(f, f[1:] + f[:1]): kinds.setdefault((a, b) if a < b else (b, a), []).append(t)
    for (a, b), t in kinds.items():
        if inner in t and any(x in SKIN_TAGS for x in t): nb.setdefault(a, []).append(b); nb.setdefault(b, []).append(a)
    loops, seen = [], set()
    for v0 in sorted(nb):
        if v0 in seen or any(len(nb[v]) != 2 for v in nb): continue
        loop, prev = [v0], None
        while True:
            n = next(x for x in nb[loop[-1]] if x != prev); prev = loop[-1]
            if n == v0: break
            loop.append(n)
        seen.update(loop); loops.append(loop)
    return loops


def _ride(V, faces, uv, tags, held, lines):
    """the mesh follows a bone's edge under the skin: where a line (a function: points -> signed distance to it) crosses an edge of the skin, the
    vertex nearer the crossing slides along that edge on to it, its place on the maps with it. (A step laid over rows that cross it at a slant came
    out as a flight of stairs: the damsel's and the butterflyfish's cheek, 22 Dec 2026.) -> (weights new x old, uv)"""
    corner, go = {}, {}
    for k, (f, t) in enumerate(zip(faces, tags)):
        if t in SKIN_TAGS:
            for i, v in enumerate(f): corner.setdefault(v, []).append((k, i))
    one = {v: all(np.abs(uv[k][i] - uv[c[0][0]][c[0][1]]).max() < 1e-9 for k, i in c) for v, c in corner.items()}      # (a vertex on a map's seam stays)
    vs = np.array(sorted(corner), int)
    for line in lines:
        a = np.full(len(V), np.nan); a[vs] = line(V[vs])
        for k, (f, t) in enumerate(zip(faces, tags)):
            if t not in SKIN_TAGS: continue
            for i, v in enumerate(f):
                for j in ((i + 1) % len(f), i - 1):
                    w = f[j]
                    if a[v] * a[w] < 0:
                        u = a[v] / (a[v] - a[w]); far = u * np.linalg.norm(V[w] - V[v])
                        if u <= 0.5 and one[v] and not held[v] and (v not in go or far < go[v][0] - 1e-12): go[v] = (far, w, u, u * (np.asarray(uv[k][j], float) - uv[k][i]))
    row, col, val = list(range(len(V))), list(range(len(V))), np.ones(len(V)); uv = [np.array(q, float) for q in uv]
    for v, (_, w, u, d) in go.items():
        val[v] = 1 - u; row.append(v); col.append(w)
        for k, i in corner[v]: uv[k][i] = uv[k][i] + d
    return csr_matrix((np.r_[val, [go[v][2] for v in go]], (row, col)), shape=(len(V),) * 2), uv


def _is_cover(within, arc, ends):
    """whether the marked arc of a slit's rim is the gill cover's edge. A cover's own skin leads forward and up from its edge, the body's behind it back and down. (Told by which arc
    lies further forward on the whole it was a coin toss: along the throat the two run side by side, and the arc that counts both ends won. On the trevally's right side the cover was taken for
    the body and laid IN under the flank: a hard black dash along the throat on that side alone, three blind judges, 26 Dec.)"""
    k = np.ones(len(arc), bool); k[list(ends)] = False; q = within / (np.linalg.norm(within, axis=1, keepdims=True) + 1e-12) @ np.array([-1.0, 1.0, 0.0])
    return q[arc & k].mean() > q[~arc & k].mean()


def _flank(V, skin, at, else_):
    """which way the skin looks round about each of the points `at`, over a reach of ROUND, each face by its size: what the flank does there, not what the two or three faces at the point do. skin: faces; else_: what the other points keep, and
    those with no skin near. -> (n, 3)"""
    N = np.array(else_, float); at = np.asarray(at, int)
    if not len(at) or not len(skin): return N
    lo, hi = V[at].min(0) - ROUND, V[at].max(0) + ROUND; Q = np.array([f[:4] if len(f) > 3 else list(f) + [f[2]] for f in skin]); q = V[Q].mean(1); k = ((q > lo) & (q < hi)).all(1); Q, q = Q[k], q[k]
    if not len(q): return N
    m = 0.5 * np.cross(V[Q[:, 2]] - V[Q[:, 0]], V[Q[:, 3]] - V[Q[:, 1]])
    for v, near in zip(at, cKDTree(q).query_ball_point(V[at], ROUND)):
        n = m[near].sum(0) if near else np.zeros(3); w = np.linalg.norm(n)
        if w > 0: N[v] = n / w
    return N


def _gill_shut(V, VN, faces, tags, took=None):
    """how the gill slits' body rims move so each lies shut under its cover: a fish at rest holds the cover down on the body (CC0 scans: a crease and a low
    step, no gap; the cage leaves its slit a lens, and at half a metre that lens is a black cut). -> D (n, 3)"""
    D = np.zeros_like(V); body, still, edge = [], [], []; within = np.zeros_like(V); on = {v for l in _rims(faces, tags, 'gill') for v in l}
    for f, t in zip(faces, tags):      # from a rim into its own skin
        if t not in SKIN_TAGS: continue
        for v in on.intersection(f): within[v] += V[f].mean(0) - V[v]
    if on:      # which way the flank looks there: the skin round about, both sides of the slit (a rim vertex's own normal is half the lining's, and the cover's roll turns it to and fro)
        o = V[list(on)]; lo, hi = o.min(0) - ROUND, o.max(0) + ROUND; Q = np.array([f[:4] if len(f) > 3 else list(f) + [f[2]] for f, t in zip(faces, tags) if t in SKIN_TAGS]); q = V[Q].mean(1)
        Q = Q[((q > lo) & (q < hi)).all(1)]; q = V[Q].mean(1); m = np.cross(V[Q[:, 2]] - V[Q[:, 0]], V[Q[:, 3]] - V[Q[:, 1]]); tree = cKDTree(q)
    for loop in _rims(faces, tags, 'gill'):
        P = V[loop]; i = int(np.argmax(P[:, 1])); j = int(np.argmax(np.linalg.norm(P - P[i], axis=1))); i, j = sorted((i, j)); arc = np.zeros(len(loop), bool); arc[i:j + 1] = True
        if not _is_cover(within[loop], arc, (i, j)): arc = ~arc
        L = np.array(loop); A, B = L[arc], [v for v, a in zip(loop, arc) if not a]; end = {loop[i], loop[j]}; order = [k for k in range(len(loop)) if arc[k]]; go = []
        for v in B:
            if v in end: continue
            best = None
            for a in order:
                b = (a + 1) % len(loop)
                if not (arc[b]): continue
                e = P[b] - P[a]; t = np.clip((V[v] - P[a]) @ e / (e @ e + 1e-15), 0, 1); X = P[a] + t * e; d = np.linalg.norm(V[v] - X)
                if best is None or d < best[0]: best = (d, X, e, loop[a], min(np.linalg.norm(X - P[i]), np.linalg.norm(X - P[j])))
            if best is None or best[0] >= SHUT_MAX: continue
            _, X, e, at, far = best; n = m[tree.query_ball_point(X, ROUND)].sum(0) if len(q) else VN[at]; n = VN[at] if not n.any() else n; n = n / (np.linalg.norm(n) + 1e-12)
            g = np.cross(e, n); go.append((v, X, n, g / (np.linalg.norm(g) + 1e-12), at, far))
        # which way is in under the cover: the rim is walked one way all along, so one answer holds for all of it, and the whole edge gives it. (Asked vertex by vertex, three of the moon wrasse's went
        # the other way where its cover's edge is hollow and the skin beside it leans across: a slot with straight corners, open with the cover shut, 26 Dec)
        # (both sides are asked, and a broad face counts for more than a narrow one: where the cover's edge is cut off square its own first faces are that cut, a hair wide and turned to and fro. They alone sent
        # the triggerfish's body lip back, away from its cover, and the slit stood open with the bare lining in it, seen from straight aside in the garden, 29 Dec)
        way = np.sign(sum(g @ (within[at] - within[v]) for v, _, _, g, at, _ in go))
        for v, X, n, g, at, far in go: D[v] = X - TUCK * n + min(UNDER_COVER, UNDER_END * far) * way * g - UNDER_DEEP * min(1.0, far / 0.013) * n - V[v]
        body += [v for v, *_ in go]; still += [v for v in loop if v not in {q[0] for q in go}]; edge += [(X, way * g) for _, X, _, g, _, _ in go]
    if body:
        more = _drawn(V, VN, faces, tags, D, np.array(body), np.array(still)); D += more
        if len(q): D = _under(V, D, np.where(np.linalg.norm(D, axis=1) > 0)[0], *(np.array(x) for x in zip(*edge)), q, m)
        if took is not None: took += body + np.where(np.linalg.norm(more, axis=1) > 0.2 * UNDER_COVER)[0].tolist()      # (what now lies under the cover, or goes there)
    return D


def _beneath(V, faces, tags, S, rows, on_skin, out=None):
    """a gill pocket's walls lie under the skin they line AS IT IS NOW: the body's skin has gone in under the shut cover, a hair deeper than the form, and its lining, kept under the form alone, stood up to 0.0017 out
    of it. With the cover down nobody sees that; lifted, it was a thin red strip beside the slit (trevally, snapper, moon wrasse, 29 Dec). rows: openings.gill_rows (row 0 the rim; the first half of each the
    cover's side, the second the body's), S: near points from cage points. Each wall asks only the skin of its own side, told by the way along the skin.
    out: each point's way out of the form. Skin that looks back in is the cover's rolled edge: asked too, `under it` was out of the fish, and at the slit's narrow end one point of the lining was pushed through the
    cover (a black speck on the batfish's pale cheek, 2 Jan 2027). -> V"""
    n = len(V); V = V.copy(); sk = [f for f, t in zip(faces, tags) if t in SKIN_TAGS]; e = np.array([(a, b) for f in sk for a, b in zip(f, f[1:] + f[:1])]); share = lambda ids: np.asarray(S @ np.isin(np.arange(S.shape[1]), ids).astype(float)).ravel()
    N = vnormals(V, sk) if len(rows) else None; faces_out = np.ones(n, bool) if out is None or N is None else (N * out).sum(1) > 0
    for R in rows:
        R = np.asarray(R); h = R.shape[1] // 2; halves = (R[:, 1:h], R[:, h + 1:]); rim = [np.where((share(q[0]) > 0.9) & on_skin)[0] for q in halves]
        if not all(len(q) for q in rim): continue
        A = csr_matrix((np.linalg.norm(V[e[:, 0]] - V[e[:, 1]], axis=1) + 1e-9, (e[:, 0], e[:, 1])), shape=(n, n)); way = [dijkstra(A, directed=False, indices=q, min_only=True, limit=4 * ROUND) for q in rim]; deep_ = [share(q[1:]) for q in halves]
        for k in (0, 1):
            w = np.where((deep_[k] > 0.3) & (deep_[k] > deep_[1 - k]) & ~on_skin)[0]; own = np.where((way[k] < way[1 - k]) & np.isfinite(way[k]))[0]; own = np.setdiff1d(own, rim[1 - k]); own = own[faces_out[own]]
            if not len(own) or not len(w): continue
            t, edge = cKDTree(V[own]), cKDTree(V[rim[k]])
            for _ in range(4):
                d, a = t.query(V[w], k=4); q = 1 / (d + 1e-4); q *= d < ROUND; q /= np.maximum(q.sum(1, keepdims=True), 1e-9); m = (N[own][a] * q[..., None]).sum(1); m /= np.maximum(np.linalg.norm(m, axis=1, keepdims=True), 1e-9)
                up = (((V[w][:, None] - V[own][a]) * N[own][a]).sum(-1) * q).sum(1) + np.minimum(0.5 * edge.query(V[w])[0], UNDER); V[w] -= np.where(d[:, 0] < ROUND, np.maximum(up, 0), 0)[:, None] * m
    return V


def _under(V, D, moved, X, G, q, m, much=None):
    """what has gone in under a cover stays under it: the cover is a bent shell, and a straight way in from its edge came out through it where it bends most (a grey slot in the snapper's cheek near the
    foot of its gill, 27 Dec, once the skin ran in 0.016 instead of 0.009). moved: the points asked; X, G: the cover's edge and which way is in; q, m: the skin's faces round about, middle and
    normal x area. Each point is put UNDER_DEEP (less, close to the edge) below the cover's own face over it; with much (a finished edge with a thickness: how much of one it is at each X) all the way to the edge. -> D"""
    t = cKDTree(X); i = t.query(q)[1]; on = ((q - X[i]) * G[i]).sum(1) > 0      # (the faces on the cover's side of its edge)
    if not on.any() or not len(moved): return D
    c, n = q[on], m[on] / (np.linalg.norm(m[on], axis=1, keepdims=True) + 1e-15); T = V[moved] + D[moved]; i = t.query(T)[1]; run = ((T - X[i]) * G[i]).sum(1); d, k = cKDTree(c).query(T, min(3, len(c)))
    d, k = d.reshape(len(T), -1), k.reshape(len(T), -1); w = 1 / (d + 1e-4); w /= w.sum(1, keepdims=True); N = (n[k] * w[..., None]).sum(1); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-15
    h = (((T[:, None] - c[k]) * n[k]).sum(-1) * w).sum(1); up = np.where(run > 0, np.maximum(h + UNDER_DEEP * (np.clip(run / 0.006, 0, 1) if much is None else 1.0), 0), 0)
    if much is not None: up = np.where((run <= 0) & (run > -EDGE_FOOT), np.clip(h + UNDER_DEEP + 0.5 * run, 0, UNDER_DEEP) * much[i] ** 3, up) * much[i]      # (... and just before the edge it lies lower than the edge: where it stood prouder, the face from there to the first point under the cover cut through the edge, brown dashes, 28 Dec)
    D = D.copy(); D[moved] -= up[:, None] * N; return D


def _drawn(V, VN, faces, tags, D, lip, still):
    """how the body's skin behind a gill slit follows its lip in under the cover: each point goes the mean of its neighbours' way along the skin, from the lip's whole way to none at UNDER_FROM. -> what comes on top of D"""
    e = np.array(sorted({(min(a, b), max(a, b)) for f, t in zip(faces, tags) if t in SKIN_TAGS for a, b in zip(f, f[1:] + f[:1])})); n = len(V)
    A = csr_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), shape=(n, n)); far = cKDTree(V[lip]).query(V)[0]; ok = far < UNDER_FROM
    if len(still):      # (the cover's own side stays: told by the way along the skin. The slit is all but shut, so through the water both its rims are as near: half the clownfish's cover was drawn along and
        L = A.multiply(1); r, c = L.nonzero(); L = csr_matrix((np.linalg.norm(V[r] - V[c], axis=1) + 1e-9, (r, c)), shape=(n, n)); ok &= dijkstra(L, indices=lip, min_only=True, limit=2 * UNDER_FROM) < dijkstra(L, indices=still, min_only=True, limit=2 * UNDER_FROM)      # laid 0.001 in under itself, and the body's skin came out through its lower edge as a row of teeth, 27 Dec)
    ok[lip] = False; ok[still] = False; m = np.where(ok & (np.asarray(A.sum(1)).ravel() > 0))[0]; M = np.zeros_like(V); M[lip] = D[lip]
    if not len(m): return M * 0
    B = A[m]; c = np.asarray(B.sum(1)).ravel()[:, None]; N = VN[m] / (np.linalg.norm(VN[m], axis=1, keepdims=True) + 1e-12)
    for _ in range(80): q = (B @ M) / c; M[m] = q - (q * N).sum(1, keepdims=True) * N
    M[lip] = 0; return M


def _jaws(V, faces, tags, lip, guess):
    """which jaw each vertex of the mouth's rim is of: the rim is one closed loop, cut at its two corners (on each side the vertex furthest back and
    out), and the higher arc is the upper jaw's. (By the skin beside each vertex alone, the last bit of the upper lip, where a small mouth's rim
    doubles back, counted as lower: nothing closed it, and a pinhole stood at the damsel's corner, 22 Dec.) Any other rim keeps the guess."""
    kinds = {}
    for f, t in zip(faces, tags):
        for a, b in zip(f, f[1:] + f[:1]): kinds.setdefault((a, b) if a < b else (b, a), []).append(t)
    nb = {}
    for (a, b), t in kinds.items():
        if 'cavity' in t and any(x in SKIN_TAGS for x in t): nb.setdefault(a, []).append(b); nb.setdefault(b, []).append(a)
    if set(nb) != set(lip.tolist()) or any(len(x) != 2 for x in nb.values()): return guess
    loop = [int(lip[0])]; prev = None
    while True:
        n = next(x for x in nb[loop[-1]] if x != prev); prev = loop[-1]
        if n == loop[0]: break
        loop.append(n)
    if len(loop) != len(lip): return guess
    P = V[loop]; out = P[:, 0] + np.abs(P[:, 2]); ends = [int(np.argmax(np.where(P[:, 2] * s > 0, out, -1e9))) for s in (1, -1)]; i, j = sorted(ends)
    arc = np.zeros(len(loop), bool); arc[i:j + 1] = True
    if P[arc, 1].mean() < P[~arc, 1].mean(): arc = ~arc
    of = dict(zip(loop, np.where(arc, 1.0, -1.0))); return np.array([of[v] for v in lip.tolist()])


def round_rims(C, V0, V):
    """the orbit's rim is round. Its ring in the cage has some 20 vertices where the head's columns happen to meet it, two close together, then a gap of 40 deg:
    cut finer by the rule that runs rows smooth, the line keeps their unevenness, flats and corners round the eye ('the eyeball's outline is cut in facets',
    judge 23 Dec). Each ring round the eye moves from that line onto the smooth one through its own vertices; what lies between two rings goes with both."""
    V = V.copy(); rings = C['openings']['eye_rings']
    for e in C['eyes']:
        c, n = np.asarray(e['c'], float), np.asarray(e['n'], float); own = min(rings, key=lambda r: np.linalg.norm(np.asarray(V0)[r[-2]].mean(0) - c))
        a = np.cross(n, [0, 1.0, 0]); a /= np.linalg.norm(a); b = np.cross(n, a)
        def polar(P): d = P - c; return np.arctan2(d @ b, d @ a), np.hypot(d @ a, d @ b), d @ n
        q, R, h = polar(V); near = np.where((R < 2.2 * e['r']) & (np.abs(h) < 1.2 * e['r']))[0]; rad, off = [], []
        for k, waves in ((-2, RIM_WAVES[0]), (-3, RIM_WAVES[1]), (-4, RIM_WAVES[1])):
            P = np.asarray(V0, float)[own[k]]; t, r, _ = polar(P); basis = lambda t: np.stack([np.ones_like(t)] + [f(j * t) for j in range(1, waves + 1) for f in (np.cos, np.sin)], -1)
            co = np.linalg.lstsq(basis(t), r, rcond=None)[0]; B = P
            for _ in range(3): B = np.stack([0.75 * B + 0.125 * (np.roll(B, 1, 0) + np.roll(B, -1, 0)), 0.5 * (B + np.roll(B, -1, 0))], 1).reshape(-1, 3)      # the line the cuts draw
            tb, rb, _ = polar(B); o = np.argsort(tb); fit = lambda x: basis(x) @ co; at = lambda x: np.interp(x, tb[o], rb[o], period=2 * np.pi)
            rad.append(at(q[near])); off.append(fit(q[near]) - at(q[near]))
        r_ = R[near]; r0, r1, r2 = rad; d0, d1, d2 = off; w = lambda lo, hi: np.clip((r_ - lo) / np.maximum(hi - lo, 1e-9), 0, 1)
        d = np.where(r_ < r1, d0 + (d1 - d0) * w(r0, r1), np.where(r_ < r2, d1 + (d2 - d1) * w(r1, r2), d2 * (1 - w(r2, 1.35 * r2)))) * np.clip(r_ / (0.7 * r0), 0, 1)
        V[near] += d[:, None] * (np.cos(q[near])[:, None] * a + np.sin(q[near])[:, None] * b)
    return V


def _dome(e, rise):
    """the clear eye's height over its rim's plane, e eye radii from its middle (the piece of a ball cage/eye.py dome_mesh makes)."""
    if not rise: return np.zeros_like(e)
    R = (1 + rise * rise) / (2 * rise); return np.sqrt(np.maximum(R * R - np.minimum(e, 1) ** 2, 0)) - (R - rise)


def _over_ball(P, e):
    """how high over the eye's plane the clear ball stands under the points P (past its foot the line it falls away on, BALL_FALL), and its foot there: how far out, how high"""
    c, n = np.asarray(e['c'], float), np.asarray(e['n'], float); e1, e2, _ = eye.frame(n); m = e['shells']['dome']['rings']; D = np.asarray(e['shells']['dome']['V'], float)[:sum(m)].reshape(len(m), m[0], 3) - c
    d = P - c; q, R = np.arctan2(d @ e2, d @ e1), np.hypot(d @ e1, d @ e2); ring = lambda k: tuple(np.interp(q, np.arctan2(D[k] @ e2, D[k] @ e1)[w], v[w], period=2 * np.pi) for w in [np.argsort(np.arctan2(D[k] @ e2, D[k] @ e1))] for v in (np.hypot(D[k] @ e1, D[k] @ e2), D[k] @ n))
    r0, z = ring(0); foot = r0, z; z = z - BALL_FALL * np.maximum(R - r0, 0)      # ring 0 is its foot, the last one the nearest to its top
    for k in range(1, len(m)): r1, z1 = ring(k); in_ = (R < r0); z = np.where(in_, z1 + ((np.clip((R - r1) / np.maximum(r0 - r1, 1e-9), 0, 1)) * (z - z1)), z); r0 = r1
    return z, foot


def orbit_skin(C, V, on_skin, much=1.0, wall=None, brow=None, N=None):
    """the soft skin round the eye: a lip that thickens toward the ball, turns over its edge and lies ON it, more above than below, and a shallow groove where it runs out over the orbit's bone. Without it the skin
    ended flat at a round hole and the ball stood in it like a glass in a drilled plate (Gary 27 Dec: "not just the look, but their surrounding tissue/base"). Living ones (snappers, butterflyfish, batfish, clownfish):
    the skin lies in over the ball above, flush under it, with a small corner toward the snout. wall: the points of the socket's own wall, which goes down behind the ball.
    brow: a shelf of skin over the eye (BROW): its edge runs nearly straight across the top of the ball and stands out over it, so the eye looks out from under it. The bony box of a boxfish or a cowfish ends in one over
    each eye (20 close-ups of each, 28 Dec; Gary: "in real life the brows are a tiny bit more pronounced and cover the top of the eyes").
    N: the skin's own normals: a brow grows out of the skin it stands on, so where the head turns away over the eye (a cowfish's roof) it is a ridge on that, not a loose sheet. -> (V, which points it is made of)"""
    V = V.copy(); made = np.zeros(len(V), bool)
    for e in C['eyes']:
        c, n, r = np.asarray(e['c'], float), np.asarray(e['n'], float), float(e['r']); up = np.array([0, 1.0, 0]); up = up - (up @ n) * n; up /= np.linalg.norm(up); d = V - c; h = d @ n; flat = d - h[:, None] * n; rho = np.linalg.norm(flat, axis=1) / r
        k = np.where(on_skin & (rho < ORBIT_OUT[1]) & (np.abs(h) < 1.2 * r) & (rho > 0.5))[0]
        if not len(k): continue
        way = flat[k] / (rho[k, None] * r); a = way @ up; t = np.clip((a + 0.35) / 1.25, 0, 1); t = t * t * (3 - 2 * t); mix = lambda p: p[0] + (p[1] - p[0]) * t
        fwd = np.cross(up, n) if np.cross(up, n)[0] < 0 else np.cross(n, up); turn = np.arctan2(a, way @ fwd) + 0.35; notch = ORBIT_NOTCH[0] * np.exp(-(turn / ORBIT_NOTCH[1]) ** 2)
        down = np.maximum(-h[k] / r - LEVEL, 0) * (1 if wall is None else ~wall[k]); run = np.where(rho[k] > 1, 1 + np.hypot(rho[k] - 1, down), rho[k] + down)      # how far off the rim along the skin: behind an eye on a turret the skin goes straight down, and all of its wall was drawn in and up as if it were the lip (a row of the skin that runs in over the eye's circle goes on counting its depth there: left off at the circle, the brow had a step in it, two dark scratches over a longhorn cowfish's eye, 1 Jan)
        # (the socket's own wall goes down too, but it hangs on the rim and goes where the rim goes: a hair outside the eye's circle it was taken for skin far off and stayed behind, folded under the brow, longhorn cowfish 1 Jan)
        s = lambda lo, hi: (lambda q: q * q * (3 - 2 * q))(np.clip((run - lo) / (hi - lo), 0, 1)); ball = e['shells'].get('dome'); rise = float((((np.asarray(ball['V'], float) - c) @ n).max()) / r) if ball else 0.0
        lean, crest, end = np.maximum(much * (mix(ORBIT_LEAN) - notch), 0.01), mix(ORBIT_CREST), mix(ORBIT_OUT); lip = much * mix(ORBIT_LIP)
        if brow:
            w = dict(BROW, **brow); up_ = np.sin(np.arctan2(a, way @ fwd) - np.radians(w['turn'])); edge = ((1 - lean) ** -BROW_CORNER + (np.maximum(up_, 0) / (1 - w['over'])) ** BROW_CORNER) ** (-1 / BROW_CORNER)
            q = np.clip((up_ - BROW_FROM[0]) / (BROW_FROM[1] - BROW_FROM[0]), 0, 1); q = q * q * (3 - 2 * q); lean, crest = 1 - edge, crest + (BROW_CREST - crest) * q
        foot = _dome(1 - lean, rise) + ORBIT_SEAT; lip = np.maximum(lip, foot + 0.01); edge_ = s(1.0, crest)
        if brow: lip = lip * (1 - q) + (foot + w['high']) * q; on = np.ones(len(k), bool) if wall is None else ~wall[k]; th = np.arctan2(a, way @ fwd); d_, j = cKDTree(np.stack([np.cos(th[on]), np.sin(th[on])], 1)).query(np.stack([np.cos(th), np.sin(th)], 1), k=min(48, int(on.sum()))); rim_ = np.minimum(rho[k][on][j].min(1), 1.0); edge_ = edge_ * (1 - q) + np.sqrt(np.clip(1 - (1 - np.clip((run - rim_) / (crest - rim_), 0, 1)) ** 2, 0, 1)) * q      # (a brow's edge is as round as it is thick, from the rim itself on, which lies a little inside the eye's own circle: begun at the circle it had a step in it, a row of dark stitches)
        out = (foot + (lip - foot) * edge_) * (1 - s(crest, end)) - much * mix(ORBIT_FOLD[:2]) * np.exp(-((run - ORBIT_FOLD[2]) / ORBIT_FOLD[3]) ** 2)
        go = out[:, None] * n - (lean * (1 - s(1.0, end)))[:, None] * way
        if brow and N is not None:      # (the two ways, out of the skin and along it to the eye, turned with the skin: the edge itself still goes down on to the ball)
            t = cKDTree(V[k]); d_, j = t.query(V[k], k=min(120, len(k)), distance_upper_bound=2.5 * BROW_EVEN * r); on = np.isfinite(d_); g = np.exp(-(np.where(on, d_, 0) / (BROW_EVEN * r)) ** 2) * on
            fall = np.arctan2(np.maximum((N[k] * way).sum(1), 0), np.maximum(N[k] @ n, 0.05)); fall = (g * fall[np.where(on, j, 0)]).sum(1) / g.sum(1) * q * s(1.0, crest)
            up_, in_ = go @ n - foot * np.sin(fall) ** 2 * (1 - s(crest, end)), (go * way).sum(1); go = (up_ * np.cos(fall) - in_ * np.sin(fall))[:, None] * n + (up_ * np.sin(fall) + in_ * np.cos(fall))[:, None] * way
        V[k] += r * go; made[k] = True
        if ball:                 # where the skin falls away behind the eye the ball stood through its own lid (a cowfish's, whose eye is higher than the roof of its box; the front of a squirrelfish's brow): it is laid over the ball there
            on = rho[k] > 1.0 if wall is None else ~wall[k]; o = k[on]; z, foot = _over_ball(V[o], e); q = z + ORBIT_SEAT * r - (V[o] - c) @ n; q = np.maximum(q, 0)
            V[o] += (q * q / (q + ORBIT_SEAT * r) * (1 - s(crest, end))[on])[:, None] * n
            v = V[o] - c; low = foot[1] - v @ n; at = v - (v @ n)[:, None] * n; R = np.linalg.norm(at, axis=1)      # ... and what goes down beside the ball (a turret's wall) goes down outside its foot
            V[o] += (np.maximum(foot[0] + ORBIT_SEAT * r - R, 0) * np.clip(low / (TURRET[0] * r) + 1, 0, 1) * np.exp(-(np.maximum(low, 0) / (TURRET[1] * r)) ** 2) / np.maximum(R, 1e-9))[:, None] * at
    return V, made


def shade(V, VN, m, skin, side):
    """how much of the open water over each point m the fish's own form takes up (0 = none): how high the skin round it stands over its own plane, every way round, less with the distance
    (the square of that height's sine is the share of a flat patch's light it takes: a shallow dip has next to none, a groove much).
    Read off the skin itself. (Before, from how slowly the form's field rose over the point: that field is no true distance, and in front of a blunt snout it rises slowly over a skin with no fold at all:
    a clownfish's bare throat had dark drips on it and every snout a dark ridge, while the grooves round the lips, the eye and the gill cover had next to nothing; faces thread, 23 Dec.)
    skin: the outer skin's faces; side: +1 / -1 for a point of the upper / lower jaw alone: it is not shaded by the lip it meets."""
    f = np.zeros(len(V)); on = np.unique(np.concatenate([np.asarray(q) for q in skin])); W = np.vstack([V[on], [V[list(q)].mean(0) for q in skin]]); of = np.r_[np.sign(side[on]), np.sign([side[list(q)].sum() for q in skin])]
    for j in (-1, 0, 1):
        k = m[np.sign(side[m]) == j]; w = W[(of == 0) | (of == j)] if j else W; T = cKDTree(w)
        for c in np.array_split(k, len(k) // 2000 + 1) if len(k) else ():
            d, i = T.query(V[c], k=min(400, len(w)), distance_upper_bound=FOLD_REACH); ok = np.isfinite(d) & (d > 4e-4); D = w[np.where(ok, i, 0)] - V[c][:, None]; d = np.where(ok, d, FOLD_REACH); n = VN[c]
            a = np.cross(n, np.where(np.abs(n[:, 1:2]) < 0.9, [[0.0, 1.0, 0.0]], [[1.0, 0.0, 0.0]])); a /= np.linalg.norm(a, axis=1, keepdims=True); b = np.cross(n, a)
            way = ((np.arctan2((D * b[:, None]).sum(-1), (D * a[:, None]).sum(-1)) / (2 * np.pi) + 1) * FOLD_WAYS).astype(int) % FOLD_WAYS; high = np.where(ok, np.clip((D * n[:, None]).sum(-1) / d, 0, 1) ** 2 * (1 - (d / FOLD_REACH) ** 2), 0)
            f[c] = np.mean([np.where(way == q, high, 0).max(1) for q in range(FOLD_WAYS)], 0)
    return f


def mates(V, fold, side):
    """of the rims' points in fold (side: +1 the upper lip's, -1 the lower's) the one across from each on the other lip. Toward the mouth's corner nothing holds the two rims to a seam any more: they are one fold,
    and go as one. Each with its own jaw's skin they went past each other, the lower lip's edge out over the upper's by three to five times the hair they lie on each other: a pale splinter at the trevally's
    corner once its mouth opened, a kink in the sergeant major's shut lips (28 Dec)."""
    mate = fold.copy()
    for s_ in (1, -1):
        m, o = side[fold] == s_, fold[side[fold] == -s_]
        if m.any() and len(o): mate[m] = o[cKDTree(V[o] * [1, 0, 1]).query(V[fold[m]] * [1, 0, 1])[1]]
    return mate


def with_covers(grid, form):
    """the mouth's and the gills' rows without a cover's edge to roll, where the record says the gill opening is a bare slit in the skin (a boxfish's, in its shell): its rows stay flat"""
    from ..checks import no_cover
    return dict(grid, covers=[], flat=0) if grid is not None and no_cover(form) else grid


NARE_WALL = (0.3, 1.0)      # DEFAULT (radii of a nostril): a bowl, its floor flat only out to the first; from the second on it is skin. (Flat out to half its width it was a drilled hole with a floor: blind judge, 2 Jan 2027)
NARE_LIP = (0.05, 1.25, 0.5)      # DEFAULT, ESTIMATE by eye on living clownfish (radii): how high its soft rim stands, where it is highest, how wide it is. (0.12 high, 0.4 wide on the clownfish of 2 Jan 2027; on a shiny snapper and wrasse that rim caught the light all round, a white grommet)
NARE_ROUND = 160      # NUM: so many points of the skin round a pair of nostrils say how it runs on across them


def round_pits(C, V0, V, S, on_skin, faces, up):
    """a nostril is a round hole in smooth skin. The cage cuts it into one of its cells with a fan of long thin triangles to the cell's corners; cut finer by the rule that runs rows smooth, pit and fan became one funnel in
    the shape of that cell: a hole drilled into a diamond, pale on one side and dark on the other (every species, 2 Jan 2027). Here every point the pit has a hand in goes onto the skin round it (a sheet bent
    as little as it can be through the points beside the cells), and from there straight in by how near the nostril's middle it lies. Along the
    skin the hole's edge, drawn out toward the cell's corners by the same cuts, goes back onto the circle it has in the cage (V0; its paint lies there),
    and what lies round it goes with it. S: near vertex x cage vertex, up: the cage face each face comes from. -> V"""
    V = np.array(V, float); N = [n for n in C.get('nostrils') or [] if n.get('laid')]; part = lambda vs: S @ np.bincount([int(v) for v in vs], minlength=S.shape[1]).clip(0, 1)
    for side in (1, -1):
        M = [n for n in N if n['side'] == side]
        if not M: continue
        own = (part([v for n in M for v in list(n['rim']) + list(n['floor'])]) > 0.01) & on_skin; q = np.where(own)[0]; b = np.where(on_skin & ~own & (V[:, 2] * side > 0))[0]; b = b[np.argsort(cKDTree(V[q]).query(V[b])[0])[:NARE_ROUND]]
        m = V[b].mean(0); w = np.linalg.svd(V[b] - m)[2][2]; w = w * (np.sign(w[2] * side) or 1); e1 = np.cross([0, 1.0, 0], w); e1 /= np.linalg.norm(e1); X = np.stack([e1, np.cross(w, e1), w], 1); P, B = (V[q] - m) @ X, (V[b] - m) @ X
        h = 0.0
        for n in M:
            r = float(n.get('r_laid') or n['r']); pit = set(map(int, list(n['rim']) + list(n['floor']))); pit = {k for k, f in enumerate(C['faces']) if pit.issuperset(map(int, f))}; in_, out_ = (np.unique(np.concatenate([f for f, k in zip(faces, up) if (int(k) in pit) == a_ and own[f].any()])) for a_ in (True, False))
            ring = P[np.isin(q, np.intersect1d(in_, out_))][:, :2]; own_ = (np.asarray(V0, float)[[int(v) for v in n['rim']]] - m) @ X[:, :2]; c = own_.mean(0); a = np.linalg.eigh(np.cov((own_ - c).T))[1] / np.array(n.get('r_slit') or (r, r)); pol = lambda Q: (np.hypot(*((Q - c) @ a).T), np.arctan2(*((Q - c) @ a).T))
            e, te = pol(ring); o = np.argsort(te); rho, th = pol(P[:, :2]); e = np.interp(th, te[o], e[o], period=2 * np.pi); g = rho / e; u = np.clip((g - 1) / 1.5, 0, 1); new = g * (1 + (e - 1) * u * u * (3 - 2 * u)); P[:, :2] = c + (P[:, :2] - c) * (new / np.maximum(rho, 1e-9))[:, None]; rho = new
            t = np.clip((rho - NARE_WALL[0]) / (NARE_WALL[1] - NARE_WALL[0]), 0, 1); h = h - float(n['depth']) * r / float(n['r']) * (1 - t * t * (3 - 2 * t)) + NARE_LIP[0] * r * np.clip(1 - ((rho - NARE_LIP[1]) / NARE_LIP[2]) ** 2, 0, 1) ** 2
        V[q] = m + np.c_[P[:, :2], h + RBFInterpolator(B[:, :2], B[:, 2], kernel='thin_plate_spline')(P[:, :2])] @ X.T
    return V


def pit_rims(C, V, VN, faces, tags, up):
    """a nostril's edge is a clean one: it wears the way round of the skin outside it alone. With the pit's steep wall counted in, the edge leaned inward and the long thin faces beside it ran from that to the flank's own:
    a dark tail above every nostril (2 Jan 2027). up: the cage face each face comes from. -> (VN, the edges' points)"""
    pits = [set(map(int, list(n['rim']) + list(n['floor']))) for n in C.get('nostrils') or [] if n.get('laid')]; inside = {k for k, f in enumerate(C['faces']) if any(q.issuperset(map(int, f)) for q in pits)}
    if not inside: return VN, np.zeros(0, int)
    out = [f for f, t, k in zip(faces, tags, up) if t in SKIN_TAGS and int(k) not in inside]; rim = np.array(sorted({v for f, k in zip(faces, up) if int(k) in inside for v in f} & {v for f in out for v in f}), int)
    VN = VN.copy(); VN[rim] = vnormals(V, out)[rim]; return VN, rim


def build(C, V0, form, face):
    """-> dict(V, VN, faces, uv, tags, up = the cage face each comes from, S = weights near vertex x cage vertex, stats)."""
    V0 = np.asarray(V0, float); V, faces, uv, tags = V0, [list(f) for f in C['faces']], C['uv'], list(C['ftag'])
    S = identity(len(V), format='csr'); up = np.arange(len(faces)); end = face.end + 0.03
    O = C['openings']; front = {v for r in O.get('cavity_rows', [])[:O.get('mouth_lining_rows', 0) + MOUTH.TONGUE_ROWS] for v in r}; front = {k for k, f in enumerate(faces) if tags[k] == 'cavity' and all(v in front for v in f)}      # (the mouth's front: as many columns as the lips have; and the tongue)
    for cut in (lambda k: True, lambda k: tags[k] in SKIN_TAGS and V[faces[k]][:, 0].min() < end or up[k] in front):
        W, faces, uv, tags, p = _split(V, faces, uv, tags, {k for k in range(len(faces)) if cut(k)}); V = W @ V; S = W @ S; up = up[p]
    V = round_rims(C, V0, V)
    W, faces, uv, tags, p, grid = MOUTH.rows(faces, uv, tags, len(V)); V = W @ V; S = W @ S; up = up[p]
    grid = with_covers(grid, form)
    still = {v for f, t in zip(faces, tags) if t in INNER_TAGS for v in f}       # linings, and the rims they share with the skin
    # what the cage seats by hand is not laid on the form: a nostril's pit goes with the skin round it, the trailing edge and the
    # orbit's lining stay where they are
    pit, seat = np.zeros(len(V0)), np.zeros(len(V0)); pit[[v for n in C.get('nostrils', []) if n.get('laid') for v in list(n['rim']) + list(n['floor'])]] = 1
    seat[[v for e in C.get('tail_edge', []) for v in np.ravel(e).astype(int)]] = 1; seat[[v for r in C['openings']['eye_rings'] for v in r[-1]]] = 1
    held = S @ (seat + pit) > 0.01; held[sorted(still)] = True
    for e in C['eyes']:
        c, n = np.asarray(e['c'], float), np.asarray(e['n'], float); d = V - c; h = d @ n; r = np.linalg.norm(d - h[:, None] * n, axis=1)
        held |= (r < EYE_KEEP * e['r']) & (np.abs(h) < 2 * e['r'])
    A = [(a, b) for f in faces for a, b in zip(f, f[1:] + f[:1])]; A = np.array(A); A = csr_matrix((np.ones(2 * len(A)), (np.r_[A[:, 0], A[:, 1]], np.r_[A[:, 1], A[:, 0]])), shape=(len(V),) * 2)
    A.data[:] = 1; deg = np.maximum(np.asarray(A.sum(1)).ravel(), 1); lost = 0; pinned = S @ seat > 0.5
    skin = {v for f, t in zip(faces, tags) if t in SKIN_TAGS for v in f}; rim = skin; edge, inner = (np.array(sorted(x), int) for x in (still & skin, still - skin))
    near_ = cKDTree(V[edge]).query(V[inner], k=min(6, len(edge))) if len(edge) else None
    def follow(V, D):         # what the linings do when their rims move by D
        out = np.zeros_like(V)
        if near_ is not None: d, k = near_; w = 1 / (d + 1e-4) ** 2; out[inner] = (D[edge][k] * (w / w.sum(1, keepdims=True))[:, :, None]).sum(1) * np.exp(-(d[:, :1] / LINING) ** 2)
        return out
    # the lips shut: the mouth's rim lies on the seam between the two rolls (the cage leaves it standing open by lip_gap, for its own
    # flat lips: seen from half a metre a black slot full of teeth). Which jaw a rim vertex is of: the side its skin lies on
    on_skin = np.zeros(len(V), bool); on_skin[sorted(skin)] = True
    mouth = {v for f, t in zip(faces, tags) if t == 'cavity' for v in f}; lip = np.array(sorted(rim & mouth), int); shut = np.zeros((len(V), 3)); side = np.zeros(len(V))
    if len(lip):
        nb = A[lip].multiply(np.where(np.isin(np.arange(len(V)), sorted(rim - mouth)), 1.0, 0.0)[None]).tocsr(); jaw = np.sign(np.asarray(nb @ V)[:, 1] / np.maximum(np.asarray(nb.sum(1)).ravel(), 1e-9) - V[lip][:, 1])
        for _ in range(6): jaw = np.sign(jaw + 0.6 * (A[lip][:, lip] @ jaw))      # (a rim keeps to one jaw)
        jaw = _jaws(V, faces, tags, lip, jaw)
        T, far, share = face.seam(V[lip], jaw); T = V[lip] + (T - V[lip]) * share[:, None]
        # toward the corner, where the rolls' seam runs out, the two rims meet halfway instead: each on the other's nearest point
        for s_ in (1, -1):
            m, o = jaw == s_, jaw == -s_
            if m.any() and o.sum() > 1: d_, k_ = cKDTree(V[lip][o]).query(V[lip][m]); half = 0.5 * (V[lip][o][k_] - V[lip][m]); half[:, 1] += SEAM * s_ * (d_ > 1e-6); T[m] += half * [0, 1, 0] * (1 - share[m])[:, None]
        keep = far < 0.03; side[lip] = jaw; lip, T, share = lip[keep], T[keep], share[keep]; shut[lip] = T - V[lip]; pinned[lip[share > 0.5]] = True; V[lip] = T
        for _ in range(8): m = (side == 0) & on_skin; side[m] = np.sign((A[m] @ side) * (np.abs(A[m] @ side) > 0))     # ... and the skin beside it belongs to that jaw's roll: the two touch, and a vertex sent out along its normal landed on the other one
        V = V + follow(V, shut)
    W, uv = _ride(V, faces, uv, tags, held | pinned, [lambda P, C=C: np.where(P[:, 0] < end, face.edge(P, C), np.nan) for C in (face.pre, face.rear)]); V = W @ V; S = W @ S
    for reach in REACH:
        N = vnormals(V, faces); D = np.zeros_like(V); go = np.where(~held)[0]; D[go] = snap(V[go], N[go], lambda P: face.sd(P, side[go]), reach, n=SCAN, it=14) - V[go]
        # (a point that finds nothing within reach stays, for it may have been on its way to another lip. One deep under the skin and clear of every rim has only the one
        # way: out, as far as it may, and the next round takes it home. A thin fish's sharp nape is rounded off by the splitting more than the first reach: it stayed a trough, 23 Dec)
        clear = (face.sd(V[go], side[go]) < 0) & (cKDTree(V[edge]).query(V[go])[0] > 2 * reach if len(edge) else True)
        ok = ~held; ok[go] = (np.linalg.norm(D[go], axis=1) < 0.98 * reach) | clear; D[~ok] = 0; lost = int((~ok).sum() - held.sum()); free = np.where(~ok & ~pinned)[0]
        free = free[on_skin[free]]; near_skin = A[free].multiply(on_skin[None]).tocsr(); cnt = np.maximum(np.asarray(near_skin.sum(1)).ravel(), 1)[:, None]
        fold_ = lip[np.isin(lip, free)] if len(lip) else lip; mate = mates(V, fold_, side)
        for _ in range(40):
            D[free] = (near_skin @ D) / cnt        # a rim goes with the skin beside it (finish.snap_to_form's rule) ...
            if len(fold_): D[fold_] = 0.5 * (D[fold_] + D[mate])       # ... and toward the mouth's corner the two lips' rims as one
        if grid is not None:                                       # ... a gill slit's rim in one piece with the skin it ends (where the cover is cut off square, its first rows are that cut: each found a way of its own along its sideways normal, the edge went in front of the row
            for G in grid['covers']: D = MOUTH.with_skin(D, G)     # behind it and later rolled outward: a red crack beside the sergeant major's shut gill and three in the batfish's, 28 Dec)
        D = D + follow(V, D)                                       # ... and the lining with its rim (or it stood through a lip that had moved: a comb of slivers)
        V = V + D
    # (asked here, before the gill cover is laid shut and the eye's lid let out: those are smooth pulls of the skin, and the paint goes with them as it would)
    V = round_pits(C, V0, V, S, on_skin, faces, up)
    laid_ = on_skin & (~held | ((S @ pit > 0.01) & (S @ seat < 0.01) & ~np.isin(np.arange(len(V)), sorted(still))))
    uv, coat = paint_stays(C, V0, V, faces, uv, tags, up, laid_ * (np.clip(cKDTree(V[edge]).query(V)[0] / SHORE, 0, 1) if len(edge) else 1.0))
    under = []; G = _gill_shut(V, vnormals(V, faces), faces, tags, under); V = V + G + follow(V, G)
    # where a face still looks the wrong way (the snapper's mouth corner: rows crowd in where two lips meet) the vertices round it slide along the
    # form to even places
    sf = np.array([k for k, t in enumerate(tags) if t in SKIN_TAGS and len(faces[k]) == 4]); Q = np.array([faces[k] for k in sf]); near_skin = A.multiply(on_skin[None]).tocsr(); cnt = np.maximum(np.asarray(near_skin.sum(1)).ravel(), 1)[:, None]
    for _ in range(EVEN):
        q = V[Q].mean(1); n = np.cross(V[Q[:, 2]] - V[Q[:, 0]], V[Q[:, 3]] - V[Q[:, 1]]); m = (q[:, 0] < end) & (np.abs(face.sd(q)) < 0.01); bad = np.where(m)[0]; j = np.sign(side[Q[bad]].sum(1)); bad = bad[(n[bad] * grad(lambda P: face.sd(P, np.tile(j, len(P) // len(j))), q[bad])).sum(1) < 0]
        if not len(bad): break
        z = np.zeros(len(V)); z[Q[bad].ravel()] = 1
        for _ in range(2): z = np.maximum(z, (near_skin @ z > 0) * 1.0)
        z = np.where((z > 0) & ~held)[0]
        if not len(z): break          # (all of it seated by hand: nothing may slide)
        for _ in range(6):
            V[z] += 0.5 * ((near_skin[z] @ V) / cnt[z] - V[z]); s_ = face.sd(V[z], side[z]); P = V[z] - s_[:, None] * grad(lambda P: face.sd(P, np.tile(side[z], len(P) // len(z))), V[z]); on_ = face.sd(P, side[z])
            V[z] = np.where(((on_ * s_ < 0) & (np.abs(on_) > 0.25 * np.abs(s_)))[:, None], V[z], P)      # (a step that lands as far off on the other side crossed a jump of the field, and the skin is where it was: a dimple by beryx's great eye)
    gum, tq = None, np.full((len(V), 2), np.nan)
    if grid is not None and len(lip):
        jaw = side[grid['inside'][0]]; k_ = np.where(jaw != 0)[0]; jaw = np.array([jaw[k_[np.argmin(np.minimum(np.abs(k_ - i), len(jaw) - np.abs(k_ - i)))]] for i in range(len(jaw))]); V = MOUTH.round_lips(face, V, grid['skin'], jaw, grad); V = MOUTH.even_throat(V, faces, tags, grid['inside']); V, gum = MOUTH.lay(face, V, grid['inside'], jaw); V, tq = MOUTH.tongue(V, sorted({v for f, t in zip(faces, tags) if t == 'cavity' for v in f}), gum, float(face.M[:, 0].max())); V = MOUTH.even_throat(V, faces, tags, grid['inside'], MOUTH.IN_ROWS, MOUTH.TONGUE_EVEN)
    core = np.full_like(V, np.nan); shaped = np.zeros(len(V), bool); edges = []      # skin that is given its own shape after the form's: a gill cover's rolled edge (core: the middle of its roll) and the lips' faces that lie on each other
    if grid is not None: shaped[np.ravel(grid['skin'][1:MOUTH.LIP_ROWS[0]])] = True
    if grid is not None and grid['covers']:
        # (which way is out there: by the skin beyond the fringe. By all the faces round a point the square cut end of a cover, a blade a hair from its skin's row, tipped it over by up to 90 degrees, and the roll lay
        # on its side: its rim came up through the cover, a sunlit rose splinter in the clownfish's white bar, 28 Dec. By the faces at the point alone, where a cover's margin is cut in splinters a hair wide, it did the same:
        # the squirrelfish's lining lay open in a dark patch just ahead of its cover's lower edge)
        fringe = set(np.concatenate([np.ravel(np.asarray(G)[:-1]) for G in grid['covers']]).tolist()); out_ = _flank(V, [f for f, t in zip(faces, tags) if t in SKIN_TAGS and not fringe & set(f)], sorted(fringe | {v for G in grid['covers'] for v in np.ravel(np.asarray(G)[-1]).tolist()}), vnormals(V, faces))
        V1, edge_, turned, rolled_ = MOUTH.roll_covers(V, out_, grid['covers'], under, sorted(skin)); uv = MOUTH.wear(faces, uv, grid['covers'], turned)
        # (and no roll stands out of the head: where the throat turns in under a snout, the way down is not the flank's, and a foxface's edge stood 0.23 % out. It goes in as one, or its rows lie flat on each other, 29 Dec)
        for G in grid['covers']:
            G = np.asarray(G)[:-1, ~np.isin(np.asarray(G)[0], under)]
            for _ in range(3):
                if not G.size: break
                d_ = face.sd(V1[G.ravel()]).reshape(G.shape); top_ = d_.argmax(0); c_ = np.arange(G.shape[1]); over_ = np.maximum(d_[top_, c_] - 0.9 * SHAPED[0], 0); w_ = np.where(over_ > 0)[0]
                if not len(w_): break
                go_ = -over_[w_, None] * grad(face.sd, V1[G[top_[w_], w_]]); ids_, k_ = np.unique(G[:, w_], return_index=True); V1[ids_] += np.tile(go_, (len(G), 1, 1)).reshape(-1, 3)[k_]
        V = V1 + follow(V, np.where(on_skin[:, None], V1 - V, 0))
        if edge_ is not None and len(under):      # ... and what lies under it is laid under it again as it is now: it was laid there before the cover took the form's relief and its edge, and came through in a brown patch (snapper, 28 Dec)
            Q = np.array([f[:4] if len(f) > 3 else list(f) + [f[2]] for f, t in zip(faces, tags) if t in SKIN_TAGS]); q = V[Q].mean(1); lo, hi = edge_[0].min(0) - 2 * ROUND, edge_[0].max(0) + 2 * ROUND; Q = Q[((q > lo) & (q < hi)).all(1)]
            # whose skin a point is, the cover's or the body's: the one it is nearer to along the skin (past the slit's ends the two are one). Taken for the cover's own, a row of the body that ends just inside the edge stayed out: a brown streak
            e_ = np.concatenate([Q[:, [0, 1]], Q[:, [1, 2]], Q[:, [2, 3]], Q[:, [3, 0]]]); e_ = e_[e_[:, 0] != e_[:, 1]]; A_ = csr_matrix((np.linalg.norm(V[e_[:, 0]] - V[e_[:, 1]], axis=1) + 1e-9, (e_[:, 0], e_[:, 1])), shape=(len(V),) * 2)
            own_ = list(under); edges = [np.asarray(G)[:, ~np.isin(G[0], under)] for G in grid['covers']]; rolled, cover = (np.unique(np.concatenate([np.ravel(w_) for w_ in G])) for G in ([G[:-2] for G in edges], [G[-1] for G in edges])); cover = np.setdiff1d(cover, under)      # (the fringe goes round the whole slit: only its columns on the cover's side are the cover's)
            to = [dijkstra(A_.maximum(A_.T), directed=False, indices=w_, min_only=True, limit=4 * ROUND) for w_ in (cover, np.array(sorted(set(under)), int))]; body = to[1] < to[0]; body[rolled] = False; u_ = np.where(body)[0]
            mine = ~body; mine[rolled] = False; Q = Q[mine[Q].all(1)]; q = V[Q].mean(1); m = np.cross(V[Q[:, 2]] - V[Q[:, 0]], V[Q[:, 3]] - V[Q[:, 1]])
            for _ in range(3): D = _under(V, np.zeros_like(V), u_, edge_[0], edge_[1], q, m, edge_[2]); V = V + D + follow(V, D); k_ = cKDTree(edge_[0]).query(V[u_])[1]; went = np.linalg.norm(D[u_], axis=1) > 1e-5; behind = ((V[u_] - edge_[0][k_]) * edge_[1][k_]).sum(1) > 0; shaped[np.setdiff1d(u_[went & ~behind], under)] = True; under += u_[went & behind].tolist()
            for G in edges: shaped[np.ravel(G[:-1])] = True; core[np.ravel(G)] = np.tile(0.5 * (V[G[0]] + V[G[-1]]), (len(G), 1))
            V1 = MOUTH.close_ends(V, grid['covers'], own_, face.sd, grad); V1 = MOUTH.even_ends(V1, grid['covers'], own_, [f for f, t in zip(faces, tags) if t in SKIN_TAGS], face.sd, grad, turned); V = V1 + follow(V, np.where(on_skin[:, None], V1 - V, 0))
    # a lining lies under the skin: at the narrow foot of the gill slit it is a hair behind the sheet the form has moved, and stood through it in a
    # comb of slivers
    if len(edge) and len(inner):
        far = near_[0][:, 0]; w = inner[(far < LINING) & (V[inner][:, 0] < end)]; own = np.setdiff1d(edge, under); deep = np.minimum(0.5 * cKDTree(V[own if len(own) else edge]).query(V[w])[0], UNDER)      # (from the edges that lie open: the body's lip, tucked in under the cover, is itself under the skin. Counted too, it let the cover's lining lie a hair under the cover, and as the throat dropped it came through: a dark speck, snapper, 26 Dec)
        if grid is not None and grid['covers']:      # (where the skin's next row lies far from a cover's edge the skin between is one long flat face, a chord under the form's curve: the lining behind it goes as much deeper)
            E_, K_ = (np.concatenate([V[np.asarray(G)[r_][np.asarray(t_) > 0]] for G, t_ in zip(grid['covers'], turned)]) for r_ in (0, -1)); d_, k_ = cKDTree(E_).query(V[w]); long_ = np.linalg.norm(K_ - E_, axis=1)[k_]; deep = deep + SLACK * np.clip(1 - d_ / np.maximum(1.5 * long_, 1e-9), 0, 1) * long_
        for _ in range(4): V[w] -= np.maximum(face.sd(V[w]) + deep, 0)[:, None] * grad(face.sd, V[w])
        V = _beneath(V, faces, tags, S, C['openings'].get('gill_rows') or [], on_skin, grad(face.sd, V))
    much = float(getattr(form, 'EY', {}).get('soft', 1.0)); eyed = np.zeros(len(V), bool)
    floor = np.zeros(len(V0)); floor[[v for r in C['openings']['eye_rings'] for v in r[-1]]] = 1
    if much > 0: V, eyed = orbit_skin(C, V, on_skin, much, S @ floor > WALL, getattr(form, 'EY', {}).get('brow'), vnormals(V, [f for f, t in zip(faces, tags) if t in SKIN_TAGS]))
    held = held | eyed; VN = vnormals(V, faces)
    # a slit's rim is skin and wears the skin's own way round. Shared with the lining behind it, which looks the other way, a rim that lies flat at the slit's two ends faced inward beside a row that faces out,
    # and the light in between ran over one thin face from dark to white: a bright splinter at both ends of every shut gill (moon wrasse and trevally from very near, 28 Dec)
    if grid is not None and grid['covers']:
        rim_ = np.unique(np.concatenate([np.asarray(G)[0] for G in grid['covers']])); VN[rim_] = vnormals(V, [f for f, t in zip(faces, tags) if t in SKIN_TAGS])[rim_]
        # (where the roll has shrunk to nothing its rows lie on one another, and their own faces, a hair across, know no direction: there they take the skin's beside them)
        for G, full_, w_ in zip(grid['covers'], turned, rolled_):
            G = np.asarray(G); j_ = np.where((full_ > 0) & (w_ < 0.4))[0]
            for r_ in range(len(G) - 1): q_ = np.clip(w_[j_] / 0.4, 0, 1)[:, None]; N_ = VN[G[r_, j_]] * q_ + VN[G[-1, j_]] * (1 - q_); VN[G[r_, j_]] = N_ / np.maximum(np.linalg.norm(N_, axis=1, keepdims=True), 1e-12)
    lit = np.unique(np.concatenate([np.ravel(np.asarray(G)[:-1]) for G in grid['covers']])).astype(int) if grid is not None and grid['covers'] else np.zeros(0, int)      # the skin's points whose way round is given here: what packs the mesh takes it from VN and not from the faces (blender/lights.py)
    VN, pits_ = pit_rims(C, V, VN, faces, tags, up); lit = np.union1d(lit, pits_).astype(int)
    m = np.where(on_skin & (~held | eyed))[0]; m = m[V[m, 0] < end + 0.05]
    fold = shade(V, VN, m, [faces[k] for k, t in enumerate(tags) if t in SKIN_TAGS], side)
    # the last row before a rim turns with the rim: a ridge, not a fold, and thinner than a texel (a comb of dashes behind the damsel's gill cover, 22 Dec):
    # it takes the shade of the skin beside it
    free_ = np.zeros(len(V)); free_[m] = 1; rim = m[np.asarray(A[m] @ (held & ~eyed & on_skin).astype(float)).ravel() > 0]
    if edges: rim = np.union1d(rim, np.concatenate([G[-1] for G in edges])); free_[np.concatenate([np.ravel(G) for G in edges])] = 0      # (a gill cover's too, whose edge has rows of its own: where the cage cuts the cover off square its last row lies on the cut, faces the body and stood in full shade: a dark thread along the clownfish's shut gill, 28 Dec)
    free_[rim] = 0
    fold[rim] = np.asarray(A[rim] @ (free_ * fold)).ravel() / np.maximum(np.asarray(A[rim] @ free_).ravel(), 1)
    for G in edges: fold[G[:-1]] = fold[G[-1]]      # (... and so do the rows of its roll)
    _, d, w = face.seam(V[m], side[m]); fold[m] = np.clip(FOLD_GAIN * fold[m] + LIP_LINE[0] * w * np.exp(-(d / (LIP_LINE[1] * face.rm)) ** 2), 0, 1) * face.quiet(V[m]); fold[m] = np.maximum(fold[m], face.line(V[m])); fold[under] = np.minimum(fold[under], UNDER_SHADE)      # ... and the line where the lips meet
    for G in edges: fold[G[:-1]] = fold[G[-1]]      # (once more: the lines drawn on a head by where a point lies ran over the turned rows in full black, single dots of it along the shut gill like stitches, clownfish and bluefin trevally from very near, 28 Dec)
    shut = np.zeros(len(V)); shut[m] = fold[m] * w * np.exp(-(d / (LIP_SHUT * face.rm)) ** 2); fold = fold - shut      # (the two lips' shade on each other goes as they part: the engine lays it on, COLOR.g)
    T = C.get('teeth') or {}; teeth, grown = np.zeros((0, 3)), None
    if T.get('F'):
        if gum is None: teeth = seat_teeth(face, T['V'], T['of'])
        else: grown = TEETH.grow(V, face.form.rec['dentition'], gum, face.form.rec['dentition']['f'], lambda P: _tooth_depth(face, P)[0]); teeth = grown['V'][grown['H'] >= 0]
    seam = np.array(sorted({v for f, t in zip(faces, tags) if t == 'cavity' for v in f} & {v for f, t in zip(faces, tags) if t in SKIN_TAGS for v in f}), int)
    if grid is not None: uv = MOUTH.lip_coat(V, faces, uv, tags, grid); uv, tags = MOUTH.turn_in(V, faces, uv, tags, grid)
    faces, uv = along_the_folds(V, VN, faces, uv)
    if grid is not None and grid['covers']: faces, uv, tags, k_ = off_the_rim(faces, uv, tags, set(rim_.tolist())); up = up[k_]
    R = dict(lit=lit, gum=gum, grown=grown, tongue=tq, lip_shut=shut, lip_in=np.zeros(len(V)) if grid is None else MOUTH.lip_in(V, grid), seam=seam, teeth=teeth, V=V, VN=VN, fold=fold, faces=faces, uv=uv, tags=tags, up=up, S=S, held=held, shaped=shaped, core=core, side=side, under=np.array(sorted(set(under)), int))
    R['stats'] = dict(covers_flat=0 if grid is None else grid['flat'], faces=len(faces), tris=sum(len(f) - 2 for f in faces), lost=lost, coat=coat, **audit(C, R, face)); return R


SHORE = 0.012          # NUM (x the fish's length): from the lips, the gill slit's edges and the eye's rim out to here a point goes only part of the way back to its paint: over the slit lies the map of the other shore

STUCK = 1e-4          # NUM (x the fish's length): a point that ends farther than this from its place on the painted patches has lost its way


FILM_TURN = 80.0      # (radians in a body length) = engine/godot/fish/creature_school.gdshader FILM_TURN: a form that turns tighter than this carries a clean wet line
FILM_EVEN = 0.0015      # DEFAULT (SL): how evenly the turn is read: finer than a lip's edge, coarser than the small triangles round a nostril


FILM_PIT = (2.0, 0.15)   # DEFAULT (radii of a nostril, share): so far round a nostril the clean line is only this strong


def film_tight(V, VN, faces, tags, per=1.0, pits=()):
    """how tightly the skin turns at each point, 0 = a flank .. 1 = an edge: where the wet film on it mirrors a clean line. The game read this off each triangle by itself, and round a nostril, where they are small and
    uneven, one mirrored the lamp and the next did not: a torn white fringe (hawkfish and foxface from very near, 29 Dec). per: the fish's whole length (SL).
    pits: the nostrils (cage.json nostrils {side, x, y, r}). The game draws the lamp in the film as a line of one breadth; on a rim as fine as a hair that is a white crumb under every nostril, where a living one's glint is
    too small to see (blind judge on trevally and moon wrasse, 1 Jan)"""
    F = [f for f, t in zip(faces, tags) if t in SKIN_TAGS]; i, j = np.array([(f[a], f[a - 1]) for f in F for a in range(len(f))]).T; n = len(V); dp, dn = np.linalg.norm(V[i] - V[j], axis=1), np.linalg.norm(VN[i] - VN[j], axis=1)
    way = np.bincount(np.r_[i, j], np.r_[dp, dp], n); k = np.nonzero(way > 0)[0]; turn = np.bincount(np.r_[i, j], np.r_[dn, dn], n)[k] / way[k]; big = (way[k] / np.bincount(np.r_[i, j], minlength=n)[k]) ** 2      # (each point counts by the skin it stands for)
    d, q = cKDTree(V[k]).query(V[k], k=min(64, len(k)), distance_upper_bound=3 * FILM_EVEN); on = np.isfinite(d); q = np.where(on, q, 0); w = np.exp(-(np.where(on, d, 0) / FILM_EVEN) ** 2) * on * big[q] * ((VN[k][:, None] * VN[k][q]).sum(2) > 0)
    out = np.zeros(n); out[k] = (w * turn[q]).sum(1) / np.maximum(w.sum(1), 1e-30) * per; tight = 1 - 1 / (1 + (out / FILM_TURN) ** 4)
    for p in pits: d = np.where(V[:, 2] * p['side'] > 0, np.hypot(V[:, 0] - p['x'], V[:, 1] - p['y']) / p['r'], np.inf); u = np.clip(d - FILM_PIT[0], 0, 1); tight = tight * (FILM_PIT[1] + (1 - FILM_PIT[1]) * u * u * (3 - 2 * u))
    return tight


def paint_stays(C, V0, V, faces, uv, tags, up, free):
    """the corners' places on the map, led back to where the coat was painted. A map is painted on the cage as it stands, each of its faces a flat patch; the close-up level's points are then laid on the
    form and even out as they go, up to half a percent of the fish along its skin, while their places on the map stood still: the paint slid with them, at a line where wide cage faces meet narrow ones
    all at once, and a round black spot beside a boxfish's eye had a nick in it (28 Dec 2026). So each point asks where on the painted patches it lies now (its foot on them, walked over the map, for
    the next patch may be stretched otherwise) and takes that place. A corner on the map's seam stays, so does every point the cage seats by hand (free 0; between 0 and 1 = so much of the way); where a face would turn
    over, its corners go only part of the way."""
    tri = [(k, i) for k, t in enumerate(C['ftag']) if t in SKIN_TAGS for i in range(1, len(C['faces'][k]) - 1)]; pick = lambda A: np.array([[A[k][0], A[k][i], A[k][i + 1]] for k, i in tri], float)
    X, U = V0[pick(C['faces']).astype(int)], pick(C['uv']); B = np.stack([U[:, 1] - U[:, 0], U[:, 2] - U[:, 0]], 2); det = B[:, 0, 0] * B[:, 1, 1] - B[:, 0, 1] * B[:, 1, 0]; ok = np.abs(det) > 1e-14; X, U, B = X[ok], U[ok], np.linalg.inv(B[ok]); T = np.stack([X[:, 1] - X[:, 0], X[:, 2] - X[:, 0]], 2) @ B      # (T: a step on the map -> a step on the patch)
    back = np.linalg.pinv(T); find = cKDTree(U.mean(1)); size = np.linalg.norm(U - U.mean(1)[:, None], axis=2).max(1)
    def patch(q):      # which patch of the map a place lies on, and how far outside it (0 = on it)
        k = find.query(q, k=min(24, len(U)))[1]; b = np.einsum('nkij,nkj->nki', B[k], q[:, None] - U[k][:, :, 0]); out = np.maximum(np.maximum(-b[..., 0], -b[..., 1]), b.sum(-1) - 1).clip(0); out = out + 1e3 * (np.linalg.norm(q[:, None] - U[k].mean(2), axis=2) > 1.01 * size[k]) * (out > 1e-6); j = out.argmin(1); n = np.arange(len(q)); return k[n, j], out[n, j]
    at = {}
    for k, f in enumerate(faces):
        if tags[k] in SKIN_TAGS:
            for i, v in enumerate(f): at.setdefault(v, []).append((k, i))
    own = {v: np.array([uv[k][i] for k, i in c], float) for v, c in at.items() if free[v]}; v = np.array([w for w, q in own.items() if np.ptp(q, 0).max() < 1e-9], int)
    if not len(v): return uv, dict(slid=0.0, left=0.0, short=0, of=0)
    q0 = np.array([own[w][0] for w in v]); q = q0.copy(); P = V[v]; k, out = patch(q); good = out < 1e-3; foot = lambda q, k: X[k][:, 0] + np.einsum('nij,nj->ni', T[k], q - U[k][:, 0]); far0 = _along(P - foot(q, k), T[k]); far = far0.copy()
    step = np.ones(len(q))
    for _ in range(24):      # (from a narrow patch into a wide one a whole step goes far too far: then half of it)
        m = np.where(good & (far > 1e-5) & (step > 0.01))[0]
        if not len(m): break
        q1 = q[m] + step[m, None] * np.einsum('nij,nj->ni', back[k[m]], P[m] - foot(q[m], k[m])); k1, out = patch(q1); f1 = _along(P[m] - foot(q1, k1), T[k1]); go = (out < 1e-3) & (f1 < far[m]); w = m[go]; q[w], k[w], far[w] = q1[go], k1[go], f1[go]; step[m] = np.where(go, np.minimum(2 * step[m], 1.0), 0.5 * step[m])
    m = np.where(good & (far > STUCK))[0]
    if len(m):      # one that began right on the edge between two patches and was sent over it from the wrong one finds no way on: it looks at every patch about it instead (three stood still in a row that went, and the spot at the root of the boxfish's tail had teeth)
        near_ = find.query(q0[m], k=min(48, len(U)))[1]; w = _nearest(P[m][:, None], X[near_]); d = np.linalg.norm(np.einsum('nki,nkic->nkc', w, X[near_]) - P[m][:, None], axis=2); j = d.argmin(1); n = np.arange(len(m)); k1 = near_[n, j]
        q1 = np.einsum('ni,nic->nc', w[n, j], U[k1]); f1 = _along(P[m] - foot(q1, k1), T[k1]); go = f1 < far[m]; w = m[go]; q[w], k[w], far[w] = q1[go], k1[go], f1[go]
    way = np.zeros((len(V), 2)); way[v] = q - q0; lost = np.zeros(len(V), bool); lost[v] = far > STUCK
    if lost.any() and not lost[v].all():      # (and one with no foot on any patch, over a ridge between two, goes as the points round it go)
        i, j = np.array([(f[a], f[a - 1]) for k, f in enumerate(faces) if tags[k] in SKIN_TAGS for a in range(len(f))]).T; there = np.zeros(len(V), bool); there[v] = True; m = there[i] & there[j]; i, j = i[m], j[m]; A = csr_matrix((np.ones(2 * len(i)), (np.r_[i, j], np.r_[j, i])), shape=(len(V),) * 2)[lost]; known = there & ~lost
        for _ in range(60):
            n = np.asarray(A @ known.astype(float)).ravel(); q_ = np.asarray(A @ (way * known[:, None])); w = np.where(lost)[0][n > 0]; way[w] = q_[n > 0] / n[n > 0, None]; known[w] = True
    go = np.zeros(len(V)); go[v] = np.asarray(free, float)[v]; turn = lambda u: 0.5 * float((u[:, 0] * np.roll(u[:, 1], -1) - u[:, 1] * np.roll(u[:, 0], -1)).sum()); ks = [k for k, t in enumerate(tags) if t in SKIN_TAGS and go[faces[k]].any()]; own = {k: np.asarray(uv[k], float) for k in ks}; area = {k: turn(own[k]) for k in ks}
    laid = lambda k: own[k] + go[faces[k], None] * way[faces[k]]
    for n in range(40):      # (where a face would turn over its corners go half as far, and half again: the lid's edge stands on another curve than the painted one)
        bad = [k for k in ks if turn(laid(k)) * area[k] <= 0.04 * area[k] ** 2]
        if not bad: break
        go[sorted({w for k in bad for w in faces[k]})] *= 0.5 if n < 12 else 0.0
    uv = list(uv)
    for k in ks: uv[k] = laid(k)
    m = go[v] == 1; p99 = lambda a: round(float(np.percentile(a, 99)) * 100, 3) if len(a) else 0.0; return uv, dict(slid=p99(far0[m]), left=p99(far[m]), short=int((~m).sum()), of=len(v))      # (% of the fish; short: those that went less than the whole way)


def _nearest(P, X):
    """the place on each triangle X (..., 3 corners, 3) nearest to the point P (..., 3), as shares of its corners (..., 3)"""
    e = np.stack([X[..., 1, :] - X[..., 0, :], X[..., 2, :] - X[..., 0, :]], -2); g = np.einsum('...ic,...jc->...ij', e, e); r = np.einsum('...ic,...c->...i', e, P - X[..., 0, :]); det = np.maximum(g[..., 0, 0] * g[..., 1, 1] - g[..., 0, 1] ** 2, 1e-30)
    s, t = (g[..., 1, 1] * r[..., 0] - g[..., 0, 1] * r[..., 1]) / det, (g[..., 0, 0] * r[..., 1] - g[..., 0, 1] * r[..., 0]) / det; best = np.stack([1 - s - t, s, t], -1); far = np.where(best.min(-1) >= 0, -1.0, np.inf)
    for i, j in ((0, 1), (1, 2), (2, 0)):      # (outside it: the nearest place on one of its edges)
        d = X[..., j, :] - X[..., i, :]; u = np.clip(((P - X[..., i, :]) * d).sum(-1) / np.maximum((d * d).sum(-1), 1e-30), 0, 1); w = np.zeros(best.shape); w[..., i], w[..., j] = 1 - u, u; f = np.linalg.norm(X[..., i, :] + u[..., None] * d - P, axis=-1); m = f < far; best[m], far[m] = w[m], f[m]
    return best


def _along(d, T):
    """how long the steps d (n, 3) are along the patches T (n, 3, 2)"""
    n = np.cross(T[:, :, 0], T[:, :, 1]); n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]; return np.linalg.norm(d - (d * n).sum(1)[:, None] * n, axis=1)


def fold_map(R, skip, n):
    """the skin's shade in its folds laid out on its map (the picture's own rows, 0 .. 1), of every face but those with a tag in skip: the ones without a fold too. Left out for speed they were empty map, and the
    margin that is drawn round what is on it, six texels wide, ran out over them: a row of dark stitches in the clownfish's white bar beside its gill cover, 28 Dec."""
    from ..maps import raster, dilate
    tri, tuv = [], []
    for f, u, t in zip(R['faces'], R['uv'], R['tags']):
        if t in skip: continue
        u = np.asarray(u)
        for i in range(1, len(f) - 1): tri.append([f[0], f[i], f[i + 1]]); tuv.append(u[[0, i, i + 1]])
    d, _, _, on = raster(tri, tuv, np.repeat(np.asarray(R['fold'])[:, None], 3, 1), R['VN'], n); return np.clip(dilate(np.nan_to_num(d), on >= 0, 6)[::-1, :, 0], 0, 1)


def off_the_rim(faces, uv, tags, rim):
    """a lining's many-cornered face, where the fine rim of a gill slit meets the coarse throat, cut into triangles that all reach a point inside: cut across three points of the rim one of them lies in the rim
    itself, and where that bends inward it filled the bend, sunlit rose in front of the skin (moon wrasse's shut gill, 28 Dec). -> faces, uv, tags, the face each comes from"""
    out = ([], [], [], [])
    for i, (f, u, t) in enumerate(zip(faces, uv, tags)):
        inner = [k for k, v in enumerate(f) if v not in rim]; n = len(f)
        if t != 'gill' or n < 5 or not inner or n - len(inner) < 3: cut = [range(n)]
        else: c = max(inner, key=lambda k: min(min((k - j) % n, (j - k) % n) for j in range(n) if f[j] in rim)) if len(inner) > 2 else inner[len(inner) // 2]; cut = [(c, (c + k) % n, (c + k + 1) % n) for k in range(1, n - 1)]
        for q in cut: out[0].append([f[k] for k in q]); out[1].append([u[k] for k in q]); out[2].append(t); out[3].append(i)
    return out


def along_the_folds(V, VN, faces, uv):
    """the quads turned so that their first corner's diagonal, along which a quad is cut in two when it is drawn, joins the two corners whose normals are
    nearer: along a crease or a roll, not over it. Cut over it, every second quad of the groove behind a lip caught the light at another place, and the wet
    shine ran beside the mouth as a jagged line (trevally, clownfish)."""
    k = np.array([i for i, f in enumerate(faces) if len(f) == 4])
    if not len(k): return faces, uv
    Q = np.array([faces[i] for i in k]); n = VN[Q]; a, b = (n[:, 0] * n[:, 2]).sum(1), (n[:, 1] * n[:, 3]).sum(1)
    flat = lambda i, j, l: np.cross(V[Q[:, j]] - V[Q[:, i]], V[Q[:, l]] - V[Q[:, i]]); whole = (flat(1, 2, 3) * flat(1, 3, 0)).sum(1) > 0      # (never the diagonal outside a quad with a dent)
    turn = set(k[(b > a + 1e-6) & whole].tolist()); one = lambda q: list(q[1:]) + list(q[:1])
    return [one(f) if i in turn else f for i, f in enumerate(faces)], [one(u) if i in turn else u for i, u in enumerate(uv)]


def _tooth_depth(face, V):
    """how far points of the teeth stand forward of TOOTH_IN behind the seam (> 0: too far out), and the way out of the mouth there."""
    q = V * [1, 1, 0] + np.abs(V[:, 2:]) * [0, 0, 1]; k = cKDTree(face.M).query(q)[1]; N = face.N[k]
    return ((q - face.M[k]) * N).sum(1) + 0.8 * np.minimum(face.ru, face.rl)[k] + TOOTH_IN, N


def seat_teeth(face, V, of):
    """the teeth behind the closed lips: each tooth, whole, moves straight in until all of it is TOOTH_IN behind the seam (the plain level's teeth
    stand for flat lips; the rolls curl in past them, and the tips stood through the lip line as a row of dark dots). -> V"""
    V = np.array(V, float); of = np.asarray(of)
    n = of.max() + 1
    for _ in range(8):          # the way in turns with the seam (a wide mouth's side teeth): one move is not always enough
        need, N = _tooth_depth(face, V); most = np.full(n, -1e9); np.maximum.at(most, of, need)
        if most.max() <= 1e-6: break
        worst = np.zeros(n, int); m = need >= most[of] - 1e-12; worst[of[m]] = np.where(m)[0]
        V = V - np.maximum(most, 0)[of, None] * N[worst[of]] * np.where(V[:, 2:] < 0, [1, 1, -1], [1, 1, 1])
    return V


def audit(C, R, face):
    """what the near level is held to (checks NL1), measured on the mesh itself: how far its skin lies off the form, skin faces that look the
    wrong way, open edges the cage does not have (a seam between fine and coarse), how far the closed lips stand apart."""
    V, faces, tags = R['V'], R['faces'], R['tags']; own = R.get('shaped', np.zeros(len(V), bool)); go = ~R['held'] & ~own; off = np.abs(face.sd(V[go], R['side'][go]))
    # (a point far off is one that has no skin of the form within OFF_FAR up or down its facing: the field's own number jumps where a great eye's mound is cut off at the crown, and read 0.9 % beside the skin, beryx)
    s_ = R['side'][go]; out_, in_ = (np.sign(face.sd(V[go] + q * OFF_FAR * R['VN'][go], s_)) for q in (1, -1)); lost_ = (off > OFF_FAR) & (out_ == in_)
    hid = np.zeros(len(V), bool); hid[R.get('under', [])] = True; lost_ &= ~hid[go] | (out_ > 0)      # (what has gone in under a shut gill cover lies under the form on purpose, as deep as the cover is thick: out there it would stand through the cover, and that is the fault)
    sk = [f for f, t in zip(faces, tags) if t in SKIN_TAGS and not R['held'][f].any()]; c = np.array([V[f].mean(0) for f in sk]); n = np.array([np.cross(V[f[2]] - V[f[0]], V[f[-1]] - V[f[1]]) if len(f) > 3 else np.cross(V[f[1]] - V[f[0]], V[f[2]] - V[f[0]]) for f in sk])
    way = np.array([V[f].mean(0) - R['core'][f].mean(0) if 'core' in R and own[f].any() else [np.nan] * 3 for f in sk]); roll = np.isfinite(way).all(1)      # (a rolled edge looks away from the middle of its roll)
    j = np.array([np.sign(R['side'][f].sum()) for f in sk])      # (a lip is judged against its own jaw's roll, not the one it touches)
    g = np.where(roll[:, None], way, grad(lambda P: face.sd(P, np.tile(j, len(P) // len(j))), c)); cs = (n * g).sum(1) / (np.linalg.norm(n, axis=1) * np.linalg.norm(g, axis=1) + 1e-15)
    def rim(fs):
        e = {}
        for f in fs:
            for a, b in zip(f, f[1:] + f[:1]): k = (a, b) if a < b else (b, a); e[k] = e.get(k, 0) + 1
        return [k for k, m in e.items() if m == 1]
    b0 = np.zeros(R['S'].shape[1]); b0[[v for k in rim(C['faces']) for v in k]] = 1; old = R['S'] @ b0 > 0.99; torn = [k for k in rim(faces) if not (old[k[0]] and old[k[1]])]
    lip = R['seam']; gap = 0.0; d = face.sd(V[own], R['side'][own]) if own.any() else np.zeros(1); lost = int(lost_.sum() + ((d > SHAPED[0]) | (d < -SHAPED[1])).sum())      # (what has its own shape stands nowhere out of the form, and goes no deeper than a lip or a cover is thick)
    if len(lip): _, d, w = face.seam(V[lip], R['side'][lip]); d = d[(w > 0.5) & (R['side'][lip] != 0)]; gap = float(np.percentile(d, 95)) if len(d) else 0.0
    t = R.get('teeth'); out = int((_tooth_depth(face, t)[0] > TOOTH_IN / 2).sum()) if t is not None and len(t) else 0
    return dict(teeth_out=out, off_p95_pctSL=round(100 * float(np.percentile(off, 95)), 4), off_points=lost, turned=int((cs < 0).sum()), turned_share=round(float((cs < 0).mean()), 5), torn_edges=len(torn), lips_apart_pctSL=round(100 * gap, 4))
