"""A fin's small marks keep their size (titan triggerfish, 2 Jan): the outline of a narrow black tooth was evened over the same length as a broad bar's and lost nine tenths of itself."""
import numpy as np

from creature_maker import fins


def area(p):
    x, y = p.T
    return abs(np.dot(x, np.roll(y, -1)) - np.dot(y, np.roll(x, -1))) / 2


def test_a_narrow_tooth_keeps_its_size():
    tooth = np.array([[0, 0], [0.008, 0], [0.004, 0.045]], float)
    assert area(fins._smooth_ring(tooth)) > 0.6 * area(tooth)


def test_a_broad_bar_still_loses_its_corners():
    bar = np.array([[0, 0], [0.1, 0], [0.1, 0.4], [0, 0.4]], float)
    ring = fins._smooth_ring(bar)
    assert area(ring) > 0.97 * area(bar)
    assert np.hypot(*(ring - bar[2]).T).min() > 0.004
