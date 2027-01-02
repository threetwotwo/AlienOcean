"""The mouth of the near level, in one piece from the lips to the throat.

A fish's lip is a roll of flesh that turns in over itself: its inside lies on the other lip's, runs up into a gutter, and comes down again as the gum the
teeth stand in; behind the gum lie the palate and, on the floor, the tongue. The plain level's mouth is a tube that starts on the lips' edge. Cut finer it
stayed one: the last row of a lip's skin ran straight to the seam, so every shut lip had a flat top that lay in the sun like the edge of a tin, and an open
mouth was a thin bag with teeth standing on nothing (28 Dec, eleven fish).

rows() gives the lips' round and the mouth's front their own rows (whole rings, so no finer face meets a coarser one); lay() puts the lining on that form.
Lengths of the form are in lip radii (face.ru, face.rl), so a small mouth has a small gutter and a small gum.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.sparse import csr_matrix, identity
from ..mesh import SKIN_TAGS

LIP_ROWS = (4, 2)       # DEFAULT: the skin's first rings beside the seam are cut in so many rows: the turn of the lip
INNER = 8               # DEFAULT: the lining's rings the lips' own columns run on over (the cage's two rows of them, each cut twice)
IN_ROWS = 16            # DEFAULT: rows from the seam to the back of the gum; two more to where the cage's own lining goes on
#                the seam,  they lie on   the gutter      up to     the gum's   behind it,   the palate
#                           each other    begins   its top   the gum   crest                   or floor
GUM_S = np.array([0.0,      0.40,         0.72,    1.05,     1.38,     1.78,      2.40,        3.4])      # DEFAULT: how far in along the lining, x the lip's radius
GUM_E = np.array([0.0,      0.0,          0.42,    0.85,     0.45,    -0.75,     -0.05,        0.40])      # DEFAULT: ... and how far into the flesh there (- out of it, toward the other jaw)
GUM_ROOM = 5.4          # DEFAULT: the whole of it takes at most this part of the way in: 1 / this x that way = the most a lip's radius counts for
GUM_MEET = 0.42         # DEFAULT: ... but a gum's crest comes out over at most this share of the room between the two jaws there: shut, they do not go through each other
CORNER = (0.72, 0.96)   # DEFAULT: from here to here along the jaw (0 tip, 1 corner) it runs out: the two jaws' linings are one fold at the corner
THROAT_EVEN = 12        # DEFAULT: how often the lining behind the last fine row, and that row, are evened out before the tongue rises from them
FLOOR = (1.0, 0.9, 0.45, 0.75)      # DEFAULT: the mouth's floor begins so far under the lower gum's crest (x the lip's radius) and has risen to where the cage has it after so much of the mouth's length; all of it to this share of the mouth's width, none from that
TONGUE = (0.62, 0.27, 1.2, 0.34, (0.35, 0.85))      # DEFAULT: the tongue: its half width x the floor's, its height x the mouth's there, how far behind the gum its free tip lies (x the lip's radius), how far back it has reached its height (x the mouth's length), and where it goes down again into the throat (share of the way from its tip to the lining's end)
TONGUE_EVEN = 12       # DEFAULT: ... and how often once it is raised
TONGUE_ROWS = 3        # DEFAULT: so many of the cage's rings behind the lips' own are cut as fine as those: the tongue rises there, and in rows a third of the mouth apart its back was one straight edge against the throat (snapper, 28 Dec)
TONGUE_SEEN = (0.0, 1.10, 0.80, 2.0, 5.5)      # DEFAULT: ... and as it is painted, along it x the length it takes to its full height: where its tip begins, how long the tip takes to round off; over how much of its half width it goes over into the floor; from where to where it is lost in the throat
COVER_ROWS = 3          # DEFAULT: the skin's first ring beside a gill slit is cut in so many rows: the turn of the cover's edge
WORN = (0.20, 0.14, 0.09, 1.0)      # DEFAULT: ... and what of the old margin each of its rows wears, from the innermost one out and on to the open skin (0 its edge, 1 the ring's far side; not the edge itself: the dark of the gap is painted right beside it)
COVER_TURN = 0.0050     # DEFAULT (SL): ... how far under itself that edge turns in
COVER_LEAST = 0.0016     # DEFAULT (SL): ... and at least so far, where the cage ends the cover square and its first ring is no wider than a hair
SLIT_END = 0.010        # DEFAULT (SL): over this much of its rim a gill slit runs out at each end, cover and body going over into one skin
SLIT_FLAT = 0.7        # DEFAULT: ... and over this share of that the skin is flat up to its rim; from there on its edge begins to roll (roll_covers)
SLIT_LAP = 0.0006       # DEFAULT (SL): ... and there the body's rim lies so far in under the cover's, half as far below it
COVER_THICK = (0.0007, 0.0040)      # DEFAULT (SL): ... down onto the body, whatever lies between them, from this to this
TURN_LESS = (0.55, 0.9) # DEFAULT: ... all of them up to here, one from here on (share of the way back to the mouth's corner; none: shut lips overlap there by a hair, and the lining's own first row showed under that edge as a black dash, bluestripe snapper 28 Dec)
LIP_BLUSH = (0.35, 0.8)  # DEFAULT, ESTIMATE: a lip shows the mouth's own soft skin before it turns in: so much of it on the line where the lips meet, none so far out (share of the lip's turn, LIP_ROWS)
TURN_IN = 4             # DEFAULT: so many rows of the lining's front, down into the gutter, are the lip's own skin


def _loop(E):
    nb = {}
    for a, b in E: nb.setdefault(a, []).append(b); nb.setdefault(b, []).append(a)
    if not nb or any(len(x) != 2 for x in nb.values()): return None
    s = min(nb); L = [s]; prev = None
    while True:
        n = nb[L[-1]][0] if nb[L[-1]][0] != prev else nb[L[-1]][1]; prev = L[-1]
        if n == s: break
        L.append(n)
    return L if len(L) == len(nb) else None


def _loops(E):
    """every closed line in a set of edges"""
    nb = {}
    for a, b in E: nb.setdefault(a, set()).add(b); nb.setdefault(b, set()).add(a)
    out = []
    while nb:
        go, own = [next(iter(nb))], set()
        while go:
            v = go.pop()
            if v not in own: own.add(v); go += [q for q in nb[v] if q not in own]
        L = _loop([(a, b) for a, b in E if a in own]); out += [L] if L else []; nb = {v: x for v, x in nb.items() if v not in own}
    return out


def rings(faces, tags, loop, side, n):
    """whole rings of quads from a closed line of vertices on: [(the ring's faces, one an edge of the line, the line on their far side)], at most n; it ends where a ring is not whole."""
    at = {}
    for k, f in enumerate(faces):
        if side(tags[k]):
            for a, b in zip(f, f[1:] + f[:1]): at.setdefault((a, b) if a < b else (b, a), []).append(k)
    out, used = [], set()
    for _ in range(n):
        K, far = [], {}
        for a, b in zip(loop, loop[1:] + loop[:1]):
            k = [q for q in at.get((a, b) if a < b else (b, a), []) if q not in used]
            if len(k) != 1 or len(faces[k[0]]) != 4: return out
            f = faces[k[0]]; i = f.index(a); c = f[(i - 1) % 4] if f[(i + 1) % 4] == b else f[(i + 1) % 4]; d = f[(i + 2) % 4]
            if far.setdefault(a, c) != c or far.setdefault(b, d) != d: return out
            K.append(k[0])
        nxt = [far[v] for v in loop]
        if len(set(K)) != len(K) or len(set(nxt)) != len(nxt): return out
        used |= set(K); out.append((K, nxt)); loop = nxt
    return out


def rows(faces, uv, tags, nv):
    """-> (weights new x old, faces, uv, tags, parent face, dict(skin, inside: grids of vertices, rows from the seam x columns) or None): the lips' first rings cut in rows, the mouth's front in IN_ROWS + 2."""
    same = lambda: (identity(nv, format='csr'), faces, uv, tags, np.arange(len(faces)), None); kinds = {}
    for f, t in zip(faces, tags):
        for a, b in zip(f, f[1:] + f[:1]): kinds.setdefault((a, b) if a < b else (b, a), []).append(t)
    rim = _loop([e for e, t in kinds.items() if len(t) == 2 and 'cavity' in t and any(x in SKIN_TAGS for x in t)])
    slits = _loops([e for e, t in kinds.items() if len(t) == 2 and 'gill' in t and any(x in SKIN_TAGS for x in t)])
    if rim is None: return same()
    lips = rings(faces, tags, rim, lambda t: t in SKIN_TAGS, len(LIP_ROWS)); inn = rings(faces, tags, rim, lambda t: t == 'cavity', INNER)
    if len(lips) < len(LIP_ROWS) or len(inn) < 4: return same()
    row, col, val = list(range(nv)), list(range(nv)), [1.0] * nv; n = nv; new = {}; gone = set(); F2, U2, T2, up = [], [], [], []

    def cut(lines, K, shares):
        """the rings between lines[0] .. lines[-1] laid anew in rows at `shares` (0 .. the number of rings)"""
        nonlocal n
        grid = [list(lines[0])]
        for s in shares[1:-1]:
            i = min(int(s), len(lines) - 2); t = s - i; ids = []
            for a, b in zip(lines[i], lines[i + 1]): row.extend((n, n)); col.extend((a, b)); val.extend((1 - t, t)); ids.append(n); n += 1
            grid.append(ids)
        grid.append(list(lines[-1])); m = len(lines[0])
        for j in range(m):
            q = [faces[r[j]] for r in K]; u = [np.asarray(uv[r[j]], float) for r in K]; a, b = lines[0][j], lines[0][(j + 1) % m]; fwd = q[0][(q[0].index(a) + 1) % 4] == b
            A = [u[0][q[0].index(a)]] + [u[i][q[i].index(lines[i + 1][j])] for i in range(len(K))]; B = [u[0][q[0].index(b)]] + [u[i][q[i].index(lines[i + 1][(j + 1) % m])] for i in range(len(K))]
            ta = lambda P, s: (lambda i: P[i] + (P[i + 1] - P[i]) * (s - i))(min(int(s), len(P) - 2))
            for r in range(len(grid) - 1):
                c = [grid[r][j], grid[r][(j + 1) % m], grid[r + 1][(j + 1) % m], grid[r + 1][j]]; w = [ta(A, shares[r]), ta(B, shares[r]), ta(B, shares[r + 1]), ta(A, shares[r + 1])]
                if not fwd: c, w = c[::-1], w[::-1]
                k = K[min(int(0.5 * (shares[r] + shares[r + 1])), len(K) - 1)][j]; F2.append(c); U2.append(np.array(w)); T2.append(tags[k]); up.append(k)
        gone.update(k for r in K for k in r); return grid

    def fringe(L):
        """the skin's first faces along the closed line L in COVER_ROWS rows. Where more than one face stands on a point of the line (a slit's turn) the wedge between takes the same rows, so nothing is torn.
        A face that lies in a corner of the line, two of its sides on it, is parted in two from that corner on, so each side has a face and the corner its own way out. (It ended the whole edge without a word: a foxface's gill
        had no rolled edge at all, and the grey lining lay open along it, 29 Dec.)"""
        nonlocal n
        at, near = {}, {}
        for k, f in enumerate(faces):
            if tags[k] in SKIN_TAGS and k not in gone:
                for a, b in zip(f, f[1:] + f[:1]): at.setdefault((a, b) if a < b else (b, a), []).append(k)
        ways, cells = [], []; of = [at.get((a, b) if a < b else (b, a), []) for a, b in zip(L, L[1:] + L[:1])]
        if any(len(k) != 1 or len(faces[k[0]]) != 4 for k in of): return None
        of = [k[0] for k in of]; own = [(faces[k], np.asarray(uv[k], float)) for k in of]; half = {}
        for j in range(len(L)):
            if of[j] == of[j - 1]:      # (the line's corner L[j]: b, and m half way from it across the face)
                k = of[j]; f = faces[k]; u = np.asarray(uv[k], float); i = f.index(L[j]); a, b, c, d = (f[(i + q) % 4] for q in (-1, 0, 1, 2)); ua, ub, uc, ud = (u[(i + q) % 4] for q in (-1, 0, 1, 2))
                row.extend((n, n)); col.extend((b, d)); val.extend((0.5, 0.5)); m, um = n, 0.5 * (ub + ud); half[m] = d; n += 1; parts = ([a, b, m, d], np.array([ua, ub, um, ud])), ([b, c, d, m], np.array([ub, uc, ud, um]))
                own[j - 1], own[j] = parts if a == L[j - 1] else parts[::-1]
        for k, (f, u), a, b in zip(of, own, L, L[1:] + L[:1]):
            i = f.index(a); fwd = f[(i + 1) % 4] == b; c, d = (f[i - 1], f[(i + 2) % 4]) if fwd else (f[(i + 1) % 4], f[(i + 2) % 4]); cells.append((k, f, u, a, b, c, d, fwd)); ways += [(a, c), (b, d)]
        if {v for _, v in ways} & set(L): return None
        ways = list(dict.fromkeys(ways)); pts = {}
        for a, c in ways:
            ids = []
            for i in range(1, COVER_ROWS): t = i / COVER_ROWS * (0.5 if c in half else 1.0); row.extend((n, n)); col.extend((a, half.get(c, c))); val.extend((1 - t, t)); ids.append(n); n += 1
            pts[a, c] = [a] + ids + [c]
        lerp = lambda a, b: [a + (b - a) * i / COVER_ROWS for i in range(COVER_ROWS + 1)]
        def put(k, f, w): F2.append(f); U2.append(np.array(w)); T2.append(tags[k]); up.append(k)
        for k, f, u, a, b, c, d, fwd in cells:
            A, B = pts[a, c], pts[b, d]; ua, ub = lerp(u[f.index(a)], u[f.index(c)]), lerp(u[f.index(b)], u[f.index(d)])
            for r in range(COVER_ROWS):
                q, w = [A[r], B[r], B[r + 1], A[r + 1]], [ua[r], ub[r], ub[r + 1], ua[r + 1]]; put(k, q if fwd else q[::-1], w if fwd else w[::-1])
            gone.add(k)
        for k in {q for w in ways for q in at.get(tuple(sorted(w)), [])} - gone:      # the wedges
            f = faces[k]; u = np.asarray(uv[k], float); m = len(f); v = [i for i in range(m) if (f[i], f[(i + 1) % m]) in pts and (f[i], f[i - 1]) in pts]
            if len(v) == 1:
                i = v[0]; A, B = pts[f[i], f[(i + 1) % m]], pts[f[i], f[i - 1]]; ua, ub = lerp(u[i], u[(i + 1) % m]), lerp(u[i], u[i - 1]); put(k, [f[i], A[1], B[1]], [u[i], ua[1], ub[1]])
                for r in range(1, COVER_ROWS - 1): put(k, [A[r], A[r + 1], B[r + 1], B[r]], [ua[r], ua[r + 1], ub[r + 1], ub[r]])
                put(k, [A[-2]] + [f[(i + 1 + q) % m] for q in range(m - 1)] + [B[-2]], [ua[-2]] + [u[(i + 1 + q) % m] for q in range(m - 1)] + [ub[-2]])
            else:
                g, h = [], []
                for i in range(m):
                    a, b = f[i], f[(i + 1) % m]; g.append(a); h.append(u[i]); mid = pts.get((a, b)) or (pts.get((b, a)) or [])[::-1]
                    for r in range(1, COVER_ROWS) if mid else (): g.append(mid[r]); h.append(u[i] + (u[(i + 1) % m] - u[i]) * r / COVER_ROWS)
                put(k, g, h)
            gone.add(k)
        return np.array([pts[w] for w in ways]).T
    line, turn = rim, []
    for (K, far), k in zip(lips, LIP_ROWS): turn += cut([line, far], [K], [i / k for i in range(k + 1)])[bool(turn):]; line = far
    grid = cut([rim] + [far for _, far in inn], [K for K, _ in inn], [len(inn) * i / (IN_ROWS + 2) for i in range(IN_ROWS + 3)])
    covers = [g for g in (fringe(L) for L in slits) if g is not None]
    keep = [k for k in range(len(faces)) if k not in gone]; F = [faces[k] for k in keep] + F2
    # the points of the old rings that no face stands on any more go too (left in, 1,300 of them hung loose inside the head and the check read a skin half a percent off its form, 28 Dec)
    on = np.zeros(n, bool); on[:nv] = True; on[[v for k in gone for v in faces[k]]] = False; on[[v for f in F for v in f]] = True; to = np.cumsum(on) - 1; num = lambda G: to[np.asarray(G)]
    return csr_matrix((val, (row, col)), shape=(n, nv))[np.where(on)[0]], [[int(to[v]) for v in f] for f in F], [uv[k] for k in keep] + U2, [tags[k] for k in keep] + T2, np.array(keep + up), dict(skin=num(turn), inside=num(grid), covers=[num(g) for g in covers], flat=len(slits) - len(covers))


def frame(face, P):
    """of points near the lips' line: (share along it 0 tip .. 1 corner, the point of it, the way out of the mouth there, the way up over the skin, the lip's radius up / down)."""
    q = P * [1, 1, 0] + np.abs(P[:, 2:]) * [0, 0, 1]; M = face.M; best = np.full(len(q), 1e9); u = np.zeros(len(q))
    for i in range(len(M) - 1):
        e = M[i + 1] - M[i]; t = np.clip(((q - M[i]) @ e) / (e @ e + 1e-15), 0, 1); d = np.linalg.norm(q - M[i] - t[:, None] * e, axis=1); m = d < best; best = np.where(m, d, best); u = np.where(m, i + t, u)
    at = lambda A: np.stack([np.interp(u, np.arange(len(M)), A[:, c]) for c in range(3)], -1); s = np.where(P[:, 2:] < 0, -1.0, 1.0) * [0, 0, 1] + [1, 1, 0]
    one = lambda r: np.interp(u, np.arange(len(M)), r)
    return u / (len(M) - 1), at(M) * s, at(face.N) * s, at(face.U) * s, one(face.ru), one(face.rl)


def round_lips(face, V, grid, jaw, grad, it=10):
    """the rows of the lips' turn laid on their own jaw's roll: evenly between the seam and the roll's face, then each to the nearest point of the form (sent along its own normal a row that lies
    flat between two lips found the other one, or nothing: the line was notched)."""
    V = V.copy(); A, B = V[grid[0]], V[grid[LIP_ROWS[0]]]; n = LIP_ROWS[0]; P = np.concatenate([A + (B - A) * (k / n) for k in range(1, n)]); j = np.tile(jaw, n - 1); f = lambda Q: face.sd(Q, np.tile(j, len(Q) // len(j)))
    for _ in range(it): d = f(P); P = P - np.clip(d, -0.003, 0.003)[:, None] * grad(f, P)
    P = P.reshape(n - 1, -1, 3); full = np.concatenate([A[None], P, B[None]]); L = np.concatenate([np.zeros((1, len(A))), np.cumsum(np.linalg.norm(np.diff(full, axis=0), axis=2), 0)]); L /= np.maximum(L[-1], 1e-9)
    for i in range(len(A)): V[grid[1:n, i]] = np.stack([np.interp(np.arange(1, n) / n, L[:, i], full[:, i, c]) for c in range(3)], -1)      # (... and even along it)
    return V


def lay(face, V, grid, jaw):
    """the lining's front laid as lip, gutter, gum and what lies behind it. jaw: +1 upper, -1 lower, a column of the grid. -> V, {'crest': the gum's crest a column, 'way': the way out of the gum there}."""
    V = V.copy(); A, E = V[grid[0]], V[grid[-1]]; u, _, N, U, ru, rl = frame(face, A); D = E - A; L = np.linalg.norm(D, axis=1); D = D / np.maximum(L, 1e-9)[:, None]
    r = np.minimum(np.where(jaw > 0, ru, rl), L / GUM_ROOM); w = 1 - np.clip((u - CORNER[0]) / (CORNER[1] - CORNER[0]), 0, 1); w = w * w * (3 - 2 * w)
    n = U * jaw[:, None]; n = n - (n * D).sum(1, keepdims=True) * D; n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    for _ in range(4): n = 0.5 * n + 0.25 * (np.roll(n, 1, 0) + np.roll(n, -1, 0)); w = 0.5 * w + 0.25 * (np.roll(w, 1) + np.roll(w, -1)); r = 0.5 * r + 0.25 * (np.roll(r, 1) + np.roll(r, -1))
    e = PchipInterpolator(np.r_[GUM_S, GUM_S[-1] + 3], np.r_[GUM_E, GUM_E[-1]]); s_ = np.linspace(0, GUM_S[-1], 400); arc = np.r_[0, np.cumsum(np.hypot(np.diff(s_), np.diff(e(s_))))]; S = np.interp(np.linspace(0, arc[-1], IN_ROWS + 1), arc, s_)      # (even along the form, not along the way in)
    old = V[grid]; c_ = int(np.argmin(GUM_E)); base = A + D * (GUM_S[c_] * r)[:, None]; out = np.zeros(len(A))      # (how far the crest may come out: by the other jaw's, straight across)
    for j in (1, -1):
        a, b = np.where(jaw == j)[0], np.where(jaw == -j)[0]; k = b[np.argmin(np.linalg.norm((base[a][:, None] - base[b][None]) * [1, 0, 1], axis=2), 1)]; out[a] = np.abs(((base[k] - base[a]) * n[a]).sum(1))
    much = np.clip(GUM_MEET * out / np.maximum(-GUM_E[c_] * r, 1e-9), 0, 1)
    for k in range(1, len(grid) - 1):
        if k <= IN_ROWS: s = S[k] * r; h = float(e(S[k])) * r; h = np.where(h < 0, h * much, h)
        else: t = (k - IN_ROWS) / (len(grid) - 1 - IN_ROWS); s = GUM_S[-1] * r * (1 - t) + L * t; h = GUM_E[-1] * r * (1 - t) ** 2
        P = A + D * s[:, None] + n * h[:, None]; V[grid[k]] = old[k] + (P - old[k]) * w[:, None]
    g = int(np.argmin(np.abs(S - GUM_S[int(np.argmin(GUM_E))])))
    return V, dict(crest=V[grid[g]], at=np.asarray(grid)[g], over=np.asarray(grid)[max(g - 4, 1):g + 5], way=-n, u=u, jaw=jaw, r=r, rim=A, rows=np.unique(np.asarray(grid)[:IN_ROWS + 1]))


def tongue_seen(q):
    """-> how much of the tongue, and of the shade in the furrow round it, there is at the places q (tongue). A floor that wore one red from gum to gullet read as a flat sheet hung across the open mouth, whatever its form (blind
    judge, five fish, 28 Dec): a living tongue is paler than the floor it lies on, round at its tip, and dark beside it."""
    q = np.asarray(q, float); tip, round_, soft, a, b = TONGUE_SEEN; e = np.hypot(q[..., 1], np.maximum(tip + round_ - q[..., 0], 0) / round_); far = 1 - _soft((q[..., 0] - a) / (b - a))
    return _soft((1 - e) / soft) * far, np.exp(-((q[..., 1] - 1.1) / 0.25) ** 2) * _soft(q[..., 0] / 0.35) * far      # (beside it alone: before its tip lies the gum's foot, and that floor's points stand in a zigzag)


def even_throat(V, faces, tags, grid, first=-1, times=THROAT_EVEN):
    """the mouth's lining from its last fine row on, evened out. The first mesh's rings there run in and out by half their distance and its faces are five times as long as the fine ones: the tongue had a scalloped hem and
    long creases, all of them the mesh's own (snapper wide open, 28 Dec). What touches the gills or the skin, and the fine rows before `first`, stays."""
    nb, held = {}, set(np.asarray(grid[:first]).ravel().tolist())
    for f, t in zip(faces, tags):
        if t != 'cavity': held.update(f); continue
        for a, b in zip(f, list(f[1:]) + [f[0]]): nb.setdefault(a, set()).add(b); nb.setdefault(b, set()).add(a)
    go = [v for v in nb if v not in held]
    if not go: return V
    r = np.repeat(np.arange(len(go)), [len(nb[v]) for v in go]); c = np.array([q for v in go for q in nb[v]]); A = csr_matrix((1.0 / np.array([len(nb[v]) for v in go])[r], (r, c)), shape=(len(go), len(V))); V = V.copy()
    for _ in range(times): V[go] = 0.5 * V[go] + 0.5 * (A @ V)
    for _ in range(times // 2): V[grid[-1]] = 0.5 * V[grid[-1]] + 0.25 * (np.roll(V[grid[-1]], 1, 0) + np.roll(V[grid[-1]], -1, 0))      # (the fine rows are laid towards that one: a point off its line is a dimple in the gum)
    return V


def _soft(t): t = np.clip(t, 0, 1); return t * t * (3 - 2 * t)


def tongue(V, inside, gum, length):
    """the tongue on the mouth's floor: a pad with a free round tip behind the lower gum, flat-topped, round to the furrow on either side, that goes down again before
    the throat: running on it filled the throat up to a ridge, and a steep tip was one flat facet of the lining's few rows (snapper wide open, 28 Dec). (The cage's own is a low swelling of its few columns.) inside: the mouth's lining vertices.
    -> the points, and each one's place on it (nan off the lining): how far back from its tip, x the length it takes to its full height; how far out from its middle, x its half width (from the roof: past any of it)"""
    V = V.copy(); Q = np.full((len(V), 2), np.nan); I = np.asarray(inside, int); P = V[I]; mid = np.abs(P[:, 2]) < 1e-5; X = P[mid]
    if mid.sum() < 6: return V, Q
    m = np.where((gum['jaw'] < 0) & (gum['u'] < 0.08))[0]; x0 = float(gum['crest'][m][:, 0].mean()) + TONGUE[2] * float(gum['r'][m].mean());
    X = X[X[:, 0] > x0]; o = np.argsort(X[:, 0]); X = X[o]      # (from the gum back: the gum's own crest was taken for roof, and the tongue had a slit down its tip)
    if len(X) < 6: return V, Q
    up = np.array([y > 0.5 * (q.min() + q.max()) for (px, y), q in ((v[:2], P[np.abs(P[:, 0] - v[0]) < 0.1 * np.ptp(X[:, 0]) + 1e-9, 1]) for v in X)])      # (the midline's roof and floor: over or under the middle of the mouth there)
    if up.sum() < 3 or (~up).sum() < 3: return V, Q
    roof, floor = (lambda x, A=X[up]: np.interp(x, A[:, 0], A[:, 1])), (lambda x, A=X[~up]: np.interp(x, A[:, 0], A[:, 1]))
    # the floor begins behind the gum's foot and rises to the throat from there: a steep head's stood higher than its gum, a red curtain right behind the teeth of an open mouth (bluefin trevally, 28 Dec)
    low0 = float(gum['crest'][m][:, 1].mean()) - FLOOR[0] * float(gum['r'][m].mean()); x1 = x0 + FLOOR[1] * length; base = floor; end_ = float(base(x1)); lim = lambda x: np.where(x < x1, low0 + (end_ - low0) * np.clip((x - x0) / (x1 - x0), 0, 1) ** 1.5, np.inf)
    x = P[:, 0]; edges = np.linspace(x.min(), x.max(), 24); wide = np.array([np.abs(P[(x >= a) & (x <= b), 2]).max(initial=0) for a, b in zip(edges[:-1], edges[1:])]); wide = np.convolve(np.pad(wide, 1, mode='edge'), [.25, .5, .25], 'valid')
    out = np.abs(P[:, 2]) / np.maximum(np.interp(x, 0.5 * (edges[1:] + edges[:-1]), wide), 1e-9); sink = np.where(x > x0, np.maximum(base(x) - lim(x), 0), 0) * (1 - np.clip((P[:, 1] - base(x)) / np.maximum(roof(x) - base(x), 1e-9), 0, 1)) * _soft((FLOOR[3] - out) / (FLOOR[3] - FLOOR[2])) * ~np.isin(I, gum['rows'])      # (between the gums' sides alone, and never the gum itself)
    P[:, 1] -= sink; V[I] = P; floor = lambda x: np.minimum(base(x), np.where(x > x0, lim(x), np.inf))
    half = TONGUE[0] * np.interp(x, 0.5 * (edges[1:] + edges[:-1]), wide); t = np.clip((x - x0) / (TONGUE[3] * length), 0, 1); back = np.clip(((x - x0) / max(x.max() - x0, 1e-9) - TONGUE[4][0]) / (TONGUE[4][1] - TONGUE[4][0]), 0, 1); tip = _soft(t) * (1 - _soft(back)); half = np.maximum(half * (0.35 + 0.65 * tip), 1e-6); room = roof(x) - floor(x)
    a = np.clip(np.abs(P[:, 2]) / half, 0, 1); top = floor(x) + TONGUE[1] * room * tip * _soft((1 - a) / 0.7); low = P[:, 1] < floor(x) + 0.5 * room; go = low & (x > x0) & (a < 1)
    V[I[go], 1] = np.maximum(P[go, 1], top[go])
    Q[I] = np.c_[(x - x0) / (TONGUE[3] * length), np.abs(P[:, 2]) / np.maximum(TONGUE[0] * np.interp(x, 0.5 * (edges[1:] + edges[:-1]), wide), 1e-6) + 6 * np.clip((P[:, 1] - floor(x)) / np.maximum(room, 1e-9) - 0.3, 0, 1)]; return V, Q


def _from_ends(V, G, on):
    """how far (along the rim) each column of a slit's fringe stands from the nearer of the slit's two ends: the last points of the cover's side (on), where its rim meets the body's"""
    m = len(on); E = V[G[0]]; s = np.r_[0, np.cumsum(np.linalg.norm(np.roll(E, -1, 0) - E, axis=1))]; ends = [s[j if on[j] else (j + 1) % m] for j in range(m) if on[j] != on[(j + 1) % m]]
    return np.min([np.minimum(np.abs(s[:-1] - e), s[-1] - np.abs(s[:-1] - e)) for e in ends], axis=0)


def with_skin(D, grid):
    """the ways D of a slit's fringe (rows: 0 = the rim .. the last = the skin's own row): every row goes the way of the skin's row beside it; a rim point that several of those stand on goes their mean. -> D"""
    G = np.asarray(grid); D = D.copy(); n = len(D); v = G[:-1].ravel(); way = np.zeros_like(D); np.add.at(way, v, np.broadcast_to(D[G[-1]], (len(G) - 1,) + D[G[-1]].shape).reshape(-1, D.shape[1])); c = np.bincount(v, minlength=n); on = c > 0
    D[on] = way[on] / c[on][:, None]; return D


def roll_covers(V, VN, grids, under, skin):
    """a gill cover ends in a soft edge that lies on the body, not in a blade: seen along the throat its lining stood in the gap as a red or grey slit (28 Dec). Each of its edge's columns turns down onto the body and
    in under itself; the lining goes on from there. under: the vertices of the body's own rim, tucked in under the cover (near._gill_shut); skin: the skin's vertices. -> V, (the edge's points, which way is in from each, how much of an edge it is there: 0 at the slit's ends), and for each column of each grid how far its rows have left the flat skin for the edge (wear, even_ends), and how much of a roll they make there."""
    from scipy.spatial import cKDTree
    V = V.copy(); hid = np.zeros(len(V), bool); hid[np.asarray(under, int)] = True; edge, way, much = [], [], []
    turned, rolled = ([np.zeros(np.shape(G)[1]) for G in grids] for _ in range(2))
    for G, full, w in zip(grids, turned, rolled):
        on = ~hid[G[0]]; n_ = len(on)
        if not on.any() or on.all(): continue
        # nothing at the slit's two ends, where cover and body are one skin. (Told in columns, four of them, it began all at once: a knot there.) Toward an end the roll first shrinks to nothing, its rows together
        # on the edge, and only then do they spread over the flat skin (even_ends). Half turned and half flat in one, the outermost row changed from one column to the next and left a hole a hair wide between
        # them: the sunlit lining showed through it as a bright splinter at the upper end of every shut gill (28 Dec)
        d = _from_ends(V, G, on); w[:] = _soft((d / SLIT_END - SLIT_FLAT) / (2 - SLIT_FLAT)) * on; full[:] = _soft(d / (SLIT_FLAT * SLIT_END)) * on
        E, K = V[G[0]], V[G[-1]]; n = VN[G[-1]]; g = K - E; g = g - (g * n).sum(1, keepdims=True) * n; long = np.linalg.norm(g, axis=1)
        # which way is in: square to the edge as it runs, on the side the skin's row lies on (one answer for the whole ring: it is walked one way). Taken from edge to row alone it was chance where the two lie a hair apart
        e = np.roll(E, -1, 0) - np.roll(E, 1, 0); q = np.cross(e, n); q = q / np.maximum(np.linalg.norm(q, axis=1), 1e-12)[:, None]; g = q * np.sign((q * g).sum())
        own = set(G.ravel().tolist()); body = np.array([v for v in skin if v not in own and np.abs(V[v] - E.mean(0)).max() < 0.25], int); body = np.r_[body, G[0][~on]]
        far, k = cKDTree(V[body]).query(E - 0.4 * COVER_TURN * -g, k=6); gap = ((E[:, None] - V[body][k]) * n[:, None]).sum(2); T = np.clip([np.median(q[q > 0]) if (q > 0).any() else COVER_THICK[0] for q in gap], *COVER_THICK)
        for _ in range(6): T = 0.5 * T + 0.25 * (np.roll(T, 1) + np.roll(T, -1))
        turn = np.clip(0.8 * long, COVER_LEAST, COVER_TURN)
        fall = np.minimum(((K - E) * n).sum(1), 0) / np.maximum(long, 1e-9)      # (where the skin falls away behind its edge the roll follows it down)
        for r, (a, h) in enumerate(((1.0, 1.0), (0.22, 0.85), (0.0, 0.30))): P = E + g * (a * turn * w)[:, None] - n * ((h * T - fall * a * turn) * w)[:, None]; V[G[r]] += on[:, None] * (P * full[:, None] + (E + (K - E) * (r / (len(G) - 1))) * (1 - full[:, None]) - V[G[r]])
        edge.append(V[G[-2]][on]); way.append(g[on]); much.append(w[on])
    return V, (np.concatenate(edge), np.concatenate(way), np.concatenate(much)) if edge else None, turned, rolled


def close_ends(V, grids, under, sd, grad):
    """a gill slit ends where cover and body are one skin: within SLIT_END of there the two rims run together like a zip, on the form's own skin (sd: how far out a point stands, grad: its slope). The cage ends the slit square and sunk in, two or three
    points wide: a dent with a red thorn in it at the upper end of every shut gill. under: the body's rim. -> V"""
    V = V.copy(); hid = np.zeros(len(V), bool); hid[np.asarray(under, int)] = True
    for G in grids:
        G = np.asarray(G); m = G.shape[1]; on = ~hid[G[0]]
        if not on.any() or on.all(): continue
        t = _from_ends(V, G, on) / SLIT_END; near = 1 - np.clip(t, 0, 1); near = near * near * (3 - 2 * near); go = np.where(near > 0)[0]; ids, k = np.unique(G[:-1, go], return_index=True); w = np.tile(near[go], (len(G) - 1, 1)).ravel()[k]
        for _ in range(3): V[ids] -= (w * sd(V[ids]))[:, None] * grad(sd, V[ids])
        # each point of the body's rim to where the cover's is as far from the end as it. (To the nearest point of it, the first one went past the end itself and the faces there stood on their heads: bluefin trevally.) The end is the body's first point: the mesh's own corner, which the skin ahead of the slit hangs on
        for j in range(m):
            q = (j + 1) % m; e, d = (j, 1) if on[j] and not on[q] else (q, -1) if on[q] and not on[j] else (None, 0)
            if e is None: continue
            tip = (e + d) % m; side_ = lambda c, d, want: [tip] + [q for q in ((c + d * k) % m for k in range(m)) if on[q] == want and G[0, q] != G[0, tip]]; b, a = side_(e + d, d, False), side_(e, -d, True); L = lambda c: np.r_[0, np.cumsum(np.linalg.norm(np.diff(V[G[0, c]], axis=0), axis=1))]
            to, row = (np.stack([np.interp(L(b), L(a), V[G[q_, a], x]) for x in range(3)], -1) for q_ in (0, -1))
            # (a hair in under the cover's skin, not on its rim: the two rims have their points at different places, and between them a crack a hair wide stood open on the lining, moon wrasse, 28 Dec)
            lap = np.minimum(SLIT_LAP, 0.2 * L(b))[:, None]; to = to + (row - to) * np.minimum(lap / np.maximum(np.linalg.norm(row - to, axis=1, keepdims=True), 1e-12), 0.3) - 0.5 * lap * grad(sd, to); c, to = np.array(b[1:]), to[1:]; k = L(b)[1:] < 0.5 * L(b)[-1]; V[G[0, c[k]]] += (to[k] - V[G[0, c[k]]]) * near[c[k]][:, None]
        # ... and the cover's own rim dips a little, so that the lining leaves it under the skin and not in it (a rose splinter low on a bluefin trevally's shut gill)
        c = np.where(on & (t < 2))[0]; ids, k = np.unique(G[0, c], return_index=True); V[ids] -= 0.3 * np.minimum(SLIT_LAP, 0.2 * SLIT_END * t[c[k]])[:, None] * grad(sd, V[ids])
    return V


def even_ends(V, grids, under, skin, sd, grad, turned=None, times=24):
    """the skin round a slit's two ends evened out once its rims have run together: the rows that had stood between them stood through each other there, a few folded faces the size of a scale's edge that threw the
    light back as a white fleck (snapper, front end of the shut gill, 28 Dec). Both rims stay, the skin beside them eases, and the rows between share out the way that is left, on the cover's side as far as they are not rolled (turned: roll_covers). skin: the skin's faces, sd, grad: as close_ends. -> V"""
    from scipy.spatial import cKDTree
    V = V.copy(); hid = np.zeros(len(V), bool); hid[np.asarray(under, int)] = True; ends, rims = [], []
    for G in grids:
        G = np.asarray(G); on = ~hid[G[0]]
        if on.any() and not on.all(): m = len(on); ends += [G[0][j if on[j] else (j + 1) % m] for j in range(m) if on[j] != on[(j + 1) % m]]; rims += G[0].tolist()
    if not ends: return V
    F = [f for f in skin if np.linalg.norm(V[f[0]] - V[ends], axis=1).min() < 3 * SLIT_END]; near = 1 - np.clip(cKDTree(V[ends]).query(V)[0] / (1.2 * SLIT_END), 0, 1); near = np.minimum(1, 2 * near); nb = {}
    for f in F:
        for a, b in zip(f, list(f[1:]) + [f[0]]): nb.setdefault(a, set()).add(b); nb.setdefault(b, set()).add(a)
    mid = np.concatenate([np.asarray(G)[1:-1].ravel() for G in grids]); own = set(rims) | set(mid.tolist()) - set(np.concatenate([np.asarray(G)[-1] for G in grids]).tolist()); go = [v for v in nb if near[v] > 0 and v not in own]
    if not go: return V
    grids = [np.asarray(G) for G in grids]; g = [(G, r, np.where((near[G[r]] > 0) & ~np.isin(G[r], G[[0, -1]]))[0]) for G in grids for r in range(1, len(G) - 1)]
    n = np.array([len(nb[v]) for v in go]); r = np.repeat(np.arange(len(go)), n); A = csr_matrix((1.0 / n[r], (r, [q for v in go for q in nb[v]])), shape=(len(go), len(V))); w = near[go][:, None]
    # what a row keeps beside its even place between rim and skin: on the body's side nothing; on the cover's the roll, as far as it has begun (roll_covers' own flat rows are even already)
    even = lambda G, r, c: V[G[0, c]] + (V[G[-1, c]] - V[G[0, c]]) * (r / (len(G) - 1)); of = {id(G): t for G, t in zip(grids, turned or [])}; keep = []
    for G, r, c in g: t = np.asarray(of.get(id(G), np.zeros(np.shape(G)[1])))[c]; keep.append(((V[G[r, c]] - even(G, r, c)) * (t > 0)[:, None], np.where(t > 0, 1.0, near[G[r, c]])[:, None]))
    for _ in range(times):
        P = V[go] + 0.7 * w * (A @ V - V[go]); V[go] = P - w * sd(P)[:, None] * grad(sd, P)
        for (G, r, c), (off, go_) in zip(g, keep): V[G[r, c]] += (even(G, r, c) + off - V[G[r, c]]) * go_
    return V


def wear(faces, uv, grids, turned):
    """the coat goes with a rolled edge: what was painted on the skin's margin stays on the edge that is seen, and the rows that went in under it wear the margin over again. (By their shares of the old, flat ring the margin went under and
    the pale rim of a snapper's gill cover began with a step where the ring was wide, 28 Dec.) turned: per column how far it has turned (roll_covers). -> uv"""
    at = {}
    for g, (G, w) in enumerate(zip(grids, turned)):
        for r, ids in enumerate(np.asarray(G).tolist()):
            for j, v in enumerate(ids): at.setdefault(v, []).append((g, j, r))
    uv = list(uv); K = COVER_ROWS; steps = {}; own = []
    for i, f in enumerate(faces):
        if sum(v in at for v in f) < 2: continue
        has = {q: k for k, v in enumerate(f) for q in at.get(v, ())}; own.append((i, has)); u = np.asarray(uv[i], float)
        for (g, j, r), k in has.items():
            if (g, j, r + 1) in has: steps.setdefault((g, j, r), []).append(u[has[g, j, r + 1]] - u[k])
    # (over the whole ring, not from row to row: the rows are not equally far apart everywhere)
    way = {}
    for g, j in {q[:2] for q in steps}:
        if turned[g][j] and all((g, j, r) in steps for r in range(K)): d = np.cumsum([np.zeros(2)] + [np.mean(steps[g, j, r], 0) for r in range(K)], 0); way[g, j] = [turned[g][j] * (WORN[r] * d[K] - d[r]) for r in range(K)]
    for i, has in own:
        new = None
        for (g, j, r), k in has.items():
            if r < K and (g, j) in way: new = np.array(uv[i], float) if new is None else new; new[k] += way[g, j][r]
        if new is not None: uv[i] = new
    return uv


def _strips(faces, uv, tags, S):
    """the coat of the rings S round the mouth (rows, columns), a strip of skin between two columns at a time: at the chin and the snout's ridge the two sides lie apart on the map. -> {the two columns: {(row, column): uv}}, whole strips only"""
    at = {v: (r, j) for r in range(len(S)) for j, v in enumerate(S[r])}; out = {}
    for f, u, t in zip(faces, uv, tags):
        if t in SKIN_TAGS and len(f) == 4 and all(v in at for v in f): c = [at[v] for v in f]; out.setdefault(frozenset(j for _, j in c), {}).update(zip(c, np.asarray(u, float)))
    return {k: q for k, q in out.items() if len(k) == 2 and len(q) == 2 * len(S)}


def _length(V, S): return np.cumsum(np.r_[np.zeros((1, S.shape[1])), np.linalg.norm(np.diff(V[S], axis=0), axis=2)], 0)


def lip_coat(V, faces, uv, tags, grid):
    """a grown lip wears its coat evenly. Its rings were cut out of one narrow ring of the first mesh and then stood out as a lip, so four of them lay on four texels: on the map 0.0004 SL to a texel along the lip and 0.002 across it, and every
    speck of the skin was drawn out into a thread over the lip, a comb (snapper, sergeant major open, 28 Dec). The ring's coat is shared out by the lip's own length across. -> uv"""
    S = np.asarray(grid['skin']); at = {v: (r, j) for r in range(len(S)) for j, v in enumerate(S[r])}; L = _length(np.asarray(V, float), S); new = {}; uv = list(uv)
    for k, q in _strips(faces, uv, tags, S).items():
        for j in k: p = np.array([q[r, j] for r in range(len(S))]); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; t = L[:, j] / max(L[-1, j], 1e-12) * d[-1]; new[k, j] = np.c_[np.interp(t, d, p[:, 0]), np.interp(t, d, p[:, 1])]
    for i, (f, t) in enumerate(zip(faces, tags)):
        if t in SKIN_TAGS and len(f) == 4 and all(v in at for v in f):
            c = [at[v] for v in f]; k = frozenset(j for _, j in c)
            if all((k, j) in new for j in k): uv[i] = np.array([new[k, j][r] for r, j in c])
    return uv


def _room(V, I, n): x = np.asarray(V, float)[I[0]][:, 0]; back = (x - x.min()) / max(np.ptp(x), 1e-9); return np.maximum(np.round(n * (1 - np.clip((back - TURN_LESS[0]) / (TURN_LESS[1] - TURN_LESS[0]), 0, 1))), 1)


def lip_in(V, grid):
    """how far a point of the skin that turns in round a lip has gone over into the mouth's own tissue: LIP_BLUSH on the seam, 1 where the lining takes over, 0 a little way out on the lip. (The upper lip's inner side wore the snout's skin to the last: a grey rubber
    ring between a pink lip and a red gum, snapper 28 Dec; and begun on the seam itself, the change lay behind the lip's edge: open wide, grey stood hard against pink, 29 Dec.) -> a number a point, to the engine as the body's COLOR.r = 1 - it"""
    S, I = np.asarray(grid['skin']), np.asarray(grid['inside']); n = min(TURN_IN, len(I) - 1); room = _room(V, I, n); out = np.zeros(len(V)); L = _length(V, S); wide = LIP_BLUSH[1] * L[min(LIP_ROWS[0], len(S) - 1)]; wide = np.minimum(wide, np.median(wide))      # (by length, not by rows alone: toward the corner the lower lip's rows lie nearly twice as far apart, bigeye trevally, 2 Jan 2027)
    for r in range(len(S)): out[S[r]] = LIP_BLUSH[0] * np.clip(1 - L[r] / np.maximum(wide, 1e-9), 0, 1)
    for r in range(n + 1): out[I[r]] = LIP_BLUSH[0] + (1 - LIP_BLUSH[0]) * np.clip(r / room, 0, 1)
    return out


def turn_in(V, faces, uv, tags, grid):
    """a lip's skin runs on round it into the mouth, as far as the gutter (tag 'lip': skin to an engine, not to what measures the skin's form). It ended on the seam: open, the lower lip had a hard white band, sunlit skin beside a
    lining that takes no sun (snapper, 28 Dec). In there it wears the lip's outer face over again, as in a mirror at the seam, so the coat runs on without a seam of its own, and as wide across the lip as along it (row for row the few
    texels of the outer rings were drawn out into the ribs of a hose). Toward the corner fewer rows of it (V: where the vertices are): there the two lips go over into each other by the mouth's own soft skin, and four bright rows crowded to a white thorn. -> uv, tags"""
    V = np.asarray(V, float); S, I = np.asarray(grid['skin']), np.asarray(grid['inside']); n = min(TURN_IN, len(S) - 1); own = {v: (r, j) for r in range(n + 1) for j, v in enumerate(I[r])}; coat = _strips(faces, uv, tags, S); L = _length(V, I[:n + 1])
    wide = np.median([np.linalg.norm(q[0, a] - q[0, b]) / max(np.linalg.norm(V[S[0, a]] - V[S[0, b]]), 1e-9) for (a, b), q in ((sorted(k), q) for k, q in coat.items())]) if coat else 0.0      # map to an SL, along the lip
    def on(q, j, d):
        p = np.array([q[r, j] for r in range(len(S))]); e = np.linalg.norm(np.diff(p, axis=0), axis=1); s = np.r_[0, np.cumsum(e)]; d = d * wide
        return p[-1] + (p[-1] - p[-2]) / max(e[-1], 1e-12) * (d - s[-1]) if d > s[-1] else np.array([np.interp(d, s, p[:, 0]), np.interp(d, s, p[:, 1])])
    room = _room(V, I, n)
    uv, tags = list(uv), list(tags)
    for i, (f, t) in enumerate(zip(faces, tags)):
        if t == 'cavity' and len(f) == 4 and all(v in own for v in f):
            c = [own[v] for v in f]; q = coat.get(frozenset(j for _, j in c))
            if q is not None and min(r for r, _ in c) < room[c[0][1]]: uv[i] = np.array([on(q, j, L[r, j]) for r, j in c]); tags[i] = 'lip'
    return uv, tags
