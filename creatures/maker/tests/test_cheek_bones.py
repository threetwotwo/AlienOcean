"""The edges of the cheek's bones, as a fish in the hand shows them: the preopercle's own step, a species' notch in it, and no scales on the bare
rim along a free edge."""
import numpy as np
from creature_maker import form
from creature_maker.coat import skin


def cheek():
    x, y = np.meshgrid(np.linspace(0.2, 0.6, 401), np.linspace(-0.1, 0.1, 81)); P = np.c_[x.ravel(), y.ravel(), np.full(x.size, 0.05)]
    v = np.linspace(0.08, -0.08, 40); edge = lambda at: np.c_[at + 0 * v, v, 0.05 + 0 * v]
    return P, [dict(name='gill cover', free=[edge(0.5)]), dict(name='preopercle', free=[edge(0.4)]), dict(name='mandible', free=[edge(0.3)])]


def test_no_scales_on_the_bare_rim_of_a_bone():
    """planted: the preopercle left out of the list (its scales ran straight over the edge and hid it)."""
    P, plates = cheek(); k = skin.bare_rim(P, plates, (0.25, 0.03)); on = np.abs(P[:, 1]) < 0.03; at = lambda a, b: k[on & (P[:, 0] >= a) & (P[:, 0] <= b)]
    assert at(0.394, 0.3995).max() < 0.05 and at(0.487, 0.4995).max() < 0.05          # bare inside both edges
    assert at(0.41, 0.47).min() > 0.95 and at(0.2, 0.38).min() > 0.95 and at(0.52, 0.6).min() > 0.95      # scaled between them, before, behind, and at the jaw's edge
    was = dict(skin.GAP_OF); skin.GAP_OF.pop('preopercle')
    try: assert skin.bare_rim(P, plates, (0.25, 0.03))[on & (np.abs(P[:, 0] - 0.397) < 0.002)].min() > 0.95
    finally: skin.GAP_OF.clear(); skin.GAP_OF.update(was)


def test_a_notch_is_cut_into_the_bones_edge_and_nowhere_else():
    """a snapper's preopercle: the record's place, depth and width, cut toward the eye. Planted: none given, the edge stays as traced."""
    y = np.linspace(0.08, -0.08, 30); curve = np.c_[0.4 + 0 * y, y].tolist(); n = dict(at=[0.4, -0.02], depth=0.012, width=0.02)
    c = np.array(form.notched(curve, n, (0.3, 0.0))); far = np.abs(c[:, 1] + 0.02) > 0.03
    assert abs((0.4 - c[:, 0]).max() - 0.012) < 0.001 and np.abs(c[far, 0] - 0.4).max() < 1e-6 and (c[:, 0] <= 0.4 + 1e-6).all()
    up = np.array(form.notched(curve[::-1], n, (0.3, 0.0))); v = np.linspace(-0.07, 0.07, 200)
    assert np.abs(np.interp(v, up[:, 1], up[:, 0]) - np.interp(v, c[::-1, 1], c[::-1, 0])).max() < 0.004      # whichever way the curve runs
    assert form.notched(curve, None, (0.3, 0.0)) is curve
