"""Every fish its own marks (engine fish/creature_school.gdshader, who_*): a mark is made wider or thinner by drawing the map along, outline and all. A copy of
that step in numpy on a small coat, with the shader's own number; the shader itself is seen in the game (tools/fish_close.gd)."""
import os, re
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates

SHADER = os.path.join(os.path.dirname(__file__), '../../../engine/godot/fish/creature_school.gdshader')
GROUND, MARK, LINE = np.array([0.895, 0.187, 0.013]), np.array([0.80, 0.80, 0.78]), np.array([0.013, 0.008, 0.005])      # the clownfish's orange, white and black (linear)


def coat(half, line=6, n=240):
    """a band 2 x half wide with a dark line on each side."""
    x = np.abs(np.mgrid[0:n, 0:n][1] - n / 2 + 0.5); c = np.where((x < half)[..., None], MARK, np.where((x < half + line)[..., None], LINE, GROUND))
    return np.stack([gaussian_filter(c[..., k], 0.7) for k in range(3)], -1)


def slope(c, half):
    way = MARK - GROUND; lod = np.log2(2 * half); h = 0.5 * 2 ** lod; k = sum(gaussian_filter(c[..., i] - GROUND[i], 0.45 * 2 ** lod) * way[i] for i in range(3)) / (way @ way)
    yy, xx = np.mgrid[0:len(c), 0:len(c)].astype(float); at = lambda dx, dy: map_coordinates(k, [yy + dy, xx + dx], order=1, mode='nearest'); a, b, e, f = at(h, h), at(-h, -h), at(h, -h), at(-h, h)
    return xx, yy, 0.5 * (a + e - b - f), 0.5 * (a + f - b - e), k


def drawn(c, half, w, draw):
    xx, yy, gx, gy, _ = slope(c, half); X, Y = xx + gx * w * draw * half, yy + gy * w * draw * half
    return np.stack([map_coordinates(c[..., i], [Y, X], order=1, mode='nearest') for i in range(3)], -1), np.diff(X, axis=1).min()


def strange(c, own):
    """how far the coat's strangest colour lies from every colour the species has, or has between two neighbouring points."""
    r = own[len(own) // 2]; t = np.linspace(0, 1, 9)[:, None, None]; pal = (r[:-1] * (1 - t) + r[1:] * t).reshape(-1, 3)
    q = np.unique(c.reshape(-1, 3).round(3), axis=0); return max(float(np.linalg.norm(pal - v, axis=1).min()) for v in q)


def white(c): return float((c.min(-1) > 0.4)[len(c) // 2].sum())


def test_a_mark_grows_and_shrinks_with_its_outline():
    draw = float(re.search(r'const float WHO_DRAW = ([\d.]+)', open(SHADER).read()).group(1))
    for half in (15, 32):
        c = coat(half); wide, s1 = drawn(c, half, 0.22, draw); thin, s2 = drawn(c, half, -0.30, draw)
        assert white(wide) > white(c) + 0.15 * half and white(thin) < white(c) - 0.15 * half, (white(thin), white(c), white(wide))
        assert strange(wide, c) < 0.06 and strange(thin, c) < 0.06 and min(s1, s2) > 0.45      # only the species' own colours, and the map is nowhere drawn together by more than half
        assert all((v.max(-1) < 0.25)[120, side].sum() >= 3 for v in (wide, thin) for side in (slice(0, 120), slice(120, 240)))      # the dark line is there on both sides, at least half as wide
    # planted: the step before it, which recoloured the strip between the old edge and the new one (a teal line inside the clownfish's black one)
    half = 32; c = coat(half); k = slope(c, half)[4]; ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1)); way = MARK - GROUND
    own = np.clip((c - GROUND) @ way / (way @ way), 0, 1.2); to = np.maximum(own, ss(0.4, 0.6, k + 0.22) * (1 - ss(0.55, 0.75, k))); assert strange(c + way * (to - own)[..., None], c) > 0.2
    assert drawn(coat(8, 2), 8, 0.22, 3 * draw)[1] < 0.2 or drawn(coat(8, 2), 8, -0.30, 3 * draw)[1] < 0.2      # planted: drawn three times as far
