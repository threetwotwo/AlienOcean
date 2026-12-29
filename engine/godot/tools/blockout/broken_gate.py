"""The three lone rocks on the garden's sand are ONE thing that happened: an arch stood over her way, the sea broke it, its top lies further on.
Gary 29 Dec 2026: "Three lone rocks: can they be stronger. In framing and story"      (thread "Rethink how she explores the world")
The arch is made whole, with its beds, then broken twice, and the middle piece is laid down again: so the broken ends fit, and only the fallen piece has its layers on end.
  python3 tools/blockout/broken_gate.py [--sheet]     looks at it in clay from her way, in some seconds (needs /tmp/ao_garden_gentle.npz from garden_gentle_level.py)"""
import os, sys
import numpy as np
from scipy.ndimage import gaussian_filter as gf, map_coordinates as mc
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from grey_rock import noise
A, B = (-10.5, -73.0), (-3.5, -53.0)                # the two feet; her way passes between them
LINE = np.array([(-10.6, -5, 4.9), (-10.4, 1.5, 4.0), (-9.2, 6.0, 3.1), (-6.0, 9.7, 2.5), (-1.2, 11.5, 2.05), (3.2, 11.3, 1.85), (7.0, 9.2, 1.9), (9.6, 5.4, 2.2), (10.6, .5, 2.9), (10.9, -5, 3.5)])      # the whole arch: metres along A to B, metres over the sand, half its thickness; heavy on A's side, slim on B's
BREAK = ((-2.0, 11.4, (.99, .16), .75), (5.6, 10.0, (.93, -.36), .8))      # where it broke: along, up, which way the break faces, how rough
FALL = dict(at=(12.5, -66.0), up=1.5, roll=42.0, yaw=70.0, tip=-16.0)      # the top now: where, its middle over the sand, turned on end by roll, faced by yaw
C = .35

def arch(s, w, h):                                # the whole arch in its own frame: + inside the rock
    L = LINE; best = np.full(s.shape, -99.0); k_ = np.linspace(0, len(L) - 1, 60); P = np.c_[[np.interp(k_, np.arange(len(L)), L[:, j]) for j in range(3)]].T; P[:, :2] = gf(P[:, :2], (2, 0), mode="nearest")
    for a, b in zip(P, P[1:]): v = b[:2] - a[:2]; k = np.clip(((s - a[0]) * v[0] + (h - a[1]) * v[1]) / (v @ v), 0, 1); r = a[2] + (b[2] - a[2]) * k; best = np.maximum(best, r * (1 - (((np.hypot(s - a[0] - k * v[0], h - a[1] - k * v[1]) / r) ** 2.4 + (np.abs(w) / (r * 1.25)) ** 2.4) ** (1 / 2.4))))
    f = lambda q, i: mc(N[i], [(np.asarray(q[j]) / .7) % 63 for j in range(3)], order=1, mode="wrap"); n1, n2 = f((s, w, h), 0), f((s * 1.9, w * 1.9, h * 1.9), 1)
    g = h + .16 * s + .10 * w + .7 * n1; e = np.array([-9, -5.6, -4.9, -2.6, -.3, .3, .9, 3.2, 4.0, 5.9, 6.3, 6.7, 8.7, 9.3, 9.6, 10.7, 11.0, 11.3, 12.3, 12.6, 15]); i = np.clip(np.searchsorted(e, g) - 1, 0, len(e) - 2); q = (g - e[i]) / (e[i + 1] - e[i]); out = np.array([.1, .42, -.15, .5, -.2, .25, -.25, .48, -.1, .3, -.3, .1, .5, -.28, .38, -.3, .2, -.3, .42, -.3, .2])[i]; soft = np.clip(np.minimum(q, 1 - q) * (e[i + 1] - e[i]) / .24, 0, 1)      # beds, thick and thin; each stands out its own amount, with worn edges
    return best + out * soft - .12 * (1 - soft) + .45 * n1 + .16 * n2
def cuts(s, w, h):                                # + on the far side of each break; a break runs in steps along the beds
    o = []
    for a, b, (u, v), rough in BREAK: l = np.hypot(u, v); n = mc(N[1], [(np.asarray(q) / 1.1) % 63 for q in (s, w, h)], order=1, mode="wrap"); o.append(((s - a) * u + (h - b) * v) / l + rough * (n * 1.3 + .5 * mc(N[1], [(np.asarray(q) / .45) % 63 for q in (s, w, h)], order=1, mode="wrap")))
    return o
_n = np.random.default_rng(12); N = [gf(_n.standard_normal((63, 63, 63)), k, mode="wrap") for k in (4.5, 2.6)]; N = [n / n.std() for n in N]

def pieces(X, Y, Z, sand):                        # -> [A's leg, B's leg, the fallen top], each a field + inside the rock
    a, b = np.array(A), np.array(B); m = (a + b) / 2; u = (b - a) / np.hypot(*(b - a)); base = min(sand(*a), sand(*b)) if callable(sand) else sand; s, w, h = (X - m[0]) * u[0] + (Y - m[1]) * u[1], (X - m[0]) * u[1] - (Y - m[1]) * u[0], Z - base
    R = arch(s, w, h); c1, c2 = cuts(s, w, h); left, right = np.minimum(R, -c1), np.minimum(R, c2)
    f = FALL; p = np.array(f["at"]); mid = np.array([2.2, 0, 10.8]); y, r, t = np.radians([f["yaw"], f["roll"], f["tip"]]); D = [X - p[0], Y - p[1], Z - sand(*p) - f["up"]]
    q = [D[0] * np.cos(y) + D[1] * np.sin(y), D[0] * np.sin(y) - D[1] * np.cos(y), D[2]]; q = [q[0], q[1] * np.cos(t) + q[2] * np.sin(t), -q[1] * np.sin(t) + q[2] * np.cos(t)]; q = [q[0] * np.cos(r) + q[2] * np.sin(r), q[1], -q[0] * np.sin(r) + q[2] * np.cos(r)]; q = [q[j] + mid[j] for j in range(3)]
    R = arch(*q); c1, c2 = cuts(*q); return [left, right, np.minimum(np.minimum(R, c1), -c2)]

def grid(): return np.arange(-24, 28, C), np.arange(-82, -44, C), np.arange(-19, 0, C)
def field(sand): x, y, z = grid(); X, Y, Z = np.meshgrid(x, y, z, indexing="ij"); return x, y, z, [gf(q.astype("f4"), .8) for q in pieces(X, Y, Z, sand)]

def main():
    import terrain_kit as K, garden_rooms_level as L, time
    from PIL import Image
    t0 = time.time(); q = np.load("/tmp/ao_garden_gentle.npz"); yy = q["y"]; import garden_gentle_level as E; G = E.ground(*np.meshgrid(L.X, yy, indexing="ij"), q["Z0"], q["K"]); hs = lambda a, b: mc(G, [(np.asarray(a) - L.X[0]) / L.C, (np.asarray(b) - yy[0]) / L.C], order=1, mode="nearest"); x, y, z, F = field(lambda a, b: float(hs([a], [b])[0]))
    s = K.Place.__new__(K.Place); s.x, s.y, s.z, s.s, s.hs = x, y, z, np.maximum.reduce(F), hs; s.a, s.u, s.r = np.zeros(2), np.array([1., 0]), np.array([0, 1.]); s.q = {"sun": [.42, .40, .82]}; s.ijk = lambda W: [(W[..., 0] - x[0]) / C, (W[..., 1] - y[0]) / C, (W[..., 2] - z[0]) / C]
    for k, f in zip("ABK", F): i = np.argwhere(f > 0); print(k, "from", [round(float(g[j]), 1) for g, j in zip((x, y, z), i.min(0))], "to", [round(float(g[j]), 1) for g, j in zip((x, y, z), i.max(0))])
    V = [((-33, -53, 2.0), (0, -62, 3.5)), ((-20, -58, 2.0), (6, -61.5, 4)), ((-8, -60.8, 1.8), (20, -61.5, 2)), ((6, -60, 2.0), (18, -64, 3)), ((13, -44, 2.6), (4, -64, 4)), ((27, -71, 3.5), (6, -60, 4))]; W, H = 640, 360; c = Image.new("RGB", (W * 2, H * 3))
    for i, (e, t) in enumerate(V): c.paste(Image.fromarray(s.look((e[0], e[1], float(hs([e[0]], [e[1]])[0]) + e[2]), (t[0], t[1], float(hs([t[0]], [t[1]])[0]) + t[2]), (W, H), 74)), (W * (i % 2), H * (i // 2)))
    o = sys.argv[1] if len(sys.argv) > 1 else "/tmp/kit/gate.png"; c.save(o); print("%.0f s: %s" % (time.time() - t0, o))
if __name__ == "__main__": main()
