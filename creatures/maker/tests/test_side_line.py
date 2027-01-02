"""the lateral line begins at the gill opening and rises out of the skin (it was cut off square at 0.3 of the length, 29 Dec)."""
import numpy as np
from creature_maker.maps import side_line


def test_it_begins_at_the_gill_and_without_an_end():
    x = np.linspace(0, .5, 2001)
    for gill in (.24, .30, .42):
        w = side_line(np.full(len(x), .3), x, .3, gill)
        assert w[x < gill - .02].max() == 0 and w[x > gill + .05].min() > .999 and np.abs(np.diff(w)).max() < .01
    assert side_line(np.array([.35]), np.array([.5]), .3, .3)[0] < 1e-6
