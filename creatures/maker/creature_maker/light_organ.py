"""A light organ: a shut pocket of glowing bacteria that stands on the skin (flashlight fish: a bean under each eye). Record: light_organ =
{outline: [[u, y] ...] its edge as seen from the side (record units, front end first, either way round), proud: how far its middle stands off the
skin (record units), lab: its own pale colour by day, glow: '#rrggbb' of its light}. The outline is measured on the photo; the skin under it is the
fish's own, so the organ lies on whatever cheek the species has. Its light and its blink are the engine's (fish/head_motion.gd, material 'glow')."""
import numpy as np

RINGS = (1.0, 0.82, 0.5)     # DEFAULT: rings of the dome, shares of the way from its middle to its edge
SINK = 0.25                  # DEFAULT: the edge lies this share of `proud` under the skin, so no gap shows at a glancing view
EDGE_N = dict(near=20, far=8)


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
    E = np.asarray(O['outline'], float); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.vstack([E, E[:1]]), axis=0), axis=1))]; t = np.linspace(0, s[-1], EDGE_N[n], endpoint=False)
    E = np.c_[tuple(np.interp(t, s, np.r_[E[:, i], E[0, i]]) for i in (0, 1))]; mid = E.mean(0)
    if E[:, 0] @ np.roll(E[:, 1], -1) < E[:, 1] @ np.roll(E[:, 0], -1): E = E[::-1]      # anticlockwise seen from +z
    R = RINGS if n == 'near' else RINGS[:1]; P = np.vstack([mid + k * (E - mid) for k in R] + [mid[None]]); q = np.r_[np.repeat(R, len(E)), 0.0]
    z = skin_z(V, F, P); bad = np.isnan(z)
    if bad.all(): raise ValueError('light_organ: its outline lies off the skin')
    if bad.any(): z[bad] = np.interp(P[bad, 0], np.sort(P[~bad, 0]), z[~bad][np.argsort(P[~bad, 0])])
    # over the pocket the skin is read as one smooth slope (a groove under the organ does not dent it), and nowhere under the skin itself
    A = np.c_[np.ones(len(P)), P - mid, (P - mid) ** 2]; z = np.maximum(z, A @ np.linalg.lstsq(A, z, rcond=None)[0])
    z = z + O['proud'] * (np.sqrt(np.clip(1 - q ** 2, 0, 1)) * (1 + SINK) - SINK); m = len(E); X = np.c_[P, z]
    f = [[k * m + i, k * m + (i + 1) % m, (k + 1) * m + (i + 1) % m, (k + 1) * m + i] for k in range(len(R) - 1) for i in range(m)] + [[(len(R) - 1) * m + i, (len(R) - 1) * m + (i + 1) % m, len(P) - 1] for i in range(m)]
    a = 2 * np.pi * np.arange(m) / m; UV = np.vstack([0.5 + 0.5 * k * np.c_[np.cos(a), np.sin(a)] for k in R] + [[[0.5, 0.5]]]); r = float(np.linalg.norm(E - mid, axis=1).mean())
    return [dict(side=1, V=X, F=f, UV=UV, c=X[-1], r=r), dict(side=-1, V=X * [1, 1, -1], F=[g[::-1] for g in f], UV=UV, c=X[-1] * [1, 1, -1], r=r)]
