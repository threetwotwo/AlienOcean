"""living skin: the last step of a coat, the same for every species. A grown coat says WHICH colour lies where; a flat patch of it still reads
as paint (Gary 23 Dec: "coat work is still very weak"). On a real fish, and on Nestaeric's, one patch of one pigment is never one colour:
  lace   the pigment sits in the scales, densest along their edges: a mark ends scale by scale, as a net round bare middles, and is a net inside
  tone   colour cells lie densest on the back and thinnest low on the flank: every patch is deeper above, lighter and warmer below, and its
         hue drifts slowly along the body (structure, not speckle: nothing here is finer than FIELD_SL)
  scale  each scale has a dark pocket and a pale free edge, and is not quite its neighbour's colour
  mark   a mark is purest along its middle, and the skin just beside it deeper (each colour cell clears its neighbours: what grew the marks),
         so stripes glow instead of lying on the fish like tape
(Pigment in the face's folds is the near level's own: cage/near.py fold.)
Everything is a shift in CIE Lab, scaled by the colour it lies on (black stays black, white stays clean), with zero mean over a patch.
Numbers are the style's (ao_style.py PROFILES skin); a style without them leaves the coat as it is."""
import numpy as np

FIELD_SL = 0.16      # DEFAULT: the drift's wavelength / 2 pi, share of the body length: two or three slow turns along a flank
MARK_SL = 0.011      # DEFAULT: how far a mark and the skin beside it feel each other
_M = np.array([[0.4124564, 0.3575761, 0.1804375], [0.2126729, 0.7151522, 0.0721750], [0.0193339, 0.1191920, 0.9503041]])
_WP = np.array([0.95047, 1.0, 1.08883])


def to_lab(c):
    X = np.asarray(c, float) @ _M.T / _WP; f = np.where(X > 0.008856, np.cbrt(np.maximum(X, 0)), 7.787 * X + 16 / 116)
    return np.stack([116 * f[:, 1] - 16, 500 * (f[:, 0] - f[:, 1]), 200 * (f[:, 1] - f[:, 2])], -1)


def to_rgb(L):
    fy = (L[:, 0] + 16) / 116; f = np.stack([fy + L[:, 1] / 500, fy, fy - L[:, 2] / 200], -1)
    X = np.where(f ** 3 > 0.008856, f ** 3, (f - 16 / 116) / 7.787) * _WP
    return np.clip(X @ np.linalg.inv(_M).T, 0, 1)


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def field(P, seed=0, sl=FIELD_SL):
    """a slow, smooth drift over the skin (-1..1): a few plane waves of nearby wavelengths, read at the skin's own points, both flanks alike in
    kind but not mirrored."""
    r = np.random.default_rng(1009 + seed); s = np.zeros(len(P))
    for _ in range(7):
        d = r.normal(size=3) * (1.0, 1.3, 0.6); d /= np.linalg.norm(d); s += np.sin(P @ d / (sl * r.uniform(0.7, 1.4)) + r.uniform(0, 6.283))
    return np.clip(s / 3.2, -1, 1)


MID_MEAN = 0.23      # the mean over a scaled skin of how near a point lies to its scale's middle (maps.scale_lattice mid)
LACE_IN, LACE_HALF, LACE_EDGE = 0.40, 0.35, 0.10      # DEFAULT: how deep a mark's border feels the scales (x a scale's length, and never more than this x half the mark's own width: a thin
                                                     # line stays a line), and how broad the edge of the pigment on one scale is (x a scale's length)


NET_RIM, PLATE_MEAN, PLATE_DEEP = (0.03, 0.2), 0.8, 0.8      # DEFAULT, ESTIMATE from photos (sergeant majors, iNaturalist): how far in front of its free edge, in scale lengths, a scale turns from dark rim to plate; the share of the skin that is plate (measured on the lattice); how deep the step is


def scale_mean(v, SID):
    """v's mean over each scale's bare plate, back at its points"""
    i = np.unique(SID, return_inverse=True)[1]; return (np.bincount(i, v) / np.bincount(i))[i]


RING_REACH = 0.8      # DEFAULT: the blur a soft ring is read from, as a share of the line's width: at the line's outer edge a tenth of it is left


def lace(P, core, ring, mid, w, size, K, fade=None, line=0.0, soft=0.0, step=0.0, SIDS=(), melt=0.0):
    """a mark laid into the scales. Colour cells lie densest along a scale's edges and thinnest in its middle, so where a mark ends it ends scale by scale: the middles go bare
    first, the net of the edges last (a sergeant major's yellow runs out down its flank as a net round white middles and its black bars have a saw's edge; close photo iNaturalist
    120274840, Don Loarie, CC BY). Until 25 Dec a mark was one flat fill with a border cut round the scales: paper. mid: how near each point lies to its scale's middle (maps.scale_lattice),
    w: how much of the skin is scaled there, size: a scale's length (SL); ring: the line drawn round the mark, `line` wide (SL): it is laid round what the mark has become,
    so it stays one line of one breadth, or with `soft` (record ring_soft, 0 .. 1) a shade that is dense at the mark and thins out away from it, as melanophores do round a snapper's blue; fade: the mark runs out over many scales
    (record fade_SL): the net shows all the way, and on naked skin it simply thins out (up to 25 Dec it was cut there as on a scale: a snapper's rose snout ended like a mask); step (record `step`, 0 .. 1),
    SIDS (which scale each point lies on, one or more reads of it): how far a scale takes the mark whole or not at all, so its side runs along the outlines of scales, tooth by tooth, as the bars of a living
    sergeant major do (traced from a photo, the teeth of that fish's scales lay between the scales of ours, and the bars looked like melting wax: blind judge, 26 Dec);
    melt (record `melt`, 0 .. 1, with step): a scale that lies across the mark's side takes as much of it as covers it, a tone in between, so the side runs out over a scale or two. Without it such a scale was
    all black or all white, and a sergeant major's bars had a cut edge, "stamped on" (blind judge, 29 Dec). -> (core, ring)"""
    from .grown import lowpass
    c = np.clip(core, 0, 1); u = c if ring is None else np.maximum(c, np.clip(ring, 0, 1)); on = u > 0.5
    if on.sum() < 50 or (~on).sum() < 50: return core, ring
    s = min(LACE_IN * size, LACE_HALF * half_width(P, on)); own = np.mean([scale_mean(mid, S_) for S_ in SIDS], axis=0) if step and fade else mid      # (fade with step: scales are taken whole there too, each at a strength of its own, so the colour ends in single scales scattered over the border: a sergeant major's lemon; without it the last ones were rings round white holes, lace: blind judge, 26 Dec)
    t = 0.5 + (K['lace'][1] if fade else K['lace'][0] * (1 - step)) * w * ((1 - step) * (mid - own) + own - MID_MEAN if step and fade else mid - MID_MEAN)
    k = 0.25 if fade else float(np.clip(0.4 / s * LACE_EDGE * size, 0.08, 0.5)); scaled = np.clip(2 * w, 0, 1); k = k + (1 - k) * melt
    t = np.clip(t, k / 2, 1 - k / 2)          # (no pigment where there is no mark, and none missing where it is whole: with uneven scales the edge of a few read as pigment at 0, stray dark rings all over a pale flank, squirrelfish 25 Dec)
    edge = lambda v: smooth(t - k / 2, t + k / 2, v)
    if step and not fade: plain = edge; edge = lambda v: np.mean([plain(v + step * scaled * (scale_mean(v, S_) - v)) for S_ in SIDS], axis=0)
    whole = lambda v: v + step * scaled * (np.mean([scale_mean(v, S_) for S_ in SIDS], axis=0) - v) if step else v
    read = lambda v: v + (smooth(t - k / 2, t + k / 2, whole(v)) - v) * scaled if fade else edge(v + (lowpass(P, v, s) - v) * scaled)      # (naked skin has no scales to feel: blurred there too, the fine green lines of a wrasse's pink face ran together, 25 Dec)
    a = read(c)
    if ring is None: return a, None
    if not line or not (a > 0.5).any(): return a, np.clip(read(u) - a, 0, 1)
    # how far a point lies from the mark is read off the mark's own blur, not off which texel of it lies nearest: at two texels wide a snapper's line came out as dashes of ink (blind judges 20 and 22, 26 Dec)
    from scipy.special import ndtri
    e = max(LACE_EDGE * size, (0.3 + 1.5 * soft) * line); blur = RING_REACH * line; v = lowpass(P, a, blur); r = (1 - smooth(line - e / 2, line + e / 2, -blur * ndtri(np.clip(v, 1e-4, 1 - 1e-4)))) * (1 - smooth(0.5, 1, a))      # (it runs on under the mark's own soft edge: with a gap there the yellow shone through between a snapper's blue and its dark line as a pale thread, 26 Dec)
    if soft: r = r * (1 - soft) + soft * smooth(0.04, 0.4, v) * (1 - smooth(0.5, 1, a))      # (a shade that thins out)
    return a, np.clip(r, 0, 1)


def plate_share(SID):
    """how much more or less than its neighbours a scale sends back (-1 .. 1), by its number"""
    return 2 * np.mod(np.sin(SID * 43.17 + 5.3) * 31415.927, 1.0) - 1


BARE_PLATES = 0.35      # ESTIMATE from photos: how far the fields between a naked skin's pores differ in shine, of what scales do


def face_plates(cells, n):
    """the shimmer of a head for shine(bare): its small scales lie each its own way as the flank's do, bare skin between them is quieter. cells: maps' OWN list without the body's scales
    [(share, where, ids of the scales at each point's sub-points, size, bare)]. A silver head without it was fog (blind judge 23, 26 Dec)."""
    out = np.zeros(n)
    for w, on, ids, _, bare in cells: out[on] += w * np.mean([plate_share(S if len(S) == len(on) else S[on]) for S in ids], 0) * (BARE_PLATES if bare else 1.0)
    return out


def shine(P, K, back, SID, scaled, head, size, marks=(), nb=None, bare=None):
    """the reflecting platelets (guanine) in the skin of a fish that is not a silver one, as the share of the light they send back like a mirror: every bony fish has them under its pigment, dense on a
    pale belly and cheek, thin under a yellow back, and a blue stripe is nothing but platelets. No two scales lie alike, so each catches the water's light by its own share: the shimmer without which a
    snapper was painted clay (laid beside iNaturalist 25906811 and 14126203, 25 Dec). K: record paint.ground.shine {back, belly, head (share of it left on the head), uneven}; a mark's own: paint.marks[].shine;
    back: how much of a point is back; SID, scaled: which scale it lies on, how much of the skin is scaled there; size: a scale's length (SL). -> metal rows"""
    m = float(K.get('back', 0.0)) * back + float(K.get('belly', 0.0)) * (1 - back); m = m * (1 - (1 - float(K.get('head', 1.0))) * head)
    for L, g in marks:
        c = np.clip(g['core'][:nb], 0, 1); r = 0 if g.get('ring') is None else np.clip(g['ring'][:nb], 0, 1); m = m * (1 - 0.85 * r)      # (a dark line is melanin over the platelets)
        if L.get('shine') is not None: m = m * (1 - c) + float(L['shine']) * c
    own = plate_share(SID)
    if bare is None: bare = 0.6 * field(P, 307, 0.09 * size)      # (naked skin with nothing known on it: a fine shimmer, no scale's border in it. A few waves crossing: over a silver head it lay as a woven cloth, blind judges 22 and 23, 26 Dec)
    return np.clip(m * (1 + float(K.get('uneven', 0.5)) * (scaled * own + (1 - scaled) * bare)), 0, 1)


def grid_noise(seed):
    """-> f(x, y): soft noise over a unit grid, about -1 .. 1"""
    g = np.random.default_rng(seed).uniform(-1, 1, 4096); v = lambda a, b: g[(a * 131 + b * 1009) % 4096]

    def f(x, y):
        i, j = np.floor(x).astype(int), np.floor(y).astype(int); fx, fy = x - i, y - j; fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        return (v(i, j) * (1 - fx) + v(i + 1, j) * fx) * (1 - fy) + (v(i, j + 1) * (1 - fx) + v(i + 1, j + 1) * fx) * fy
    return f


def clumps(P, size, share, seed=0):
    """where a layer's marks stand: in clumps about `size` across (SL), over `share` of the skin, bare between them (record layer clump: [size, share]). A bluefin trevally's blue is no round spot: it is
    single scales and pairs of them, three to a dozen in a ragged group, then none for a while (close photo from the side, measured only; blind judge 24, 26 Dec: "flat, evenly scattered confetti").
    The sides of the fish have clumps of their own. -> 0..1 at each point"""
    side = np.where(P[:, 2] >= 0, 0.0, 37.0); x, y = P[:, 0] / size, P[:, 1] / size; v = grid_noise(31 + seed)(x + side, y) + 0.5 * grid_noise(47 + seed)(2.1 * x + side + 0.3, 2.1 * y + 0.7)
    q = np.quantile(v, 1 - float(np.clip(share, 0, 1))); return smooth(q - 0.05, q + 0.05, v)


def in_zones(zones, x, hs):
    """0..1 at each point: how much of a layer's zones (record zone: one or a list of {s, h_bottom, h_top, soft_h}) lies there."""
    w = np.zeros(len(x))
    for z in (zones if isinstance(zones, list) else [zones or {}]):
        a, b = z.get('s', (-1.0, 2.0)); k = max(float(z.get('soft_h', 0.05)), 1e-6) / 2; lo, hi = z.get('h_bottom', -9.0), z.get('h_top', 9.0)
        w = np.maximum(w, smooth(a - 0.01, a + 0.01, x) * (1 - smooth(b - 0.01, b + 0.01, x)) * smooth(lo - k, lo + k, hs) * (1 - smooth(hi - k, hi + k, hs)))
    return w


def round_in(Q, k, n, r, turn, texel):
    """each point's share of a round speck about the middle of its cell (k: which cell, n: points in each, r: each speck's radius, turn: which way it lies), its edge soft by a texel. Whole cells of skin as specks had straight sides and
    corners, "confetti": a living trevally's are round, some twice the size of others (photos A and B, 27 Dec)."""
    M = np.stack([np.bincount(k, Q[:, i]) / n for i in range(3)], -1); r = np.minimum(r, 0.8 * np.sqrt(n / np.pi) * texel)      # (no wider than its cell lets it be round)
    v = Q - M[k]; far = np.linalg.norm(v, axis=1); wave = 1 + 0.10 * np.sin(2 * np.arctan2(v[:, 1], v[:, 0]) + 6.28 * turn[k]) + 0.05 * np.sin(3 * np.arctan2(v[:, 1], v[:, 0]) + 17.0 * turn[k]); return np.clip((r[k] * wave - far) / texel + 0.5, 0, 1)      # (round as grown, not as punched)


def flecks(P, along, round_, zone, rec, texel, seed=0):
    """single scales that wear a colour of their own, in ragged groups with bare skin between (record layer `flecks`: {size: a scale, SL; group: [how wide a group is, SL, the share of the skin under
    groups]; fill: how many scales of a group wear it; stray: how many outside; along: [[x, share], ...]; bare: the specks lie on skin without scales}). A bluefin trevally's blue: each fleck is ONE scale, whole or not at all. Grown as spots of that size by the
    reaction it took forty minutes and ran together to flat splashes (26 Dec). along, round_: each point's place along the body and round it (SL); zone: 0..1, how likely a scale is there to wear it at all; texel: SL.
    -> 0..1 at each point"""
    c = float(rec.get('size', 0.0055)); wide, share = rec.get('group', (0.026, 0.3)); side = np.where(P[:, 2] >= 0, 0, 1)
    n1, n2 = (grid_noise(k + seed) for k in (31, 47)); group = lambda x, y, s: n1(x / wide + 37.0 * s, y / wide) + 0.5 * n2(2.1 * x / wide + 37.0 * s + 0.3, 2.1 * y / wide + 0.7)
    some = np.random.default_rng(seed).choice(len(P), min(len(P), 200000), replace=False); q = np.quantile(group(along[some], round_[some], side[some]), 1 - float(share)); hash_ = np.random.default_rng(seed + 5).random(1 << 16)
    out = np.zeros(len(P)); near = np.where(zone > 0.004)[0]; x0, y0, s0, z0 = along[near], round_[near], side[near], zone[near]
    if rec.get('bare'):      # on bare skin a speck is one of its small round cells, read in space (bare_cells): laid in rows along and round the body, specks on a steep forehead were drawn out into dashes (blind judge 28, 27 Dec)
        vary = float(rec.get('vary', 0.0))      # (record flecks.vary, 0 .. 1: how unlike one another in strength: some black, some faint ones lying deeper under the shine; all equally black, a trevally's back was a printed pattern: blind judge, 27 Dec)
        for d_ in ((-0.3, -0.12), (0.12, -0.3), (0.3, 0.12), (-0.12, 0.3)):
            Q = P[near] + np.array([*d_, 0.0]) * texel; u, k = np.unique(bare_cells(Q, c, seed=17 + seed), return_inverse=True); n = np.bincount(k); cx, cy, cz, cs = (np.bincount(k, w_) / n for w_ in (x0, y0, z0, s0)); cz = cz * (n > 0.4 * np.median(n)); in_ = smooth(q - 0.12, q + 0.12, group(cx, cy, np.round(cs)))      # (a cell the skin only grazes is a splinter, no speck)
            out[near] += 0.25 * (_toss(u, 23 + seed) < cz * (in_ * float(rec.get('fill', 0.75)) + (1 - in_) * float(rec.get('stray', 0.02))) * (np.interp(cx, *np.array(rec['along'], float).T) if rec.get('along') else 1.0))[k] * round_in(Q, k, n, c * (0.34 + 0.26 * _toss(u, 41 + seed)), _toss(u, 53 + seed), texel) * (1 - 0.8 * vary * _toss(u, 67 + seed) ** 2)[k]
        return out
    for dx, dy in ((-0.3, -0.12), (0.12, -0.3), (0.3, 0.12), (-0.12, 0.3)):      # (four looks within a texel: a scale's edge is soft by a texel, no wider)
        x, y = x0 + dx * texel, y0 + dy * texel; v = y / (0.86 * c); best = np.full(len(x), 1e9); ci = np.zeros(len(x), int); cj = np.zeros(len(x), int)      # (rows of scales, each half a scale on from the last, none of them ruled: the nearest middle owns the point)
        for b in (-1, 0, 1):
            j = np.floor(v).astype(int) + b; i0 = np.floor(x / c - 0.5 * (j % 2)).astype(int)
            for a in (-1, 0, 1):
                i = i0 + a; h = (i * 7919 + j * 104729 + s0 * 31337) % (1 << 16); d = (x / c - i - 0.5 - 0.5 * (j % 2) - 0.5 * (hash_[h] - 0.5)) ** 2 + (0.86 * (v - j - 0.5) - 0.4 * (hash_[(h * 3 + 1) % (1 << 16)] - 0.5)) ** 2
                m = d < best; best[m] = d[m]; ci[m] = i[m]; cj[m] = j[m]
        _, k = np.unique(((s0 * 2 + 1) * 1000003 + ci) * 4001 + cj, return_inverse=True); n = np.bincount(k)
        cx, cy, cz, cs = (np.bincount(k, w_) / n for w_ in (x, y, z0, s0)); ci, cj = (np.round(np.bincount(k, w_) / n).astype(int) for w_ in (ci, cj)); in_ = smooth(q - 0.12, q + 0.12, group(cx, cy, cs))
        p = cz * (in_ * float(rec.get('fill', 0.75)) + (1 - in_) * float(rec.get('stray', 0.02))) * (np.interp(cx, *np.array(rec['along'], float).T) if rec.get('along') else 1.0)
        out[near] += 0.25 * (hash_[(ci * 15485863 + cj * 32452843 + np.round(cs).astype(int) * 49979687 + 17) % (1 << 16)] < p)[k]
    return out


def waver(P, core, ring, amount, step, seed=11):
    """a stripe's edges as they stand on a living fish: iridophores lie in the scales, so the stripe swings a little from scale to scale and its two edges are frayed across its run, three or
    four streaks to a scale, each edge on its own (bluestripe snapper close up, iNaturalist 25906811 and 14126203: the ruler-straight ribbon with its even line read as a sticker to two
    blind judges, 25 Dec). The mark is read a little above or below each point, core and line together, so the line follows. amount: the swing (SL, record layer waver); step: a scale (SL)."""
    from scipy.spatial import cKDTree
    from .grown import lowpass
    u = np.clip(core if ring is None else np.maximum(core, ring), 0, 1); near = np.where((lowpass(P, u, 1.5 * amount) > 0.002) & (lowpass(P, 1 - u, 2.5 * amount) > 0.002))[0]
    if len(near) < 50: return core, ring
    noise = grid_noise(seed); q = P[near]; side = np.where(q[:, 2] >= 0, 0.0, 37.0)

    d = 0.7 * noise(q[:, 0] / (1.3 * step) + side, q[:, 1] / (6 * step)) + 0.8 * noise(q[:, 0] / (0.22 * step) + side, q[:, 1] / (0.6 * step))
    dd, k = cKDTree(P).query(q + np.c_[np.zeros(len(q)), amount * d, np.zeros(len(q))], k=4, workers=-1); w = 1 / np.maximum(dd, 1e-7) ** 2; w /= w.sum(1, keepdims=True)
    out = []
    for f in (core, ring):
        if f is None: out.append(None); continue
        g = np.array(f, float, copy=True); g[near] = (np.asarray(f, float)[k] * w).sum(1); out.append(g)
    if out[1] is not None: out[1][near] *= np.clip(0.93 + 0.14 * grid_noise(seed + 6)(q[:, 0] / (0.24 * step) + side, q[:, 1] / step), 0.8, 1)      # (the line's dark cells stand in the same streaks, a little denser here than there: on living ones it is one line. Down to a third, and still at 60 %, it read as dashes of ink, bristles: blind judges 20, 22 and 25, 26 Dec)
    return tuple(out)


def pale_edge(free, hs, T):
    """how much of the pale part of its scale a point holds (0 .. 1): each scale of a squirrelfish is red in its pocket and silver toward its free edge, a thin rim on the back, most of the scale on the belly
    (Rui Ribeiro, iNaturalist 611895881, CC BY). free: how far in front of the scale's free edge (maps.scale_lattice), hs: section height, T: the record's paint.ground.scales {lab, reach [back, belly] in
    scale lengths, soft, share}. Drawn as lines on rows of their own the pale rims missed the built scales, and the coat came out blotched (squirrelfish, 25 Dec)."""
    r = T['reach'][1] + (T['reach'][0] - T['reach'][1]) * smooth(-0.8, 0.8, hs); s = T['soft'] / 2
    return 1 - smooth(r - s, r + s, free)


def edge_share(T, hs):
    """how plainly a scale's edge wears its colour at section height hs (record share: one number, or [back, belly])"""
    s = T['share']; return s[1] + (s[0] - s[1]) * smooth(-0.8, 0.8, hs) if isinstance(s, (list, tuple)) else s


def scale_tone(col, pale, scaled, fine, T, hs=0.0):
    """the ground with every scale's own two tones: the pale part takes T's colour. scaled: where the skin has scales; fine: where the map can carry them (elsewhere they run into their mean, so no line is
    drawn where they end)."""
    on = scaled * fine > 0.9; m = float(pale[on].mean()) if on.any() else 0.0; k = (edge_share(T, hs) * scaled * (m + (pale - m) * fine))[:, None]
    return col + (np.asarray(T['rgb'], float) - col) * k


def plate(free):
    """0 on a scale's rounded free edge .. 1 on the plate that fills the rest of what shows of it. free: how far a point lies in front of that edge, in scale lengths (maps.scale_lattice)."""
    return smooth(*NET_RIM, free)


def net(col, cover, plate_, w, K):
    """inside a mark, too: a scale's plate holds less of its pigment than its free edge (a black bar is a net of black round dusky blue plates, a yellow back a net of yellow round lemon ones).
    plate_: from plate(). Read off the middle of a scale instead, a sergeant major's bars were polka dots (blind judge, 26 Dec)."""
    L = to_lab(col); m = np.clip(cover, 0, 1) * w * (plate_ - PLATE_MEAN) * PLATE_DEEP; L[:, 0] = np.clip(L[:, 0] + K['net'][0] * m * (1 - L[:, 0] / 105), 0, 100); L[:, 1:] *= (1 - K['net'][1] * m)[:, None]; return to_rgb(L)


RED_LINE, RED_EASE = 47.0, 3.0      # DEFAULT (deg, CIE Lab hue): an orange turns toward red as far as here, easing in over this much. sRGB red lies at 40
RED_KEEP = 0.5       # DEFAULT: ... and never more than half the way from its own hue to that line (held at the line alone, the clownfish's nose and back fin were drawn at 42 in the game: red)


def orange(h, own, C):
    """a dense orange stays an orange: drift, countershade and blood may deepen it, not carry it over the line to red (a clownfish's nose and back did, by 14 deg
    together, and it melted into the red fan behind it: garden judges, 23 Dec). own: the hue the pigment had; one that is red by itself stays red. Radians."""
    r, e = np.radians(RED_LINE), np.radians(RED_EASE); w = smooth(30, 50, C) * smooth(0, 1, (own - r) / (0.5 * e))
    r = r + RED_KEEP * np.clip(own - r, 0, None)
    return h + (r + e * np.logaddexp(0, (h - r) / e) - h) * w * (h < np.radians(90))


def living(col, P, hs, K, cover=None, ground=None):
    """tone + mark on a finished coat (linear RGB at the skin's points). hs: section height (-1 belly .. 1 back); cover: how much of a mark lies at
    each point, over the coat `ground`."""
    L = to_lab(col); C = np.hypot(L[:, 1], L[:, 2]); h = np.arctan2(L[:, 2], L[:, 1])
    k = np.clip(L[:, 0] / 50, 0, 1) * np.clip((104 - L[:, 0]) / 30, 0, 1); kc = smooth(6, 22, C)    # (black stays black, white clean; a grey has no hue to turn)
    up = smooth(-0.55, 0.95, hs) - 0.5; f0, f1 = field(P, 0), field(P, 1)
    L[:, 0] += k * (-2 * K['back'] * up + K['drift'] * f0)
    turn = np.clip(1.5 * np.cos(h - np.radians(30)), -1, 1)      # toward the light: a gold turns lemon, a blue turns cyan; on the back a gold goes orange
    turn = np.where((h > np.radians(40)) & (h < np.radians(115)), 0.25 * turn, turn)      # (a gold takes little before it reads green or red)
    cold = np.cos(h - np.radians(30)) < 0; turn = np.where(cold & (up > 0), 0.0, turn)      # (a blue on the back is a deep blue, no violet: the trevally's spangles and tail turned purple)
    own_h = h.copy(); C = C * (1 + K['chroma'] * (0.5 * f1 + up) * kc); h = h + np.radians(K['hue']) * (0.6 * np.where(cold, np.minimum(f1, 0.2), f1) - 1.2 * up * turn) * kc
    if cover is not None and cover.any():
        from .grown import lowpass
        a = np.clip(cover, 0, 1); q = np.clip(lowpass(P, a, MARK_SL), 0, 1); own = np.sign(L[:, 0] - to_lab(ground)[:, 0]) * np.minimum(1, np.abs(L[:, 0] - to_lab(ground)[:, 0]) / 8)
        L[:, 0] += np.clip(L[:, 0] / 50, 0, 1) * a * own * K['core'] * (2 * smooth(0.35, 0.95, q) - 1); L[:, 0] -= k * (1 - a) * K['halo'] * smooth(0.02, 0.45, q); C = C * (1 + 0.2 * (1 - a) * smooth(0.02, 0.45, q) * kc)
    h = orange(h, own_h, C); L[:, 1], L[:, 2] = C * np.cos(h), C * np.sin(h)
    return to_rgb(L)


# ---------------------------------------------------------------- the layers under and in the pigment
# Gary 23 Dec, on the first round: "still a bit one dimensional. Real fish skin has layers, and also upon closer inspection has multitude of colors,
# revealing vein work and something like bruising ... Mucus". From below: flesh and its blood, vessels, the pigment cells over them (denser here, thinner
# there), the reflecting plates in the scales, and a wet film on top (the film is the engine's: creature_school.gdshader mucus).
# Read off close photos of living fish (iNaturalist: snapper, bluefin trevally, silver seabream, coral grouper): the snout and lips are rosy and see-through,
# the cheek and cover are a patchwork of cream, rose, rust and slate, a scale is seldom its neighbour's hue.
FLUSH = np.array([0.0, 13.0, 3.0])          # ESTIMATE, CIE Lab shift: blood near the surface
BRUISE = np.array([[-7.0, 11.0, -10.0], [-3.0, -8.0, 9.0], [-5.0, -4.0, -11.0], [2.0, 10.0, 6.0]])      # ESTIMATE: plum, olive, slate, rust: what shows where pigment lies thin
VEIN = np.array([-9.0, 3.0, -9.0])          # ESTIMATE: a vessel under skin reads blue-violet (red is scattered back less from depth)
PLATE = np.array([[1.0, 8.0, -4.0], [1.0, -8.0, 3.0], [0.0, -3.0, -8.0], [1.0, 3.0, 8.0]])        # ESTIMATE: a scale's plates reflect rose, green, blue or gold


GRAIN = (0.32, 0.36), (0.7, 0.55), (2.6, 2.1)      # ESTIMATE from photos (snapper, sergeant major, close): bare skin's own surface: fine and coarser low warts, their size x a scale's length and
                                       # height x a scale's, and the slow unevenness of what lies under it (nerve canals, bone, muscle), likewise. (At twice this a clownfish's face was orange peel in the sun, 25 Dec)


def warts(P, size, seed):
    """low round bumps of uneven height, one to a cell of `size` (SL), each off its cell's middle; mean 0, the highest about 1. Read in space, so both flanks are alike in kind and no seam of the map shows."""
    q = P / size; c = np.floor(q); s = np.zeros(len(P)); hash_ = lambda k, n: np.mod(np.sin(k @ np.array([12.9898, 78.233, 37.719]) + n) * 43758.5453, 1.0)
    for d in np.stack(np.meshgrid(*[(-1, 0, 1)] * 3, indexing='ij'), -1).reshape(-1, 3):
        k = c + d; s += (0.3 + 0.7 * hash_(k, seed + 7)) * np.exp(-((q - k - 0.5 - 0.7 * (np.stack([hash_(k, seed + i) for i in range(3)], -1) - 0.5)) ** 2).sum(1) / 0.13)
    return s - 0.17


TIPS = 0.08           # NUM: the share of light the grains' tops hold on average: taken off again, so grains leave the coat as light as it was
GRANULES_OFF_LIPS = 1.1, 2.2      # ESTIMATE, same photos: from the lips to where the grains are whole (half widths of the mouth): lips are smooth, and so are horns


def granules(P, size):
    """the raised grains of a skin without scales, one to `size` (SL), none quite alike -> (how high, mean 0; how much of a pale top, 0..1). A cowfish's skin is set with them close, each with a paler top, and by
    them a living one reads as skin and not as a toy (iNaturalist 71774986, 767886585)"""
    w = warts(P, size, 131); return w, smooth(0.04, 0.55, w)


LEAN_GROUP = 4.0      # how fast the common lean drifts along the skin (scales to a radian: a dozen on, it leans the other way)
BLOCK_TOP, BLOCK_LONG = 0.28, 4.0      # measured on a giant trevally's photo (2 Jan): how far forward the top of a streak of light lies (x its height), and how much longer it is than broad
BLOCK_DRIFT, BLOCK_WAVES = 0.55, ((1.0, 1.0, 211), (2.6, 0.8, 221))      # DEFAULT: the share of the slow drift; the waves along the trunk (length in blocks, share, seed)


def lean(SIDS, own):
    """how each scale leans away from the skin it sits in (radians, two ways across the skin). A scale is a flat plate in its own pocket and every one leans a
    little its own way (own, degrees), so a silver side, whose mirror lies in the scales, breaks the water it reflects into a flash here and a dark plate there
    instead of showing one smooth sheet (every blind judge's first fault on the silver fish, 24 to 26 Dec; the lean of the reflecting plates: Gur et al. 2014).
    SIDS: the scale at each of a texel's sub-points (their mean softens the plates' edges)."""
    from scipy.special import ndtri
    t = np.zeros((len(SIDS[0]), 2))
    for S in SIDS:
        for c, (a, b) in enumerate(((12.9898, 1.7), (39.425, 4.1))): t[:, c] += ndtri(np.clip(np.mod(np.sin(S * a + b) * 43758.5453, 1.0), 0.023, 0.977)) / len(SIDS)
    return np.radians(own) * t


LEAN_SKIN = 0.25      # ESTIMATE from photos: how much of a scale's lean shows on a skin without silver (a clownfish's: velvet, every scale under one smooth thick slime)
LEAN_SILVER = 0.2     # ESTIMATE: from this much mirror on, all of it


def lean_share(mirror, own=1.0):
    """how much of its scales' lean a skin shows, by how much mirror it holds (0 .. 1, the coat's own). What leans is the silver in a scale; pigment lies in soft skin over it and takes the light evenly. Leaning just as
    far, a clownfish glittered like a dress of sequins and a snapper's yellow went brown scale by scale (26 Dec). own: the species' own share of it (record.style lean): where the light leaves a
    surgeonfish's flank its minute scales, leaning each its own way, took it one by one, white crumbs along the belly."""
    return own * (LEAN_SKIN + (1 - LEAN_SKIN) * np.clip(np.asarray(mirror, float) / LEAN_SILVER, 0, 1))


def lean_together(P, size, deg, block=None):
    """... and neighbours lean together (deg, degrees), drifting over LEAN_GROUP scales (size: a scale's length). block: a muscle block's length along the trunk (SL). The skin lies on the blocks and bends
    with each, so scales on one block lean alike and the light from above breaks over a silver side in short streaks along the muscle, top forward, crowded here and absent there (living giant and bluefin
    trevallies, 2 Jan; a drift of round patches alone read as dandruff)."""
    g = np.stack([field(P, 201 + c, LEAN_GROUP * size) for c in range(2)], -1)
    if block:
        along = np.stack([P[:, 0] + BLOCK_TOP * np.sqrt(P[:, 1] ** 2 + 4e-4), P[:, 1] / BLOCK_LONG, P[:, 2] / BLOCK_LONG], -1)
        g = BLOCK_DRIFT * g / np.maximum(g.std(0), 1e-9) + sum(w * np.stack([field(along, n + c, k * block / 6.283) for c in range(2)], -1) for k, w, n in BLOCK_WAVES)
    return np.radians(deg) * g / np.maximum(g.std(0), 1e-9)


def grain(P, scale, seed=3, shown=None):
    """the surface of skin that wears no scales (x a scale's height, mean 0): low warts close together, over a slow unevenness. A head was as smooth as its cage up to 25 Dec, so light stood on it in one
    clean spot: "plastic", every blind judge. scale: a scale's length (SL). shown(size) -> 0..1: how far the picture can carry warts of that size (SL); what is too fine for it is left out, the rest stays."""
    return sum(high * warts(P, size * scale, seed + 20 * k) * (1.0 if shown is None else shown(size * scale)) for k, (size, high) in enumerate(GRAIN))


def rough_field(P, seed, sl):
    """a field of soft-edged patches (0..1) with wandering outlines: the slow drift read at points pushed about by two finer drifts."""
    w = np.stack([field(P, seed + 11 + k, 0.45 * sl) for k in range(3)], -1); return smooth(-0.1, 0.75, field(P + 0.9 * sl * w, seed, sl))


def thin(P, hs, feet, eye, gill, nose=0.0):
    """how thin the skin lies over the flesh (0..1): lips and snout, round the eye, the cheek and cover, the throat and belly, the feet of the fins."""
    x = P[:, 0]; head = 1 - smooth(gill - 0.02, gill + 0.1, x); lips = 1 - smooth(0.02, 0.45 * eye[0] + 0.03, x - nose)
    de = np.hypot(x - eye[0], P[:, 1] - eye[1]) / eye[2]; ring = np.exp(-((de - 1.25) / 0.45) ** 2)
    from scipy.spatial import cKDTree
    foot = np.exp(-(cKDTree(feet).query(P, workers=-1)[0] / 0.028) ** 2) if len(feet) else 0.0
    return np.clip(0.18 + 0.42 * head + 0.25 * (1 - smooth(-0.75, -0.1, hs)) + 0.4 * lips + 0.3 * ring + 0.5 * foot, 0, 1), np.clip(0.8 * lips + 0.5 * ring + 0.7 * foot, 0, 1)


MUSCLE = np.array([-4.5, 9.0, 3.0]); SEPTUM = np.array([5.0, -3.5, 1.5])      # Lab, the red of the flesh and the pale sheet between two blocks of it


def flesh(P, hs, eye, gill, end, nose=0.0, blocks=24):
    """the muscle map: what lies right under the skin (ported from the muscle layer, 21 Nov 2026: jaw adductor on the cheek, muscle blocks on the trunk).
    -> (red, septum), 0..1. Trunk: one block of muscle per vertebra (blocks: 24 behind the head in a perch-like fish), folded to a W on its side: the great cone
    points forward along the middle, the upper and lower arms turn forward again at the back and the belly; a strip of red muscle runs along the middle."""
    x = P[:, 0]; a = np.abs(np.clip(hs, -1, 1)); trunk = smooth(gill, gill + 0.05, x) * (1 - smooth(end - 0.06, end, x))
    lean = np.where(a < 0.55, a, 1.1 - a)      # how far back the sheet lies at this height, in arms' lengths
    step = (end - gill) / blocks; ph = (x - gill - 1.6 * step * lean / 0.55 + 0.12 * step * field(P, 71, 0.05)) / step; d = np.abs(np.mod(ph, 1) - 0.5) * 2      # 1 on the sheet
    sept = trunk * smooth(0.72, 0.98, d) * (1 - 0.5 * smooth(0.8, 1.0, a)); red = trunk * (0.35 + 0.65 * np.exp(-((hs - 0.02) / 0.16) ** 2)) * (1 - smooth(0.6, 1.0, d))
    # the cheek: the jaw muscle fans from the edge of the cheek plate behind and under the eye down to the corner of the mouth
    foot = np.array([nose + 0.55 * (eye[0] - nose), eye[1] - 1.5 * eye[2]]); q = P[:, :2] - foot; r = np.hypot(q[:, 0], q[:, 1]); R = np.hypot(0.62 * (gill - foot[0]), eye[2]); t = np.arctan2(q[:, 1], q[:, 0])
    fan = smooth(0.0, 0.35, r / R) * (1 - smooth(0.8, 1.1, r / R)) * smooth(-0.75, -0.35, t) * (1 - smooth(0.35, 0.75, t)) * smooth(1.2, 1.7, np.hypot(P[:, 0] - eye[0], P[:, 1] - eye[1]) / eye[2])
    fibre = 0.5 + 0.5 * np.sin(t * 46 + 1.5 * field(P, 73, 0.03)); return np.clip(red + fan * (0.6 + 0.4 * fibre), 0, 1), np.clip(sept + 0.45 * fan * smooth(0.75, 1.0, 1 - fibre), 0, 1)


def vessels(P, PX, roots, res, seed=5, n=9000, cap=0.05):
    """the vessels under the skin, grown: every patch of skin is fed from the nearest great vessel (roots: the gill opening, the eye, the feet of the fins)
    along the cheapest way through uneven tissue, and a vessel is as wide as what it feeds. P: the skin's points, PX: their (column, row) on the map.
    -> cover (0..1) per map texel (res, res)"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import dijkstra
    from scipy.spatial import cKDTree
    from PIL import Image, ImageDraw
    r = np.random.default_rng(seed); k = r.choice(len(P), min(4 * n, len(P)), replace=False); Q = P[k]
    # points no closer than an even spread's spacing (dart throwing on a grid of that size), so no two vessels run side by side
    cell = np.sqrt(0.55 / n); _, one = np.unique(np.floor(Q / cell).astype(int), axis=0, return_index=True); k = k[one]; Q = P[k]; U = PX[k].astype(float)
    d, j = cKDTree(Q).query(Q, k=9); i = np.repeat(np.arange(len(Q)), 8); j = j[:, 1:].ravel(); d = d[:, 1:].ravel()
    ok = np.linalg.norm(U[i] - U[j], axis=1) < 12 * np.median(np.linalg.norm(U[i] - U[j], axis=1)); i, j, d = i[ok], j[ok], d[ok]      # (no vessel jumps from one chart to another)
    w = (d ** 1.7) * np.exp(1.1 * r.normal(size=len(Q))[i] * 0.6 + 0.5 * field(Q, 77, 0.03)[i]); G = coo_matrix((w, (i, j)), (len(Q),) * 2).tocsr()
    s = np.unique(cKDTree(Q).query(np.asarray(roots))[1]); D, pre, src = dijkstra(G, directed=False, indices=s, return_predecessors=True, min_only=True)
    load = np.isfinite(D).astype(float)
    for v in np.argsort(-np.where(np.isfinite(D), D, -1)):
        if pre[v] >= 0: load[pre[v]] += load[v]
    im = Image.new('L', (res, res)); dr = ImageDraw.Draw(im); mm = np.median(np.linalg.norm(U[i] - U[j], axis=1) / np.maximum(np.linalg.norm(Q[i] - Q[j], axis=1), 1e-9))     # texels a body length
    for v in np.argsort(load):
        p = pre[v]
        if p < 0 or load[v] < 7: continue
        g = pre[p] if pre[p] >= 0 else p; a, b, c = (U[v] + U[p]) / 2, U[p], (U[p] + U[g]) / 2; t = np.linspace(0, 1, 7)[:, None]; B = (1 - t) ** 2 * a + 2 * t * (1 - t) * b + t * t * c      # (a smooth bend at every joint)
        wd = mm * 0.0011 * (load[v] / 40) ** 0.38; dr.line([tuple(q) for q in B], fill=int(np.clip(90 + 60 * np.log10(load[v] / 7), 60, 255)), width=max(int(round(wd)), 1), joint='curve')
    from scipy.ndimage import gaussian_filter
    return np.clip(gaussian_filter(np.asarray(im, np.float32) / 255, 0.0006 * mm + 0.5) * 1.25, 0, 1)


OWN_REACH = 1.1, 1.7  # DEFAULT, set beside photos of living trevallies (26 Dec): how far off its own place (in scales) a scale's paint is read, each by itself and with its neighbours (a colour's border wanders)
OWN_TONE = 0.06       # ... how far a silver scale's own lightness strays (share, one spread)
GLINT = (0.10, 0.38)  # ... every how manieth silver scale happens to face the light, and how much brighter it stands (share)
OWN_PLAIN = 0.35, 0.7  # ... how much of tone and glint a spot without silver keeps, on a plain fish and on a silver one (its back is pigment over the same plates)


def cell_ids(ids, P):
    """scale ids that tell the two flanks apart (the lattice counts alike on both), one array a sub-point"""
    return [np.where(P[:, 2] < 0, -np.asarray(S) - 0.5, np.asarray(S) + 0.5) for S in ids]

OWN_FINE = 0.006      # ... scales up to this long (SL) stray that far; longer ones less, by the root of their length: a small scale is a grain of light, a big one that stood out was a chip of plaster (sergeant major, 26 Dec)


WHOLE_AT = 0.25, 0.75      # DEFAULT: a scale at the edge of the scaled skin is there when that much of it would show (its own share between the two, so the edge steps in and out by a scale or two)


def whole_scales(w, ids, P):
    """how much of the scaled skin stands at each point, scale by scale: at the edge of the scaled skin a scale is there or it is not. w: the soft share, ids: the scale each
    sub-point lies on. (Faded in over four scales, a moon wrasse's nape dissolved into an airbrushed blur between a bare head and a scaled body: a painted mask, blind judge, 26 Dec.)"""
    w = np.asarray(w, float); on = np.nonzero((w > 0.004) & (w < 0.996))[0]; out = w.copy()
    if not len(on): return out
    S = cell_ids([np.asarray(i)[on] for i in ids], P[on]); u, k = np.unique(S[len(S) // 2], return_inverse=True)
    share = np.bincount(k, w[on]) / np.bincount(k); there = share > WHOLE_AT[0] + (WHOLE_AT[1] - WHOLE_AT[0]) * np.mod(np.sin(u * 12.9898 + 4.1) * 43758.5453, 1.0)
    m = np.zeros(len(on))
    for q in S: j = np.clip(np.searchsorted(u, q), 0, len(u) - 1); m += np.where(u[j] == q, there[j], w[on] > 0.5) / len(S)
    out[on] = m
    return out


def bare_cells(P, size, seed=17, middle=False):
    """the cell a point lies in: skin that wears no scales is a mosaic too, of small round fields between its pores, laid without rows. (nearest of points strewn one to a box of `size`, read in space)"""
    from scipy.spatial import cKDTree
    q = P / size; B = 2048; code = lambda k: ((k[:, 0] + B // 2) * B + k[:, 1] + B // 2) * B + k[:, 2] + B // 2; hash_ = lambda k, n: np.mod(np.sin(k @ np.array([12.9898, 78.233, 37.719]) + n) * 43758.5453, 1.0)
    c = np.unique(code(np.floor(q).astype(np.int64))); c = np.unique(np.concatenate([c + (a * B + b) * B + d for a in (-1, 0, 1) for b in (-1, 0, 1) for d in (-1, 0, 1)]))
    k = np.stack([c // B // B, c // B % B, c % B], 1) - B // 2; at = k + 0.5 + 0.6 * (np.stack([hash_(k, seed + i) for i in range(3)], -1) - 0.5)
    d, i = cKDTree(at).query(q, workers=-1); return (c[i].astype(float), d) if middle else c[i].astype(float)      # (middle: how far the point lies from its cell's, too, in cells)


def _toss(S, k):
    return np.mod(np.sin(np.asarray(S) * (12.9898 + 0.731 * k) + 1.7 * k) * 43758.5453, 1.0)


def face_scales(style, K):
    """how plainly the scales of a head stand beside the flank's: (share of their relief, share of their own paint and lean). A face is where one looks, its scales are small, and small things of one contrast
    read louder: with each cheek scale painted as strongly as a flank scale a bluestripe snapper wore a mosaic (Gary, 26 Dec: "tone the scales a little bit. More tasteful"); on three living ones the cheek is
    one skin with scales felt in it. K: the style's near_skin; record.style face sets it for a species, 1 = as on the flank."""
    k = float(np.clip((style or {}).get('face', K.get('face', 1.0)), 0, 1)); return k ** 0.5, k


HEAD_CLOSE = 0.756    # two scales of a head lie at least this far apart (scale lengths): strewn as close as that they stand as densely as the body's rows (one to 0.82 of a scale's square), so both are one size
HEAD_COVER = 0.78     # the radius of a scale (scale lengths), as in maps.scale_lattice


def head_places(P, size, seed=5):
    """where the scales of a head sit: strewn over the skin one by one, none nearer to another than HEAD_CLOSE, until none finds room. P: points close together on that skin. -> (n, 3)"""
    from scipy.spatial import cKDTree
    d = HEAD_CLOSE * size; q = np.floor(P / (0.22 * size)).astype(np.int64); q = P[np.unique(q, axis=0, return_index=True)[1]]
    q = q[np.argsort(_toss(np.arange(len(q)), seed))]; near = cKDTree(q).query_ball_point(q, d, workers=-1); free = np.ones(len(q), bool); keep = []
    for i, n in enumerate(near):
        if free[i]: keep.append(i); free[n] = False
    return q[keep]


def head_scales(P, at, back, size):
    """the scale on top at each point of a head, from the places of its scales (head_places): the one that begins furthest forward, as in the rows of the body (maps.scale_lattice). back: the way along the skin toward the
    tail. A head's scales sit in no rows: up to 26 Dec the rows of the body, counted from the ridge, were read on over the head, and where a head grows deeper from step to step every row ran steeply across it: its scales
    stood as tall thin shingles (sergeant major). -> (h: 0 at a scale's front edge .. 1 at its free edge, its id)"""
    from scipy.spatial import cKDTree
    k = min(10, len(at)); d, i = cKDTree(at).query(P, k=k, workers=-1); d, i = d.reshape(len(P), k), i.reshape(len(P), k)
    du = np.einsum('ijk,ik->ij', P[:, None, :] - at[i], back) / size; first = np.where(d < HEAD_COVER * size, -du, 1e9); first[:, 0] = np.minimum(first[:, 0], 1e8)
    t = np.argmin(first, 1)[:, None]; return np.clip((np.take_along_axis(du, t, 1)[:, 0] + HEAD_COVER) / (2 * HEAD_COVER), 0, 1) ** 1.6, np.take_along_axis(i, t, 1)[:, 0] + 1.0


BARE_STRAY = 0.10     # DEFAULT: how far a field of bare skin may stray from the coat at its place, as a share of that colour


def own_paint(col, P, ids, size, seed=0, hard=None, reach=OWN_REACH, bare=False):
    """every scale wears ONE colour: that of the coat a step off its own place. A living head is a mosaic of small scales, and where two of its colours meet they meet scale by scale in a ragged line;
    drawn as a soft ramp, texel by texel, the same colours read as an airbrushed ball ("clay", "plastic": nine blind judges, 23 to 26 Dec). ids: the scale at each of a texel's sub-points (cell_ids),
    size: a scale's length there (SL), hard: 0..1, marks with an edge of their own (specks, bands): no scale takes its paint from one, and they are drawn over the scales as they were.
    bare: skin without scales is one hide: its fields stray BARE_STRAY from the coat at most. Where a snapper's pale lips turn to slate within one field's width, whole fields of lip stood in the slate as
    warts (27 Dec). -> col"""
    from scipy.spatial import cKDTree
    from scipy.special import ndtri
    hard = np.zeros(len(P)) if hard is None else np.clip(np.asarray(hard, float), 0, 1); free = np.nonzero(hard < 0.05)[0]
    if not len(free): return col
    u, k = np.unique(np.concatenate(ids), return_inverse=True); k = k.reshape(len(ids), -1); n = np.maximum(np.bincount(k[0], minlength=len(u)), 1)
    at = np.stack([np.bincount(k[0], P[:, c], len(u)) for c in range(3)], 1) / n[:, None]; s_ = np.bincount(k[0], np.broadcast_to(size, len(P)), len(u)) / n
    off = np.stack([ndtri(np.clip(_toss(u, 3 * seed + c + 1), 0.03, 0.97)) for c in range(3)], 1); drift = np.stack([field(at, 241 + c, 6 * float(np.median(s_))) for c in range(3)], 1); off = reach[0] * off + reach[1] * drift / max(float(drift.std()), 1e-9); C = np.asarray(col)[free[cKDTree(P[free]).query(at + s_[:, None] * off, workers=-1)[1]]]
    alone = np.bincount(k[0], minlength=len(u)) == 0; out = np.zeros(np.shape(col)); w = np.zeros(len(P))
    for q in k: ok = ~alone[q]; out[ok] += C[q[ok]]; w += ok
    out = np.where(w[:, None] > 0, out / np.maximum(w, 1)[:, None], col)
    if bare: d = out - np.asarray(col, float); far = np.linalg.norm(d, axis=1) / np.maximum(np.linalg.norm(col, axis=1), 1e-6); out = np.asarray(col, float) + d / np.sqrt(1 + (far / BARE_STRAY) ** 2)[:, None]
    # a mark's thin edge and the shade round it hold only part of a texel, and the coat below shows through the rest: there the scale's paint takes the place of the coat below, and the mark keeps all it had. Mixed by
    # `hard` alone it counted twice, a shade of 60 % came out at 36, and the dark line along a snapper's blue broke up into a row of bristles (blind judge 25, 26 Dec)
    below = np.asarray(col, float).copy(); part = np.nonzero((hard >= 0.05) & (hard < 1))[0]
    if len(part): dd, j = cKDTree(P[free]).query(P[part], k=min(6, len(free)), workers=-1); below[part] = np.asarray(col)[free[j.reshape(len(part), -1)]].mean(1)
    return np.clip(np.asarray(col) + (out - below) * (1 - hard)[:, None], 0, None)


def own_share(w, two_toned=None):
    """how far a scale takes its one paint (own_paint, w): not where the body's scales are of two tones by their record (pale_edge, two_toned: how much of the skin is scaled there): each has its paint already, red in its
    pocket and pale at its edge, and one colour picked off either made some scales all red and some all pale, a blotched coat (squirrelfish, 26 Dec). two_toned counts WHOLE scales (whole_scales): with the soft share of the scaled skin the first two rows behind the head
    were half of one paint, and stood behind a snapper's gill as loose flat orange chips (blind judge, 30 Dec)."""
    return w if two_toned is None else w * (1 - np.clip(two_toned, 0, 1))


BARE_TONE = 0.35      # DEFAULT: how far the fields of bare skin stray in lightness, beside scales


def own_tone(P, ids, size, mirror, seed=0, silvery=False, light=None, bare=False):
    """... and its own lightness, and one in some faces the light: they stand together in drifting swarms, as the plates under them do (share of the colour, mean about 0). mirror: how much silver the coat holds (0..1); light: how light
    the coat is (0..1): on a pale belly there is little room above it, and a glint as strong as on the back was a grain of salt.
    bare: skin without scales has no plates to face the light and is one smooth hide: no glints, and its fields stray little (at a scale's own strength lips and snouts looked crusted with salt, a clownfish's
    chin flaky: two blind judges, 26 Dec)."""
    from scipy.special import ndtri
    k = OWN_PLAIN[bool(silvery)]; q = k + (1 - k) * np.clip(np.asarray(mirror, float) / LEAN_SILVER, 0, 1); t = sum(OWN_TONE * ndtri(np.clip(_toss(S, 3 * seed + 11), 0.03, 0.97)) + (0.0 if bare else GLINT[1]) * (_toss(S, 3 * seed + 12) < GLINT[0]) for S in ids) / len(ids)
    g = field(P, 231, 9 * size); t = t * np.clip(1 + 0.8 * g / max(float(np.std(g)), 1e-9), 0.2, 2.2)
    if light is not None: t = np.where(t > 0, t * np.clip(1.4 * (1 - np.asarray(light, float)), 0.35, 1), t)
    return q * (BARE_TONE * t if bare else t - GLINT[0] * GLINT[1]) * min(1.0, OWN_FINE / size) ** 0.5


GAP_SL, RIM_SL = 0.0045, 0.0055      # ESTIMATE from photos (bluestripe snapper, bluefin trevally, red seabream): how far the shade reaches out from under the gill cover, and
                                    # how wide the thin skin along the cover's own edge is (body lengths)
GAP = np.array([-22.0, 9.0, 1.0]); RIM = np.array([7.0, -1.0, -3.0])      # Lab: deep in the opening it is dark and a little red; the rim is thin and pale
CAST = (0.013, -11.0)      # DEFAULT: the soft shade a cover that stands off the body throws behind its edge: how far it reaches (SL), how dark (Lab L). A hairline alone reads as engraved (two blind judges, 25 Dec)
EDGE_OWN = 0.25     # DEFAULT: how much of the opening's shade the cover's own edge takes, where the coat knows the real edge (real_edges): it is the thin pale skin that turns into view on a breath
TUCKED = (0.0008, 0.0030)     # DEFAULT (SL): the first of the body's skin behind the real edge lies tucked under the cover: shade and scales come in over it. The two sides of a slit touch on the
                               # map, and a shade that began at its full depth bled across texel by texel: a fine fringe along the trevally's edge (26 Dec)
GAP_OF = {'gill cover': 1.0, 'preopercle': 0.3}     # a real opening, and a bone's edge under the skin
RIM_OF = {'gill cover': 1.0, 'preopercle': 0.35}      # both edges are thin and pale in the hand; on fish swimming free the cover's shows and the preopercle hardly does (snappers, trevallies, wrasses, 25 Dec)
BARE_OF = {'gill cover': 0.020, 'preopercle': 0.011}      # ESTIMATE from the same photo (SL): the skin along a bone's free edge has no scales. The cover's is its soft membrane,
                                                          # the preopercle's its flange. (Scales ran straight over the preopercle, and its edge could not be seen in the game, 23 Dec)


def _edges(P, plates, eye, reach):
    """the free edges of the cheek's bones: for each, (its name, the points within `reach`, how far each lies outside it (inside: below 0), its distance,
    the share of the edge there: it runs out toward both ends)."""
    from scipy.spatial import cKDTree
    Q = np.c_[P[:, :2], np.abs(P[:, 2])]
    for p in plates:
        if not len(p['free']) or p['name'] not in GAP_OF: continue
        M = np.concatenate([np.asarray(a, float) for a in p['free']]); M[:, 2] = np.abs(M[:, 2]); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(M, axis=0), axis=1))]
        keep = np.r_[True, np.diff(s) > 1e-9]; M, s = M[keep], s[keep]; t = np.linspace(0, s[-1], max(int(s[-1] / 0.001), 8)); M = np.stack([np.interp(t, s, M[:, i]) for i in range(3)], -1)
        d, i = cKDTree(M).query(Q, distance_upper_bound=reach); on = np.isfinite(d)
        g = np.gradient(M, axis=0); n = np.c_[-g[:, 1], g[:, 0]]; n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
        n *= -1.0 if (((M[:, :2] - np.array(eye[:2])) * n).sum(1) * np.gradient(t)).sum() < 0 else 1.0      # out of the cover: away from the eye, the whole edge as one (point by point, the sides swapped
                                                                                                       # where a snapper's notch runs toward the eye: a crossed pair of hair-thin strokes on its cheek, 25 Dec)
        o = ((Q[on, :2] - M[i[on], :2]) * n[i[on]]).sum(1); o = o if p.get('out') is None else np.where(p['out'][on], np.abs(o), -np.abs(o)); a = np.clip(np.minimum(t, t[-1] - t) / 0.03, 0, 1)[i[on]]
        yield p['name'], on, o, d[on], a * a * (3 - 2 * a) * p.get('show', 1.0)


def real_edges(plates, V, faces, cuts, face):
    """the bones' plates with the gill cover's free edge where the mesh has it, not where the form's bone ends: the cover's skin is laid on past the bone, round a
    fold and over the slit, and between the two lay 0.2 to 1.2 % of the body in the shade meant for the flank behind the cover. As the cover swung out its edge turned
    into view as a flat grey ribbon (trevally, 26 Dec). faces: the skin's, cuts: each slit's (cover's margin, body's lip) as vertices, face: each point's face.
    A plate so placed says of each point whether it lies on the body's side of the slit ('out'): under the throat the lip lies tucked up inside the cover's outline."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import dijkstra
    if not cuts: return plates
    E = np.array([(a, b) for f in faces for a, b in zip(f, list(f[1:]) + [f[0]])]); n = len(V); W = coo_matrix((np.linalg.norm(V[E[:, 0]] - V[E[:, 1]], axis=1) + 1e-9, (E[:, 0], E[:, 1])), (n, n)).tocsr()
    far = [dijkstra(W, directed=False, indices=sorted({int(v) for c in cuts for v in c[k]}), min_only=True) for k in (0, 1)]
    out = np.array([np.mean(far[1][list(f)]) < np.mean(far[0][list(f)]) for f in faces])[face]
    return [dict(p, free=[V[np.asarray(c[0], int)] for c in cuts[:1]], out=out) if p['name'] == 'gill cover' and len(p['free']) else p for p in plates]


def bare_rim(P, plates, eye):
    """how much of the cheek's scales stands at each point: none on the bare skin along the free edges of its bones. (Behind a gill cover's real edge the flank's scales
    run on under it, as on the living trevally.)"""
    k = np.ones(len(P))
    real = {p['name'] for p in plates if p.get('out') is not None}
    for name, on, o, r, a in _edges(P, plates, eye, 2 * max(BARE_OF.values())):
        w = BARE_OF[name]; k[on] = np.minimum(k[on], 1 - a * np.where(o > 0, 1 - smooth(*TUCKED, r) if name in real else 1 - smooth(0.1 * w, 0.4 * w, r), 1 - smooth(0.75 * w, 1.25 * w, r)))
    return k


FREE_RIM = 0.0045      # DEFAULT (SL): the strip of the cover along its free edge that is fold and membrane, and turns into view as it lifts


def free_rim(P, plates, eye):
    """the points on the gill cover's own free edge, where the mesh has one (real_edges)"""
    k = np.zeros(len(P), bool)
    for name, on, o, r, a in _edges(P, [p for p in plates if p['name'] == 'gill cover' and p.get('out') is not None], eye, FREE_RIM): k[on] |= o <= 0
    return k


def margins(col, P, plates, eye, K):
    """the free edges of the cheek's bones as the coat shows them. The gill cover ends in the open: behind it lies its own shade and the red of the gills, its edge is a
    thin pale skin. (Drawn by the form alone, a bevel of 0.6 % of the body, the cover's edge went out wherever the light came from behind: 'only a line', 23 Dec.)"""
    L = to_lab(col); real = {p['name'] for p in plates if p.get('out') is not None}
    for name, on, o, r, a in _edges(P, plates, eye, max(4 * GAP_SL, 2.5 * CAST[0])):
        k = K.get('gap', 1.0) * a
        under = smooth(*TUCKED, r) if name in real else 1.0; q = np.where(o > 0, np.exp(-(r / GAP_SL) ** 2) * under, np.exp(-(r / (0.35 * GAP_SL)) ** 2) * (EDGE_OWN if name in real else 1.0)) * k * GAP_OF[name] * np.clip(L[on, 0] / 60, 0.3, 1.1); own = smooth(35, 60, np.hypot(L[on, 1], L[on, 2]))
        L[on, 0] += q * GAP[0]; L[on, 1:] += (q * (1 - own))[:, None] * GAP[1:] - 0.3 * (q * own)[:, None] * L[on, 1:]      # (the red of the opening shows on pale skin; a dense orange with more red in it was drawn as a red line)
        L[on, 0] += np.where(o > 0, np.exp(-(r / CAST[0]) ** 2) * under, 0.0) * k * GAP_OF[name] * CAST[1] * np.clip(L[on, 0] / 60, 0.3, 1.1)
        L[on] += (np.where(o > 0, 0.0, np.exp(-((r - 1.1 * RIM_SL) / (0.6 * RIM_SL)) ** 2)) * k * RIM_OF[name])[:, None] * RIM
    L[:, 0] = np.clip(L[:, 0], 0, 99); return to_rgb(L)


def of_species(K, style=None, silvery=False):
    """what lies under a species' skin, as its record says (record.style, shares, default 1). vessels: a species whose pigment lies dense over them shows few. flush: how far blood reddens thin bare skin
    (a bluestripe snapper's snout is mauve grey; at 1 it was drawn salmon pink, 25 Dec). clouds: how far a broad patch strays from the coat's own hue; a silver fish's skin strays most, and on a
    head with no marks over it that was muddy green and lilac clouds (bluefin trevally, blind judge 15). flesh: how far the blocks of muscle show through the trunk's skin."""
    s = style or {}; c = float(s.get('clouds', 1.0)); return dict(K, hue=K['hue'] * (K['irid'] if silvery else 1.0) * c, bruise=K['bruise'] * c, vein=K['vein'] * float(s.get('vessels', 1.0)), blood=K['blood'] * float(s.get('flush', 1.0)), flesh=K['flesh'] * float(s.get('flesh', 1.0)))


def layers(col, P, hs, K, T, blood, vein=None, SID=None, w=None, h=None, meat=None, cover=None):
    """the finished coat with what lies under it and in it. T: how thin the skin is, blood: how near the blood lies (thin); vein: vessels' cover; SID, w, h:
    the scale at each point, how much of the skin is scaled there, the scale's height (0 in its pocket .. 1 at its free edge); meat: the muscle map (flesh);
    cover: how much of a mark lies at each point: its pigment stands over what is under it (a blush through a blue stripe was a purple smear, 23 Dec)."""
    L = to_lab(col); k = np.clip(L[:, 0] / 45, 0.12, 1); C = np.hypot(L[:, 1], L[:, 2]); q = k * (1 - 0.45 * smooth(25, 75, C))        # (a dense, pure pigment hides more of what is under it)
    add = (blood * (0.45 + 0.55 * smooth(12, 40, C)))[:, None] * FLUSH * K['blood']      # (on silver or olive, with no pigment of its own to blend into, a full flush was a red nose: trevally)
    for i, b in enumerate(BRUISE): add = add + (rough_field(P, 31 + 7 * i, 0.021 + 0.006 * i) * (0.25 + 1.1 * T))[:, None] * b * K['bruise']
    add = add - np.average(BRUISE, axis=0) * 0.33 * K['bruise'] * (0.25 + 1.1 * T)[:, None]      # (the patches trade colour among themselves: the coat's own mean stays)
    q = q if cover is None else q * (1 - 0.65 * np.clip(cover, 0, 1))
    if vein is not None: add = add + (vein * (0.15 + 0.85 * T))[:, None] * VEIN * K['vein']
    if meat is not None: add = add + ((meat[0] * (0.3 + 0.7 * T))[:, None] * MUSCLE + (meat[1] * (0.3 + 0.7 * T))[:, None] * SEPTUM) * K['flesh']
    if SID is not None:
        r = np.mod(np.sin(SID * 37.719 + 4.37) * 24634.63, 1.0); g = 0.5 * r + 0.5 * (0.5 + 0.5 * field(P, 91, 0.018)); n = np.minimum((np.clip(g, 0, 0.9999) * 1.6 - 0.3).clip(0, 0.9999) * 4, 3.9999).astype(int)     # neighbours lean the same way
        a = np.mod(np.sin(SID * 12.9898 + 1.7) * 43758.5453, 1.0) * 0.8 + 0.2; edge = 1.0 if h is None else 0.45 + 0.9 * np.clip(h, 0, 1)
        add = add + (PLATE[n] - PLATE.mean(0)) * (a * edge * w)[:, None] * K['plate']
        if h is not None: add = add + ((0.55 - np.clip(h, 0, 1)) * w)[:, None] * np.array([-5.0, 5.0, -5.0]) * K['plate']      # the pocket is deep and plum, the free edge warm
    add = add + (field(P, 123, 0.0045) * (0.3 + 0.7 * T))[:, None] * np.array([1.6, 1.2, -1.2]) * K['bruise']      # clusters of pigment cells, a few to a scale
    q = q * (1 - 0.8 * smooth(64, 84, L[:, 0]) * (1 - smooth(8, 22, C)))        # (white skin tints readily: at full strength a belly was a rainbow, at 0.6 of it from L 80 up a snapper's silver jaw and breast were slate, "like dirt", 25 Dec; at 0.6 its belly still held a pink and teal speckle that no living one has, 26 Dec)
    q = q * (0.55 + 0.45 * smooth(6, 30, C))        # (a silver or olive coat has no pigment to hide a tint in: the same flush made its snout crimson)
    add = add * q[:, None]
    from .grown import lowpass
    # what lies under the skin mottles a coat, it does not dye it: on a coat with little pigment of its own the reds taken together stay near the species' own tone
    # (a bluefin trevally's brassy green back and head went to rust in the game's light, 23 Dec). A warm, saturated coat keeps its blush
    add[:, 1] -= UNDYED * (1 - smooth(18, 48, C)) * np.maximum(lowpass(P, add[:, 1], DYE_SL), 0)
    # ... and green swallows red: flesh or a plum cell under a green pigment shows as a darker green. Added up as Lab numbers the two gave brown (a moon wrasse's clean green flank had a brown
    # smear round each side fin's root, where the skin is drawn thin, 29 Dec)
    dark = SWALLOW[0] * smooth(*SWALLOW[1:3], -L[:, 1]) * np.maximum(add[:, 1], 0); add[:, 1] -= dark; add[:, 0] -= SWALLOW[3] * dark
    # ... and a dense pigment keeps its hue: blood shines through it as a deeper or duller tone of its own, not as another colour (a clownfish's orange nose and back went
    # to crimson and it melted into the red fan behind it; the snapper's gold read as 'heavily orange': garden judges, 23 Dec)
    M = L + add; h0, h1 = np.arctan2(L[:, 2], L[:, 1]), np.arctan2(M[:, 2], M[:, 1]); d = np.angle(np.exp(1j * (h1 - h0))); r = np.radians(HUE_HOLD); w_ = smooth(30, 50, C)
    hue = orange(h0 + d * (1 - w_) + r * np.tanh(d / r) * w_, h0, C); c1 = np.hypot(M[:, 1], M[:, 2]); return to_rgb(np.stack([np.clip(M[:, 0], 0, 99), c1 * np.cos(hue), c1 * np.sin(hue)], -1))


def keep_hue(before, after, P=None):
    """all that plays in a coat (warm backs, blood, bruises, plates) plays round its pigment's own hue: taken together it does not turn it. Each part had its own limit and all of them leaned to red:
    the snapper's yellow, measured at 93 deg, was drawn at 83, "mustard orange, like glazed ceramic" (both blind judges, 25 Dec). Per hue of the coat before, the median turn is taken back.
    P: the points; then a broad patch of the coat (HUE_WIDE) keeps no more than HUE_DRIFT of what is left: the whole flank was right on the mean while its middle leaned 5 deg to red and its back to green."""
    A, B = to_lab(before), to_lab(after); C = np.hypot(A[:, 1], A[:, 2]); h0, h1 = np.arctan2(A[:, 2], A[:, 1]), np.arctan2(B[:, 2], B[:, 1]); d = np.angle(np.exp(1j * (h1 - h0))); w = smooth(25, 45, C); on = np.flatnonzero(C > 30)
    if len(on) < 50: return after
    at = np.radians(np.arange(-180, 180, 10)); near = lambda t: on[np.abs(np.angle(np.exp(1j * (h0[on] - t)))) < np.radians(10)]
    D = np.array([np.median(d[k]) if len(k) >= 50 else 0.0 for k in map(near, at)]); h = h1 - w * np.interp(np.degrees(h0), np.r_[np.degrees(at), 180.0], np.r_[D, D[0]]); c = np.hypot(B[:, 1], B[:, 2])
    if P is not None:
        from .grown import lowpass
        t = np.angle(np.exp(1j * (h - h0))); wide = lowpass(P, w * t, HUE_WIDE) / np.maximum(lowpass(P, w, HUE_WIDE), 0.05); r = np.radians(HUE_DRIFT); h = h - w * (wide - r * np.tanh(wide / r))
    return to_rgb(np.stack([B[:, 0], c * np.cos(h), c * np.sin(h)], -1))


FIN_ACROSS = 0.15      # DEFAULT: how much of a colour across its own a dull fin takes from the layers under a skin


def fin_tone(own, after):
    """a fin is a web between rays: no scales, no muscle and little blood lie under it, so what mottles a body's coat has nothing to show there. A strong pigment held its hue against it (keep_hue), a dull
    one did not: a sergeant major's silver blue tail was grey mauve with pink and green stains, "like dirty glass" (blind judge 35, 27 Dec). It plays lighter and darker and stronger and paler in its one colour."""
    A, B = to_lab(own), to_lab(after); C = np.hypot(A[:, 1], A[:, 2]); u = A[:, 1:] / np.maximum(C, 1e-6)[:, None]; d = B[:, 1:] - A[:, 1:]; on = np.sum(d * u, 1)[:, None] * u * smooth(1, 6, C)[:, None]; w = (1 - smooth(25, 45, C))[:, None]
    B[:, 1:] = A[:, 1:] + d * (1 - w) + (on + FIN_ACROSS * (d - on)) * w; return to_rgb(B)


HUE_WIDE, HUE_DRIFT = 0.05, 2.0      # DEFAULT (body lengths, deg): how wide a patch is broad; how far such a patch may lean from its pigment's own hue (smaller blotches, scales and vessels play on)
HUE_HOLD = 4.0       # DEFAULT (deg): the most what lies under the skin turns the hue of a dense pigment (chroma past 30 to 50)
SWALLOW = 0.9, 4.0, 14.0, 0.3      # DEFAULT: how much of a red under a green pigment is swallowed, from how green on (Lab a, below nought) and where wholly, and how much darker it gets for it
UNDYED, DYE_SL = 0.75, 0.05      # DEFAULT: how much of the reds' own mean is taken back there, the mean read over this many body lengths
OWN_HALF_MAX = 0.02      # DEFAULT (body lengths)
OWN_HALF_MIN = 0.007     # ... a triggerfish's bars (0.005) were chewed at their thin ends even when bent by 0.003 (26 Dec)

def half_width(P, on):
    """half the width of a mark (body lengths): how deep its middle lies inside it. The deep tenth of its points stands for the middle; a blotch is held to
    OWN_HALF_MAX, its edge moves no further than a stripe's."""
    from scipy.spatial import cKDTree
    d, _ = cKDTree(P[~on]).query(P[on][::max(1, int(on.sum()) // 5000)]); return float(min(np.percentile(d, 90), OWN_HALF_MAX))

def thinnest(P, G, nb):
    """half the width of a coat's thinnest mark. The engine bends all of a fish's coat by one share of it (fish/individual.gd), so the thinnest mark sets how far any edge
    may move: read off the main mark alone, a Picasso triggerfish's broad black blotch let its thin side bars bend by twice their own width, into blobs with holes (26 Dec).
    A mark thinner than OWN_HALF_MIN is a line of a few texels: bent at all it is chewed, so such a coat keeps its edges (0) and its fish vary in colour alone."""
    on = [q['core'][:nb] > 0.9 for q in G]; h = min(half_width(P, o) for o in on if o.sum() >= 50 and (~o).any()); return h if h >= OWN_HALF_MIN else 0.0


def own_range(col, P, uv, G, nb, xend):
    """what an engine needs to give every fish of a species its own coat from this one map (engine fish/individual.gd): the ground's and the main mark's colour
    (linear; the mark that covers most skin, the ground right round it), so a pixel says by its own colour how much of a mark it is, and how far the map runs a
    body length along and up the flank, so a coat can be bent by a share of the body. No marks: no pair, the fish vary in their ground alone."""
    side = np.abs(P[:, 2]) > np.percentile(np.abs(P[:, 2]), 60); A = np.c_[P[side, 0], P[side, 1], np.sign(P[side, 2]), np.ones(side.sum())]
    X = np.linalg.lstsq(A, uv[side], rcond=None)[0]; out = dict(uv_BL=[round(float(X[0, 0] * xend), 4), round(float(X[1, 1] * xend), 4)])
    g = max(G, key=lambda q: float((q['core'][:nb] > 0.9).mean()), default=None) if G else None
    if g is None: return out
    on = g['core'][:nb] > 0.9; off = np.max([np.maximum(q['core'][:nb], 0 if q['ring'] is None else q['ring'][:nb]) for q in G], axis=0) < 0.03
    if on.sum() < 50: return out
    lo, hi = np.percentile(P[on, 1], [5, 95]); lo, hi = lo - 0.02 * xend, hi + 0.02 * xend; off &= (P[:, 1] > lo) & (P[:, 1] < hi)       # (the belly under the marks is not their ground)
    if off.sum() < 50: return out
    return dict(out, ground=[round(float(v), 5) for v in np.median(col[off], 0)], mark=[round(float(v), 5) for v in np.median(col[on], 0)], mark_share=round(float(on.mean()), 4), mark_half_BL=round(thinnest(P / xend, G, nb), 5))
