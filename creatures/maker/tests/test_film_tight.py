"""how tightly the near skin turns, for the wet film's clean line (cage/near.py film_tight): nothing on a flank, an edge whole, and even where small and large triangles meet"""
import numpy as np
from creature_maker.cage.near import film_tight, FILM_TURN
from creature_maker.mesh import SKIN_TAGS

TAG = sorted(SKIN_TAGS)[0]


def tube(r, n=48, m=60, even=True, long=0.05):
    a = np.linspace(0, 2 * np.pi, n, endpoint=False); x = np.linspace(0, long, m)
    if not even: x = np.sort(np.r_[0, np.random.default_rng(1).random(m - 2) ** 3 * long, long])
    V = np.array([(q, r * np.cos(b), r * np.sin(b)) for q in x for b in a]); N = np.array([(0, np.cos(b), np.sin(b)) for q in x for b in a])
    return V, N, [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(m - 1) for j in range(n)]


def test_a_flank_has_none_and_an_edge_is_whole():
    V, N, F = tube(0.12, 200, 40); assert film_tight(V, N, F, [TAG] * len(F)).max() < 0.01
    V, N, F = tube(1 / (6 * FILM_TURN)); t = film_tight(V, N, F, [TAG] * len(F)); assert t.min() > 0.8, t.min()


def test_uneven_triangles_do_not_tear_it():
    V, N, F = tube(1 / (2 * FILM_TURN), n=32, m=80, even=False); t = film_tight(V, N, F, [TAG] * len(F)); inner = (V[:, 0] > 0.004) & (V[:, 0] < 0.046)
    step = max(abs(t[f[a]] - t[f[a - 1]]) for f in F for a in range(4) if inner[list(f)].all()); assert step < 0.35, step


def test_a_nostril_wears_no_white_crumb():
    V, N, F = tube(1 / (6 * FILM_TURN)); r = 0.002; t, q = (film_tight(V, N, F, [TAG] * len(F), pits=p) for p in ((), [dict(side=1, x=0.02, y=0.0, r=r)])); d = np.hypot(V[:, 0] - 0.02, V[:, 1]); own = V[:, 2] > 0
    assert q[own & (d < 2 * r)].max() < 0.2 < 0.8 < t[own & (d < 2 * r)].min() and np.allclose(q[~own | (d > 3 * r)], t[~own | (d > 3 * r)])      # quiet round the nostril, as it was everywhere else


def test_a_nostril_is_looked_for_where_it_lies():
    from creature_maker.cage.small import pits
    a = np.linspace(0, 2 * np.pi, 8, endpoint=False); V = np.stack([0.05 + 0.002 * np.cos(a), 0.01 + 0.002 * np.sin(a), 0 * a + 0.03], 1)
    q = pits([dict(side=1, x=0.047, y=0.013, r=0.003, laid=True, rim=list(range(8))), dict(side=-1, laid=False, rim=None)], V); assert len(q) == 1 and np.allclose([q[0]['x'], q[0]['y'], q[0]['r']], [0.05, 0.01, 0.002])      # the record's point is only asked for


def nostril():
    """a pit in a flat cell 20 wide: 4 corners, a rim of 8, a floor of 8, and the faces between them"""
    a = (np.arange(8) + 0.5) * np.pi / 4; ring = lambda r, z: np.stack([r * np.cos(a), r * np.sin(a), 0 * a + z], 1); V = np.r_[[(-.01, -.01, 0), (.01, -.01, 0), (.01, .01, 0), (-.01, .01, 0)], ring(.004, 0), ring(.002, -.003)]
    fan = [q for c, k in enumerate((5, 7, 1, 3)) for q in [(c, (c + 1) % 4, 4 + k)] + [((c + 1) % 4, 4 + (k + i + 1) % 8, 4 + (k + i) % 8) for i in (0, 1)]]; wall = [(4 + k, 4 + (k + 1) % 8, 12 + (k + 1) % 8, 12 + k) for k in range(8)]
    return V, [list(f) for f in fan + wall], dict(laid=True, side=1, rim=list(range(4, 12)), floor=list(range(12, 20)), r=.004, r_laid=.004, depth=.003)


def test_a_nostrils_edge_faces_as_the_skin_round_it():
    """with its walls counted in the edge leaned into the hole and drew a dark tail on the cheek (2 Jan 2027)"""
    from creature_maker.cage.near import pit_rims
    from creature_maker.mesh import vnormals
    V, F, n = nostril(); N = vnormals(V, F); assert N[4:12, 2].max() < 0.995      # planted: as it was, the edge leans
    M, rim = pit_rims(dict(nostrils=[n, dict(laid=False, rim=None, floor=None)], faces=F), V, N, F, [TAG] * len(F), range(len(F))); assert list(rim) == list(range(4, 12)) and np.allclose(M[:12], [0, 0, 1]) and np.allclose(M[12:], N[12:])
    assert pit_rims(dict(faces=F), V, N, F, [TAG] * len(F), range(len(F)))[0] is N      # a fish whose nostrils found no room


def test_a_nostril_is_a_round_hole_in_smooth_skin():
    """the cage's fan from a pit to its cell's corners, cut finer, was a funnel in the cell's shape: a hole drilled into a diamond (2 Jan 2027). Here such a funnel on a curved cheek, its edge drawn out upward"""
    from scipy.sparse import lil_matrix
    from creature_maker.cage.near import round_pits
    cheek = lambda P: .03 - 4 * P[:, 0] ** 2 - 6 * P[:, 1] ** 2; V, F, n = nostril(); g = np.linspace(-.03, .03, 25); X, Y = (q.ravel() for q in np.meshgrid(g, g)); k = np.maximum(np.abs(X), np.abs(Y)) > .011; V = np.r_[V, np.c_[X, Y, 0 * X][k]]
    bad = V.copy(); bad[4:12, 1] += .002 * (bad[4:12, 1] > 0); bad[:, 2] += cheek(bad); bad[4:12, 2] -= .001; S = lil_matrix((len(V), len(V))); S.setdiag(1); W = round_pits(dict(nostrils=[n, dict(laid=False, side=-1)], faces=F), V + np.c_[0 * V[:, :2], cheek(V)], bad, S.tocsr(), np.ones(len(V), bool), F, range(len(F)))
    down = cheek(W) - W[:, 2]; h = np.hypot(W[:, 0], W[:, 1]); assert np.ptp(np.hypot(*(bad[4:12, :2] - bad[4:12, :2].mean(0)).T)) > 4e-4 > 1e-5 > np.ptp(h[4:12]) and abs(h[4:12].mean() - .004) < 1e-5      # its edge is a circle again
    assert np.abs(down[4:12]).max() < 2e-4 and .0018 < down[12:20].min() and down[12:20].max() < .0031 and np.allclose(W[20:], bad[20:])      # ... and lies in the skin, its floor nearly as deep as asked, and nothing else has moved
    assert np.array_equal(round_pits(dict(faces=F), V, bad, S.tocsr(), np.ones(len(V), bool), F, range(len(F))), bad)      # a fish whose nostrils found no room
