"""The near level's fins (23 Dec): the fish within an arm's length wore the far fish's fins, a sheet of some 25 points across with the rays painted on.
Here each fin is laid out again on its own card (fins.py), the way a fin is built: rays stand as rods with a flared head on the bone under them, taper, and
fork twice toward the margin; the web hangs between them, slack, and is drawn tight at each ray; behind each spine's tip the web drops to the next spine.

build(C) -> {fin: dict(V, F, UV, T, S)}. S: each new point as shares of the card's own points, so skin weights and vertex colours follow the card's."""
import numpy as np
from scipy.interpolate import Akima1DInterpolator
from scipy.sparse import coo_matrix, vstack
from .. import fins as FINS

GAP_COLS = 4         # DEFAULT: columns from a ray to the next (a slack web needs its middle and its quarters)
COLS_MAX = 220       # DEFAULT: a fin of very many rays takes fewer
ROWS = 13            # DEFAULT: rows from root to margin
SAG = 0.11           # ESTIMATE from photos of spread fins: the web hangs this share of the gap between two rays out of their plane
EASE = 0.012         # ESTIMATE: a relaxed soft fin's margin lies this share of the fin's height to and fro, about a wave and a half along the fin
SCALLOP = 0.05       # ESTIMATE: between two soft rays the margin draws in by this share of the gap
RAY_SIDES = 5


def _grid(f):
    """the card as rows x columns: points, place in the atlas, T."""
    V = np.asarray(f['V'], float); T = np.asarray(f['T'], float); md = f.get('median') or f.get('fan')
    M = int(md['cols']) if md else int(np.sum(np.abs(T - T[0]) < 1e-9))      # (a plain card's root row is all T = 0)
    R = len(V) // M; assert R * M == len(V), (R, M, len(V)); return V.reshape(R, M, 3), np.asarray(f['UV'], float).reshape(R, M, 2), T.reshape(R, M)


def _fine(A, x, axis):
    """a smooth curve through the card's points (Akima: no overshoot beside a corner of the outline)."""
    n = A.shape[axis]; return Akima1DInterpolator(np.arange(n), A, axis=axis)(np.clip(x, 0, n - 1)) if n > 2 else (np.take(A, [0], axis) * (1 - x) + np.take(A, [1], axis) * x)


def _shares(cu, ru, R, M):
    c0 = np.minimum(np.floor(cu).astype(int), M - 2); r0 = np.minimum(np.floor(ru).astype(int), R - 2); a, b = cu - c0, ru - r0; n = len(cu); i = np.arange(n)
    return coo_matrix((np.r_[(1 - a) * (1 - b), a * (1 - b), (1 - a) * b, a * b], (np.r_[i, i, i, i], np.r_[r0 * M + c0, r0 * M + c0 + 1, (r0 + 1) * M + c0, (r0 + 1) * M + c0 + 1])), shape=(n, R * M)).tocsr()


def refine(f, name, flat=False):
    """one fin. flat: the planted fault, no slack in the web."""
    G, UV, T = _grid(f); R, M = G.shape[:2]; nr = max(int(f['rays']), 2); sp = int((f.get('median') or {}).get('spines', 0)); q = int(np.clip((COLS_MAX - 1) // (nr - 1), 2, GAP_COLS)); nc = (nr - 1) * q + 1
    cu = np.linspace(0, M - 1, nc); ru = np.linspace(0, R - 1, ROWS); g = _fine(_fine(G, cu, 1), ru, 0); t = np.clip(_fine(_fine(T, cu, 1), ru, 0), 0, 1); uv = np.stack([np.interp(cu, np.arange(M), UV[0, :, 0]) * np.ones((ROWS, 1)), 0 * t], -1)
    v0, v1 = UV[..., 1].min(), UV[..., 1].max(); uv[..., 1] = v0 + t * (v1 - v0)
    ph = np.linspace(0, nr - 1, nc); fr = ph - np.floor(ph); hang = np.sin(np.pi * fr) ** 2; dU = np.gradient(g, axis=1); dT = np.gradient(g, axis=0); n = np.cross(dU, dT); n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-15
    gap = np.linalg.norm(dU, axis=-1, keepdims=True) * q; out = np.clip(t, 0, 1)[..., None]; side, sag = 1.0, SAG
    if f.get('fan') and M == 2 * nr - 1:      # (a side fin's card has its web drawn in toward the body already, fins.PLEAT: the rest of the way)
        r = int(0.7 * ROWS); mid = g[r, q // 2::q]; a, b = g[r, :-1:q], g[r, q::q]; side = float(np.sign(np.median(np.sum((mid - 0.5 * (a + b)) * n[r, q // 2::q], -1))) or 1.0); sag = SAG - FINS.PLEAT
    if not flat:
        # the web: tight at the root (it is skin there) and slack from a quarter of the way out; the margin's soft end lies easy
        H = np.linalg.norm(g[-1] - g[0], axis=-1).max(); soft = np.clip((ph - sp) / 2, 0, 1)[None, :, None]; put = lambda x: x * x * (3 - 2 * x)
        g = g + n * side * gap * sag * hang[None, :, None] * put(np.clip(out / 0.3, 0, 1)) + n * EASE * H * soft * out ** 2.5 * np.sin(2 * np.pi * 1.5 * ph / (nr - 1) + 0.7)[None, :, None]
        g[-1] += (g[-2] - g[-1]) / (np.linalg.norm(g[-2] - g[-1], axis=-1, keepdims=True) + 1e-15) * np.minimum(SCALLOP * gap[-1], 0.5 * np.linalg.norm(g[-2] - g[-1], axis=-1, keepdims=True)) * hang[:, None] * soft[0]
    V = g.reshape(-1, 3); F = [[r * nc + i, r * nc + i + 1, (r + 1) * nc + i + 1, (r + 1) * nc + i] for r in range(ROWS - 1) for i in range(nc - 1)]
    if list(f['F'][0]) != [0, 1, M + 1, M]: F = [x[::-1] for x in F]      # (a side fin's faces look out from the body: fins.py winds them)
    S = _shares(np.tile(cu, ROWS), np.repeat(ru, nc), R, M)
    # the rays: every one a rod (fins.ray_strands on the fine sheet), kept to the stations that hold its curve
    fd = dict(V=V, T=t.ravel(), lens=np.linalg.norm(g[-1] - g[0], axis=1)); st = FINS.ray_strands(fd, nr, sp, near=True); FINS.fit_strands(st, None, tol=0.5); tb = FINS.tube_mesh(st, RAY_SIDES)
    if len(tb['V']):
        tu, tt = tb['UV'][:, 0], np.asarray(tb['T'], float); c = np.clip(tu, 0, 1) * (M - 1); tcol = t[:, np.clip(np.round(tu * (nc - 1)).astype(int), 0, nc - 1)]
        rr = np.array([np.interp(min(v, 1.0), tcol[:, i], ru) for i, v in enumerate(tt)]); S = vstack([S, _shares(c, rr, R, M)]).tocsr()
        F = F + [[i + len(V) for i in x] for x in tb['F']]; uvt = np.stack([np.interp(c, np.arange(M), UV[0, :, 0]), v0 + np.minimum(tt, 1) * (v1 - v0)], -1); V = np.vstack([V, tb['V']]); uv = np.vstack([uv.reshape(-1, 2), uvt]); t = np.r_[t.ravel(), np.minimum(tt, 1)]
    return dict(V=V, F=F, UV=uv.reshape(-1, 2), T=t.ravel(), S=S, cols=nc, rows=ROWS)


def build(C, flat=False): return {k: refine(f, k, flat) for k, f in C['fins'].items()}


def slack(fine, k_rays):
    """how far the web hangs out of its two rays' chord at mid height, share of the gap: median over the gaps."""
    nc, nr = fine['cols'], k_rays; q = (nc - 1) // (nr - 1); P = np.asarray(fine['V'])[:nc * fine['rows']].reshape(fine['rows'], nc, 3)[int(0.7 * fine['rows'])]
    a, b = P[:-1:q], P[q::q]; m = P[q // 2::q][:len(a)]; ch = b - a; L = np.linalg.norm(ch, axis=1) + 1e-15; d = m - a; return float(np.median(np.linalg.norm(d - (np.sum(d * ch, 1) / L ** 2)[:, None] * ch, axis=1) / L))
