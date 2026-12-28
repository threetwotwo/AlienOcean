"""The line where a cave's sand meets nearly level stone, drawn as one smooth curve (28 Dec 2026).

Sand and a slab that lie almost level cross wherever the stone's small bumps say so: a line torn like paper, with chips and slits (the First Cave's key frame). Real sand fills the small hollows and
lies in a calm line. So near such stone the sand's own height is bent, by a hand's breadth at most, until the crossing follows the stone's form without its bumps. Where stone rises steeply nothing moves.
The sheet keeps its 6 cm cells and gets 2 cm ones along the line only.

Run: python3 tools/blockout/sand_shore.py <folder with cavesand.raw and the stones' cave[nr]_*.raw> <out folder>      then tools/blockout/coral_trees_bake.gd -- <out folder> <bake folder> canyons no_life
The raw files are first_cave_light.py's; stones already in the game: tools/blockout/mesh_to_raw.gd."""
import glob, os, sys
import numpy as np
from scipy.ndimage import gaussian_filter, grey_dilation, label, map_coordinates, maximum_filter, median_filter
from scipy.spatial import Delaunay

FINE = 3      # cells of the line in one cell of the sheet
WIDE = .12      # m: bumps of the stone narrower than about this no longer show in the line
FLAT = (.08, .16)      # m: how far above or below the line the sand is still bent
STEEP = (.9, 1.8)      # rise of the stone out of the sand from which it is left alone
MOST = .20      # m the sand may rise
LEAST = .02      # ... and sink: the level's own coarse ground lies only 5 cm under the sheet
REST = .38      # the steepest the raised sand lies (tangent; loose sand slides from about .65). Steeper, and the ground's own program takes it for bare rock and paints it dark: a black seam (28 Dec)
BANK = .06      # m the sand lies up on the stone, so that the line comes from more sand, hardly ever from less
CHIP = .05      # m2: a stone or a hole smaller than this goes

ease = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

def read(f):      # x, y, height of each point, and its triangles
    b = open(f, "rb").read(); n, m = np.frombuffer(b, "<i4", 2); v = np.frombuffer(b, "<f4", n * 3, 8).reshape(-1, 3).astype(float); return np.c_[v[:, 0], -v[:, 2], v[:, 1]], np.frombuffer(b, "<i4", m, 8 + n * 40).reshape(-1, 3)

def write(f, v, n, t):
    g = lambda q: np.c_[q[:, 0], q[:, 2], -q[:, 1]].astype("<f4"); p = v[t]; up = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])[:, 2] > 0; t = np.where(up[:, None], t[:, ::-1], t)      # (Godot's front side runs with the clock)
    with open(f, "wb") as o: o.write(np.array([len(v), t.size], "<i4").tobytes()); o.write(g(v).tobytes()); o.write(g(n).tobytes()); o.write(np.ones((len(v), 4), "<f4").tobytes()); o.write(t.astype("<i4").tobytes())

def grid(v):
    xs, ys = np.unique(v[:, 0].round(3)), np.unique(v[:, 1].round(3)); c = (xs[-1] - xs[0]) / (len(xs) - 1); Z = np.full((len(xs), len(ys)), np.nan); Z[np.round((v[:, 0] - xs[0]) / c).astype(int), np.round((v[:, 1] - ys[0]) / c).astype(int)] = v[:, 2]
    assert not np.isnan(Z).any(), "the sheet is no longer a plain grid: start from first_cave_light.py's"; return Z, xs[0], ys[0], c

def stone(files, x0, y0, c, H):      # the stones' upper skin over the sheet, as far as 35 cm above the sand
    top = np.full(H.shape, -99.); dice = np.random.default_rng(1); hi = np.array([x0, y0]) + np.array(H.shape) * c
    for f in files:
        v, t = read(f); Q = v[t]; m = Q.mean(1); Q = Q[(m[:, :2] > [x0 - .5, y0 - .5]).all(1) & (m[:, :2] < hi + .5).all(1) & (m[:, 2] < H.max() + .5)]
        if not len(Q): continue
        k = np.ceil(np.linalg.norm(np.cross(Q[:, 1] - Q[:, 0], Q[:, 2] - Q[:, 0]), axis=1) / 2 / c ** 2 * 5).astype(int); i = np.repeat(np.arange(len(Q)), k); a, b = dice.random((2, len(i))); w = a + b > 1; a[w], b[w] = 1 - a[w], 1 - b[w]
        p = Q[i, 0] + (Q[i, 1] - Q[i, 0]) * a[:, None] + (Q[i, 2] - Q[i, 0]) * b[:, None]; g = np.round((p[:, :2] - [x0, y0]) / c).astype(int); ok = ((g >= 0) & (g < H.shape)).all(1); g, p = g[ok], p[ok]; ok = p[:, 2] - H[tuple(g.T)] < .35; np.maximum.at(top, tuple(g[ok].T), p[ok, 2])
    return median_filter(top, 3)

def chips(Z, top, c):      # small chips of stone go under, small holes in the sand's cover go away
    for through in (True, False):
        E = top - Z; L, _ = label((E > 0) == through); size = np.bincount(L.ravel()) * c * c; E = np.clip(np.where((L > 0) & (size[L] < CHIP), E + (.02 if through else -.02), 0), -LEAST, .12); Z = Z + gaussian_filter(maximum_filter(E, 3) if through else -maximum_filter(-E, 3), 1.2) * 1.2
    return Z

def bend(H, top, c):
    D = top - H; S = gaussian_filter(np.clip(D, -.2, .2), WIDE / c); w = gaussian_filter((1 - ease(*FLAT, abs(S - BANK))) * (1 - ease(*STEEP, np.hypot(*np.gradient(S, c)))), .03 / c)
    Z = H + gaussian_filter(np.where(D > -.45, np.clip(np.clip(D, -.45, .45) - S + BANK, -LEAST, MOST), 0) * w, .02 / c)
    Z = chips(np.maximum(Z, H - LEAST), top, c); k = int(.3 / c); a, b = np.mgrid[-k:k + 1, -k:k + 1]; cone = -np.hypot(a, b) * c * REST
    wild = np.hypot(*np.gradient(gaussian_filter(H, .1 / c), c)) > .3      # the hill outside the cave's walls: its foot is not to run in over the floor
    for _ in range(3): Z = np.maximum(Z, grey_dilation(np.where((Z - H > .004) & ~wild, Z, -99.), structure=cone))      # what was raised runs out in a toe as flat as sand lies
    return np.maximum(chips(gaussian_filter(Z, .02 / c), top, c), H - LEAST)

def line(H, top, c): e = (top - H) > 0; return ((e[1:] != e[:-1]).sum() + (e[:, 1:] != e[:, :-1]).sum()) * c

def main(src, out):
    Z, x0, y0, c = grid(read(os.path.join(src, "cavesand.raw"))[0]); f = c / FINE; n = [(k - 1) * FINE + 1 for k in Z.shape]; I, J = np.meshgrid(np.arange(n[0]), np.arange(n[1]), indexing="ij"); H = map_coordinates(Z, [I / FINE, J / FINE], order=1, mode="nearest")
    top = stone(sorted(glob.glob(os.path.join(src, "cave[nr]_*.raw"))), x0, y0, f, H); N = bend(H, top, f); edge = np.minimum.reduce([I, J, n[0] - 1 - I, n[1] - 1 - J]) * f; N = H + (N - H) * ease(.1, .5, edge)
    print("line of sand and stone: %.1f m before, %.1f m after; sand moved by %.2f to %.2f m, over 1 cm on %.1f m2" % (line(H, top, f), line(N, top, f), (N - H).min(), (N - H).max(), (abs(N - H) > .01).sum() * f * f))
    near = maximum_filter((abs(top - N) < .05).astype(np.uint8), 5) > 0; keep = near | ((I % FINE == 0) & (J % FINE == 0)); a, b = np.gradient(gaussian_filter(N, 1), f); q = np.dstack([-a, -b, np.ones_like(N)]); q /= np.linalg.norm(q, axis=2, keepdims=True)
    P = np.c_[I[keep], J[keep]].astype(float); t = Delaunay(P).simplices; w = P[t]; t = t[abs((w[:, 1, 0] - w[:, 0, 0]) * (w[:, 2, 1] - w[:, 0, 1]) - (w[:, 1, 1] - w[:, 0, 1]) * (w[:, 2, 0] - w[:, 0, 0])) > .01]; os.makedirs(out, exist_ok=True)
    write(os.path.join(out, "cavesand.raw"), np.c_[P * f + [x0, y0], N[keep]], q[keep], t); print("sheet: %d triangles (%d before)" % (len(t), (Z.shape[0] - 1) * (Z.shape[1] - 1) * 2))
    k = FINE * 3; s = N[::k, ::k]; i, j = [m.ravel() for m in np.meshgrid(np.arange(s.shape[0] - 1), np.arange(s.shape[1] - 1), indexing="ij")]; p = i * s.shape[1] + j; r = s.shape[1]; write(os.path.join(out, "cavesand_col.raw"), np.c_[(I[::k, ::k] * f + x0).ravel(), (J[::k, ::k] * f + y0).ravel(), s.ravel()], q[::k, ::k].reshape(-1, 3), np.r_[np.c_[p, p + r, p + 1], np.c_[p + r, p + r + 1, p + 1]])

if __name__ == "__main__": main(*sys.argv[1:3])
