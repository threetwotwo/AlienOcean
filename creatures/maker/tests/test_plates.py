"""Bony plates (coat/plates.py): a boxfish's coat hangs on them. On a box they must run on over its ridges, differ from flank to flank, carry their spots in their middles, and end where the skin is soft."""
import numpy as np
from creature_maker.coat import plates

W = dict(size=[[0, .05], [1, .09]], zone=dict(x=[.1, .9]), seed=3)


class Box:
    """a box one long, .5 high, .4 wide"""
    XEND = 1.0
    @staticmethod
    def sec(x): x = np.asarray(x, float); return np.zeros_like(x), np.full_like(x, .25), np.full_like(x, .2)


def skin(n=61, m=25):
    """(V, F) of the box's four sides, welded at its ridges, and a fine set of points on them"""
    c = np.array([[-.2, -.25], [.2, -.25], [.2, .25], [-.2, .25], [-.2, -.25]]); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]
    round_ = lambda t: np.c_[np.interp(t, L, c[:, 0]), np.interp(t, L, c[:, 1])]; grid = lambda x, t: np.stack([np.repeat(x, len(t)), np.tile(round_(t)[:, 1], len(x)), np.tile(round_(t)[:, 0], len(x))], 1)
    t = np.linspace(0, L[-1], 4 * m + 1)[:-1]; V = grid(np.linspace(0, 1, n), t); k = len(t); i, j = np.meshgrid(np.arange(n - 1), np.arange(k), indexing='ij'); a, b = i * k + j, i * k + (j + 1) % k; F = np.r_[np.stack([a, b, a + k], -1).reshape(-1, 3), np.stack([b, b + k, a + k], -1).reshape(-1, 3)]
    return V, F, grid(np.linspace(.05, .95, 700), np.linspace(0, L[-1], 1401)[:-1])


V, F, P = skin(); Q = plates.lattice(V, F, Box, W); on = (P[:, 0] > .2) & (P[:, 0] < .8)


def test_plates_have_the_size_asked_for_and_about_six_sides():
    from scipy.spatial import cKDTree
    d, i = cKDTree(Q).query(Q, k=2); inner = (Q[:, 0] > .2) & (Q[:, 0] < .8); want = np.interp(Q[:, 0], [0, 1], [.05, .09]); print(np.percentile(d[inner, 1] / want[inner], (1, 50, 99))); assert .8 < np.median(d[inner, 1] / want[inner]) < 1.1 and (d[inner, 1] / want[inner]).min() > .6
    e = np.unique(np.sort(cKDTree(Q).query(P, k=2)[1], 1), axis=0); sides = np.bincount(e.ravel(), minlength=len(Q))[inner]; print(np.bincount(sides)); assert np.median(sides) == 6 and len(np.unique(sides)) >= 3 and ((sides >= 4) & (sides <= 8)).mean() > .97      # (and never all alike)


def test_a_seam_runs_on_over_a_ridge():
    """just either side of a ridge the net is the same. Planted: each side of the box with a net of its own"""
    s = plates.read(P, Q, dict(W, draw='seam', wide=.006, soft=.004), Box);
    A = np.c_[np.linspace(.2, .8, 3000), np.full(3000, .2495), np.full(3000, .2)]; B = np.c_[A[:, 0], np.full(3000, .25), np.full(3000, .1995)]; r = lambda X, q: plates.read(X, q, dict(W, draw='seam', wide=.006, soft=.004), Box)
    ours = np.abs(r(A, Q) - r(B, Q)).mean(); own = np.abs(r(A, Q) - r(B, plates.lattice(V, F, Box, dict(W, seed=9)))).mean(); print(ours, own, s[on].mean()); assert ours < .02 and own > 5 * ours and .02 < s[on].mean() < .5


def test_the_flanks_differ():
    a = P[on & (np.abs(P[:, 2] - .2) < 1e-9)]; w = dict(W, draw='seam', wide=.006, soft=.004); s, m = plates.read(a, Q, w, Box), plates.read(a * [1, 1, -1], Q, w, Box); assert np.corrcoef(s, m)[0, 1] < .3


def test_a_spot_sits_in_the_middle_of_its_plate():
    s = plates.read(P, Q, dict(W, draw='spot', r=.012, vary=0, soft=.002), Box); m = plates.read(P, Q, dict(W, draw='middle', vary=0), Box); e = plates.read(P, Q, dict(W, draw='seam', wide=.003, soft=.002), Box); print(m[on & (s > .9)].min()); assert s[on].max() > .99 and m[on & (s > .9)].min() > .15 and e[on & (s > .5)].max() < .05
    few = plates.spotted(Q, Box, dict(W, apart=.2)); d = np.linalg.norm(Q[few][:, None] - Q[few][None], axis=2); assert 5 < few.sum() < len(Q) / 3 and d[~np.eye(few.sum(), dtype=bool)].min() > .2


def test_the_shell_ends_where_the_skin_is_soft():
    eye = dict(x=.3, y=.05, d=.12); hard = np.where(P[:, 0] > .7, 0.0, 1.0); r = np.hypot(P[:, 0] - .3, P[:, 1] - .05) / .06
    for w in (dict(W, draw='seam', wide=.006), dict(W, draw='middle'), dict(W, draw='spot', r=.012)):
        s = plates.read(P, Q, w, Box, eye, hard); assert s[r < 1.1].max() == 0 and s[P[:, 0] > .72].max() == 0 and s[P[:, 0] < .07].max() < .05 and s.max() > .9
    assert (plates.read(P, plates.lattice(V, F, Box, W), dict(W, draw='middle'), Box) == plates.read(P, Q, dict(W, draw='middle'), Box)).all()


def test_a_horn_wears_its_own_colour():
    from creature_maker import horns
    H = horns.read(dict(horns=dict(brow=dict(line=[[.3, .2, .1], [.2, .5, .15]], r=[.02, .008], blend=.02)))); t, own = horns.along(np.array([[.3, .2, .1], [.2, .5, .15], [.2, .5, -.15], [.25, .35, .125], [.5, 0, .2]]), H)
    assert np.allclose(own[:4], 1) and own[4] == 0 and np.allclose(t[[0, 1, 2]], [0, 1, 1], atol=.02) and .4 < t[3] < .6


def test_no_spot_is_cut_by_a_slit():
    """a spot stands whole on shell or not at all: at a boxfish's gill slit and at its nostril lay halves of spots with torn edges"""
    g = np.linspace(0, 1, 101); P = np.stack(np.meshgrid(g, g), -1).reshape(-1, 2); P = np.c_[P, 0 * P[:, 0]]; hard = (np.abs(P[:, 0] - 0.5) > 0.02).astype(float); Q = np.array([[0.2, 0.5, 0], [0.45, 0.5, 0], [0.58, 0.5, 0], [0.8, 0.5, 0]])
    assert plates.roomy(P, Q, dict(size=0.2), hard).tolist() == [1, 0, 0, 1] and plates.roomy(P, Q, dict(size=0.2, room=0.2), hard).tolist() == [1, 0, 1, 1]


def test_a_horns_colour_climbs_evenly_round_a_bend():      # (read off the nearest piece of its line alone, the skin outside a bend belongs to a few corners: rings round a cowfish's front horns, 28 Dec 2026)
    from creature_maker import horns
    h = horns.Horn('brow', [[.18, .28, .046], [.12, .31, .066], [.06, .34, .092], [.02, .37, .11], [-.06, .417, .134], [-.14, .463, .15]], [.046, .036, .027, .019, .0145, .012, .0098][:6], .065, 1)
    s = np.linspace(.05, .55, 240) * h.length; C = np.stack([np.interp(s, h.S, h.P[:, k]) for k in range(3)], 1); T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]; b = (h.P[0] + h.P[-1]) / 2 - h.P[len(h.P) // 2]
    for q in (b, -b):
        n = q - (T @ q)[:, None] * T; n /= np.linalg.norm(n, axis=1)[:, None]; t, own = horns.along(C + n * 1.5 * np.interp(s, h.S, h.R)[:, None], [h]); step = np.diff(t[own > 0]); assert step.max() < 2.5 * np.median(step) and (step > 0).mean() > 0.95


def test_spots_are_strung_along_a_line_and_on_its_twin():
    """a bow of spots over the box's roof, from its middle out to one side: its twin on the other. Planted: a line in the middle plane has none."""
    w = dict(strung=[[[.3, .3, .02], [.5, .3, .12]]], gap=.05, r=.012, vary=0, soft=.002); q = plates.strung(V, F, w); assert np.allclose(q[:, 1], .25) and (q[:, 2] > 0).sum() == (q[:, 2] < 0).sum() == 5
    s = plates.layer(P, w, V, F, Box); far = np.abs(np.abs(P[:, 2]) - (.02 + (P[:, 0] - .3) * .5)) > .04; assert s.max() > .99 and s[far | (P[:, 1] < .24)].max() == 0
    assert (plates.strung(V, F, dict(w, strung=[[[.3, .3, 0], [.5, .3, 0]]]))[:, 0] > 0).sum() == 5
    class Low(Box):
        sec = staticmethod(lambda x: tuple(np.full_like(np.asarray(x, float), v) for v in (0., .2, .2)))      # (the same skin on a case a fifth lower: the roof stands off it, as a horn's foot does)
    assert plates.layer(P, w, V, F, Low)[P[:, 1] > .249].max() > .99


def test_a_belly_has_plates_of_its_own_colour_and_they_are_the_flanks_run_on():
    """zone.h: a layer that lies on the belly alone, on the same plates as a layer over the whole case (a cowfish's gold belly was bare, 29 Dec 2026). Planted: without zone.h it lies on the roof too."""
    w = dict(size=.09, seed=3, draw='seam', wide=.006, soft=.003); low = dict(w, zone=dict(h=[[0, -2, -.8], [1, -2, -.8]])); made = {}; a = plates.layer(P, w, V, F, Box, made=made); b = plates.layer(P, low, V, F, Box, made=made); h = plates.height(Box, P)
    assert len(made) == 1 and b[h > -.7].max() == 0 and np.allclose(b[h < -.9], a[h < -.9]) and b.max() > .9 and a[h > .9].max() > .9


def test_round_a_pair_of_fins_no_spot_is_half_wiped_away():
    """round a pair of fins' roots the right flank is given the left one's coat (maps.both_alike): a black spot that reached in there from the right alone lost half of itself (yellow boxfish, 2 Jan 2027).
    So after that coat is laid every spot is still whole: no wide half-black. Planted: without the word of the pair there are such smudges; and far from the fins the flanks still differ."""
    from creature_maker import maps
    t = np.linspace(0, 1, 30); card = lambda s: dict(V=np.c_[.45 + 0 * np.r_[t, t], np.r_[t, t] * .2 - .1, s * np.r_[.2 + 0 * t, .3 + 0 * t]], UV=np.c_[np.r_[t, t], np.r_[0 * t, 1 + 0 * t]])
    fins = dict(pectoral_L=card(1), pectoral_R=card(-1)); pair = maps.both_alike(P, fins); right = on & (np.abs(P[:, 2] + .2) < 1e-9) & (np.abs(P[:, 1]) < .2); smudge = []; n = []
    for seed in range(4):
        w = dict(W, draw='spot', r=.024, soft=.002, vary=.1, apart=.1, seed=seed); q = plates.lattice(V, F, Box, w); hard = np.ones(len(P))
        for p in (pair, None):
            a = plates.read(P, q, w, Box, None, hard, p); b = pair(a); smudge.append(int(((b > .15) & (b < .85) & right).sum()) - int(((a > .15) & (a < .85) & right).sum())); n.append(a[right].mean())
        whole = plates.read(P, q, w, Box, None, hard, pair); mir = plates.read(P * [1, 1, -1], q, w, Box, None, hard, pair); far = right & (np.abs(P[:, 0] - .45) > .25); assert np.corrcoef(whole[far], mir[far])[0, 1] < .5
    print('smudged texels with and without', smudge, 'share of black', np.round(n, 3)); assert max(smudge[::2]) < 0.2 * max(smudge[1::2]) and min(n[::2]) > .6 * min(n[1::2])
