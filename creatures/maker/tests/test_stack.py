"""a stripe laid scale by scale and the belly's rows of scales (creature_maker/coat/stack.py): the line keeps the breadth its record measured and yet no two scales of it are alike."""
import numpy as np
from creature_maker.coat import stack

SIZE = 0.014


def flank(n=700):
    """a flat flank with one scale to every SIZE by SIZE"""
    x, y = np.meshgrid(np.linspace(0.2, 0.9, n), np.linspace(-0.03, 0.03, n // 4)); P = np.stack([x.ravel(), y.ravel(), np.full(x.size, 0.05)], -1)
    return P, np.floor(P[:, 0] / SIZE) * 131.0 + np.floor(P[:, 1] / SIZE), x.shape


def line(**W):
    P, S, shp = flank(); n = len(P); L = dict(lab=[78, -10, -26], stack=dict(plate_lab=[91, -9, -12], seam_lab=[50, -4, -30], **W), prepattern=dict(lines=[[[0.25, 0.0], [0.85, 0.0]]], lines_w=[0.0175], lines_edge=0.0034, lines_taper=[[0.05, 0.05]]))
    o = stack.lay(P, P[:, 1], np.full(n, 0.18), L, [S] * 4, np.ones(n), np.ones(n), np.full(n, SIZE)); dy = P[:, 1].reshape(shp)[1, 0] - P[0, 1]; mid = slice(shp[1] // 4, 3 * shp[1] // 4)
    return {k: o[k].reshape(shp) for k in ('core', 'ring')}, o['core'].reshape(shp).sum(0)[mid] * dy, o['rgb'], shp, dy, mid


def test_the_line_is_as_broad_as_measured_and_every_scale_a_little_different():
    _, wide, *_ = line(); assert abs(wide.mean() / 0.0175 - 1) < 0.12, wide.mean()
    per = wide[:len(wide) // 18 * 18].reshape(-1, 18).mean(1); assert 0.06 < per.std() / per.mean() < 0.25, per.std() / per.mean()
    even = line(stray=0.0, drift=0.0, comb=0.0)[1]; assert even.std() / even.mean() < 0.02      # planted: the ruler-straight ribbon


def test_the_dark_border_is_thick_here_and_thin_there_but_never_gone():
    f, _, _, shp, dy, mid = line(); r = (np.clip(f['ring'] - f['core'], 0, 1)).sum(0)[mid] * dy / 2
    per = r[:len(r) // 18 * 18].reshape(-1, 18).mean(1); assert per.min() > 0.0008 and per.std() / per.mean() > 0.12, (per.min(), per.std() / per.mean())


def test_it_goes_out_toward_its_ends_and_nothing_lies_beyond_them():
    f, *_ = line(); P, _, shp = flank(); x = P[:, 0].reshape(shp)[0]; wide = f['core'].sum(0)
    assert wide[(x < 0.235) | (x > 0.865)].max() == 0 and wide[(x > 0.25) & (x < 0.27)].mean() < 0.6 * wide[(x > 0.4) & (x < 0.7)].mean()


def test_a_scales_free_edge_stands_in_the_line_as_a_dark_seam():
    P, S, _ = flank(); n = len(P); L = dict(lab=[78, -10, -26], stack=dict(plate_lab=[91, -9, -12], seam_lab=[50, -4, -30]), prepattern=dict(lines=[[[0.25, 0.0], [0.85, 0.0]]], lines_w=[0.0175], lines_edge=0.0034)); on = (np.abs(P[:, 1]) < 0.004) & (np.abs(P[:, 0] - 0.5) < 0.15)
    a, b = [stack.lay(P, P[:, 1], np.full(n, 0.18), L, [S], np.full(n, p), np.ones(n), np.full(n, SIZE))['rgb'][on].sum(1).mean() for p in (0.0, 1.0)]; assert a < 0.65 * b, (a, b)


def test_belly_rows_are_beads_with_warm_pigment_between_and_stay_under_their_course():
    P, S, _ = flank(); n = len(P); hs = P[:, 1] / 0.03; row = P[:, 1] / SIZE; mid = np.exp(-(((P[:, 0] / SIZE) % 1 - 0.5) / 0.3) ** 2 - ((row % 1 - 0.5) / 0.3) ** 2)
    o = stack.rows(P, dict(rows=dict(top=[[0.25, 0.4], [0.85, 0.4]], soft=0.1, bottom=[-1.0, -0.6], dot_lab=[93, 3, -2], line_lab=[72, 14, 46])), hs, np.ones(n), row, mid, [S])
    assert o['core'][hs > 0.5].max() == 0 and o['core'][np.abs(hs) < 0.3].max() > 0.5
    here = (np.abs(hs) < 0.3) & (o['core'] > 0.3); between = np.abs(2 * (row % 1) - 1) > 0.9; blue = o['rgb'][:, 2]; assert blue[here & between].mean() < 0.6 * blue[here & (mid > 0.8)].mean()
