"""alike.py 0.1.0 (rock cast): how alike do two stones look? Two pictures of stones, each cut out, brought to one size and laid over each other; turned up to 20 degrees and
scaled a little until they fit best. Half the score is the outline (overlap), half is how the faces turn (normals). 1 = the same picture, about .5 = two strangers.
gives_away(mesh views, strangers) = how often two views of ONE stone are more alike than two different stones: .5 = the stone never gives itself away, 1 = always."""
import math
import numpy as np
from numba import njit, prange
import yard as Y

S = 56


def look(mesh, M, sink=0.0, eye_up=0.12, px=150):
    """The stone alone as a swimmer sees it from about 3 of its own heights away: S x S x 4 (normals in the viewer's frame, inside), centred, one area."""
    V, N, A, T = mesh; P = V @ M.T; z0 = P[:, 2].min(); hgt = P[:, 2].max() - z0; g = z0 + sink * hgt; c = np.array([0, 0, g + 0.5 * (1 - sink) * hgt]); r = 3.2 * np.linalg.norm(P.max(0) - P.min(0)) / 1.7
    eye = c + np.array([0, -r, eye_up * r]); R, f = Y.view(eye, c, 40, px, px); q = (P - eye) @ R.T; s = np.stack([q[:, 0] / q[:, 2] * f + px / 2, -q[:, 1] / q[:, 2] * f + px / 2, q[:, 2]], 1)
    Z = np.full((px, px), 1e9); I = np.full((px, px), -1, np.int64); B = np.zeros((px, px, 2), np.float32); Y._raster(s, T.astype(np.int64), Z, I, B, 0, 0.05); m = I >= 0; t = T[np.maximum(I, 0)]; w = np.concatenate([B, 1 - B.sum(-1, keepdims=True)], -1)
    Nn = N @ np.linalg.inv(M); Nn /= np.linalg.norm(Nn, axis=1, keepdims=True); n = np.einsum('yxk,yxkc->yxc', w, Nn[t]) @ R.T; pz = np.einsum('yxk,yxk->yx', w, P[:, 2][t]); m &= pz > g
    if m.sum() < 50: return np.zeros((S, S, 4), np.float32)
    yy, xx = np.nonzero(m); cy, cx = yy.mean(), xx.mean(); k = math.sqrt(m.sum()) / (0.52 * S); gy, gx = np.mgrid[0:S, 0:S]; iy = np.clip((cy + (gy - S / 2 + .5) * k + .5).astype(int), 0, px - 1); ix = np.clip((cx + (gx - S / 2 + .5) * k + .5).astype(int), 0, px - 1)
    o = np.zeros((S, S, 4), np.float32); o[..., :3] = n[iy, ix]; o[..., 3] = m[iy, ix]; o[..., :3] *= o[..., 3:]; return o


@njit(cache=True, fastmath=True)
def _fit(a, b):
    best = -1.0; n = a.shape[0]; h = n / 2 - 0.5
    for t in range(-2, 3):
        for s in range(3):
            q = t * 0.1745; k = (0.88, 1.0, 1.14)[s]; c, d = math.cos(q) * k, math.sin(q) * k; cr, sr = math.cos(q), math.sin(q); both = 0.0; any_ = 0.0; dot = 0.0
            for y in range(0, n, 1):
                for x in range(0, n, 1):
                    u, v = x - h, y - h; i, j = int(c * u - d * v + h + 0.5), int(d * u + c * v + h + 0.5); m = 0.0
                    if 0 <= i < n and 0 <= j < n: m = b[j, i, 3]
                    A = a[y, x, 3]; any_ += max(A, m); 
                    if A > 0 and m > 0: both += 1; bx, by = b[j, i, 0], b[j, i, 1]; dot += a[y, x, 0] * (cr * bx - sr * by) + a[y, x, 1] * (sr * bx + cr * by) + a[y, x, 2] * b[j, i, 2]
            iou = both / max(any_, 1.0); nn = dot / max(both, 1.0); best = max(best, 0.5 * iou + 0.5 * max(nn, 0.0) * min(1.0, 1.2 * iou))
    return best


@njit(parallel=True, cache=True)
def fits(L, P):
    o = np.empty(len(P), np.float32)
    for i in prange(len(P)): o[i] = _fit(L[P[i, 0]], L[P[i, 1]])
    return o


def auc(own, others):
    o = np.sort(others); return float((np.searchsorted(o, own, 'left') + np.searchsorted(o, own, 'right')).mean() / 2 / len(o))


def any_way_up(rng):
    q = rng.normal(size=4); q /= np.linalg.norm(q); w, x, y, z = q; return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
