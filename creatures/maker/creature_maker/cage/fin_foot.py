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
SEE_FROM = 0.15             # DEFAULT: no sun comes through the foot this far up; from here to its upper edge it lets more and more through, as the web does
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


# ---- a side fin's foot. A pectoral or a pelvic is a paddle of rays on a short stalk of muscle (a tenth of the fin), over which the flank's own skin runs up onto the rays. The
# sheet used to come out of the flank along one straight line: a leaf stuck on (23 Dec, the snapper's stripe broke off in a step there).
PAIR_HIGH = dict(pectoral=0.13, pelvic=0.10)      # ESTIMATE from the photos (the snapper's record reads 0.12 and 0.10): share of a ray's length the flesh climbs ...
PAIR_LOW = 0.6              # DEFAULT: ... and no higher than this x the row of its rays' roots is long: a stalk, not a sleeve
PAIR_PLUMP = 0.16           # ESTIMATE: half the thickness of the muscle where the fin leaves the skin, x how high it climbs; it thins to the rays' own at its upper edge
PAIR_ENDS = 0.35            # DEFAULT: at the first and the last ray it is this much of that thick: a muscle's belly is in its middle
PAIR_LENS = 0.35            # DEFAULT: ... and it climbs only this much of its height there: seen from the side a lens, whose ends lie down on the flank
SWEPT = np.radians(45)      # DEFAULT: how far off the square of the rays' row the columns of the muscle's inner side may run along the rays
CLIMB = 0.85                # DEFAULT: over a fin that lies along the flank the muscle takes this share of its way up to come to its full height
PAIR_FILLET = 0.55          # DEFAULT: the round the skin makes from the flank onto the muscle, x how high it climbs
Q2 = np.r_[0, 0.08, 0.18, 0.3, 0.43, 0.56, 0.69, 0.81, 0.91, 1.0]      # rows, share of the way
TURN = np.radians([45, 68, 90, 112, 135])      # DEFAULT: past the first and the last ray it runs round the fin's edge onto the inner side: one closed collar
INNER = np.array([0.2, 1.0, 0.2])      # DEFAULT: how much a step along, up and out of the flank counts when the inner side looks for its paint on the outer one
RELAX = 30                  # DEFAULT: rounds of that
EVEN = 0.06                 # DEFAULT: ... its lower edge is run even over this share of the rays
TURN_IN = np.radians(28), 0.3                  # DEFAULT: ... and begins to turn this far over this share of the rays before it, so no ridge stands at the last ray


def build_pairs(cards, fines, form):
    """the feet of the side fins: {fin: dict as `build` gives, plus top (the fine sheet's point each column ends at)}."""
    return {k: _pair(k, cards[k], f, form) for k, f in fines.items() if k[-2:] in ('_L', '_R') and f.get('leave') is not None}


RAY_SHOWS = 0.3             # DEFAULT: over this share of its length past the flesh a side fin's ray comes up out of it: at the flesh's edge the fin is one smooth sheet


def flesh(foot):
    """what a foot says of its thickness in the export (COLOR_0 R): 1 = as thick as the body, 0.9 = rays and web. The engine lights the first as skin and the second as a thin sheet (creature_school.gdshader fin_flesh)."""
    return 1 - 0.1 * np.clip((np.resize(foot['rise'], len(foot['V'])) - SEE_FROM) / (1 - SEE_FROM), 0, 1)


def root_facing(foot, sheet):
    """a side fin's normals where it leaves its foot: the smooth sheet's own at the flesh's edge, each ray's further out. (Without a foot a side fin's root is lit as the skin it cuts
    through; a pelvic stands across the belly's skin, and lit so it began as a dark patch under a pale foot.)"""
    n = np.asarray(sheet, float); w = (1 - ease(foot['past'] / RAY_SHOWS))[:, None]; same = 1.0 if np.median((n * foot['root']).sum(1)) >= 0 else -1.0      # (a pelvic's faces are told apart by its winding, not by which side the belly calls out)
    return unit(n * (1 - w) + same * foot['root'] * w)


def facing(foot, sheet):
    """a foot's normals: a side fin's take the fin's own (sheet: the fine fin's) over its upper half, so the light runs from the flank onto the rays without a step."""
    if 'top' not in foot: return foot['N']
    b = ease((foot['rise'] - 0.5) / 0.5)[:, None]; n = np.asarray(sheet, float)[foot['top']]; n = n * np.where((n * foot['N']).sum(1, keepdims=True) < 0, -1, 1); return unit(foot['N'] * (1 - b) + n * b)


def _pair(name, card, fine, form):
    from ..form import grad
    from .near_fins import _grid, _shares
    nc, rows = fine['cols'], fine['rows']; g = np.asarray(fine['V'], float)[:nc * rows].reshape(rows, nc, 3); t = np.asarray(fine['T'], float)[:nc * rows].reshape(rows, nc); uv = np.asarray(fine['UV'], float)[:nc * rows].reshape(rows, nc, 2)
    R, M = _grid(card)[2].shape; sd = form.sd_flank; k = len(Q2)
    # where each ray comes out of the skin (its first crossing: a short low ray lies along the flank and near_fins.leave counts from where it lets go), and how high the flesh climbs it
    h = sd(g); r = np.array([(np.flatnonzero((h[:-1, j] < 0) & (h[1:, j] >= 0)).tolist() or [0])[0] for j in range(nc)]); j = np.arange(nc); lv = t[r, j] + (t[r + 1, j] - t[r, j]) * np.clip(-h[r, j] / (h[r + 1, j] - h[r, j] + 1e-15), 0, 1)
    lv = gaussian_filter1d(lv, 2, mode='nearest'); long_ = np.linalg.norm(g[-1] - g[0], axis=1); at = lambda s: np.stack([[np.interp(s[c], t[:, c], g[:, c, q]) for q in range(3)] for c in range(nc)])
    base = np.linalg.norm(np.diff(at(lv), axis=0), axis=1).sum(); lens = _lens(np.linspace(-1, 1, nc), PAIR_LENS); edge = lv + gaussian_filter1d(np.minimum(np.minimum(PAIR_HIGH[name[:-2]] * np.maximum(long_, 0.5 * long_.max()), PAIR_LOW * base) / long_, 0.35) * lens, 2, mode='nearest') * (1 - lv)
    def onto(P):      # the skin next to a point
        for _ in range(8):
            G = grad(sd, P); P = P - np.clip(sd(P), -0.02, 0.02)[..., None] * G
        return P
    P0, E = at(lv), at(edge); up = unit(at(edge + 0.05) - at(np.maximum(edge - 0.03, 0))); across = np.gradient(E, axis=0); n = unit(np.cross(across, up))
    P0 = onto(P0); N0 = grad(sd, P0); n = n * np.where((n * N0).sum(1).mean() < 0, -1, 1); high = np.linalg.norm(E - P0, axis=1); high = gaussian_filter1d(high, 1.5, mode='nearest'); flat = lambda v, m: unit(v - (v * m).sum(-1, keepdims=True) * m)
    # what stands in it: the rods' and the web's half thickness over the foot's upper half, run smooth
    V_, T_ = np.asarray(fine['V'], float), np.asarray(fine['T'], float); rod = np.arange(len(V_)) >= nc * rows; c_ = np.clip(np.round((np.asarray(fine['UV'])[:, 0] - uv[0, 0, 0]) / (uv[0, -1, 0] - uv[0, 0, 0]) * (nc - 1)).astype(int), 0, nc - 1); near = rod & (T_ < edge[c_] * 1.1)
    thick = np.zeros(nc); np.maximum.at(thick, c_[near], _over(V_[near], g, n)); thick = gaussian_filter1d(maximum_filter1d(thick, 5), 1.5, mode='nearest')
    even = lambda A: gaussian_filter1d(A, EVEN * nc, axis=0, mode='nearest'); P1 = onto(even(P0)); N1 = grad(sd, P1); side = flat(np.gradient(P1, axis=0), N1); d = np.cross(N1, side); d = d * np.sign((d * flat(n - unit(E - P0), N0)).sum())      # (where it starts on the skin runs even and
    # square to the row of roots: each ray's own way out of the skin is uneven by a little, and a fan's rays meet in front of it; drawn out along them to a wide foot's edge the columns crossed. In
    # front of a hollow row even square ones meet: there they take their places in the rays' order)
    # ... and on its inner side, as far as the fin lies along the flank, along the rays (no further than SWEPT off that square): a trevally's rays run 40 degrees off the square of their row, and the
    # inner columns of the first ones began above the fin, climbed over the muscle's rim and came down again behind it: a shelf over the fin that faced the sky
    ray = flat(np.repeat(np.mean(unit(E - P0), 0)[None], nc, 0), N1); lie = ease((np.linalg.norm(flat(unit(E - P0), N0), axis=1).mean() - 0.45) / 0.35); c_o = np.maximum(-(ray * d).sum(1), 1e-3)
    along = unit(d - side * (lie * np.clip((ray * side).sum(1) / c_o, -np.tan(SWEPT), np.tan(SWEPT)))[:, None]); toward = lambda q, a: unit(d[q] * (1 + np.cos(a)) + along[q] * (1 - np.cos(a)))
    st = []      # columns: (fine column, direction it starts from on the skin, side of the fin it ends on, how far it has turned: < 0 round the first ray, > 0 round the last)
    x = np.arange(nc) / (nc - 1); soft = TURN_IN[0] * (np.clip((x - 1) / TURN_IN[1] + 1, 0, 1) ** 2 - np.clip(1 - x / TURN_IN[1], 0, 1) ** 2)
    for q, a in [(0, -a) for a in TURN[::-1]] + list(enumerate(soft)) + [(nc - 1, a) for a in TURN] + [(q, np.pi - soft[q]) for q in range(nc - 1, -1, -1)] + [(0, -TURN[-1])]:
        f = np.clip(np.sign(a) * max(abs(a) - TURN_IN[0], 0) * np.pi / (np.pi - 2 * TURN_IN[0]), -np.pi, np.pi)
        st.append((q, np.cos(a) * toward(q, a) + np.sin(a) * side[q], np.cos(f) * n[q] + np.sin(f) * unit(across[q]), f))
    c = np.array([s[0] for s in st]); go = unit(np.array([s[1] for s in st])); face = unit(np.array([s[2] for s in st])); a = np.array([s[3] for s in st]); H = float(high.mean())
    field = _flesh(at, lv, edge, thick, H, sd); W = np.full(len(c), 0.1 * H)      # it begins where the round leaves the flank
    for _ in range(20):
        S0 = onto(P1[c] + go * W[:, None]); m = field(S0, True) < 0; W = W + np.where(m, 0.06 * H, 0)
        if not m.any(): break
    W = gaussian_filter1d(maximum_filter1d(W[:-1], 5, mode='wrap'), EVEN * nc, mode='wrap')[np.r_[:len(W) - 1, 0]]; S0 = P1[c] + go * W[:, None]
    for q in (np.arange(len(TURN), len(TURN) + nc), np.arange(len(c) - 2, len(TURN) * 2 + nc - 1, -1)): S0[q] = S0[q[np.argsort(S0[q] @ unit(P1[-1] - P1[0]), kind='stable')]]
    S0 = onto(gaussian_filter1d(S0[:-1], 1.5, axis=0, mode='wrap')[np.r_[:len(c) - 1, 0]]); n0 = grad(sd, S0)
    end = E[c] + face * 0.3 * LIFT; run = flat(P0[c] - S0, n0); L = np.linalg.norm(end - S0, axis=1)[:, None, None]; y = Q2[None, :, None]
    V = S0[:, None] * (2 * y ** 3 - 3 * y ** 2 + 1) + 0.9 * L * run[:, None] * (y ** 3 - 2 * y ** 2 + y) + end[:, None] * (3 * y ** 2 - 2 * y ** 3) + 0.9 * L * up[c][:, None] * (y ** 3 - y ** 2)
    out = unit(n0[:, None] * (1 - y) + face[:, None] * y); V = V + out * (4 * y * (1 - y)) * 0.12 * L; w = np.r_[0, np.ones(k - 2), 0][None, :, None]      # (its last row lies down on the web: standing off it by the rays' thickness its edge was an open lip, a dark line under the foot)
    for _ in range(RELAX):      # ... and its net runs even, or columns that start from a hollow edge cross on their way in: each point slides toward the middle of its neighbours, along the muscle
        U = V[:-1]; ring = 0.5 * (np.roll(U, 1, 0) + np.roll(U, -1, 0)) - U; ring[:, 1:-1] = 0.5 * ring[:, 1:-1] + 0.25 * (U[:, 2:] + U[:, :-2]) - 0.5 * U[:, 1:-1]; o = out[:-1]; ring -= (ring * o).sum(-1, keepdims=True) * o
        al = unit(np.roll(U[:, 0], -1, 0) - np.roll(U[:, 0], 1, 0)); ring[:, 0] = (ring[:, 0] * al).sum(1, keepdims=True) * al; ring[:, -1] = 0; V[:-1] = U + 0.5 * ring; V[-1] = V[0]
    S0 = V[:, 0] = onto(V[:, 0]); n0 = grad(sd, S0)
    for _ in range(8):      # every point onto the muscle's own surface
        q = V.reshape(-1, 3); G = grad(field, q); V = V - w * (np.clip(field(q), -0.15 * H, 0.15 * H)[:, None] * G).reshape(V.shape)
    lies = 1 - ease((np.abs((unit(E - P0) * N0).sum(1)) - 0.45) / 0.35)[c][:, None, None]; N = grad(field, V.reshape(-1, 3)).reshape(V.shape)
    # ... but over a fin that lies along the flank it climbs no faster than what it covers: the plate about the roots stood at its full height a third of the way up, long before the rays came
    # out of the skin, and the front of the muscle caught the light as a drawn line (the snapper: 29 degrees off the skin beside it, 23 Dec)
    q = V.reshape(-1, 3); h = sd(q).reshape(V.shape[:2]); far = np.c_[np.zeros(len(c)), np.cumsum(np.linalg.norm(np.diff(V, axis=1), axis=2), 1)]; top = gaussian_filter1d(h.max(1)[:-1], 2, mode='wrap')[np.r_[:len(c) - 1, 0]][:, None]
    low = np.clip(np.cos(a), 0, 1)[:, None] * lies[..., 0]; V = V - (low * np.maximum(h - top * ease(far / (CLIMB * far[:, -1:])), 0))[..., None] * grad(sd, q).reshape(V.shape)
    # (and on its inner side, in the narrow gap between the flank and the fin, no column comes down again: the field has two skins there, a hair apart, and a point fell back onto the lower one)
    q = V.reshape(-1, 3); h = sd(q).reshape(V.shape[:2]); fell = np.clip(-np.cos(a), 0, 1)[:, None] * lies[..., 0] * (np.maximum.accumulate(h, 1) - h); fell[-1] = fell[0]; V = V + fell[..., None] * grad(sd, q).reshape(V.shape); low = np.maximum(low, ease(fell / (0.02 * H)))
    turn = np.cross(np.gradient(V, axis=0), np.gradient(V, axis=1)); turn[[0, -1]] = np.cross(V[1] - V[-2], np.gradient(V[0], axis=0)); turn = unit(turn * np.where((turn * N).sum(-1, keepdims=True) < 0, -1, 1)); N = unit(N * (1 - low[..., None]) + turn * low[..., None])
    N[:, 0] = n0; N[:, -1] = unit(N[:, -2] + face); V[:, 0] = S0 - n0 * LIFT
    # the skin it was lifted from: under a fin that lies along the flank the skin right below each point (its stripes run on over the foot as they are); under one that stands off it
    # the flank from where the foot starts to under its upper edge. Worn as far as the fin's own root wears it there (near_fins.root_skin: free)
    look = onto((V * lies + (S0[:, None] * (1 - y) + onto(E[c])[:, None] * y) * (1 - lies)).reshape(-1, 3)); T = Q2[None] * edge[c][:, None]; v0, v1 = uv[..., 1].min(), uv[..., 1].max(); u = uv[0, c, 0][:, None]
    # its place on the fin's map: at its upper edge every column at its own ray, at its lower edge spread over the map's whole width, so the stations round the first and the last ray have
    # paint of their own (all on one line of texels, a stripe that runs over the first ray broke off there); the inner side reads what the outer does
    m = nc + 2 * len(TURN); far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(S0[:m], axis=0), axis=1))]; far = uv[0, 0, 0] + far / far[-1] * (uv[0, -1, 0] - uv[0, 0, 0])
    from scipy.spatial import cKDTree
    # and at its lower edge the inner side reads what is painted on the outer one next to it, above all as far up the flank as it stands itself: a coat changes up a flank far more than along
    # it. It read the outer side's paint ray by ray, and there the same ray starts lower: over the trevally's side fin, where one looks down behind it, the belly's pale silver stood as a
    # knob on the blue flank (23 Dec)
    q = S0 * INNER; far = np.r_[far, far[cKDTree(q[:m]).query(q[m:])[1]]]; far[m:] = gaussian_filter1d(far, 2, mode='nearest')[m:]; far[-1] = far[0]; far = far[:, None]
    UV = np.stack([far * (1 - Q2) + u * Q2, v0 + T * (v1 - v0)], -1)
    co = c * (M - 1) / (nc - 1); ru = np.linspace(0, R - 1, rows); hold = np.repeat(ease(Q2)[None], len(c), 0); cc = np.repeat(co[:, None], k, 1).ravel(); rr = np.repeat(np.array([np.interp(edge[i], t[:, i], ru) for i in c])[:, None], k, 1).ravel()
    S = diags((1 - hold).ravel()) @ _shares(cc, np.zeros(len(cc)), R, M) + diags(hold.ravel()) @ _shares(cc, rr, R, M)
    i = np.arange(len(c) * k).reshape(len(c), k); F = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4); V, N = V.reshape(-1, 3), N.reshape(-1, 3)
    if (np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 3]] - V[F[:, 0]]) * N[F[:, 0]]).sum() < 0: F = F[:, ::-1]
    F = [list(map(int, f)) for f in F]; top = np.array([int(np.argmin(np.abs(t[:, j] - edge[j]))) * nc + j for j in c]); own = np.arange(len(c) * k) < m * k
    return dict(V=V, N=N, F=F, F1=[f for f in F if own[f].all()], UV=UV.reshape(-1, 2), T=T.ravel(), S=S.tocsr(), look=look, root=n[c_], past=T_ - edge[c_], rise=np.tile(Q2, len(c)), free=((edge - lv)[c][:, None] * Q2).ravel(), one=len(V), high=float(high.max()), wide=float(W.max()), top=np.repeat(top, k))


_lens = lambda x, end: end + (1 - end) * np.sqrt(np.clip(1 - x * x, 0, 1))      # 1 in the middle of a row (x = 0), `end` at its first and last (-1, 1)


def _flesh(at, lv, edge, thick, H, sd):
    """the muscle of a side fin and the skin that runs from the flank onto it, as one distance field: a plate about the rays' roots, thick at the skin and thin as the rays at its upper edge
    (round at the first and the last ray), joined to the body with a round that runs out up the rays. field(P, True) = how far P lies outside the round."""
    from scipy.spatial import cKDTree
    fine = lambda v, h: int(np.clip(np.ceil(v / h), 8, 400)); n = fine(np.linalg.norm(np.diff(at(edge), axis=0), axis=1).sum(), 0.02 * H); j = np.linspace(0, len(lv) - 1, n); i = np.arange(len(lv)); s = np.linspace(-0.6, 1.0, fine(1.6 * H, 0.02 * H)); col = lambda v: np.stack([np.interp(j, i, v[:, q]) for q in range(v.shape[1])], -1)
    C = np.concatenate([col(at(np.clip(lv + u * (edge - lv), 0, 1))) for u in s]); s_ = np.repeat(s, n); up = np.clip(s_, 0, 1); x = np.tile(np.linspace(-1, 1, n), len(s)); belly = _lens(x, PAIR_ENDS); tall = _lens(x, PAIR_LENS); r = LIFT + BARE * np.tile(np.interp(j, i, thick), len(s)) + PAIR_PLUMP * H * belly * (1 - up) * (1 + 0.6 * up); tree = cKDTree(C)
    def field(P, reach=False):
        P = np.asarray(P, float); d, q = tree.query(P.reshape(-1, 3), k=40); e = d - r[q]; m = e.min(1, keepdims=True); w = np.exp(-(e - m) / (0.012 * H)); w /= w.sum(1, keepdims=True); f = (e * w).sum(1); u = (w * up[q]).sum(1); k = PAIR_FILLET * H * (w * tall[q]).sum(1) * (1 - u * u) + 1e-9
        if reach: return (f - k).reshape(P.shape[:-1])
        b = sd(P.reshape(-1, 3)); h = np.clip(1 - np.abs(f - b) / k, 0, 1); return (np.minimum(f, b) - 0.25 * k * h * h).reshape(P.shape[:-1])
    return field


def _over(P, g, n):
    """how far points stand off the sheet g (rows, columns, 3) on the side its columns' facings n look to."""
    from scipy.spatial import cKDTree
    G = g.reshape(-1, 3); i = cKDTree(G).query(P)[1]; return np.maximum(((P - G[i]) * n[i % g.shape[1]]).sum(1), 0)
