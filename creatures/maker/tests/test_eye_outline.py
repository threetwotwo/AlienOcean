"""No eye is a circle: the outlines of the opening and the pupil (creature_maker/eye_look/outline.py)."""
import numpy as np
import pytest
from creature_maker.eye_look import maps as M, outline as O
from creature_maker.cage.eye import frame

TH = np.linspace(-np.pi, np.pi, 1440, endpoint=False)


def span(f):      # length and height of an outline, and its area
    r = O.share(TH, f); return np.ptp(r * np.cos(TH)), np.ptp(r * np.sin(TH)), 0.5 * (r ** 2).mean() * 2 * np.pi


def test_a_form_is_as_long_as_it_says_and_keeps_its_circles_area():
    for long in (0.2, 0.92, 1.0, 1.45):
        a, b, area = span((long, 0, 0, 2)); assert abs(a / b - long) < 0.01 and abs(area / np.pi - 1) < 0.002
    a, b, _ = span((3.0, 0, 0, 4.0)); assert abs(a / b - 3) < 0.03 and O.share(np.arctan(1 / 3), (3.0, 0, 0, 4.0)) > 1.15 * O.share(np.arctan(1 / 3), (3.0, 0, 0, 2.0))      # a bar fills its corners


def test_an_egg_is_narrow_toward_the_snout_and_a_turn_lifts_its_front():
    f = (1.45, 0, 0.4, 2); at = lambda x: O.share(np.radians([x, -x]), f)
    front, back = at(40).mean(), at(140).mean(); assert front < 0.93 * back and O.share(0.0, f) == pytest.approx(O.share(np.pi, f)) and (np.diff(O.share(np.linspace(0, 1.3, 90), f)) < 0).all()
    assert O.share(np.radians(20), (1.45, 20, 0, 2)) == pytest.approx(np.sqrt(1.45)) and O.share(np.radians(-20), (1.45, 20, 0, 2)) < 1.12


def test_a_record_says_its_words_and_the_rest_stays_round():
    assert O.form(None, O.PUPIL) == O.PUPIL and O.form(dict(long=1.45), O.PUPIL)[1:] == O.PUPIL[1:] and O.form([1, 0, 0, 2], O.PUPIL)[0] == 1
    for bad in (dict(wide=2), dict(long=9), dict(egg=0.9)):
        with pytest.raises(ValueError): O.form(bad, O.PUPIL)


def test_the_opening_moves_skin_and_ball_together_and_nothing_further_off():
    n = np.array([-0.2, 0.2, 0.96]); n /= np.linalg.norm(n); e1, e2, _ = frame(n); c = np.array([0.1, 0.02, 0.05]); r = 0.03; f = O.form(dict(long=1.2, turn=0), O.OPENING); ring = lambda k, h=0.0: c + r * (k * (np.cos(TH)[:, None] * e1 + np.sin(TH)[:, None] * e2) + h * n)
    eye = [dict(c=c, n=n, r=r)]; rim = O.opened(ring(1.0), eye, f) - c; a, b = np.ptp(rim @ e1), np.ptp(rim @ e2); assert abs(a / b - 1.2) < 0.01
    for k in (2.0, 3.0): assert np.abs(O.opened(ring(k), eye, f) - ring(k)).max() < 1e-12
    assert np.abs(O.opened(ring(1.0, -1.3), eye, f) - ring(1.0, -1.3)).max() < 1e-12      # the head's other side, the mouth's roof
    near, far = (O.opened(ring(1.0 + d), eye, f) for d in (-1e-3, 1e-3)); assert np.linalg.norm(near - far, axis=1).max() < 3e-3 * r      # no tear between ball and skin
    out = [np.linalg.norm(O.opened(ring(k), eye, f) - c, axis=1) for k in np.linspace(0.05, 2.2, 60)]; assert all((y > x).all() for x, y in zip(out, out[1:]))      # and no fold
    assert np.abs(O.opened(ring(0.4), eye, f) - ring(0.4)).max() < 0.02 * r      # the pupil keeps the outline its own words give it


def test_the_maps_draw_the_pupil_the_record_asks_for_and_a_finished_pack_gets_the_same():
    x, y, s, th = M.grid(256); hole = np.where(s < 0.5, 0.0, np.where(s < O.IRIS_EDGE, 0.5 + 0.4 * s, 0.2)); f = O.form(dict(long=1.45, egg=0.4), O.PUPIL)
    new = O.redraw(hole, 0.5, None, f); want = s < 0.5 * O.share(th, f); assert ((new < 0.3) & (s < 0.9) != want).mean() < 0.01 and ((s < 0.5) != want).mean() > 0.04      # (a circle would be caught)
    back = O.redraw(new, 0.5, None, f, undo=True); assert np.abs(back - hole)[(np.abs(s - 0.5) > 0.03) & (s < 0.9)].max() < 0.02


def test_an_iris_is_clouded_but_keeps_its_bright_rim_its_pupil_and_what_lies_outside():
    x, y, s, th = M.grid(256); f = (1.3, -5, 0.2, 2.0); col = np.full((256, 256, 3), 0.4); out = O.clouded(col, 0.5, f, 0.7); q = (s - 0.5 * O.share(th, f)) / (O.IRIS_EDGE - 0.5 * O.share(th, f)); lum = out.mean(-1)
    assert np.abs(out - col)[(q < 0.06) | (q > 1.1)].max() < 1e-9 and O.clouded(col, 0.5, f, 0) is col and (O.clouded(col, 0.5, f, 0.7) == out).all()
    ring = (q > 0.35) & (q < 0.85); up = ring & (np.sin(th) > 0.5); low = ring & (np.sin(th) < -0.5); assert lum[ring].std() > 0.08 * lum[ring].mean() and lum[up].mean() < 0.85 * lum[low].mean() and lum.min() > 0.1
