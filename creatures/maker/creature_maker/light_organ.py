"""A light organ: a shut pocket of glowing bacteria that stands on the skin (flashlight fish: a bean under each eye). Record: light_organ =
{outline: [[u, y] ...] its edge as seen from the side (record units, front end first, either way round), proud: how far its middle stands off the
skin (record units), lab: its own pale colour by day, glow: '#rrggbb' of its light}. The outline is measured on the photo; the skin under it is the
fish's own, so the organ lies on whatever cheek the species has. Its light and its blink are the engine's (fish/head_motion.gd, material 'glow')."""
import numpy as np

RINGS = (1.0, 0.82, 0.5)     # DEFAULT: rings of the dome, shares of the way from its middle to its edge
SKIRT, LIP, LIP_MAX = (1.04, 0.8), 0.12, 0.6     # DEFAULT: near, the dome's edge stands LIP x `proud` clear of the skin's slope, or as much as the skin rises over that there (LIP_MAX at most), and a skirt goes down from it (how far out, how deep x `proud`), so the
                             # outline seen is the organ's own. Sunk straight into the skin its edge was wherever scales and the eye's rim happened to cut it (25 Dec)
SINK = 0.25                  # DEFAULT: far off, the edge lies this share of `proud` under the skin, so no gap shows at a glancing view
EDGE_N = dict(near=40, far=8)
ROUND = 3                    # DEFAULT: the traced edge is drawn with this many harmonics: a bean, its ends and its bend, without the corners between a hand's
                             # clicks (15 of them read as a torn strip of paper stuck under the eye, 25 Dec)


def bean(E, n):
    """a traced outline (N, 2) as a smooth closed curve of n points, evenly spaced along it. It keeps the trace's area and middle."""
    def even(E, n):
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.vstack([E, E[:1]]), axis=0), axis=1))]; t = np.linspace(0, s[-1], n, endpoint=False)
        return np.c_[tuple(np.interp(t, s, np.r_[E[:, i], E[0, i]]) for i in (0, 1))]
    area = lambda E: 0.5 * (E[:, 0] @ np.roll(E[:, 1], -1) - E[:, 1] @ np.roll(E[:, 0], -1))
    c = np.fft.fft(even(E, 256) @ [1, 1j]); k = np.abs(np.fft.fftfreq(256, 1 / 256)); q = np.fft.ifft(np.where(k <= ROUND, c, 0)); S = np.c_[q.real, q.imag]
    m = S.mean(0); return even(m + (S - m) * np.sqrt(abs(area(E) / area(S))), n)


def skin_z(V, F, P):
    """the outermost skin at side-view points P (N, 2) on the fish's +z side: z, or nan off the skin. V, F: triangles."""
    T = V[F]; T = T[T[:, :, 2].min(1) > 0]; a, b, c = T[:, 0], T[:, 1], T[:, 2]; z = np.full(len(P), np.nan)
    d = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (b[:, 1] - a[:, 1]); ok = np.abs(d) > 1e-14; a, b, c, d = a[ok], b[ok], c[ok], d[ok]
    for i, (x, y) in enumerate(P):
        u = ((x - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (y - a[:, 1])) / d; v = ((b[:, 0] - a[:, 0]) * (y - a[:, 1]) - (x - a[:, 0]) * (b[:, 1] - a[:, 1])) / d
        k = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6)
        if k.any(): z[i] = (a[k, 2] + u[k] * (b[k, 2] - a[k, 2]) + v[k] * (c[k, 2] - a[k, 2])).max()
    return z


def build(rec, V, faces, n='near'):
    """-> [{side, V, F, UV, c, r}] left and right, or [] when the species has none. V, faces: the skin (body lengths, as the cage)."""
    O = rec.get('light_organ')
    if not O: return []
    V = np.asarray(V, float); F = np.array([(f[0], f[i], f[i + 1]) for f in faces for i in range(1, len(f) - 1)])
    E = bean(np.asarray(O['outline'], float), EDGE_N[n]); mid = E.mean(0)
    if E[:, 0] @ np.roll(E[:, 1], -1) < E[:, 1] @ np.roll(E[:, 0], -1): E = E[::-1]      # anticlockwise seen from +z
    near = n == 'near'; R = (SKIRT[0],) + RINGS if near else RINGS[:1]; P = np.vstack([mid + k * (E - mid) for k in R] + [mid[None]]); q = np.r_[np.repeat(R, len(E)), 0.0]
    z = skin_z(V, F, P); bad = np.isnan(z)
    if bad.all(): raise ValueError('light_organ: its outline lies off the skin')
    if bad.any(): z[bad] = np.interp(P[bad, 0], np.sort(P[~bad, 0]), z[~bad][np.argsort(P[~bad, 0])])
    # over the pocket the skin is read as one smooth slope, and the organ sits on that: a firm body has an even rim whatever facets and scales lie round it.
    # (Set point by point on the skin wherever that stood higher, the rim went up and down with every facet of the cheek, 25 Dec)
    x, y = (P - mid).T / np.abs(E - mid).max(); A = np.c_[x * 0 + 1, x, y, x * x, y * y, x * y]; A = np.c_[A, x ** 3, y ** 3, x * x * y, x * y * y] if near else A; fit = A @ np.linalg.lstsq(A, z, rcond=None)[0]; over = float((z - fit)[q >= 1].max()) / O['proud']
    foot = min(max(LIP, over), LIP_MAX) if near else -SINK; z = fit + O['proud'] * np.where(q > 1, -SKIRT[1], np.sqrt(np.clip(1 - q ** 2, 0, 1)) * (1 - foot) + foot); m = len(E); X = np.c_[P, z]
    f = [[k * m + i, k * m + (i + 1) % m, (k + 1) * m + (i + 1) % m, (k + 1) * m + i] for k in range(len(R) - 1) for i in range(m)] + [[(len(R) - 1) * m + i, (len(R) - 1) * m + (i + 1) % m, len(P) - 1] for i in range(m)]
    a = 2 * np.pi * np.arange(m) / m; UV = np.vstack([0.5 + 0.5 * min(k, 1) * np.c_[np.cos(a), np.sin(a)] for k in R] + [[[0.5, 0.5]]]); r = float(np.linalg.norm(E - mid, axis=1).mean())
    return [dict(side=1, V=X, F=f, UV=UV, c=X[-1], r=r), dict(side=-1, V=X * [1, 1, -1], F=[g[::-1] for g in f], UV=UV, c=X[-1] * [1, 1, -1], r=r)]


RIDE = 0.35      # DEFAULT: a point of the organ moves as the skin round it does within this share of the organ's radius (it is firm: no single skin point pulls at it)


def ride(o, V):
    """(organ points, skin points) shares: how far each point of the organ follows each point V of the skin. Rows sum to 1."""
    d = np.linalg.norm(o['V'][:, None] - V[None], axis=2); d = np.sqrt(np.maximum(d ** 2 - d.min(1, keepdims=True) ** 2, 0)); w = np.exp(-0.5 * (d / (RIDE * o['r'])) ** 2); w[w < 1e-3] = 0
    return w / w.sum(1, keepdims=True)
