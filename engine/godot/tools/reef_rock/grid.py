"""grid.py: the numba kernels of the reef rock grower (signed fields on a regular grid, metres, z up, inside > 0).
Nothing here knows about reefs: distance, wear, occlusion, sampling."""
import math
import numpy as np
from numba import njit, prange


@njit(cache=True, fastmath=True)
def _h(i, j, k, s):
    n = (i * 374761393 + j * 668265263 + k * 2147483647 + s * 1274126177) & 0xffffffff
    n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
    return ((n ^ (n >> 16)) & 0xffffff) / 16777215.0


@njit(cache=True, fastmath=True)
def vnoise(x, y, z, s):
    """Value noise, -1..1, smooth (quintic)."""
    i, j, k = math.floor(x), math.floor(y), math.floor(z); u, v, w = x - i, y - j, z - k; i, j, k = int(i), int(j), int(k)
    u = u * u * u * (u * (u * 6 - 15) + 10); v = v * v * v * (v * (v * 6 - 15) + 10); w = w * w * w * (w * (w * 6 - 15) + 10)
    a = (_h(i, j, k, s) * (1 - u) + _h(i + 1, j, k, s) * u) * (1 - v) + (_h(i, j + 1, k, s) * (1 - u) + _h(i + 1, j + 1, k, s) * u) * v
    b = (_h(i, j, k + 1, s) * (1 - u) + _h(i + 1, j, k + 1, s) * u) * (1 - v) + (_h(i, j + 1, k + 1, s) * (1 - u) + _h(i + 1, j + 1, k + 1, s) * u) * v
    return 2 * (a * (1 - w) + b * w) - 1


@njit(cache=True, fastmath=True)
def smax(a, b, k):
    h = max(k - abs(a - b), 0.0) / k
    return max(a, b) + h * h * k * 0.25


@njit(cache=True, fastmath=True)
def smin(a, b, k):
    return -smax(-a, -b, k)


@njit(parallel=True, cache=True, fastmath=True)
def redistance(f, h, band):
    """A field whose zero surface is right but whose slope is not -> signed distance (m) inside +-band. Fast sweeping from the cells the
    surface passes through (their distance = f / |grad f|), 2 rounds of 8 sweeps."""
    nx, ny, nz = f.shape; d = np.full(f.shape, np.float32(1e3), np.float32)
    for i in prange(nx):
        for j in range(ny):
            for k in range(nz):
                c = f[i, j, k]; cross = False
                for a, b, e in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)):
                    p, q, r = i + a, j + b, k + e
                    if 0 <= p < nx and 0 <= q < ny and 0 <= r < nz and (f[p, q, r] > 0) != (c > 0): cross = True
                if cross:
                    gx = f[min(i + 1, nx - 1), j, k] - f[max(i - 1, 0), j, k]; gy = f[i, min(j + 1, ny - 1), k] - f[i, max(j - 1, 0), k]
                    gz = f[i, j, min(k + 1, nz - 1)] - f[i, j, max(k - 1, 0)]; g = math.sqrt(gx * gx + gy * gy + gz * gz) / (2 * h)
                    d[i, j, k] = min(abs(c) / max(g, 1e-6), 1.5 * h)
    fix = d < 900
    for it in range(2):
        for sx in (1, -1):
            for sy in (1, -1):
                for sz in (1, -1): _sweep(d, fix, h, band, sx, sy, sz)
    out = np.empty(f.shape, np.float32)
    for i in prange(nx):
        for j in range(ny):
            for k in range(nz): out[i, j, k] = min(d[i, j, k], band) * (1.0 if f[i, j, k] > 0 else -1.0)
    return out


@njit(cache=True, fastmath=True)
def _sweep(d, fix, h, band, sx, sy, sz):
    nx, ny, nz = d.shape
    for i in (range(nx) if sx > 0 else range(nx - 1, -1, -1)):
        for j in (range(ny) if sy > 0 else range(ny - 1, -1, -1)):
            for k in (range(nz) if sz > 0 else range(nz - 1, -1, -1)):
                if fix[i, j, k]: continue
                a = min(d[i - 1, j, k] if i > 0 else 1e3, d[i + 1, j, k] if i < nx - 1 else 1e3)
                b = min(d[i, j - 1, k] if j > 0 else 1e3, d[i, j + 1, k] if j < ny - 1 else 1e3)
                c = min(d[i, j, k - 1] if k > 0 else 1e3, d[i, j, k + 1] if k < nz - 1 else 1e3)
                if a > b: a, b = b, a
                if b > c: b, c = c, b
                if a > b: a, b = b, a
                if a > band: continue
                t = a + h
                if t > b:
                    t = 0.5 * (a + b + math.sqrt(max(2 * h * h - (a - b) ** 2, 0.0)))
                    if t > c: t = (a + b + c + math.sqrt(max((a + b + c) ** 2 - 3 * (a * a + b * b + c * c - h * h), 0.0))) / 3
                if t < d[i, j, k]: d[i, j, k] = t


@njit(parallel=True, cache=True, fastmath=True)
def wear(f, rate, h, steps, lo_only):
    """Curvature flow: the surface moves by its mean curvature times rate (m2 per step, <= h*h/7). lo_only: only convex rock is lost, hollows
    are not filled. rate is a field."""
    nx, ny, nz = f.shape; f = f.copy()
    for s in range(steps):
        g = f.copy()
        for i in prange(1, nx - 1):
            for j in range(1, ny - 1):
                for k in range(1, nz - 1):
                    if abs(f[i, j, k]) > 4 * h or rate[i, j, k] <= 0: continue
                    l = f[i + 1, j, k] + f[i - 1, j, k] + f[i, j + 1, k] + f[i, j - 1, k] + f[i, j, k + 1] + f[i, j, k - 1] - 6 * f[i, j, k]
                    if lo_only and l > 0: continue
                    g[i, j, k] = f[i, j, k] + rate[i, j, k] / (h * h) * l
        f = g
    return f


@njit(parallel=True, cache=True, fastmath=True)
def blur(f, r):
    """Three box passes of radius r cells (about a gaussian of sigma r)."""
    nx, ny, nz = f.shape; g = f.copy()
    for it in range(3):
        o = np.empty(g.shape, np.float32)
        for j in prange(ny):
            for k in range(nz):
                for i in range(nx):
                    a = 0.0; n = 0
                    for q in range(max(i - r, 0), min(i + r, nx - 1) + 1): a += g[q, j, k]; n += 1
                    o[i, j, k] = a / n
        p = np.empty(g.shape, np.float32)
        for i in prange(nx):
            for k in range(nz):
                for j in range(ny):
                    a = 0.0; n = 0
                    for q in range(max(j - r, 0), min(j + r, ny - 1) + 1): a += o[i, q, k]; n += 1
                    p[i, j, k] = a / n
        for i in prange(nx):
            for j in range(ny):
                for k in range(nz):
                    a = 0.0; n = 0
                    for q in range(max(k - r, 0), min(k + r, nz - 1) + 1): a += p[i, j, q]; n += 1
                    g[i, j, k] = a / n
    return g


@njit(cache=True, fastmath=True)
def at(f, x, y, z):
    """Trilinear sample at grid coordinates, clamped."""
    nx, ny, nz = f.shape
    x = min(max(x, 0.0), nx - 1.001); y = min(max(y, 0.0), ny - 1.001); z = min(max(z, 0.0), nz - 1.001)
    i, j, k = int(x), int(y), int(z); u, v, w = x - i, y - j, z - k
    a = (f[i, j, k] * (1 - u) + f[i + 1, j, k] * u) * (1 - v) + (f[i, j + 1, k] * (1 - u) + f[i + 1, j + 1, k] * u) * v
    b = (f[i, j, k + 1] * (1 - u) + f[i + 1, j, k + 1] * u) * (1 - v) + (f[i, j + 1, k + 1] * (1 - u) + f[i + 1, j + 1, k + 1] * u) * v
    return a * (1 - w) + b * w


@njit(parallel=True, cache=True, fastmath=True)
def sample(f, P):
    o = np.empty(len(P), np.float32)
    for i in prange(len(P)): o[i] = at(f, P[i, 0], P[i, 1], P[i, 2])
    return o


@njit(cache=True, fastmath=True)
def grad(f, x, y, z, e):
    gx = at(f, x + e, y, z) - at(f, x - e, y, z); gy = at(f, x, y + e, z) - at(f, x, y - e, z); gz = at(f, x, y, z + e) - at(f, x, y, z - e)
    l = math.sqrt(gx * gx + gy * gy + gz * gz) + 1e-9
    return -gx / l, -gy / l, -gz / l   # outward


@njit(cache=True, fastmath=True)
def trace(f, h, x, y, z, dx, dy, dz, tmax, floor_k):
    """Sphere trace through a distance field from outside; metres travelled to rock, or tmax. floor_k: grid z of the sand (rays below stop)."""
    t = 0.0
    for s in range(90):
        px, py, pz = x + dx * t / h, y + dy * t / h, z + dz * t / h
        if pz < floor_k and dz < 0: return t
        if px < 0 or py < 0 or pz > f.shape[2] - 1 or px > f.shape[0] - 1 or py > f.shape[1] - 1: return tmax
        d = -at(f, px, py, pz)
        if d < 0.15 * h: return t
        t += max(d * 0.9, 0.25 * h)
        if t > tmax: return tmax
    return t


def dirs(n):
    """n even directions on the upper unit hemisphere (golden spiral, equal area)."""
    i = np.arange(n) + 0.5; z = 1 - i / n; r = np.sqrt(1 - z * z); a = i * math.pi * (3 - math.sqrt(5))
    return np.stack([r * np.cos(a), r * np.sin(a), z], 1).astype(np.float32)


@njit(parallel=True, cache=True, fastmath=True)
def light(f, h, P, N, D, dist, floor_k):
    """Per point (grid coordinates, outward normal): ambient occlusion within dist (cosine over its own hemisphere) and sky (share of the
    downwelling light that reaches it: cosine to the zenith over the open upper hemisphere)."""
    n = len(P); o = np.empty((n, 2), np.float32)
    for i in prange(n):
        nx, ny, nz = N[i, 0], N[i, 1], N[i, 2]
        # frame round the normal
        if abs(nz) < 0.9: ax, ay, az = -ny, nx, 0.0
        else: ax, ay, az = 0.0, -nz, ny
        l = math.sqrt(ax * ax + ay * ay + az * az); ax /= l; ay /= l; az /= l
        bx, by, bz = ny * az - nz * ay, nz * ax - nx * az, nx * ay - ny * ax
        x, y, z = P[i, 0] + nx * 1.5, P[i, 1] + ny * 1.5, P[i, 2] + nz * 1.5
        s = 0.0; w = 0.0; k = 0.0; kw = 0.0
        for q in range(len(D)):
            u, v, c = D[q, 0], D[q, 1], D[q, 2]
            t = trace(f, h, x, y, z, u * ax + v * bx + c * nx, u * ay + v * by + c * ny, u * az + v * bz + c * nz, dist, floor_k)
            s += c * min(t / dist, 1.0) ** 0.7; w += c
            t = trace(f, h, x, y, z, u, v, c, 6.0, -1e9); kw += c
            if t >= 5.9: k += c * max(0.0, 1.0) if (u * nx + v * ny + c * nz) > 0 else 0.0
        o[i, 0] = s / w; o[i, 1] = k / kw
    return o
