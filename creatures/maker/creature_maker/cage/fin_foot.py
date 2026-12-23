"""The foot of a back or belly fin: the flesh its rays stand in.

A ray of these fins does not stick in the skin. Its head sits on a small bone between the body's own muscles, a pair of slips raise and fold it and one on
each side leans it over, and the skin runs up over all of that before it thins to the fin's web (advisor's fin base answer, 21 Nov 2026; photos of a
bluestripe snapper, a sea bream and a trevally in the hand: a pale scaled band along the fin's base, a sixth of the soft rays high, one low rib to each ray).
Until 23 Dec the near level's fin was a sheet that came out of the back along one line.

Here the skin itself climbs: a sheet of flesh on each side, from the flank FOOT_WIDE out from the midline up to FOOT_HIGH of the rays. It wears the skin
it covers (every point knows the place on the back it was lifted from, `look`), and its hold on the ray goes from none on the flank to the ray's own at its
upper edge, as a muscle's does from its origin to its insertion: when the ray leans or folds, the foot rolls with it.

stand(...) says for each column of a fin's fine sheet where it leaves the skin and how high the flesh goes (near_fins.refine hangs the slack web from there);
build(fins, form) lays the feet of all of a fish's back and belly fins: two fins that stand on one line (a spiny and a soft back fin) share one.
"""
import numpy as np
from scipy.ndimage import gaussian_filter1d, maximum_filter1d
from scipy.sparse import diags, vstack

FOOT_HIGH = 0.16            # ESTIMATE from the photos: share of a soft ray's length the flesh climbs
FOOT_SPINE = 0.09           # ESTIMATE: ... of a spine's: it stands in a low sheath and folds down into it
FOOT_LIM = (0.004, 0.017)   # DEFAULT (SL): and never less or more than this
FOOT_WIDE = 1.15            # DEFAULT: its reach down the flank x its height (the slips run down between the body's muscles at about 45 deg)
RIB = 0.09                  # ESTIMATE from the photos: how far a ray's head and its slips stand out of the band, x the rays' spacing (or the band's width, where that is less)
COVER = 1.2                 # DEFAULT: flesh over a ray's head, x the ray's half width ...
BARE = 0.2                  # DEFAULT: ... which thins to this share of it at the upper edge: a ray comes out of the flesh little by little, not through a hole in a kerb
ROOMY = 1.8                 # DEFAULT: the band is at least this many times as wide as what stands in it is thick
LIFT = 0.0003               # DEFAULT (SL): the foot's lower edge lies this far under the skin it comes out of, its upper edge this far off the web
JOIN = 0.006                # DEFAULT (SL): two fins whose ends are closer than this stand on one foot
Q = np.r_[0, 0.07, 0.16, 0.28, 0.42, 0.57, 0.72, 0.86, 1.0, 1.12]      # rows, share of the way up; the last one turns in to the web behind the edge
ENDS = np.r_[0.14, 0.3, 0.48, 0.66, 0.83, 1.0]      # DEFAULT: columns past the fin's first and last ray, where the flesh runs down to nothing ...
END_LONG = 2.0              # DEFAULT: ... this many times its width there
FLESH = 0.75                # DEFAULT: the foot is solid this far up; over the rest the web's own thinness comes in
unit = lambda v: v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-15)
ease = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))


def stand(g, t, rays, spines, form):
    """g: a back or belly fin's fine sheet (rows, columns, 3), t: its shares. -> for each column: x, where it leaves the skin (P0, share t0), its length
    L and way up, how high (H, share `edge`) and how wide (W) the flesh stands round it; None for a fin too low to have a foot."""
    rows, nc = t.shape; q = (nc - 1) / (rays - 1); c = np.arange(nc); ph = c / q; top = bool(np.mean(g[-1, :, 1] - g[0, :, 1]) > 0); sg = 1.0 if top else -1.0
    h = sg * (g[..., 1] - line(form, top)(g[..., 0])); up_ = (h[:-1] < 0) & (h[1:] >= 0); r = np.array([np.flatnonzero(up_[:, i])[-1] if up_[:, i].any() else 0 for i in c]); a = np.clip(-h[r, c] / (h[r + 1, c] - h[r, c] + 1e-15), 0, 1)
    P0 = g[r, c] * (1 - a[:, None]) + g[r + 1, c] * a[:, None]; t0 = t[r, c] * (1 - a) + t[r + 1, c] * a; L = np.linalg.norm(g[-1] - P0, axis=1)
    if gaussian_filter1d(L, q, mode='nearest').max() < 3 * FOOT_LIM[0]: return None
    soft = np.clip((ph - (spines - 1)) / 2, 0, 1) if spines else np.ones(nc); L_ = gaussian_filter1d(L, q, mode='nearest')
    H = gaussian_filter1d(np.minimum(np.clip(L_ * (FOOT_SPINE + (FOOT_HIGH - FOOT_SPINE) * soft), *FOOT_LIM), 0.4 * L_), q, mode='nearest')
    gap = gaussian_filter1d(np.abs(np.gradient(P0[:, 0])) * q, q, mode='nearest')
    return dict(top=top, sg=sg, q=q, x=P0[:, 0], y=P0[:, 1], t0=t0, L=L, up=unit(g[np.minimum(r + 3, rows - 1), c] - P0), H=H, W=FOOT_WIDE * H, edge=np.minimum(t0 + H / np.maximum(L, 1e-9) * (1 - t0), 0.6), rib=RIB * np.minimum(gap, FOOT_WIDE * H) * (0.15 + 0.5 * np.cos(2 * np.pi * (ph - np.round(ph)))))


def line(form, top):
    edge = form.TOP if top else form.BOT; return lambda x: np.asarray(edge(np.clip(x, 0, form.XEND)), float)


def _section(form, x, y, sg, wide, n=28):
    """the way down the flank from each of the outline's points (x, y), square to the outline as seen from the side (straight down under a level back, forward where an
    angelfish's back end runs down to the stalk): points on the skin (len(x), n + 1, 3), the way walked, out to `wide`, and the outline's inward direction."""
    t = unit(np.stack([gaussian_filter1d(np.gradient(v), 1.0, mode='nearest') for v in (x, y)], -1)); m = sg * np.stack([t[:, 1], -t[:, 0]], -1); d = 1.1 * wide * np.linspace(0, 1, n + 1) ** 2
    X, Y = x[:, None] + d * m[:, :1], y[:, None] + d * m[:, 1:]; Z = np.asarray(form.skin_z(X, Y), float); Z[:, 0] = 0; P = np.stack([X, Y, Z], -1)
    return P, np.concatenate([np.zeros((len(x), 1)), np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=-1), 1)], 1), np.c_[m, 0 * x]


def _at(P, s, w):
    """the section's points a way w (len(x), k) along it, and the way there it runs (unit, from the flank to the midline)."""
    out, run = np.empty(w.shape + (3,)), np.empty(w.shape + (3,)); e = 2e-4
    for i in range(len(P)):
        g = lambda u: np.stack([np.interp(u, s[i], P[i, :, k]) for k in range(3)], -1)
        out[i] = g(w[i]); run[i] = unit(g(np.maximum(w[i] - e, 0)) - g(w[i] + e))
    return out, run


def _joined(B):
    """two fins on one line share their foot: at the join both have the mean of the two, eased in over a ray and a half. -> {fin: [first end joined, last]}."""
    on = {k: [False, False] for k in B}
    for a in B:
        for b in B:
            A, D = B[a], B[b]
            if a == b or A['top'] != D['top'] or abs(A['x'][-1] - D['x'][0]) > JOIN: continue
            on[a][1] = on[b][0] = True
            for key in ('x', 'y', 'H', 'W', 'up', 'rib'):
                m = 0.5 * (A[key][-1] + D[key][0])
                for S, e in ((A, -1), (D, 0)):
                    d = np.arange(len(S['x'])); d = d[::-1] if e else d; w = 1 - ease(d / (1.5 * S['q'])); S[key] = S[key] + (w[:, None] if S[key].ndim > 1 else w) * (m - S[key][e])
            for S in (A, D): S['up'] = unit(S['up'])
    return on


def _stout(b, x, up, H, pts, form):
    """how far out of the fin's plane whatever stands in the foot reaches at each column (rays' heads, spines, web), run smooth: the flesh covers it."""
    h = b['sg'] * (pts[:, 1] - line(form, b['top'])(pts[:, 0])); inside = (h > -0.004) & (h < 1.3 * H.max()); p, h = pts[inside], h[inside]
    lean = up[:, 0] / np.maximum(np.abs(up[:, 1]), 0.2); out = np.zeros(len(x)); near = 0.75 * np.maximum(np.abs(np.gradient(x)), 5e-4)
    for i in range(len(x)):
        k = (np.abs(p[:, 0] - x[i] - lean[i] * h) < near[i]) & (h < 1.2 * H[i] + 1e-4)
        if k.any(): out[i] = np.abs(p[k, 2]).max()
    return np.maximum(out, gaussian_filter1d(maximum_filter1d(out, 3), 1.0, mode='nearest'))


def build(cards, fines, form):
    """cards: the fins' cards (cage.json fins), fines: near_fins.build's sheets of the same names (with `stand`). -> {fin: dict(V, N, F, F1, UV, T, S (as the sheet's), look
    (the place on the skin each point was lifted from), rise (0 on the flank .. 1 at the upper edge), bare (how far the
    fin's own coat takes over from the skin's: it only begins where the fin leaves the back, below that its map holds the ground colour), one (points of one face), high, wide)}."""
    B = {k: dict(f['stand']) for k, f in fines.items() if f.get('stand')}; on = _joined(B); pts = []
    for k in B:      # every point on a ray's or the web's edges, not only its corners
        V = np.asarray(fines[k]['V'], float); F = np.array([q for q in fines[k]['F'] if len(q) == 4]); s = np.linspace(0, 1, 6)[None, :, None]
        for i, j in ((0, 1), (1, 2)): pts.append((V[F[:, i]][:, None] * (1 - s) + V[F[:, j]][:, None] * s).reshape(-1, 3))
    feet = {k: _foot(cards[k], fines[k], b, on[k], np.concatenate(pts), form) for k, b in B.items()}
    for a in B:      # (one skin over the join: the same points, facing the same way)
        for b in B:
            if a != b and on[a][1] and on[b][0] and abs(B[a]['x'][-1] - B[b]['x'][0]) < 1e-9 and B[a]['top'] == B[b]['top']:
                A, D = feet[a], feet[b]; k = len(Q)
                for o in (0, 1):
                    i, j = np.arange(k) + (o + 1) * A['one'] - k, np.arange(k) + o * D['one']; A['V'][i] = D['V'][j] = 0.5 * (A['V'][i] + D['V'][j]); A['N'][i] = D['N'][j] = unit(A['N'][i] + D['N'][j])
    return feet


def _foot(card, fine, b, joined, pts, form):
    from .near_fins import _shares
    M = int(card['median']['cols']); R = len(card['V']) // M; nc, rows = fine['cols'], fine['rows']; t = np.asarray(fine['T'])[:nc * rows].reshape(rows, nc); uv = np.asarray(fine['UV'])[:nc * rows].reshape(rows, nc, 2)
    col = np.linspace(0, M - 1, nc); du = (uv[0, -1, 0] - uv[0, 0, 0]) / (nc - 1); keys = ('x', 'y', 'H', 'W', 'up', 'rib', 't0', 'edge'); A = {n: np.asarray(b[n], float) for n in keys}; A.update(co=col, u=uv[0, :, 0])
    # past the first and the last ray the flesh runs down to nothing, unless the next fin stands there
    for e, s in ((0, -1), (-1, 1)):
        if joined[e]: continue
        w = ENDS[::-1] if s < 0 else ENDS; o = np.ones(len(w)); end = {n: v[e] for n, v in A.items()}
        xs = np.clip(end['x'] + s * np.linspace(0, END_LONG * end['W'], 60), 0.005, form.XEND - 0.002); arc = np.r_[0, np.cumsum(np.hypot(np.diff(xs), np.diff(line(form, b['top'])(xs))))]      # (along the outline: behind an angelfish's fins it runs straight down)
        xe = np.interp(w * END_LONG * end['W'], arc, xs); new = dict(x=xe, y=line(form, b['top'])(xe) + (end['y'] - line(form, b['top'])(end['x'])) * (1 - ease(w)), H=end['H'] * (1 - ease(w)), W=end['W'] * np.sqrt(np.maximum(1 - w ** 2, 0)), up=unit(end['up'] * (1 - ease(w))[:, None] + np.array([0, b['sg'], 0]) * ease(w)[:, None]), rib=0 * o, t0=o * end['t0'], edge=o * end['edge'], co=o * end['co'], u=end['u'] + s * np.minimum(w * 1.5 * abs(du), 0.012))
        A = {n: np.concatenate([new[n], A[n]] if s < 0 else [A[n], new[n]]) for n in A}
    x, H, up = A['x'], A['H'], unit(A['up']); n, k = len(x), len(Q); q1 = np.minimum(Q, 1.0); y = q1[None, :, None]; live = np.clip(H / np.interp(A['co'], col, b['H']), 0, 1)
    stout = np.interp(A['co'], col, COVER * _stout(b, b['x'], b['up'], b['H'], pts, form)) * live; W = np.maximum(A['W'], ROOMY * stout)
    P, s, m = _section(form, x, A['y'], b['sg'], float(W.max())); foot, run = _at(P, s, W[:, None]); foot, run = foot[:, 0], run[:, 0]; nrm = unit(np.cross(np.gradient(foot, axis=0), run)); nrm *= np.where(nrm[:, 2:] - (nrm * m).sum(1, keepdims=True) < 0, -1, 1)
    crest = np.stack([x, A['y'], 0 * x], -1) + m * (LIFT * (1 - live))[:, None]
    # each column a curve from the flank, leaving along the skin, to the edge, arriving along the ray; a ray's head and its slips stand out of it
    E = crest + up * H[:, None]; E[:, 2] = LIFT * live + BARE * stout; S0 = foot - nrm * LIFT; g = 0.8 * np.linalg.norm(E - S0, axis=1)[:, None, None]
    V = S0[:, None] * (2 * y ** 3 - 3 * y ** 2 + 1) + g * run[:, None] * (y ** 3 - 2 * y ** 2 + y) + E[:, None] * (3 * y ** 2 - 2 * y ** 3) + g * up[:, None] * (y ** 3 - y ** 2)
    face = lambda V, d: (lambda N: N * np.where((N * nrm[:, None]).sum(-1).mean(1)[:, None, None] < 0, -1, 1))(unit(np.cross(np.gradient(V, axis=0), np.gradient(V, d, axis=1))))
    V += face(V, q1 + np.r_[np.zeros(k - 1), 1e-3]) * ((A['rib'] * live)[:, None, None] * ease((y - 0.1) / 0.4) * (1 - ease((y - 0.6) / 0.4)))
    V[..., 2] = np.maximum(V[..., 2], stout[:, None] * (ease(q1 / 0.2) * (1 - (1 - BARE) * ease((q1 - 0.3) / 0.7)))[None]); V[:, -1] = E + up * (H * (Q[-1] - 1))[:, None]; V[:, -1, 2] = 0.0      # the lip: the edge turns in to the web
    way = np.cumsum(np.linalg.norm(np.diff(V[:, :-1], axis=1), axis=-1), 1); way = np.c_[np.zeros(n), way / (way[:, -1:] + 1e-15), np.ones(n)]; look = _at(P, s, W[:, None] * (1 - way))[0]
    N = face(V, np.arange(k)); N[:, -1] = N[:, -2]; w0 = 1 - ease(q1 / 0.35)[None, :, None]; N = unit(N * (1 - w0) + nrm[:, None] * w0)
    # its place in the fin's map: the strip the web has inside the foot; its hold: none on the flank, the ray's own at the edge
    T = way * A['edge'][:, None]; T[:, -1] = A['edge'] * 1.12; v0, v1 = uv[..., 1].min(), uv[..., 1].max(); UV = np.stack([np.repeat(A['u'][:, None], k, 1), v0 + T * (v1 - v0)], -1)
    ru = np.linspace(0, R - 1, rows); hold = ease(way) * np.clip(2 * live, 0, 1)[:, None]; near = np.clip(np.round(np.interp(A['co'], col, np.arange(nc))).astype(int), 0, nc - 1)
    rr = np.stack([np.interp(T[i], t[:, near[i]], ru) for i in range(n)]); cc = np.repeat(A['co'][:, None], k, 1).ravel(); S = diags((1 - hold).ravel()) @ _shares(cc, np.zeros(n * k), R, M) + diags(hold.ravel()) @ _shares(cc, rr.ravel(), R, M)
    i = np.arange(n * k).reshape(n, k); F = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4); V, N = V.reshape(-1, 3), N.reshape(-1, 3)
    if (np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 3]] - V[F[:, 0]]) * N[F[:, 0]]).sum() < 0: F = F[:, ::-1]
    mir = np.array([1.0, 1.0, -1.0]); F1 = [list(map(int, f)) for f in F]; one = len(V)
    return dict(V=np.vstack([V, V * mir]), N=np.vstack([N, N * mir]), F=F1 + [[j + one for j in f[::-1]] for f in F1], F1=F1, UV=np.tile(UV.reshape(-1, 2), (2, 1)), T=np.tile(T.ravel(), 2), S=vstack([S, S]).tocsr(), look=look.reshape(-1, 3), rise=way.ravel(), bare=np.clip((T - A['t0'][:, None]) / np.maximum(A['edge'] - A['t0'], 1e-6)[:, None] * 1.3 - 0.3, 0, 1).ravel(), one=one, high=H, wide=W)
