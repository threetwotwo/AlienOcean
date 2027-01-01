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
from ..form import TAIL_LOBE as SKIN_LOBE

FOOT_HIGH = 0.16            # ESTIMATE from the photos: share of a soft ray's length the flesh climbs
FOOT_SPINE = 0.09           # ESTIMATE: ... of a spine's: it stands in a low sheath and folds down into it
FOOT_LIM = (0.004, 0.017)   # DEFAULT (SL): and never less or more than this
FOOT_OWN = 0.06             # DEFAULT (SL): ... or than this, where the record says how high it is
WALL = 0.8                  # DEFAULT: how far a back or belly fin's foot turns its shading to the side over its first third: a low foot is nearly a saddle and faced the sky, while the back beside it lay in the fin's own shadow: a sunlit thread along a trevally's back (25 Dec)
SKIN_UP = 0.6               # DEFAULT: how soon a back or belly fin's own colour takes over on its foot (power of the way up; at 0.6 half way at 0.4 of it). At 1.3 the back's paint stood up the foot to two thirds, a wall that faces the sun: one hard pale line along a trevally's blue fins (blind judge, 25 Dec)
FOOT_RISE = 0.45            # DEFAULT: a high foot rises to its height over the fin's first rays, this much for each step behind its front: at full height from the first ray it ran out over the nape as a hood (moorish idol, 25 Dec)
FOOT_WIDE = 1.15            # DEFAULT: its reach down the flank x its height (the slips run down between the body's muscles at about 45 deg)
RIB = 0.09                  # ESTIMATE from the photos: how far a ray's head and its slips stand out of the band, x the rays' spacing (or the band's width, where that is less)
COVER = 1.2                 # DEFAULT: flesh over a ray's head, x the ray's half width ...
BARE = 0.2                  # DEFAULT: ... which thins to this share of it at the upper edge: a ray comes out of the flesh little by little, not through a hole in a kerb
ROOMY = 1.8                 # DEFAULT: the band is at least this many times as wide as what stands in it is thick
TUCK = 1.0, 6.0             # DEFAULT: a foot's points that stand less than the first x LIFT over the drawn skin lie under it, over the second x LIFT they stay where they are
SHEATH = 0.65               # DEFAULT: a ray thickens over this share of the flesh round it below the flesh's edge, and comes to its full thickness a quarter of its height past it
TUCK_LIT = 14.0             # DEFAULT: over this many x LIFT its shading turns from the skin's to its own ...
TUCK_LIT_UP = 0.4           # DEFAULT: ... or over this share of its height, where that is less: a low foot stood within those LIFTs up to its edge and kept the shading of the ridge under it, flat to the sky: a pale thread along the back under a trevally's fins (26 Dec)
TUCK_DEEP = 0.02            # NUM (SL): how far the skin under a foot's point is looked for
LIFT = 0.0003               # DEFAULT (SL): the foot's lower edge lies this far under the skin it comes out of, its upper edge this far off the web
THIN = 0.15                 # DEFAULT: between two rays the flesh's edge lies this x LIFT over the web: on it, not through it
JOIN = 0.006                # DEFAULT (SL): two fins whose ends are closer than this stand on one foot
Q = np.r_[0, 0.07, 0.16, 0.28, 0.42, 0.57, 0.72, 0.86, 1.0, 1.12]      # rows, share of the way up; the last one turns in to the web behind the edge
ENDS = np.r_[0.14, 0.3, 0.48, 0.66, 0.83, 1.0]      # DEFAULT: columns past the fin's first and last ray, where the flesh runs down to nothing ...
END_LONG = 2.0              # DEFAULT: ... this many times its width there
FLESH = 0.45                # DEFAULT: the foot is solid this far up; over the rest the web's own thinness comes in
SEE_FROM = 0.15             # DEFAULT: no sun comes through the foot this far up; from here to its upper edge it lets more and more through, as the web does
WEB_LESS = 0.85             # NUM: a fin's sheet at its tips is this much less than as thick as the body, evenly from its root (blender/export_glb.py colours it so)
unit = lambda v: v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-15)
ease = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))


def stand(g, t, rays, spines, form, foot=None, show=1.0):
    """g: a back or belly fin's fine sheet (rows, columns, 3), t: its shares. show: how much of its rays the flesh tells of (record skeleton.median.<fin>.rays_show). -> for each column: x, where it leaves the skin (P0, share t0), its length
    L and way up, how high (H, share `edge`) and how wide (W) the flesh stands round it; None for a fin too low to have a foot. foot: the species' own
    share of its rays (record skeleton.median.<fin>.baseBand.w): a clownfish's back and belly fins are body for a third of their height, a fin with a line along its base looked stuck on (24 Dec).
    A back fin is the one that stands on the back: told by its tips over its roots, one whose rays trail lower than they start (threadfin butterflyfish) was a belly fin with no foot (25 Dec)."""
    rows, nc = t.shape; q = (nc - 1) / (rays - 1); c = np.arange(nc); ph = c / q; x0 = g[0, :, 0]; top = bool(np.mean(g[0, :, 1] - 0.5 * (line(form, True)(x0) + line(form, False)(x0))) > 0); sg = 1.0 if top else -1.0
    h = sg * (g[..., 1] - line(form, top)(g[..., 0])); up_ = (h[:-1] < 0) & (h[1:] >= 0); r = np.array([np.flatnonzero(up_[:, i])[-1] if up_[:, i].any() else 0 for i in c]); a = np.clip(-h[r, c] / (h[r + 1, c] - h[r, c] + 1e-15), 0, 1)
    P0 = g[r, c] * (1 - a[:, None]) + g[r + 1, c] * a[:, None]; t0 = t[r, c] * (1 - a) + t[r + 1, c] * a; L = np.linalg.norm(g[-1] - P0, axis=1)
    if gaussian_filter1d(L, q, mode='nearest').max() < 3 * FOOT_LIM[0]: return None
    soft = np.clip((ph - (spines - 1)) / 2, 0, 1) if spines else np.ones(nc); L_ = gaussian_filter1d(L, q, mode='nearest')
    high, lim = (foot, (FOOT_LIM[0], FOOT_OWN)) if foot else (FOOT_HIGH, FOOT_LIM); H = gaussian_filter1d(np.minimum(np.clip(L_ * (FOOT_SPINE + (high - FOOT_SPINE) * soft), *lim), 0.4 * L_), q, mode='nearest')
    if foot: H = np.minimum(H, FOOT_LIM[1] + FOOT_RISE * np.minimum(P0[:, 0] - P0[:, 0].min(), P0[:, 0].max() - P0[:, 0]))
    gap = gaussian_filter1d(np.abs(np.gradient(P0[:, 0])) * q, q, mode='nearest')
    return dict(top=top, sg=sg, q=q, x=P0[:, 0], y=P0[:, 1], t0=t0, L=L, up=unit(g[np.minimum(r + 3, rows - 1), c] - P0), H=H, W=FOOT_WIDE * H, edge=np.minimum(t0 + H / np.maximum(L, 1e-9) * (1 - t0), 0.6), rib=RIB * show * np.minimum(gap, FOOT_WIDE * H) * (0.15 + 0.5 * np.cos(2 * np.pi * (ph - np.round(ph)))))


def line(form, top):
    """the outline the fins of the back or the belly stand on. The stalk's own rounds off at its end; the flesh of the tail's foot carries it straight on from there."""
    edge = form.TOP if top else form.BOT
    return lambda x: np.asarray(form.stalk(top, np.clip(x, 0, form.XEND)) if hasattr(form, 'stalk') else edge(np.clip(x, 0, form.XEND)), float)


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


def seat(skin, P, n, reach=0.004):
    """how far along n each point P has to go to lie on the drawn skin (points, faces): the body's mesh runs in straight pieces from point to point, up to a thousandth of the fish under the form's
    own round back, and a foot laid on the form began in the air beside it: a dark slit and a light hairline along its lower edge (24 Dec). 0 where the skin is not met within `reach`."""
    from scipy.spatial import cKDTree
    V, T = np.asarray(skin[0], float), np.asarray([[q[0], q[i], q[i + 1]] for q in skin[1] for i in range(1, len(q) - 1)]); lo, hi = P.min(0) - 5 * reach, P.max(0) + 5 * reach; T = T[(V[T].max(1) >= lo).all(1) & (V[T].min(1) <= hi).all(1)]
    if not len(T): return np.zeros(len(P))
    A, e1, e2 = V[T[:, 0]], V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]; c, t = np.zeros(len(P)), np.zeros(len(P)); k = min(48, len(T)); near = cKDTree(A + (e1 + e2) / 3).query(P, k=k)[1].reshape(len(P), -1); best = np.full(len(P), np.inf)
    for j in range(near.shape[1]):      # (a line through a triangle, Moeller and Trumbore 1997)
        a, u, v = A[near[:, j]], e1[near[:, j]], e2[near[:, j]]; h = np.cross(n, v); d = (u * h).sum(1); d = np.where(np.abs(d) < 1e-15, 1e-15, d); s = P - a; b = (s * h).sum(1) / d; q = np.cross(s, u); g = (n * q).sum(1) / d; w = (v * q).sum(1) / d
        ok = (b > -1e-3) & (g > -1e-3) & (b + g < 1.001) & (np.abs(w) < reach) & (np.abs(w) < best); best[ok] = np.abs(w[ok]); t[ok] = w[ok]
    return t


def _even_light(P, N, wide=0.0045):
    """normals evened over so much of the fish (body lengths): the rim of a side fin's foot turns to the sky within a hair, and that hair shone as a white scratch at the top of its root (trevally,
    sergeant major, moon wrasse, 29 Dec). Only points that face much the same way count."""
    from scipy.spatial import cKDTree
    q = cKDTree(P).query_pairs(2 * wide, output_type='ndarray'); i, j = np.r_[q[:, 0], q[:, 1], np.arange(len(P))], np.r_[q[:, 1], q[:, 0], np.arange(len(P))]; w = np.exp(-(np.linalg.norm(P[i] - P[j], axis=1) / wide) ** 2) * np.maximum((N[i] * N[j]).sum(1) + 0.2, 0)
    out = np.zeros_like(N); np.add.at(out, i, N[j] * w[:, None]); return unit(out)


def tuck(foot, skin, sd, columns=0):
    """a foot lies over the drawn skin or under it, never in it. Its lower part runs out along the flank a hair above it, and the flank is drawn in straight pieces: over a quarter of every foot the
    two sheets lay in one another and showed in patches, a crumpled light bit at the front of the trevally's side fin and a hairline under the back fins (24 Dec). What stands less than TUCK
    of LIFTs over the drawn skin goes under it, so the foot comes out of the skin at an angle, along one line. sd: the body's distance field, for which way is out."""
    from ..form import grad
    V = foot['V']; n = unit(grad(sd, V)); d = seat(skin, V, n, TUCK_DEEP); h = -d; up = np.resize(foot['rise'], len(V)); free = (d != 0) * (1 - ease((up - 0.55) / 0.25)); x = ease((h / LIFT - TUCK[0]) / (TUCK[1] - TUCK[0]))
    was = h
    if columns:      # (a side fin's foot rises so slowly over the flank that single points of it stood in and out by turns: patches of flank in the trevally's foot, once it had a colour of its own. Each column comes out once, on
        # one line round the foot, and stays out)
        X = (h / LIFT > TUCK[0]).reshape(-1, columns); first = np.where(X[:, ::-1].all(1), 0, columns - np.argmin(X[:, ::-1], 1)).astype(float); first[X[:, -1] == 0] = columns - 1
        m = len(first) - 1; line = gaussian_filter1d(maximum_filter1d(np.minimum(first[:m], columns - 3), 7, mode='wrap'), 4.0, mode='wrap')[np.r_[:m, 0]]; x = ease((np.arange(columns)[None] - line[:, None] + 0.5) / 1.0).ravel(); h = np.where(x > 0, np.maximum(h, 3 * LIFT * x), h)
        q_ = up.reshape(-1, columns); q0 = np.array([np.interp(l_, np.arange(columns), r_) for l_, r_ in zip(line, q_)])[:, None]; foot['seen'] = np.clip((q_ - q0) / np.maximum(1 - q0, 1e-6), 0, 1).ravel()      # (how far up each point is of what stands out of the skin: near_fins.pair_skin paints by it)
    if columns: foot['N'] = _even_light(V, foot['N'])
    foot['V'] = V + n * (free * (h * x + (np.minimum(h, 0) - 2 * LIFT) * (1 - x) - was))[:, None]; w = ((d != 0) * (1 - ease(np.maximum((h / LIFT - TUCK[0]) / TUCK_LIT, foot.get('seen', up) / TUCK_LIT_UP))))[:, None]; foot['N'] = unit(foot['N'] * (1 - w) + n * w); return foot      # (and where it comes out it faces as the skin does: no line of light along it. Counted from where a side fin's foot comes out: at its two ends that is half way up, and there it had turned to the sky already, a crest of bright crumbs at the top of three of five, 29 Dec)


def sheathe(fines):
    """the rays of the back and belly fins inside their feet: each thins on its way down into the flesh, to a tenth of its thickness well before the back's skin, so none comes out
    through the flesh or the skin below it: at every ray a dark speck stood on the line where the foot comes out of the back (24 Dec). Done to the sheets themselves, once the feet are built."""
    for f in fines.values():
        b = f.get('stand')
        if not b: continue
        V = f['V'] = np.array(f['V'], float); nc, rows = f['cols'], f['rows']; n = nc * rows; T, uv = np.asarray(f['T'], float), np.asarray(f['UV'], float)[:, 0]; g, t = V[:n].reshape(rows, nc, 3), T[:n].reshape(rows, nc); rod = np.arange(n, len(V))
        c = np.clip((uv[rod] - uv[0]) / (uv[nc - 1] - uv[0]) * (nc - 1), 0, nc - 1); i = np.round(c).astype(int); mid = np.array([np.interp(a, t[:, j], g[:, j, 2]) for a, j in zip(T[rod], i)]); s = 0.1 + 0.9 * ease((T[rod] / np.maximum(b['edge'][i], 1e-9) - 1 + SHEATH) / (SHEATH + 0.25))
        V[rod, 2] = mid + (V[rod, 2] - mid) * s
    return fines


def build(cards, fines, form, skin=None):
    """cards: the fins' cards (cage.json fins), fines: near_fins.build's sheets of the same names (with `stand`). -> {fin: dict(V, N, F, F1, UV, T, S (as the sheet's), look
    (the place on the skin each point was lifted from), rise (0 on the flank .. 1 at the upper edge), bare (how far the
    fin's own coat takes over from the skin's: it only begins where the fin leaves the back, below that its map holds the ground colour), one (points of one face), high, wide)}.
    skin: the drawn body, (points, faces): the feet are let into that (seat)."""
    B = {k: dict(f['stand']) for k, f in fines.items() if f.get('stand')}; on = _joined(B); pts = []
    for k in B:      # every point on a ray's or the web's edges, not only its corners
        V = np.asarray(fines[k]['V'], float); F = np.array([q for q in fines[k]['F'] if len(q) == 4]); s = np.linspace(0, 1, 6)[None, :, None]
        for i, j in ((0, 1), (1, 2)): pts.append((V[F[:, i]][:, None] * (1 - s) + V[F[:, j]][:, None] * s).reshape(-1, 3))
    feet = {k: _foot(cards[k], fines[k], b, on[k], np.concatenate(pts), form, skin) for k, b in B.items()}
    if skin is not None: feet = {k: tuck(f, skin, form.sd_body) for k, f in feet.items()}
    for a in B:      # (one skin over the join: the same points, facing the same way)
        for b in B:
            if a != b and on[a][1] and on[b][0] and abs(B[a]['x'][-1] - B[b]['x'][0]) < 1e-9 and B[a]['top'] == B[b]['top']:
                A, D = feet[a], feet[b]; k = len(Q)
                for o in (0, 1):
                    i, j = np.arange(k) + (o + 1) * A['one'] - k, np.arange(k) + o * D['one']; A['V'][i] = D['V'][j] = 0.5 * (A['V'][i] + D['V'][j]); A['N'][i] = D['N'][j] = unit(A['N'][i] + D['N'][j])
    return feet


def _foot(card, fine, b, joined, pts, form, skin=None):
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
    # (between two rays it runs out onto the web and ends in it, with no thickness left; it stood off the web by the rays' own thickness there, a row of small straight shelves. 24 Dec)
    ray = np.clip(1 - np.abs(np.interp(A['co'], col, np.arange(nc)) / b['q'] - np.round(np.interp(A['co'], col, np.arange(nc)) / b['q'])) * b['q'], 0, 1); own = (BARE * stout) * ray
    E = crest + up * H[:, None]; E[:, 2] = np.maximum(own, THIN * LIFT * live); S0 = foot + nrm * ((np.minimum(seat(skin, foot, nrm), 0) if skin is not None else 0 * live) - LIFT)[:, None]; g = 0.8 * np.linalg.norm(E - S0, axis=1)[:, None, None]
    V = S0[:, None] * (2 * y ** 3 - 3 * y ** 2 + 1) + g * run[:, None] * (y ** 3 - 2 * y ** 2 + y) + E[:, None] * (3 * y ** 2 - 2 * y ** 3) + g * up[:, None] * (y ** 3 - y ** 2)
    face = lambda V, d: (lambda N: N * np.where((N * nrm[:, None]).sum(-1).mean(1)[:, None, None] < 0, -1, 1))(unit(np.cross(np.gradient(V, axis=0), np.gradient(V, d, axis=1))))
    V += face(V, q1 + np.r_[np.zeros(k - 1), 1e-3]) * ((A['rib'] * live)[:, None, None] * ease((y - 0.1) / 0.4) * (1 - ease((y - 0.6) / 0.4)))
    V[..., 2] = np.maximum(V[..., 2], ease(q1 / 0.2)[None] * (stout[:, None] * (1 - ease((q1 - 0.3) / 0.7))[None] + E[:, 2:] * ease((q1 - 0.3) / 0.7)[None])); V[:, -1] = E + up * (H * (Q[-1] - 1))[:, None]; V[:, -1, 2] = 0.0      # the lip: the edge turns in to the web
    way = np.cumsum(np.linalg.norm(np.diff(V[:, :-1], axis=1), axis=-1), 1); way = np.c_[np.zeros(n), way / (way[:, -1:] + 1e-15), np.ones(n)]; look = _at(P, s, W[:, None] * (1 - way))[0]
    N = face(V, np.arange(k)); N[:, -1] = N[:, -2]; w0 = 1 - ease(q1 / 0.35)[None, :, None]; N = unit(N * (1 - w0) + nrm[:, None] * w0)
    N = unit(N * (1 - WALL * (1 - w0)) + np.array([0, 0, 1.0]) * WALL * (1 - w0))      # (its light is the wall's it stands as, not the saddle's under it)
    # its place in the fin's map: the strip the web has inside the foot; its hold: none on the flank, the ray's own at the edge
    T = way * A['edge'][:, None]; T[:, -1] = A['edge'] * 1.12; v0, v1 = uv[..., 1].min(), uv[..., 1].max(); UV = np.stack([np.repeat(A['u'][:, None], k, 1), v0 + T * (v1 - v0)], -1)
    ru = np.linspace(0, R - 1, rows); hold = ease(way) * np.clip(2 * live, 0, 1)[:, None]; near = np.clip(np.round(np.interp(A['co'], col, np.arange(nc))).astype(int), 0, nc - 1)
    rr = np.stack([np.interp(T[i], t[:, near[i]], ru) for i in range(n)]); cc = np.repeat(A['co'][:, None], k, 1).ravel(); S = diags((1 - hold).ravel()) @ _shares(cc, np.zeros(n * k), R, M) + diags(hold.ravel()) @ _shares(cc, rr.ravel(), R, M)
    i = np.arange(n * k).reshape(n, k); F = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4); V, N = V.reshape(-1, 3), N.reshape(-1, 3)
    if (np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 3]] - V[F[:, 0]]) * N[F[:, 0]]).sum() < 0: F = F[:, ::-1]
    mir = np.array([1.0, 1.0, -1.0]); F1 = [list(map(int, f)) for f in F]; one = len(V)
    return dict(V=np.vstack([V, V * mir]), N=np.vstack([N, N * mir]), F=F1 + [[j + one for j in f[::-1]] for f in F1], F1=F1, UV=np.tile(UV.reshape(-1, 2), (2, 1)), T=np.tile(T.ravel(), 2), S=vstack([S, S]).tocsr(), look=look.reshape(-1, 3), place=V, rise=way.ravel(), bare=np.clip((T - A['t0'][:, None]) / np.maximum(A['edge'] - A['t0'], 1e-6)[:, None] * 1.3 - 0.3, 0, 1).ravel(), one=one, high=H, wide=W)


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
TURN_MAP = 0.05             # DEFAULT: ... which has this share of the fin's map at each end
SMALL = 0.7                 # ESTIMATE from photos (bluefin trevally, sergeant major, bluestripe snapper): the scales on a side fin's foot are this much of the flank's beside it
INNER = np.array([0.2, 1.0, 0.2])      # DEFAULT: how much a step along, up and out of the flank counts when the inner side looks for its paint on the outer one
GILL_CLEAR = 0.004          # DEFAULT (SL): it starts at least this far behind the gill cover's edge
RELAX = 30                  # DEFAULT: rounds of that
EVEN = 0.06                 # DEFAULT: ... its lower edge is run even over this share of the rays
TURN_IN = np.radians(28), 0.3                  # DEFAULT: ... and begins to turn this far over this share of the rays before it, so no ridge stands at the last ray


def build_pairs(cards, fines, form, skin=None):
    """the feet of the side fins: {fin: dict as `build` gives, plus top (the fine sheet's point each column ends at)}."""
    feet = {k: _pair(k, cards[k], f, form, skin) for k, f in fines.items() if k[-2:] in ('_L', '_R') and f.get('leave') is not None}; return feet if skin is None else {k: tuck(f, skin, form.sd_flank, len(Q2)) for k, f in feet.items()}


RAY_SHOWS = 0.3             # DEFAULT: over this share of its length past the flesh a side fin's ray comes up out of it: at the flesh's edge the fin is one smooth sheet


def comes_out(foot):
    """the line, column by column, along which a side fin's foot comes out of the drawn skin (tuck: seen)."""
    V = np.asarray(foot['V'], float).reshape(-1, len(Q2), 3); s = np.asarray(foot.get('seen', foot['rise']), float)[:V.shape[0] * len(Q2)].reshape(-1, len(Q2)); return V[np.arange(len(V)), np.maximum((s <= 0).sum(1) - 1, 0)]


def flesh(foot):
    """what a foot says of its thickness in the export (COLOR_0 R): 1 = as thick as the body, 0.9 and under = rays and web. The engine lights the first as skin and the second as a thin sheet
    (creature_school.gdshader fin_flesh). At its upper edge it is as thick as the web it ends on (WEB_LESS of the way out along a ray): the tail's ends far out, and was a tone darker there in a line."""
    return 1 - np.maximum(0.1, WEB_LESS * np.asarray(foot['T'], float)) * np.clip((np.resize(foot['rise'], len(foot['V'])) - SEE_FROM) / (1 - SEE_FROM), 0, 1)


BEGINS = 0.15              # DEFAULT: a side fin's rays and web begin this share of the flesh's height below its upper edge


def begin(fine, foot):
    """a side fin without the start of its rays that stands hidden in the flesh: fine -> the same with every ray and the web begun just under the flesh's upper edge (BEGINS). Each ray turns whole about its
    head while the flesh over it follows only by and by, so a fin held wide open swung its hidden start out through the skin in front of it: a pale card with a cut edge at a hanging snapper's
    root (25 Dec)."""
    from scipy.sparse import csr_matrix
    nc, rows = fine['cols'], fine['rows']; n = nc * rows; V, T, UV = (np.asarray(fine[q], float) for q in ('V', 'T', 'UV')); t, at = T[:n].reshape(rows, nc), T - foot['past'] - BEGINS * foot['deep']; low = np.flatnonzero(T < at); c = foot['ray']
    def on(k, v):      # the web's own weights at height v on the ray of point k
        q = t[:, c[k]]; r = int(np.clip(np.searchsorted(q, v, side='right') - 1, 0, rows - 2)); w = float(np.clip((v - q[r]) / (q[r + 1] - q[r] + 1e-15), 0, 1)); return (r * nc + c[k], 1 - w), ((r + 1) * nc + c[k], w)
    def row(v): e = [(i, j, w) for i, k in enumerate(low) for j, w in on(k, v[k])]; i, j, w = (np.array(x) for x in zip(*e)); return csr_matrix((w, (i, j)), (len(low), len(V)))
    if not len(low): return dict(fine)
    A, B = row(at), row(T); D = A - B; V, UV, T = V.copy(), UV.copy(), T.copy(); shift = D @ np.asarray(fine['V'], float), D @ np.asarray(fine['UV'], float); V[low] += shift[0]; UV[low] += shift[1]; T[low] = at[low]
    S = fine['S'].tolil(); S[low] = (A @ fine['S']).tolil(); under = np.zeros(len(V), bool); under[low] = True
    return dict(fine, V=V, UV=UV, T=T, S=S.tocsr(), F=[f for f in fine['F'] if not under[list(f)].all()])


def root_facing(foot, sheet):
    """a side fin's normals where it leaves its foot: the smooth sheet's own at the flesh's edge, each ray's further out. (Without a foot a side fin's root is lit as the skin it cuts
    through; a pelvic stands across the belly's skin, and lit so it began as a dark patch under a pale foot.)"""
    n = np.asarray(sheet, float); w = (1 - ease(foot['past'] / RAY_SHOWS))[:, None]; same = 1.0 if np.median((n * foot['root']).sum(1)) >= 0 else -1.0      # (a pelvic's faces are told apart by its winding, not by which side the belly calls out)
    return unit(n * (1 - w) + same * foot['root'] * w)


def facing(foot, sheet):
    """a foot's normals: a side fin's and the tail's take the fin's own (sheet: the fine fin's) over their upper half, so the light runs from the flank onto the rays without a step."""
    if 'top' not in foot: return foot['N']
    b = ease((np.resize(foot.get('seen', foot['rise']), len(foot['V'])) - 0.5) / 0.5)[:, None]; n = np.asarray(sheet, float)[foot['top']]; n = n * np.where((n * foot['N']).sum(1, keepdims=True) < 0, -1, 1); return unit(foot['N'] * (1 - b) + n * b)


def _pair(name, card, fine, form, skin=None):
    from ..form import grad
    from .near_fins import _grid, _shares
    nc, rows = fine['cols'], fine['rows']; g = np.asarray(fine['V'], float)[:nc * rows].reshape(rows, nc, 3); t = np.asarray(fine['T'], float)[:nc * rows].reshape(rows, nc); uv = np.asarray(fine['UV'], float)[:nc * rows].reshape(rows, nc, 2)
    R, M = _grid(card)[2].shape; sd = form.sd_flank; k = len(Q2)
    # where each ray comes out of the skin (its first crossing: a short low ray lies along the flank and near_fins.leave counts from where it lets go), and how high the flesh climbs it
    h = sd(g); r = np.array([(np.flatnonzero((h[:-1, j] < 0) & (h[1:, j] >= 0)).tolist() or [0])[0] for j in range(nc)]); j = np.arange(nc); lv = t[r, j] + (t[r + 1, j] - t[r, j]) * np.clip(-h[r, j] / (h[r + 1, j] - h[r, j] + 1e-15), 0, 1)
    lv = gaussian_filter1d(lv, 2, mode='nearest'); long_ = np.linalg.norm(g[-1] - g[0], axis=1); at = lambda s: np.stack([[np.interp(s[c], t[:, c], g[:, c, q]) for q in range(3)] for c in range(nc)])
    base = np.linalg.norm(np.diff(at(lv), axis=0), axis=1).sum(); lens = _lens(np.linspace(-1, 1, nc), PAIR_LENS); edge = lv + gaussian_filter1d(np.minimum(np.minimum(PAIR_HIGH[name[:-2]] * np.maximum(long_, 0.5 * long_.max()), PAIR_LOW * base) / long_, 0.35) * lens, 2, mode='nearest') * (1 - lv)
    # (the rays leave the flesh on one round arc, whichever way they run: where a trevally's first rays climb slantwise it came to a point, an arrowhead of yellow on its flank, 29 Dec)
    e0 = edge - lv; pin = ease(np.minimum(np.arange(nc), np.arange(nc)[::-1]) / max(0.12 * nc, 1.0))      # (its two ends stay as low as they lay: lifted with the rest the first ray's stood over the fin as a small knob)
    for _ in range(4):
        E = at(edge); ch = E[-1] - E[0]; L_ = np.linalg.norm(ch) + 1e-12; ch = ch / L_; x_ = np.clip(((E - E[0]) @ ch) / L_, 0, 1); run_ = unit(E - at(np.maximum(edge - 0.03, 0))); m_ = run_.mean(0); m_ = unit(m_ - (m_ @ ch) * ch); d_ = (E - E[0]) @ m_; round_ = np.sqrt(np.clip(1 - (2 * x_ - 1) ** 2, 0, 1)); D = float((d_ * round_).sum() / (round_ ** 2).sum())
        edge = np.clip(edge + (D * round_ - d_) / np.maximum(run_ @ m_, 0.35) / long_, lv + 0.3 * e0, lv + 2.5 * e0); edge = gaussian_filter1d(edge, 2, mode='nearest'); edge = (lv + e0) * (1 - pin) + edge * pin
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
    S0 = gaussian_filter1d(S0[:-1], 1.5, axis=0, mode='wrap')[np.r_[:len(c) - 1, 0]]; rl = np.array(sorted((getattr(form, 'rec', {}).get('cover') or {}).get('rear') or [], key=lambda p_: p_[1]), float)
    if len(rl) > 1:      # (it hangs on the shoulder girdle behind the gill's opening: where its front reached under the cover its edge came up again along the cover's, a spur over the trevally's fin, 29 Dec)
        S0[:, 0] = np.where((S0[:, 1] >= rl[0, 1]) & (S0[:, 1] <= rl[-1, 1]), np.maximum(S0[:, 0], np.interp(S0[:, 1], rl[:, 1], rl[:, 0]) + GILL_CLEAR), S0[:, 0])
    S0 = onto(S0); n0 = grad(sd, S0)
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
    N[:, 0] = n0; N[:, -1] = unit(N[:, -2] + face); V[:, 0] = S0 + n0 * ((np.minimum(seat(skin, S0, n0), 0) if skin is not None else np.zeros(len(S0))) - LIFT)[:, None]
    # the skin it was lifted from: under a fin that lies along the flank the skin right below each point (its stripes run on over the foot as they are); under one that stands off it
    # the flank from where the foot starts to under its upper edge. Worn as far as the fin's own root wears it there (near_fins.root_skin: free)
    look = onto((V * lies + (S0[:, None] * (1 - y) + onto(E[c])[:, None] * y) * (1 - lies)).reshape(-1, 3)); T = Q2[None] * edge[c][:, None]; v0, v1 = uv[..., 1].min(), uv[..., 1].max(); u = uv[0, c, 0][:, None]
    # its place on the fin's map: at its upper edge every column at its own ray, at its lower edge spread over the map's whole width, so the stations round the first and the last ray have
    # paint of their own (all on one line of texels, a stripe that runs over the first ray broke off there); the inner side reads what the outer does
    m = nc + 2 * len(TURN); k_ = len(TURN); far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(S0[:m], axis=0), axis=1))]; far = far / far[-1]; e0, e1 = far[k_], 1 - far[m - 1 - k_]; s0, s1 = min(e0, TURN_MAP), min(e1, TURN_MAP)
    # (they get no more of it than TURN_MAP at each end, and the rays' own columns stand as they do at the upper edge: spread by their length on the skin those round the ends took a sixth of the map
    # each, and what is painted along the rays, straight on the map, ran 20 to 40 degrees askew over the foot and bent in a zigzag where it met the fin: sergeant major, 29 Dec)
    far = np.r_[far[:k_] * s0 / max(e0, 1e-9), s0 + np.linspace(0, 1, nc) * (1 - s0 - s1), 1 - (1 - far[m - k_:]) * s1 / max(e1, 1e-9)]; far = uv[0, 0, 0] + far * (uv[0, -1, 0] - uv[0, 0, 0])
    from scipy.spatial import cKDTree
    # and at its lower edge the inner side reads what is painted on the outer one next to it, above all as far up the flank as it stands itself: a coat changes up a flank far more than along
    # it. It read the outer side's paint ray by ray, and there the same ray starts lower: over the trevally's side fin, where one looks down behind it, the belly's pale silver stood as a
    # knob on the blue flank (23 Dec)
    q = S0 * INNER; far = np.r_[far, far[cKDTree(q[:m]).query(q[m:])[1]]]; far[m:] = gaussian_filter1d(far, 2, mode='nearest')[m:]; far[-1] = far[0]; far = far[:, None]
    UV = np.stack([far * (1 - Q2) ** 2 + u * (1 - (1 - Q2) ** 2), v0 + T * (v1 - v0)], -1)      # (and they come in to the edge straight along the rays)
    co = c * (M - 1) / (nc - 1); ru = np.linspace(0, R - 1, rows); hold = np.repeat(ease(Q2)[None], len(c), 0); cc = np.repeat(co[:, None], k, 1).ravel(); rr = np.repeat(np.array([np.interp(edge[i], t[:, i], ru) for i in c])[:, None], k, 1).ravel()
    S = diags((1 - hold).ravel()) @ _shares(cc, np.zeros(len(cc)), R, M) + diags(hold.ravel()) @ _shares(cc, rr, R, M)
    i = np.arange(len(c) * k).reshape(len(c), k); F = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4); V, N = V.reshape(-1, 3), N.reshape(-1, 3)
    if (np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 3]] - V[F[:, 0]]) * N[F[:, 0]]).sum() < 0: F = F[:, ::-1]
    F = [list(map(int, f)) for f in F]; top = np.array([int(np.argmin(np.abs(t[:, j] - edge[j]))) * nc + j for j in c]); own = np.arange(len(c) * k) < m * k
    # where the scales it wears are read (near_fins.pair_skin): the flank's skin from where the foot starts rearward, under the fin, laid out over the foot as it is long and wide, its scales SMALL of theirs
    G_ = V.reshape(len(c), k, 3); o = S0[len(TURN):len(TURN) + nc].mean(0); no = unit(grad(sd, o[None])[0]); back = flat(ray.mean(0), no); wide = np.cross(no, back); wide = wide * np.sign((P1[-1] - P1[0]) @ wide or 1.0)
    way = np.c_[np.zeros(len(c)), np.cumsum(np.linalg.norm(np.diff(G_, axis=1), axis=2), 1)]; long_ = way[len(TURN):len(TURN) + nc, -1]; A = ((S0 - o) @ back)[:, None] * (1 - way / way[:, -1:]) + ((S0[len(TURN):len(TURN) + nc] - o) @ back + long_)[c][:, None] * way / way[:, -1:]
    worn = onto((o + (A[..., None] * back + ((G_ - o) @ wide)[..., None] * wide) / SMALL).reshape(-1, 3)); climb = unit(np.gradient(G_, axis=1)).reshape(-1, 3)
    w_ = unit(G_[:, 5] - S0); w_ = (w_ * n0).sum(1), (w_ * unit(run)).sum(1); fold = np.repeat(gaussian_filter1d((1 - np.cos(np.arctan2(np.maximum(w_[0], 0), w_[1])))[:-1] / 2, 2, mode='wrap')[np.r_[:len(c) - 1, 0]], k)      # (how much of the sky the foot takes from its lower edge: none where it runs out flat, half where it stands up, more where it leans over)
    return dict(V=V, N=N, F=F, F1=[f for f in F if own[f].all()], UV=UV.reshape(-1, 2), T=T.ravel(), S=S.tocsr(), look=look, root=n[c_], past=T_ - edge[c_], deep=(edge - lv)[c_], ray=c_, rise=np.tile(Q2, len(c)), free=((edge - lv)[c][:, None] * Q2).ravel(), one=len(V), high=float(high.max()), wide=float(W.max()), top=np.repeat(top, k), worn=worn, climb=climb, back=back, wide_=wide, base=fold)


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


# ---- the tail's foot. A tail's rays sit on the last bones of the stalk, and the skin with its small scales runs on from the stalk over their first part, over the small muscles
# that spread and close the fan, and thins away between and along the rays: there is no edge where the stalk ends. The stalk used to round off and stop over the fan like a chin (24 Dec).
TAIL_HIGH = 0.17            # ESTIMATE from the photos (bluestripe snapper, bluefin trevally in the hand): share of a middle ray's length the flesh climbs from where the ray leaves the stalk ...
TAIL_LOBE = 0.70            # ESTIMATE: ... and this much more of it on the outermost rays, whose muscles are the big ones: the flesh ends in a shallow hollow arc, not in a chin
TAIL_LIM = 0.5              # DEFAULT: and never further out than this share of a ray
TAIL_RIB = 0.4              # ESTIMATE: a ray's head under this thicker skin stands out this much of what it does in a back fin's foot (RIB), and runs on into the ray itself
RAY_OUT = 0.7               # DEFAULT: from this far up the flesh the rays break through it
TAIL_PLUMP = 0.16           # ESTIMATE: the small muscles over the rays' heads: their belly, x the stalk's half thickness at the rays' roots
Q3 = np.linspace(0, 1, 15) ** 0.9      # rows, share of the way from the stalk to the flesh's edge
SHUT = np.radians([14, 28, 42, 56, 70, 81, 90])      # DEFAULT: past the first and the last ray the two sides round off and meet in the outline
TAIL_RAGGED = 0.25          # ESTIMATE from photos (snapper, sergeant major): no two rays carry the flesh equally far, and it runs out a little farther between two than on one: all ending on one line it was a seam
                            # across the whole tail, where two sheets of web become one (clownfish and moon wrasse, both blind judges, 25 Dec)
FINGER = 0.22               # ESTIMATE from photos (moon wrasse, clownfish): the fin's own colour comes down into that skin along the rays and the skin runs out between them: at half way this much more and less
OUT_FROM = 0.55             # DEFAULT: the skin the foot wears is the stalk's own next to it, this far to the stalk's end; from there on the same skin goes on once more in the same direction (again), in the
                            # tone it has there, and thins away into the fin's own coat. (A stretched one drew its scales as long smears; read back the way it came, two rows of scales stood back to
                            # back and closed into dark holes as soon as scales showed on a stalk at all: snapper, 26 Dec)
AGAIN = 0.8                 # DEFAULT: that second reading starts this far (x the first's length) behind the first
AGAIN_OVER = 0.16           # DEFAULT: ... and takes over from it within this part of its length: less than a scale


def build_tail(cards, fines, form, skin=None):
    """the tail's foot: {'caudal': dict as `build` gives, plus place (where each point is, for a coat's bands) and tone (the place on the stalk whose tone the skin has there: near_fins.root_skin)}; {} without a tail."""
    return {k: _tail(cards[k], f, form, skin) for k, f in fines.items() if k == 'caudal' and f.get('leave') is not None}      # (not tucked: it covers the stalk's end, a hair over it, and dips under the skin only where it starts)


def _tail(card, fine, form, skin=None):
    from .near_fins import _grid, _shares
    from ..form import grad
    nc, rows = fine['cols'], fine['rows']; g = np.asarray(fine['V'], float)[:nc * rows].reshape(rows, nc, 3); t = np.asarray(fine['T'], float)[:nc * rows].reshape(rows, nc); uv = np.asarray(fine['UV'], float)[:nc * rows].reshape(rows, nc, 2)
    R, M = _grid(card)[2].shape; q = max((nc - 1) / (max(int(card['rays']), 2) - 1), 1.0); x = np.linspace(-1, 1, nc); lv = gaussian_filter1d(np.asarray(fine['leave'], float), 0.5 * q, mode='nearest'); long_ = np.linalg.norm(g[-1] - g[0], axis=1); mid = long_[nc // 4:-(nc // 4)].mean()
    edge = np.minimum(gaussian_filter1d(lv + TAIL_HIGH * (1 + TAIL_LOBE * x * x) * mid / long_, 1.5 * q, mode='nearest'), TAIL_LIM); at = lambda c, s: np.stack([np.interp(s, t[:, c], g[:, c, i]) for i in range(3)], -1)
    ph_ = np.arange(nc) / q; ray_ = np.random.default_rng(int(card['rays'])).uniform(-1, 1, int(np.ceil(ph_[-1])) + 2); edge = np.minimum(lv + (edge - lv) * (1 + TAIL_RAGGED * (0.65 * np.interp(ph_, np.arange(len(ray_)), ray_) - 0.35 * np.cos(2 * np.pi * (ph_ - np.round(ph_))))), TAIL_LIM)
    # in the fin's own plane: each ray's way from its root in the stalk to the flesh's edge, and past the first and the last ray the outline: from the stalk's own, along it, onto the fin's leading edge
    # (it begins where the stalk is still whole, in front of the rounded edge the skin ends in: begun at the rays' roots, a little behind it, the outline came down with that edge and rose again, a nick on every
    # tail, 25 Dec; ahead: how much of each column lies in front of its ray's root)
    n = 40; way = np.linspace(0, 1, n); lo = 0 if g[0, 0, 1] < g[0, -1, 1] else -1; P = []; ahead = np.zeros(nc); xs = min(float(g[0, :, 0].min()), form.XEND - SKIN_LOBE[0] - 0.006); mid_ = lambda x: 0.5 * (form.stalk(True, x) + form.stalk(False, x))
    for i in range(nc):
        r_ = g[0, i]; xa = np.linspace(xs, r_[0], 12)[:-1]; ya = mid_(xa) + (r_[1] - mid_(r_[0])) / form.stalk(True, r_[0], half=True) * form.stalk(True, xa, half=True); q_ = np.vstack([np.c_[xa, ya, 0 * xa + r_[2]], at(i, np.linspace(0, edge[i], 30))]); d_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q_, axis=0), axis=1))]
        ahead[i] = d_[11] / d_[-1]; P.append(np.stack([np.interp(way * d_[-1], d_, q_[:, j]) for j in range(3)], -1))
    P = np.stack(P); soft = gaussian_filter1d(P, 3, axis=1, mode='nearest'); w_ = np.minimum(ease(way / 0.2), ease((1 - way) / 0.2))[None, :, None]; P = P * (1 - w_) + soft * w_; ahead = float(ahead.mean()); sheets, fine_c, turn = [P], [np.arange(nc)], [np.zeros(nc)]
    for e, first in ((0, True), (-1, False)):
        top = e != lo; sg = 1.0 if top else -1.0; L = (lambda own: lambda x: np.asarray(own(np.clip(x, 0, form.XEND)), float))(form.TOP if top else form.BOT); p = P[e]; x0 = p[0, 0]; S = np.array([x0, L(x0) - sg * LIFT]); d0 = unit(np.array([1.0, (L(x0 + 2e-3) - L(x0 - 2e-3)) / 4e-3])); E = p[-1, :2]; d1 = unit(p[-1, :2] - p[-6, :2]); a = np.linalg.norm(E - S); w = way[:, None]
        B = S * (2 * w ** 3 - 3 * w ** 2 + 1) + a * d0 * (w ** 3 - 2 * w ** 2 + w) + E * (3 * w ** 2 - 2 * w ** 3) + a * d1 * (w ** 3 - w ** 2); over = np.maximum(np.maximum(sg * (np.asarray(form.stalk(top, B[:, 0]), float) - B[:, 1]) * (B[:, 0] < form.XEND), sg * (p[:, 1] - B[:, 1])) + LIFT * (2 * ease(way / 0.15) - 1), 0); over = np.maximum(over, gaussian_filter1d(over, 1.5)) * (1 - ease((way - 0.8) / 0.2)); B[:, 1] += sg * over
        B = np.c_[B, p[:, 2]]; b = np.sin(SHUT)[:, None, None]; new = p[None] * (1 - b) + B[None] * b; sheets, fine_c, turn = ([new[::-1]] + sheets, [np.full(len(SHUT), 0)] + fine_c, [SHUT[::-1]] + turn) if first else (sheets + [new], fine_c + [np.full(len(SHUT), nc - 1)], turn + [SHUT])
    P, c, turn = np.concatenate(sheets), np.concatenate(fine_c), np.concatenate(turn); m = len(P); s = np.concatenate([np.zeros((m, 1)), np.cumsum(np.linalg.norm(np.diff(P[..., :2], axis=1), axis=-1), 1)], 1); long_f = s[:, -1:]
    # its height over that plane: it leaves the stalk along the skin and runs out to nothing along the rays, over the bellies of the small muscles, and never under what is left of the stalk. At its
    # edge it comes down onto the web at a flat angle: a ray comes out of the flesh little by little, and between two rays there is no kerb
    body = np.where(P[..., 0] < form.XEND, np.asarray(form.skin_z(np.minimum(P[..., 0], form.XEND), P[..., 1]), float), 0.0); h0 = body[:, :1]; m0 = np.clip(np.gradient(body, axis=1)[:, :1] / np.maximum(np.gradient(s, axis=1)[:, :1], 1e-9), -3 * h0 / long_f, 0); u = s / long_f
    h = h0 * (2 * u ** 3 - 3 * u ** 2 + 1) + m0 * long_f * (u ** 3 - 2 * u ** 2 + u) + TAIL_PLUMP * np.interp(c, np.arange(nc), gaussian_filter1d(h0[len(SHUT):-len(SHUT), 0], 2 * q, mode='nearest'))[:, None] * np.cos(turn)[:, None] * 16 * u ** 2 * (1 - u) ** 2
    gap = np.abs(np.gradient(g[rows // 2, :, 1])).mean() * q; ph = c / q; h = h + (TAIL_RIB * RIB * gap * (0.5 + np.cos(2 * np.pi * (ph - np.round(ph)))) * np.cos(turn))[:, None] * ease((u - 0.3) / 0.55) * (1 - ease((u - 0.8) / 0.25))
    # ... it rides over each ray's crest as far as RAY_OUT, and from there to its edge comes down onto the web beside it: the ray breaks through little by little, a point that widens (it lay on
    # the crest to the end, and all the rays came out thick at once in one straight line, 24 Dec)
    W_, T_ = np.asarray(fine['V'], float), np.asarray(fine['T'], float); rod = np.arange(len(W_)) >= nc * rows; c_ = np.clip((np.asarray(fine['UV'])[:, 0] - uv[0, 0, 0]) / (uv[0, -1, 0] - uv[0, 0, 0]) * (nc - 1), 0, nc - 1); near = rod & (np.abs(T_ - np.interp(c_, np.arange(nc), edge)) < 0.05) & (np.abs(c_ / q - np.round(c_ / q)) < 0.05)
    crest = np.zeros(max(int(card['rays']), 2)); np.maximum.at(crest, np.clip(np.round(c_[near] / q).astype(int), 0, len(crest) - 1), np.abs(W_[near, 2])); lies = np.where(np.abs(ph - np.round(ph)) < 0.5 / q, crest[np.clip(np.round(ph).astype(int), 0, len(crest) - 1)], 0) * np.cos(turn); h = h + lies[:, None] * ease((u - 0.4) / 0.3) * (1 - ease((u - RAY_OUT) / (1 - RAY_OUT)))
    rest = (body + LIFT * np.cos(turn)[:, None]) * (body > 0) * ease(u / 0.12); over = np.maximum(rest - h, 0); h = h + np.maximum(over, gaussian_filter1d(over, 1.5, axis=1)) - LIFT * (1 - ease(u / 0.12)) - LIFT * ease((u - 0.9) / 0.1) * np.cos(turn)[:, None]; h = np.maximum(h, np.where(u > 0.12, THIN * LIFT, -LIFT) * np.cos(turn)[:, None])
    if skin is not None:      # (let into the drawn stalk, as `seat` says)
        S0 = np.c_[P[:, 0, :2], h0]; n0 = unit(grad(form.sd_flank, S0)); d = np.minimum(seat(skin, S0, n0), 0)[:, None] * n0; back = (1 - ease(u / 0.3)); P = P + np.concatenate([d[:, :2], 0 * d[:, :1]], 1)[:, None] * back[..., None]; h = h + d[:, 2:] * back
    row = lambda A: np.stack([[np.interp(Q3, way, A[i, :, j]) for j in range(A.shape[2])] for i in range(m)]).transpose(0, 2, 1); Pq, hq, uq = row(P), row(h[..., None])[..., 0], row(u[..., None])[..., 0]; k = len(Q3)
    # the skin it wears (OUT_FROM), and how far the fin's own coat takes over
    full = (ahead + (1 - ahead) * np.interp(c, np.arange(nc), lv / edge)) * OUT_FROM; full = np.clip(full, 0.25, 0.8)[:, None]; soft = 0.06; held = np.where(uq < full, np.clip(full - np.sqrt((uq - full) ** 2 + soft ** 2) + (np.sqrt(full ** 2 + soft ** 2) - full), 0, 1), np.sqrt(full ** 2 + soft ** 2) - soft)
    more = full - np.abs(np.clip(uq - AGAIN * full, 0, None) - full); over = ease((uq - full * (1 - AGAIN_OVER)) / (full * AGAIN_OVER))
    def on(b): q = np.stack([[np.interp(b[i], u[i], P[i, :, j]) for j in range(2)] for i in range(m)]).transpose(0, 2, 1); return np.concatenate([q, np.asarray(form.skin_z(q[..., 0], q[..., 1]), float)[..., None]], -1)
    look, again, tone = on(held), on(np.clip(more, 0, 1)), on(held); bare = np.clip((uq - full) / (1 - full), 0, 1); bare = np.clip(bare + FINGER * np.cos(2 * np.pi * (ph - np.round(ph)))[:, None] * 4 * bare * (1 - bare), 0, 1)      # (evenly: eased once more, olive turned to blue within a scale's width, a dark line across the trevally's tail)
    T = (Q3 ** (1 / (1 - ahead)))[None] * edge[c][:, None]; v0, v1 = uv[..., 1].min(), uv[..., 1].max(); du = (uv[0, -1, 0] - uv[0, 0, 0]) / (nc - 1); side = np.where(np.arange(m) < len(SHUT), -1, 1); U = uv[0, c, 0] + side * np.sin(turn) * np.minimum(1.5 * abs(du), 0.012) * np.sign(du); UV = np.stack([np.repeat(U[:, None], k, 1), v0 + T * (v1 - v0)], -1)
    ru = np.linspace(0, R - 1, rows); cc = np.repeat((c * (M - 1) / (nc - 1))[:, None], k, 1).ravel(); rr = np.stack([np.interp(T[i], t[:, c[i]], ru) for i in range(m)]).ravel(); hold = np.repeat(ease(Q3)[None], m, 0).ravel(); S = diags(1 - hold) @ _shares(cc, 0 * rr, R, M) + diags(hold) @ _shares(cc, rr, R, M)
    i = np.arange(m * k).reshape(m, k); F = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4); out = []
    for z in (1.0, -1.0):
        V = Pq + np.stack([0 * hq, 0 * hq, z * hq], -1); N = unit(np.cross(np.gradient(V, axis=0), np.gradient(V, axis=1))); N *= np.where((N[..., 2] * z).mean() < 0, -1, 1); rim = np.cos(turn)[:, None, None]
        N[:, 0] = unit(grad(form.sd_flank, V[:, 0])); w = 1 - ease(uq / 0.2)[..., None]; N = unit(N * (1 - w) + N[:, :1] * w); f = F if (np.cross(V.reshape(-1, 3)[F[:, 1]] - V.reshape(-1, 3)[F[:, 0]], V.reshape(-1, 3)[F[:, 3]] - V.reshape(-1, 3)[F[:, 0]])[:, 2] * z).sum() > 0 else F[:, ::-1]
        out.append((V.reshape(-1, 3), N.reshape(-1, 3), [list(map(int, a)) for a in f]))
    (V, N, F1), (V2, N2, F2) = out; one = len(V)
    return dict(V=np.vstack([V, V2]), N=np.vstack([N, N2]), F=F1 + [[j + one for j in a] for a in F2], F1=F1, UV=np.tile(UV.reshape(-1, 2), (2, 1)), T=np.tile(T.ravel(), 2), S=vstack([S, S]).tocsr(), look=look.reshape(-1, 3), again=(again.reshape(-1, 3), over.ravel()), tone=tone.reshape(-1, 3), place=V, rise=np.repeat(Q3[None], m, 0).ravel(), bare=bare.ravel(), one=one, top=np.tile(np.repeat(np.array([int(np.argmin(np.abs(t[:, j] - edge[j]))) * nc + j for j in c]), k), 2), high=float(((edge - lv) * long_).max()), wide=float(long_f.max()), edge=edge, cols=m, rows=k)
