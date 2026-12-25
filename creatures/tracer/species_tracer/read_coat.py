"""The living fish's colours and marks, read off the same photos as its shape (read_living.py), by the machine.

  python -m species_tracer.read_coat RECORD.json DIR LIVING.json OUT_DIR

How: every side view that agrees with the others is laid flat (s along the fish, h between its own belly and back), so a stripe lies at the same place in each. The water's tint and the light's fall
from back to belly are taken out by the photos themselves (even_light: each is brought to the middle of all), small differences in place by sliding each on to one that leads (slide), and the
middle of the lot is one clean living skin, with no glare, no shadow and no single fish's scars. The last tint they all share goes out by the belly, white in most reef fish (WHITE); --no-white for one
whose belly is not.
"""
import json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as ND
from . import read_living as RL
from .living import body

NX, NY = 720, 260          # the flat skin's samples: along the length, from back to belly
IN = 0.985                 # of the half depth: the outermost rim is water as much as skin
ROUNDS = 3
ODD = 0.6                  # a view whose marks follow the others' less than this share as well as most do is another pattern (young, dead, wrong kind) and is left out
WHITE = (84.0, 0.0, 2.0)   # Lab of a living fish's palest skin
S_, H_ = np.linspace(0, 1, NX), np.linspace(1, -1, NY)


def lin(a): return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
def srgb(a): a = np.clip(a, 0, 1); return np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)
def lab(a):
    from skimage.color import rgb2lab
    return rgb2lab(srgb(a))
def rgb(L):
    from skimage.color import lab2rgb
    return lin(np.clip(lab2rgb(L), 0, 1))


def flat(T, v, LV):
    """one view's side laid flat, linear light; under a raised fin the fish read from all of them says where its body ends"""
    e = {}
    for s in ('top', 'bot'):
        r = np.interp(RL.X, *body(LV[s]).T); z = ~T.under(s); e[s] = np.interp(S_, RL.X, r + np.interp(RL.X, RL.X[z], (getattr(v, s) - r)[z]) if z.any() else r)
    m, a = (e['top'] + e['bot']) / 2, (e['top'] - e['bot']) / 2 * IN; P = np.stack([np.broadcast_to(S_, (NY, NX)), m + H_[:, None] * a], -1)
    return lin(v.skin(P.reshape(-1, 2)).reshape(NY, NX, 3)).astype(np.float32)


def even_light(U, R):
    """U brought to R's light: a gain a colour, sloping from back to belly"""
    q = np.log((U + 0.01) / (R + 0.01))[::4, ::4]; h = np.broadcast_to(H_[::4, None], q.shape[:2]); A = np.c_[np.ones(h.size), h.ravel()]; out = U.copy()
    for c in range(3):
        y = q[..., c].ravel(); w = np.ones(len(y))
        for _ in range(8): k = np.linalg.lstsq(A * w[:, None], y * w, rcond=None)[0]; w = 1 / np.sqrt(1 + ((y - A @ k) / 0.15) ** 2)          # (a glare or a shadow does not count)
        out[..., c] = (U[..., c] + 0.01) * np.exp(-(k[0] + k[1] * H_[:, None])) - 0.01
    return np.clip(out, 0, 4)


def tone(R):
    """the one mix of L, a, b that carries this fish's marks (black bars: L; blue lines on yellow: b)"""
    q = lab(R).reshape(-1, 3); q = q - q.mean(0); return np.linalg.svd(q[::7], full_matrices=False)[2][0] / q.std()


def _hats(n, k):
    """k smooth humps along n samples"""
    x = np.linspace(0, k - 1, n)[:, None] - np.arange(k); return np.interp(np.abs(x), np.linspace(0, 2, 41), [(4 - 6 * t * t + 3 * t ** 3) / 6 if t < 1 else (2 - t) ** 3 / 6 for t in np.linspace(0, 2, 41)])


def slide(U, R, w, grid=(5, 11), stiff=0.02, only=3):
    """how far U's marks lie from R's (rows, columns): one smooth sheet over the whole side, a few humps each way, first by the broad marks, then the fine. (A free flow, every point its own way, tore
    the bars to rags.)"""
    k = 4; g = lambda a: ND.zoom(ND.gaussian_filter(lab(a) @ w, k / 2), 1 / k, order=1); A0, B0 = g(R), g(U); ny, nx = A0.shape; E = np.einsum('ia,jb->ijab', _hats(ny, grid[0]), _hats(nx, grid[1])).reshape(ny * nx, -1); n = E.shape[1]; c = np.zeros((2, n))
    y, x = np.mgrid[0:ny, 0:nx]; d2 = lambda m: np.diff(np.eye(m), 2, axis=0); I = [np.eye(m) for m in grid]; Z = np.r_[np.kron(d2(grid[0]), I[1]), np.kron(I[0], d2(grid[1])), 0.12 * np.eye(n)]; Z = Z.T @ Z
    for s, it in ((8, 12), (4, 12), (1.5, 12))[:only]:
        A, B = ND.gaussian_filter(A0, s), ND.gaussian_filter(B0, s); t = A.std() + 1e-6; A, B = A / t, B / t
        for _ in range(it):
            f = (E @ c.T).T.reshape(2, ny, nx); b = ND.map_coordinates(B, [y + f[0], x + f[1]], order=1, mode='nearest'); r = A - b; r = r - ND.gaussian_filter(r, 12); q = 1 / np.sqrt(1 + (r / 0.4) ** 2); dy, dx = np.gradient(b)
            J = np.c_[E * (q * dy).reshape(-1, 1), E * (q * dx).reshape(-1, 1)]; H = J.T @ J; m = stiff * ny * nx * 0.05; H[:n, :n] += m * Z; H[n:, n:] += m * Z; rhs = J.T @ (q * r).ravel() - m * np.r_[Z @ c[0], Z @ c[1]]
            c = c + 0.8 * np.linalg.solve(H, rhs).reshape(2, n)
    f = (E @ c.T).T.reshape(2, ny, nx) * k; return np.stack([ND.zoom(v, (NY / ny, NX / nx), order=1) for v in f])


def slid(U, f): y, x = np.mgrid[0:NY, 0:NX]; return np.stack([ND.map_coordinates(U[..., c], [y + f[0], x + f[1]], order=1, mode='nearest') for c in range(3)], -1)


def skin(T, K, LV, white='belly'):
    """-> (the living skin, flat, linear; every view brought to it). One fish leads: the one most like the rest. The others are slid on to it, so the middle of them all stays sharp; then the
    whole is slid to where the marks lie on the middle fish."""
    raw = [flat(T, v, LV) for v in K]; U = [u / max(np.median(u), 1e-3) * 0.2 for u in raw]; R = np.median(U, 0)
    for _ in range(ROUNDS): U = [even_light(u, R) for u in U]; R = np.median(U, 0)
    w = tone(R); g = lambda a: ND.gaussian_filter(lab(a) @ w, 4)[20:-20, 40:-40].ravel(); like = lambda W, R: np.array([np.corrcoef(g(u), g(R))[0, 1] for u in W])
    for _ in range(2): W = [slid(u, slide(u, R, w, only=1)) for u in U]; R = np.median(W, 0)
    q = like(W, R); lead = int(q.argmax()); R = U[lead]; keep = q > ODD * q.max()
    for _ in range(2): F = [slide(u, R, w) for u in U]; W = [slid(u, f) for u, f in zip(U, F)]; q = like(W, R); keep = q > ODD * np.median(q); R = np.median([u for u, k in zip(W, keep) if k], 0)
    back = -np.median([f for f, k in zip(F, keep) if k], 0); W = np.array([slid(u, back) for u, k in zip(W, keep) if k]); R = np.median(W, 0)
    if white: z = R[(H_ < -0.55) & (H_ > -0.85)][:, (S_ > 0.35) & (S_ < 0.7)]; k = rgb(np.array(WHITE)[None, None])[0, 0] / np.median(z.reshape(-1, 3), 0)
    else: k = np.array([1.0, 1, 1])
    return R * k, W * k, lead


def main(a):
    D = json.load(open(a[0])); T = RL.Outline(D); K = RL.consensus(T, RL.views(T, a[1])); LV = json.load(open(a[2])); os.makedirs(a[3], exist_ok=True); R, U, lead = skin(T, K, LV, None if "--no-white" in a else "belly")
    im = lambda q: Image.fromarray((srgb(q) * 255).astype(np.uint8)); im(R).save(a[3] + '/skin.png'); n = -(-len(U) // 4); S = Image.new('RGB', (4 * NX // 2, n * NY // 2))
    for i, u in enumerate(U): S.paste(im(u).resize((NX // 2, NY // 2)), (i % 4 * NX // 2, i // 4 * NY // 2))
    S.save(a[3] + '/views.jpg'); print(len(U), 'of', len(K), 'views, led by', K[lead].q['photo']); return 0


if __name__ == '__main__': sys.exit(main(sys.argv[1:]))
