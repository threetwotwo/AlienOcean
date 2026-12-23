"""living skin: the last step of a coat, the same for every species. A grown coat says WHICH colour lies where; a flat patch of it still reads
as paint (Gary 23 Dec: "coat work is still very weak"). On a real fish, and on Nestaeric's, one patch of one pigment is never one colour:
  seat   the pigment sits in the scales, so a mark's border steps from scale to scale instead of cutting across them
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


def seat(P, SID, w, share):
    """where each point of the skin reads the marks: `share` of the way toward the middle of the scale it lies on, so a mark's border turns
    round the scales' free edges in small scallops, with its rims, and stays one clean line. (A mean per scale, laid over the drawn mark,
    showed both: a ghost chain of scales, 23 Dec.) w: how much of the skin here is scaled. -> index of the point to read, per point"""
    from scipy.spatial import cKDTree
    ids, inv = np.unique(SID + 0.1 * (P[:, 2] < 0), return_inverse=True); n = np.maximum(np.bincount(inv), 1)
    mid = np.stack([np.bincount(inv, P[:, k]) / n for k in range(3)], -1)[inv]
    k = np.where(w > 0.02)[0]; at = np.arange(len(P)); at[k] = cKDTree(P).query(P[k] + (mid[k] - P[k]) * (share * w[k])[:, None], workers=-1)[1]
    return at


def crisp(core, width):
    """a mark's border drawn in to `width` of its own soft edge (a photo's blur is the lens's, not the fish's)."""
    c = np.clip(core, 0, 1); return np.maximum(smooth(0.5 - width / 2, 0.5 + width / 2, c), 0) if width < 1 else c


def living(col, P, hs, K, cover=None, ground=None):
    """tone + mark on a finished coat (linear RGB at the skin's points). hs: section height (-1 belly .. 1 back); cover: how much of a mark lies at
    each point, over the coat `ground`."""
    L = to_lab(col); C = np.hypot(L[:, 1], L[:, 2]); h = np.arctan2(L[:, 2], L[:, 1])
    k = np.clip(L[:, 0] / 50, 0, 1) * np.clip((104 - L[:, 0]) / 30, 0, 1); kc = smooth(6, 22, C)    # (black stays black, white clean; a grey has no hue to turn)
    up = smooth(-0.55, 0.95, hs) - 0.5; f0, f1 = field(P, 0), field(P, 1)
    L[:, 0] += k * (-2 * K['back'] * up + K['drift'] * f0)
    turn = np.clip(1.5 * np.cos(h - np.radians(30)), -1, 1)      # toward the light: a gold turns lemon, a blue turns cyan; on the back a gold goes orange
    turn = np.where((h > np.radians(40)) & (h < np.radians(115)), 0.5 * turn, turn)      # (a gold takes little lemon before it reads green)
    cold = np.cos(h - np.radians(30)) < 0; turn = np.where(cold & (up > 0), 0.0, turn)      # (a blue on the back is a deep blue, no violet: the trevally's spangles and tail turned purple)
    C = C * (1 + K['chroma'] * (0.5 * f1 + up) * kc); h = h + np.radians(K['hue']) * (0.6 * np.where(cold, np.minimum(f1, 0.2), f1) - 1.2 * up * turn) * kc
    if cover is not None and cover.any():
        from .grown import lowpass
        a = np.clip(cover, 0, 1); q = np.clip(lowpass(P, a, MARK_SL), 0, 1); own = np.sign(L[:, 0] - to_lab(ground)[:, 0]) * np.minimum(1, np.abs(L[:, 0] - to_lab(ground)[:, 0]) / 8)
        L[:, 0] += np.clip(L[:, 0] / 50, 0, 1) * a * own * K['core'] * (2 * smooth(0.35, 0.95, q) - 1); L[:, 0] -= k * (1 - a) * K['halo'] * smooth(0.02, 0.45, q); C = C * (1 + 0.2 * (1 - a) * smooth(0.02, 0.45, q) * kc)
    L[:, 1], L[:, 2] = C * np.cos(h), C * np.sin(h)
    return to_rgb(L)
