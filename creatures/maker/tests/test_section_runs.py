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


def test_a_notch_does_not_throw_the_section_out():
    """a round snout with a thin upright wall over it (a cowfish's face, 28 Dec), sinking a little from one section to the next: where the wall leaves the snout the rows lie close together as seen from the
    middle. Each section of the run (its first and last
    are single readings) stays within its own rows and changes evenly along the body. Planted: the stiff curve through the same rows swings out past them, elsewhere in each section, a ridge for every one."""
    from scipy.interpolate import CubicSpline
    s = np.cos(np.linspace(np.pi, 0, 81)); xs = np.arange(.200, .216, .001); wall = .2 * np.sqrt(1 - s ** 20)
    rows = [np.maximum(np.sqrt(np.maximum(1 - ((s + 1 - h) / h) ** 2, 0)), wall) for h in np.linspace(.85, .70, len(xs))]; F = Form.__new__(Form); T = F._sections([dict(x=float(x), w=np.c_[s, w].tolist()) for x, w in zip(xs, rows)])
    uneven = lambda R: np.abs(R[1:-1] - .5 * (R[2:] + R[:-2])).max(); rad = [np.hypot(s, w / w.max())[1:-1] for w in rows]
    assert all(r.max() < max(1, q.max()) + 2e-3 and r.min() > min(1, q.min()) - 2e-3 for r, q in list(zip(T['rho'], rad))[1:-1]) and abs(T['drho'][:, [0, -1]]).max() < 1e-6
    stiff = []
    for w, q in zip(rows, rad):
        a = np.arctan2(w / w.max(), s)[1:-1]; o = np.argsort(a); a, q = a[o], q[o]; k = np.r_[True, np.diff(a) > 1e-6]; stiff.append(CubicSpline(np.r_[0, a[k], np.pi], np.r_[1, q[k], 1], bc_type=((1, 0.0), (1, 0.0)))(T['phi']))
    print(uneven(T['rho'][1:-1]), uneven(np.array(stiff)[1:-1])); assert uneven(np.array(stiff)[1:-1]) > 3 * uneven(T['rho'][1:-1])


def test_the_width_under_a_run_of_sections_is_theirs():
    """each section of a run is laid as its share of the width there, which is no trace to be evened: evened like one it slid under them, and a crest stood up round the foot of a cowfish's mouth (1 Jan 2027).
    A fish with single sections, or none, keeps its evened width."""
    import json, os
    from creature_maker.form import HW_FAIR_TOL, HW_FAIR_LEN, pch_fair
    from creature_maker.record import adapt
    at = lambda n: adapt(os.path.join(os.path.dirname(__file__), '..', 'records', n + '.json')); r = at('lactoria_cornuta'); hw = np.array(r['outline']['hw'], float); F = Form(r); x = hw[3:-3, 0]; x = x[(x > .03) & (x < .6)]; w = np.interp(x, *hw.T)
    assert np.abs(F.HW(x) - w).max() < 1e-9 and np.abs(pch_fair(hw, HW_FAIR_TOL, HW_FAIR_LEN)(x) - w).max() > 3e-4      # planted: evened
    r = at('lutjanus_kasmira'); hw = np.array(r['outline']['hw'], float); x = np.linspace(.3, .8, 400); assert np.array_equal(Form(r).HW(x), np.maximum(pch_fair(hw, HW_FAIR_TOL, HW_FAIR_LEN)(x), 0))
