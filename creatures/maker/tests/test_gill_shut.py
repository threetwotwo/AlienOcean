"""a gill slit's lower lip goes in under its cover, also where the cover's edge is cut off square (the triggerfish's slit stood open, 29 Dec)."""
import numpy as np
from creature_maker.cage import near


def slit(bevel, n=9):
    """an upright slit in a flat flank (facing +z): the cover's skin before it (-x), the body's behind; bevel: the first faces of the cover are a hair wide and turn back"""
    y = np.linspace(-.06, .06, n); V, F, T = [], [], []
    line = lambda x, z: [V.append((x(t), t, z)) or len(V) - 1 for t in y]
    bow = lambda t: .004 * (1 - (t / .06) ** 2)
    edge, body = line(lambda t: 0.0, 0.0), line(lambda t: -bow(t), -.0012); body[0], body[-1] = edge[0], edge[-1]
    inn = line(lambda t: -.004, -.01); far_c, far_b = line(lambda t: -.02, 0.0), line(lambda t: .02, 0.0)
    rows = [(edge, line(lambda t: .0004, .0003), 'body')] if bevel else []; rows += [(rows[-1][1] if bevel else edge, far_c, 'body'), (far_b, body, 'body'), (inn, edge, 'gill'), (body, inn, 'gill')]
    for a, b, t in rows:
        for i in range(n - 1):
            f = list(dict.fromkeys([a[i], a[i + 1], b[i + 1], b[i]]))
            if len(f) > 2: F.append(f); T.append(t)
    return np.array(V, float), F, T, edge[1:-1], body[1:-1]


def test_the_bodys_lip_goes_in_under_the_cover():
    for bevel in (False, True):
        V, F, T, edge, body = slit(bevel); N = np.tile([0., 0., 1.], (len(V), 1)); D = near._gill_shut(V, N, F, T); W = V + D
        assert (W[body][:, 0] < V[edge][:, 0] - .002).all() and (W[body][:, 2] < 0).all(), (bevel, W[body])
        assert not D[edge].any()
