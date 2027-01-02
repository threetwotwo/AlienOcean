"""What the calm garden's light and film make of a paint on a fish, and the way back: the paint that is SEEN as a wanted colour.

A species record reads its colours off living fish in daylight. The garden's sun is warm and its film lifts and pales: a white belly (Lab [95, 9, 16]) arrives [96, -5, 25], a grey snout
[57, -11, -15] arrives [68, -17, -2], a sky blue stripe [76, -12, -40] arrives [83, -27, -20]. So a record with paint.as_seen true holds the colours the PICTURE is to show, and the style lays the
paint that arrives as them (ao_style.own_colours).
MEASURED 26 Dec 2026: 23 paints laid in small fields over a bluestripe snapper in the close studio (engine tools/fish_close.gd, the level's own light, water and film; film share 1.00), read back
by paint and by part of the body. film(paint x E + S + G x paint's mean) meets them within 1 to 3 Lab steps."""
import functools
import numpy as np
from .ao_style import lab, lab_rgb

# the level's film (engine look nemo): contrast, colour, white, share of the hue it keeps; black point as in the film's shader
CON, WHITE, HUE = 1.3, (1.12, 1.0, 1.0609), 0.35
#      E (light on the paint, R G B)   S (added)                  G (light that comes back whitened by the skin)
SIDE = (1.821, 1.732, 1.094), (-0.009, -0.018, -0.009), (0.018, 0.032, 0.086)      # the flank, lit by the water and the sand: what one looks at
SUN = (3.034, 2.479, 1.672), (-0.028, -0.026, -0.020), (0.068, 0.074, 0.109)      # the shoulder, in the full sun
SUN_SHARE = 0.35      # DEFAULT: the sunlit part's say in the paint chosen
TOP_L = 88.0      # DEFAULT (L*): no paint is paler: it would burn out in the sun
_srgb = lambda v: np.where(v <= .0031308, v * 12.92, 1.055 * np.maximum(v, 1e-9) ** (1 / 2.4) - .055)


def film(x):
    """scene light (n, 3) -> the screen's linear colour"""
    x = np.maximum(np.atleast_2d(np.asarray(x, float)), 0) * WHITE + (.0035, .0042, .0077); lo = np.maximum(x @ (.25, .6, .15), 1e-6)[:, None]
    y = HUE * x * (1 + lo / 25) / (1 + lo) + (1 - HUE) * x * (1 + x / 25) / (1 + x); y = .18 * (np.maximum(y, 1e-6) / .18) ** CON
    over = np.maximum(np.sort(y, 1)[:, 1] - 1, 0)[:, None]; y = np.minimum(y, .9 + .1 * (1 - np.exp(-np.maximum(y - .9, 0) / .1)))
    return np.clip(y + (y.max(1, keepdims=True) - y) * over / (1 + over), 0, 1)


def seen(L, zone=SIDE):
    """the Lab a paint of this Lab is seen as"""
    a = np.clip(lab_rgb(np.asarray(L, float)), 0, 1); E, S, G = (np.asarray(v) for v in zone); return lab(film(a * E + S + G * a.mean())[0])


@functools.lru_cache(maxsize=4096)
def _paint(L):
    from scipy.optimize import least_squares
    w = np.array(L); k = np.array([.6, 1, 1]); f = lambda p: np.concatenate([(seen(p) - w) * k, SUN_SHARE * (seen(p, SUN) - w) * k])
    # (two starts: at a strong yellow the way back has a false bottom, 5 L* too pale)
    return tuple(min((least_squares(f, np.clip(w * (d, 1, 1), (5, -60, -80), (TOP_L - 1, 60, 80)), bounds=((2, -80, -100), (TOP_L, 80, 100))) for d in (1.0, 0.8)), key=lambda r: r.cost).x)


def paint(L):
    """the paint (Lab) that is seen as L in the garden, in the best middle way between the flank's light and the sun's"""
    return np.array(_paint(tuple(round(float(v), 2) for v in L)))


GREY = -1.0, -5.0      # DEFAULT (a*, b*): bare skin with no colour of its own, as the picture shows it: the grey of a living sergeant major's lips, a shade cool in the water


@functools.lru_cache(maxsize=1)
def _greys(): return np.array([paint((L, *GREY)) for L in range(15, 100, 5)]).T


def grey(L):
    """the a*, b* of the paints of lightness L (n,) that are seen as plain grey (GREY). -> (n, 2)"""
    q = _greys(); return np.stack([np.interp(L, q[0], q[1]), np.interp(L, q[0], q[2])], -1)


def through(c):
    """a wanted colour (linear RGB) -> the paint for it (linear RGB list)"""
    return np.clip(lab_rgb(paint(lab(np.asarray(c, float)))), 0, 1).round(5).tolist()
