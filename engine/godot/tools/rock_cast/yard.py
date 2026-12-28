"""yard.py 0.2.0 (rock cast): a yard of clay stones in a second, without the game: many instances of a few meshes, one sun, soft sky, sand. For lineups and for the
measure of how alike two stones look. Meshes: (V, N, A, T) = points, normals, openness 0..1, triangles. Z up, metres."""
import math
import numpy as np
from numba import njit, prange


@njit(cache=True, fastmath=True)
def _raster(V, T, Z, I, B, base, near):
    """V: x, y in pixels, z = distance. Z depth, I triangle id, B barycentrics."""
    H, W = Z.shape
    for t in range(len(T)):
        a, b, c = V[T[t, 0]], V[T[t, 1]], V[T[t, 2]]
        if a[2] < near or b[2] < near or c[2] < near: continue
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-9: continue
        x0 = max(int(math.ceil(min(a[0], b[0], c[0]))), 0); x1 = min(int(math.floor(max(a[0], b[0], c[0]))), W - 1); y0 = max(int(math.ceil(min(a[1], b[1], c[1]))), 0); y1 = min(int(math.floor(max(a[1], b[1], c[1]))), H - 1)
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                u = ((b[1] - c[1]) * (x - c[0]) + (c[0] - b[0]) * (y - c[1])) / den; v = ((c[1] - a[1]) * (x - c[0]) + (a[0] - c[0]) * (y - c[1])) / den; w = 1 - u - v
                if u < -1e-4 or v < -1e-4 or w < -1e-4: continue
                iz = u / a[2] + v / b[2] + w / c[2]; z = 1 / iz
                if z < Z[y, x]: Z[y, x] = z; I[y, x] = base + t; B[y, x, 0] = u / a[2] * z; B[y, x, 1] = v / b[2] * z


@njit(parallel=True, cache=True, fastmath=True)
def _shade(Z, I, B, VV, NN, AA, TT, TI, eye, R, f, W, H, sun, SM, so, sr, su, ss, sand, col, sky, ground, alb):
    img = np.empty((H, W, 3), np.float32); n = SM.shape[0]
    for y in prange(H):
        for x in range(W):
            i = I[y, x]; rx, ry = (x - W / 2) / f, -(y - H / 2) / f; dx, dy, dz = R[0, 0] * rx + R[1, 0] * ry + R[2, 0], R[0, 1] * rx + R[1, 1] * ry + R[2, 1], R[0, 2] * rx + R[1, 2] * ry + R[2, 2]
            if i < 0 and (not ground or dz >= -1e-4 or (sand - eye[2]) / dz > 60):
                for c in range(3): img[y, x, c] = sky[c]
                continue
            t = (sand - eye[2]) / dz if ground and dz < -1e-4 else 1e9; g = i < 0 or Z[y, x] > t; ao = 1.0
            if g: px, py, pz = eye[0] + dx * t, eye[1] + dy * t, sand; nx, ny, nz = 0.0, 0.0, 1.0; k0, k1, k2 = 0.80, 0.76, 0.66; s = t
            else:
                a, b, c_ = TT[i]; u, v = B[y, x]; w = 1 - u - v; nx, ny, nz = u * NN[a, 0] + v * NN[b, 0] + w * NN[c_, 0], u * NN[a, 1] + v * NN[b, 1] + w * NN[c_, 1], u * NN[a, 2] + v * NN[b, 2] + w * NN[c_, 2]
                l = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-9; nx /= l; ny /= l; nz /= l; ao = u * AA[a] + v * AA[b] + w * AA[c_]; s = Z[y, x]; px, py, pz = eye[0] + dx * s, eye[1] + dy * s, eye[2] + dz * s; q = TI[i]; k0, k1, k2 = col[q, 0], col[q, 1], col[q, 2]
            nl = max(nx * sun[0] + ny * sun[1] + nz * sun[2], 0.0); lit = 1.0
            if nl > 0:
                off = max(0.02, 2.0 / ss); ox, oy, oz = px + nx * off - so[0], py + ny * off - so[1], pz + nz * off - so[2]; q0 = (ox * sr[0] + oy * sr[1] + oz * sr[2]) * ss + n / 2; q1 = (ox * su[0] + oy * su[1] + oz * su[2]) * ss + n / 2; dep = -(ox * sun[0] + oy * sun[1] + oz * sun[2]) + 60; m = 0.0
                for e in range(-1, 2):
                    for h in range(-1, 2):
                        a0, a1 = int(q0 + e * 1.3 + 0.5), int(q1 + h * 1.3 + 0.5); m += 1.0 if not (0 <= a0 < n and 0 <= a1 < n) or SM[a1, a0] > dep - max(0.05, 1.5 / ss) else 0.0
                lit = m / 9
            up = 0.5 + 0.5 * nz; hz = 1 - math.exp(-s * alb)
            for c in range(3):
                kd = (k0, k1, k2)[c]; e = kd * ((1.05, 0.98, 0.86)[c] * nl * lit + ao * ((0.20, 0.30, 0.42)[c] * up + (0.20, 0.18, 0.14)[c] * (1 - up) * 0.8)); img[y, x, c] = e * (1 - hz) + sky[c] * hz
    return img


def view(eye, to, fov, W, H):
    f = np.asarray(to, float) - eye; f /= np.linalg.norm(f); r = np.cross(f, [0, 0, 1.0]); r /= np.linalg.norm(r) + 1e-9; u = np.cross(r, f); return np.array([r, u, f]), 0.5 * W / math.tan(math.radians(fov) / 2)


def draw(meshes, inst, eye, to, fov=50, W=960, H=540, sand=0.0, sun=(-0.55, -0.35, 0.76), haze=0.03, ground=True, sky=(0.20, 0.42, 0.55), cols=None, ids=False, ss=2):
    """inst: (mesh, 3x3 matrix with scale, place). -> uint8 picture (and with ids the picture's instance numbers, with 'depth' how far each point is too)."""
    W0, H0 = W, H; W, H = W * ss, H * ss; eye = np.asarray(eye, float); R, f = view(eye, to, fov, W, H); sun = np.array(sun, float); sun /= np.linalg.norm(sun)
    VV, NN, AA, TT, TI = [], [], [], [], []; o = 0
    for q, (m, M, p) in enumerate(inst):
        V, N, A, T = meshes[m]; VV.append(V @ M.T + p); nn = N @ np.linalg.inv(M); NN.append(nn / (np.linalg.norm(nn, axis=1, keepdims=True) + 1e-9)); AA.append(A); TT.append((T if np.linalg.det(M) > 0 else T[:, ::-1]) + o); TI.append(np.full(len(T), q)); o += len(V)
    VV, NN, AA, TT, TI = np.concatenate(VV), np.concatenate(NN).astype(np.float32), np.concatenate(AA).astype(np.float32), np.concatenate(TT).astype(np.int64), np.concatenate(TI)
    c = (VV - eye) @ R.T; z = np.maximum(c[:, 2], 1e-6); S = np.stack([c[:, 0] / z * f + W / 2, -c[:, 1] / z * f + H / 2, c[:, 2]], 1); Z = np.full((H, W), 1e9); I = np.full((H, W), -1, np.int64); B = np.zeros((H, W, 2), np.float32); _raster(S, TT, Z, I, B, 0, 0.05)
    n = 2048; so = VV.mean(0); sr = np.cross(sun, [0, 0, 1.0]); sr /= np.linalg.norm(sr); su = np.cross(sr, sun); w = VV - so; sc = 0.48 * n / max(np.abs(w @ sr).max(), np.abs(w @ su).max(), 1.0); L = np.stack([(w @ sr) * sc + n / 2, (w @ su) * sc + n / 2, -(w @ sun) + 60], 1); SM = np.full((n, n), 1e9); J = np.full((n, n), -1, np.int64); _raster(L, TT, SM, J, np.zeros((n, n, 2), np.float32), 0, 0.01)
    col = np.tile([0.62, 0.55, 0.52], (len(inst), 1)) if cols is None else np.asarray(cols, float); im = _shade(Z, I, B, VV, NN, AA, TT, TI, eye, R, f, W, H, sun, SM, so, sr, su, sc, sand, col, np.array(sky, float), ground, haze)
    im = im.reshape(H0, ss, W0, ss, 3).mean((1, 3)); im = np.clip(im * 1.25, 0, None); im = (np.clip(im / (1 + 0.25 * im), 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)
    if not ids: return im
    if ground:      # what the sand hides
        yy, xx = np.mgrid[0:H, 0:W]; dz = R[0, 2] * (xx - W / 2) / f - R[1, 2] * (yy - H / 2) / f + R[2, 2]; I = np.where((dz < -1e-4) & (Z > (sand - eye[2]) / np.minimum(dz, -1e-4)), -1, I)
    n = np.where(I >= 0, TI[np.maximum(I, 0)], -1)[::ss, ::ss]; return (im, n, Z[::ss, ::ss]) if ids == 'depth' else (im, n)


def mesh_from(g, tris=24000):
    """A grown field -> a clay mesh with its openness."""
    from skimage.measure import marching_cubes
    import fast_simplification, sys, os
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'reef_rock'))
    import grid as G
    d, h, lo = g['d'], float(g['h']), np.asarray(g['lo']); V, T, _, _ = marching_cubes(np.pad(d, 1, constant_values=-h), 0.0); V, T = fast_simplification.simplify(V.astype(np.float32), T.astype(np.int32), max(0.0, 1 - tris / len(T))); V = V - 1
    N = np.array([G.grad(d, *map(float, v), 1.2) for v in V]) if False else _grads(d, V.astype(np.float64)); w = V * h + lo
    b = [np.clip(-G.blur(d, max(1, int(round(r / h)))) / r, -0.7, 0.7) for r in (0.10, 0.28)]; A = 0.5 + 0.55 * sum(_samp(x.astype(np.float32), V.astype(np.float64)) for x in b); A = np.clip(A, 0.05, 1)
    c = np.cross(w[T[:, 1]] - w[T[:, 0]], w[T[:, 2]] - w[T[:, 0]]); 
    if (c * (N[T[:, 0]] + N[T[:, 1]] + N[T[:, 2]])).sum() < 0: T = T[:, ::-1]
    return w.astype(np.float64), N, A, T


def _grads(d, V):
    from scipy.ndimage import map_coordinates
    e = 1.2; f = lambda o: map_coordinates(d, (V + o).T, order=1, mode='nearest'); n = -np.stack([f(np.array(a) * e) - f(-np.array(a) * e) for a in ((1, 0, 0), (0, 1, 0), (0, 0, 1))], 1); return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9)


def _samp(f, V):
    from scipy.ndimage import map_coordinates
    return map_coordinates(f, V.T, order=1, mode='nearest')


def rot(yaw, pitch=0.0, roll=0.0):
    a, b, c = map(math.radians, (yaw, pitch, roll)); return np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]]) @ np.array([[1, 0, 0], [0, math.cos(b), -math.sin(b)], [0, math.sin(b), math.cos(b)]]) @ np.array([[math.cos(c), 0, math.sin(c)], [0, 1, 0], [-math.sin(c), 0, math.cos(c)]])


def seat(mesh, M, sink=0.2):
    """The height at which a stone lies: `sink` = the share of its height that is under the sand."""
    z = (mesh[0] @ M.T)[:, 2]; return -z.min() - sink * (z.max() - z.min())
