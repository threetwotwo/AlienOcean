"""The rows of a close-up fin lie in order from the root out (2 Jan 2027). A young batfish's belly fins are longer than its body on a foot of 4 %: the smooth curve through the card's rows dipped before the leap,
a row lay before the one under it, and the web began past the edge of its foot: an open ring one saw the water through."""
import numpy as np
from creature_maker.cage import near_fins as NF

LEAP = np.array([0.0, 0.012, 0.024, 0.036, 0.2288, 0.4216, 0.6144, 0.8072, 1.0])[:, None] * np.ones((1, 5))      # the young batfish's belly fin, as the cage lays it
EVEN = np.linspace(0, 1, 9)[:, None] ** 1.2 * np.ones((1, 5))


def test_rows_rise_from_the_root_to_the_tip():
    for rows in (13, 17, 25):
        x = np.linspace(0, 8, rows); t = NF._rising(LEAP, x); assert (np.diff(t, axis=0) > 0).all() and np.allclose(t[[0, -1]], LEAP[[0, -1]])
    assert (np.diff(NF._fine(LEAP, np.linspace(0, 8, 13), 0), axis=0) < 0).any()      # planted: the smooth curve alone dips


def test_a_fin_whose_rows_were_in_order_is_left_as_it_was():
    x = np.linspace(0, 8, 13); assert np.array_equal(NF._rising(EVEN, x), NF._fine(EVEN, x, 0))
