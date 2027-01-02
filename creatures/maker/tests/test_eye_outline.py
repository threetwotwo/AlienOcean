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


def test_a_flat_upper_edge_is_straight_has_two_corners_and_rides_to_the_engine():
    f = O.form(dict(long=1.25, flat=0.4), O.PUPIL, 1); r, o = O.share(TH, f), O.share(TH, f[:4]); x, y = r * np.cos(TH), r * np.sin(TH); assert abs((r ** 2).mean() - 1) < 0.002 and len(f) == 5
    top = (np.abs(x) < 0.5) & (y > 0); assert np.ptp(y[top]) < 0.5 * np.ptp((o * np.sin(TH))[top]) and np.ptp(y[top]) < 0.05 * np.ptp(y)      # straight, and the oval's own top is not
    assert -y.min() > 1.4 * y.max() and np.abs(r / o - O.upper(f)[1])[y < 0].max() < 1e-6      # the underside stays the oval's
    line, even = O.engine(f)[4:]; c, s = np.cos(TH) / 1.25 ** 0.5, np.sin(TH) * 1.25 ** 0.5; e = even * ((c * c + s * s) ** 2 + (np.maximum(np.sin(TH), 0) * line) ** 4) ** -0.25; assert np.abs(e - r).max() < 1e-3      # what the shader draws
    assert O.form(dict(long=1.25), O.PUPIL, 1) == (1.25, 0, 0, 2) and len(O.engine(O.ROUND)) == 4      # who says nothing of it keeps its four numbers
    half, own = O.form(dict(long=1.44, flat=0.4, hand=0.5), O.PUPIL), O.form(dict(long=1.44, flat=0.4), O.PUPIL); assert half[0] == pytest.approx(1.2) and half[4] == pytest.approx(0.2) and own[0] == 1.44 and own[4] == 0.4
    with pytest.raises(ValueError): O.form(dict(flat=0.9), O.PUPIL)


def test_a_record_says_its_words_and_the_rest_stays_round():
    assert O.form(None, O.PUPIL) == O.PUPIL and O.form(dict(long=1.45), O.PUPIL, 1)[1:] == O.PUPIL[1:] and O.form([1, 0, 0, 2], O.PUPIL, 1)[0] == 1
    for bad in (dict(wide=2), dict(long=9), dict(egg=0.9)):
        with pytest.raises(ValueError): O.form(bad, O.PUPIL)


def test_the_opening_moves_skin_and_ball_together_and_nothing_further_off():
    n = np.array([-0.2, 0.2, 0.96]); n /= np.linalg.norm(n); e1, e2, _ = frame(n); c = np.array([0.1, 0.02, 0.05]); r = 0.03; f = O.form(dict(long=1.2, turn=0), O.OPENING, 1); ring = lambda k, h=0.0: c + r * (k * (np.cos(TH)[:, None] * e1 + np.sin(TH)[:, None] * e2) + h * n)
    eye = [dict(c=c, n=n, r=r)]; rim = O.opened(ring(1.0), eye, f) - c; a, b = np.ptp(rim @ e1), np.ptp(rim @ e2); assert abs(a / b - 1.2) < 0.01
    for k in (2.0, 3.0): assert np.abs(O.opened(ring(k), eye, f) - ring(k)).max() < 1e-12
    assert np.abs(O.opened(ring(1.0, -1.3), eye, f) - ring(1.0, -1.3)).max() < 1e-12      # the head's other side, the mouth's roof
    near, far = (O.opened(ring(1.0 + d), eye, f) for d in (-1e-3, 1e-3)); assert np.linalg.norm(near - far, axis=1).max() < 3e-3 * r      # no tear between ball and skin
    out = [np.linalg.norm(O.opened(ring(k), eye, f) - c, axis=1) for k in np.linspace(0.05, 2.2, 60)]; assert all((y > x).all() for x, y in zip(out, out[1:]))      # and no fold
    assert np.abs(O.opened(ring(0.4), eye, f) - ring(0.4)).max() < 0.02 * r      # the pupil keeps the outline its own words give it


def test_the_maps_draw_the_pupil_the_record_asks_for_and_a_finished_pack_gets_the_same():
    x, y, s, th = M.grid(256); hole = np.where(s < 0.5, 0.0, np.where(s < O.IRIS_EDGE, 0.5 + 0.4 * s, 0.2)); f = O.form(dict(long=1.45, egg=0.4), O.PUPIL, 1)
    new = O.redraw(hole, 0.5, None, f); want = s < 0.5 * O.share(th, f); assert ((new < 0.3) & (s < 0.9) != want).mean() < 0.01 and ((s < 0.5) != want).mean() > 0.04      # (a circle would be caught)
    back = O.redraw(new, 0.5, None, f, undo=True); assert np.abs(back - hole)[(np.abs(s - 0.5) > 0.03) & (s < 0.9)].max() < 0.02


def test_an_eye_is_as_lopsided_as_it_was_measured_and_a_softer_hand_keeps_its_kind():
    a, b = O.form(dict(long=1.48, turn=-18, egg=0.4), O.PUPIL), O.form(dict(long=1.48, turn=-18, egg=0.4, hand=0.5), O.PUPIL); assert a == (1.48, -18, 0.4, 2) and 1.15 < b[0] < 1.3 and b[1] == -9 and b[2] == 0.2
    assert O.form(dict(long=0.92), O.PUPIL)[0] < 1 and O.form(None, O.PUPIL) == O.ROUND


def test_a_species_marks_stay_in_the_iris_lie_where_the_record_says_and_are_no_two_alike():
    from creature_maker.eye_look import iris_marks as I
    x, y, s, th = M.grid(256); f = (1.2, -5, 0.1, 2.0); q = (s - 0.5 * O.share(th, f)) / (O.IRIS_EDGE - 0.5 * O.share(th, f)); col = np.full((256, 256, 3), 0.2); on = (q > 0.1) & (q < 0.9); red = '#ff0000'
    for k in I.KINDS:
        out = I.grown(col, 0.5, f, [dict(kind=k, rgb=red)], 'a_b'); hit = out[..., 0] > 0.35
        assert np.abs(out - col)[(q < 0) | (q > 1.1)].max() < 1e-9 and 0.02 < hit[(q > 0) & (q < 1)].mean() < 0.97 and (I.grown(col, 0.5, f, [dict(kind=k, rgb=red)], 'a_b') == out).all(), k
        assert np.abs(I.grown(col, 0.5, f, [dict(kind=k, rgb=red)], 'c_d') - out).max() > 0.05, k      # another species, another pattern
    cap = I.grown(col, 0.5, f, [dict(kind='cap', rgb=red)], 'a_b')[..., 0]; assert cap[on & (y > 0.5)].mean() > 0.5 and cap[on & (y < 0)].mean() < 0.21
    front = I.grown(col, 0.5, f, [dict(kind='flecks', rgb=red, to=0, spread=45)], 'a_b')[..., 0]; assert front[on & (x > 0.7)].mean() > 0.25 and np.abs(front[on & (x < 0)] - 0.2).max() < 1e-9
    for bad in (dict(kind='star', rgb=red), dict(kind='cap', rgb=red, size=2), dict(kind='cap')):
        with pytest.raises(ValueError): I.said([bad])


def test_an_upper_edge_that_falls_to_the_snout_or_hangs_in():
    """a boxfish's pupil is a drop with its point to the snout, a cowfish's a bean (Gary 28 Dec: "The iris can be even more lopsided")"""
    drop, bean = (O.form(dict(long=1.38, hand=1, **w), O.PUPIL) for w in (dict(turn=5, egg=.4, flat=.26, slant=-17), dict(egg=.4, flat=.12, sag=.3)))
    for f in (drop, bean):
        line, even, m, q = O.engine(f)[4:]; t = TH - np.radians(f[1]); h = np.maximum(np.sin(t) - m * np.cos(t), 0); u = line * h * (1 + q * h ** 3); r = O.share(TH, f)      # what the shader draws (creature_school.gdshader eye_edge)
        assert np.abs(even * (O.share(TH, f[:4]) ** -4 + u ** 4) ** -0.25 - r).max() < 1e-3 and abs((r ** 2).mean() - 1) < 0.01      # ... and as large as the circle it stands for
    def high(f, x):      # its upper edge over the place x (the snout at +x)
        k = (TH > 0.05) & (TH < np.pi - 0.05); r = O.share(TH[k], f); return np.interp(x, (r * np.cos(TH[k]))[::-1], (r * np.sin(TH[k]))[::-1])
    assert high(drop, -0.5) > high(drop, 0.5) + 0.15 and high(bean, 0.0) < min(high(bean, -0.6), high(bean, 0.4)) - 0.02
    assert O.form(dict(flat=.2, hand=1), O.PUPIL) == (1, 0, 0, 2, .2) and len(O.engine(O.form(dict(flat=.2), O.PUPIL))) == 6      # who says nothing of the two keeps the numbers it had


def test_a_ring_keeps_its_width_along_a_hanging_edge():
    assert np.allclose(O.across(TH, O.ROUND), 1) and O.across(TH, O.form(dict(long=1.38, egg=.4, flat=.12, sag=.3, hand=1), O.PUPIL)).min() < 0.85


def test_an_eye_under_a_brow_has_no_shade_painted_on_its_clear_shell():
    """the orbit's own skin lies over the shell's edge there; a scrap of the shade that showed before it was a line of black specks on the cheek (boxfish, 29 Dec 2026)."""
    uv = dict(rim=1 / 1.3, rim_in=0.762, rim_out=0.777, edge_in=0.868); _, _, s, _ = M.grid(256)
    bare, under = (M.cornea_maps(uv, 256, brow=b)[0][..., 3] for b in (None, dict(over=0.3))); ring = (s > 0.95 * uv['rim'])
    assert bare[ring].max() > 0.9 and under[ring].max() < 0.01 and np.allclose(bare[s < 0.5 * uv['rim']], under[s < 0.5 * uv['rim']])      # (the glow stays)


def test_a_pupil_with_a_flat_upper_edge_can_be_checked():
    """the maps' own word for it is the engine's, eight numbers; the check read those as the outline itself and broke on every boxfish and cowfish (1 Jan)"""
    from creature_maker import checks
    uv = dict(iris_edge=0.9223, pupil=0.3738, pupil_ring=0.4336, lens=0.3258, lens_r=0.4915, rim_iris=0.9709, rim=0.7692, rim_in=0.7656, rim_out=0.7862, edge_in=0.8748, cap=0.2881); EY = dict(iris=[.35, .31, .24], look=dict(iris='#5a4e3e', iris2='#f0c878', hole=dict(long=1.5, turn=42, egg=.3, square=1.8, flat=.45, slant=-44)))
    base, nrm, orm, info = M.iris_maps(EY, uv, 256); cb, co, cn = M.cornea_maps(uv, 64, np.array([.17, .16, .15])); assert len(info['hole']) == 8 and len(info['drawn']) == 7
    R = checks.eye_look_checks(dict(base=base, normal=nrm, orm=orm, cornea=cb, cornea_orm=co, info=info), uv, EY); assert R['EY4_fibre'] >= 0
