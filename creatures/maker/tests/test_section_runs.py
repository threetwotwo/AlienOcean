"""Cross-sections read close together are one body, read as a curve through them; far apart, single readings with a smooth step between (form.py SECT_RUN)."""
import numpy as np
from creature_maker.form import Form, SECT_RUN


def loft(xs):
    """a square tube that grows round toward its end: rows |s|^n + w^n = 1, n falling evenly from 6 to 2"""
    s = np.cos(np.linspace(np.pi, 0, 61)); F = Form.__new__(Form)
    F.SECT = F._sections([dict(x=float(x), w=np.c_[s, (1 - np.abs(s) ** (6 - 5 * x)) ** (1 / (6 - 5 * x))].tolist()) for x in xs]); return F


def pace(w):
    """how evenly the half-width changes along the body, against its own steady course: 1 = steady, 0 = it stands still somewhere"""
    d = np.diff(w); t = np.arange(len(d)); return float((d / np.polyval(np.polyfit(t, d, 3), t)).min())


def test_a_run_of_sections_has_no_terraces():
    """planted: the same run by the smooth step alone stands still at each station (ribs round a boxfish, 28 Dec)."""
    F = loft(np.arange(0.2, 0.6, 0.02)); x = np.linspace(0.3, 0.5, 801); at = lambda j: F.SECT['w'][j, 461]; k, k1, t = F._station(x)
    assert pace(F._across(at, x)) > 0.9 and pace((1 - t) * at(k) + t * at(k1)) < 0.05


def test_sections_far_apart_keep_their_smooth_step():
    """every record of the game's fish: nothing about it changes, to the last digit."""
    xs = np.arange(0.2, 0.7, SECT_RUN * 3); F = loft(xs); x = np.linspace(0.1, 0.8, 500); k, k1, t = F._station(x); at = lambda j: F.SECT['w'][j, 300]
    assert np.array_equal(F._across(at, x), (1 - t) * at(k) + t * at(k1))


def test_a_face_that_stands_up_square_is_not_overshot():
    """from one station to the next the width leaps to four times itself, stations unevenly apart (a cowfish's face behind its lips, 28 Dec): the curve stays between its stations and goes only one way.
    Planted: by the slopes of its neighbours alone it dips below the thinnest one, a section with no width, whose skin shot out to infinity."""
    xs = np.r_[np.arange(.200, .210, .002), np.arange(.210, .262, .004)]; w = np.where(xs < .228, .1, .4); F = loft(xs); at = lambda j: w[j]; x = np.linspace(.202, .256, 2000); y = F._across(at, x)
    assert y.min() > .1 - 1e-9 and y.max() < .4 + 1e-9 and np.diff(y).min() > -1e-9
    k, k1, t = F._station(x); m = np.gradient(w, xs); h = xs[k1] - xs[k]; q = np.clip((x - xs[k]) / h, 0, 1); free = (1 - t) * at(k) + t * at(k1) + h * q * (1 - q) * ((1 - q) * m[k] - q * m[k1]); assert free.min() < .1 - .005
