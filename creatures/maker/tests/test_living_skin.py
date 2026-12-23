"""the living skin (creature_maker/coat/skin.py): no patch of a coat is one flat colour, and none of what makes it alive is noise."""
import numpy as np
from creature_maker import ao_style
from creature_maker.coat import skin

K = ao_style.PROFILES['nemo']['skin']


def flank(rgb, n=120):
    """a flat patch of one colour on a barrel one body length long -> (points, section height, colours, grid shape)"""
    x, t = np.meshgrid(np.linspace(0.2, 0.9, 3 * n), np.linspace(-1.4, 1.4, n)); P = np.stack([x.ravel(), 0.15 * np.sin(t).ravel(), 0.08 * np.cos(t).ravel()], -1)
    return P, np.sin(t).ravel(), np.tile(np.asarray(rgb, float), (len(P), 1)), x.shape


def alive(rgb, K=K):
    """(back-to-belly step in L*, spread of hue in degrees, steepest step between neighbours in dE) of a flat patch after the skin step"""
    P, hs, col, shp = flank(rgb); L = skin.to_lab(skin.living(col, P, hs, K)); G = L.reshape(shp + (3,))
    h = np.degrees(np.unwrap(np.arctan2(L[:, 2], L[:, 1]))); step = max(np.linalg.norm(np.diff(G, axis=a), axis=-1).max() for a in (0, 1))
    return L[hs < -0.6, 0].mean() - L[hs > 0.6, 0].mean(), np.percentile(h, 95) - np.percentile(h, 5), step


GOLD, BLUE = (0.72, 0.38, 0.03), (0.03, 0.22, 0.6)


def test_one_pigment_is_deeper_on_the_back_and_drifts_in_hue():
    for c in (GOLD, BLUE):
        dl, dh, step = alive(c); assert dl > 5 and dh > 5 and step < 1.5, (c, dl, dh, step)      # (smooth: under what the eye tells apart from texel to texel)
    flat = dict(K, back=0.0, drift=0.0, chroma=0.0, hue=0.0)      # planted: the coat as it was, one paint per patch
    dl, dh, _ = alive(GOLD, flat); assert abs(dl) < 0.5 and dh < 0.5


def test_black_stays_black_and_white_stays_clean():
    for c, L_, tol in (((0.003, 0.003, 0.004), 2.7, 1.5), ((0.9, 0.88, 0.84), 95.0, 3.5)):
        P, hs, col, _ = flank(c); L = skin.to_lab(skin.living(col, P, hs, K)); assert np.abs(L[:, 0] - L_).max() < tol + 1 and np.hypot(L[:, 1], L[:, 2]).max() < 8


def test_a_stripe_is_purest_along_its_middle_and_the_skin_beside_it_deeper():
    P, hs, col, _ = flank(GOLD); d = np.abs(P[:, 1]); cover = np.clip((0.02 - d) / 0.002 + 0.5, 0, 1); g = col.copy(); col = col * (1 - cover[:, None]) + np.array((0.25, 0.6, 0.95)) * cover[:, None]
    k = dict(K, back=0.0, drift=0.0, chroma=0.0, hue=0.0)
    def read(k): L = skin.to_lab(skin.living(col, P, hs, k, cover, g))[:, 0]; return L[d < 0.004].mean() - L[(d > 0.015) & (d < 0.018)].mean(), L[d > 0.06].mean() - L[(d > 0.022) & (d < 0.026)].mean()
    a, b = read(k); assert a > 2 and b > 1.5, (a, b)
    a, b = read(dict(k, core=0.0, halo=0.0)); assert abs(a) < 0.5 and abs(b) < 0.5      # planted: a strip of tape


def test_a_blurred_border_is_drawn_in():
    c = np.linspace(0, 1, 101); q = skin.crisp(c, 0.5); w = lambda v: ((v > 0.1) & (v < 0.9)).sum()
    assert w(q) < 0.55 * w(c) and q[50] == 0.5 and q[0] == 0 and q[-1] == 1
