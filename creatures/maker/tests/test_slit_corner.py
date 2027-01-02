"""the gill slit turns its corner where the cover's edge does (it made a hard corner with a hump on the batfish, 29 Dec)."""
import json, os
import numpy as np
from creature_maker.cage import gill


def test_the_corner_is_where_the_edge_turns_for_good():
    t = np.linspace(np.pi / 2, -np.pi / 2, 60); arc = np.c_[.3 + .1 * np.cos(t), .1 * np.sin(t)]      # a half circle, top to front end
    low = gill.lower_edge(arc); assert abs(low[0, 0] - .4) < 1e-3 and np.array_equal(gill.lower_edge(arc[::-1]), low)
    assert abs(gill.corner(low) - (.3 + .1 * np.cos(np.pi / 4))) < .004
    steep = np.array([[.4, 0], [.39, -.05], [.37, -.1]]); assert gill.corner(steep) == .37      # it never turns forward: its end
    wrasse = np.array([[.4, .0], [.36, -.02], [.33, -.06], [.31, -.10], [.25, -.11]]); assert .30 < gill.corner(wrasse) < .32      # not at the bend on its way down
