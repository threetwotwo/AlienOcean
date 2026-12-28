"""A fringed tail (record paint.fins.caudal.fringe, 0 .. 1; fins.tail_fringe): its rays hold together in groups, a few breaks run in between them, loose strands end unevenly.
Gary, 27 Dec, on the snapper: "More fringes perhaps"; drawn after Gill's tail in Finding Nemo (film still fish_4)."""
import os, sys
import numpy as np, pytest
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from creature_maker.fins import tail_fringe, TAIL_FRINGE

N = 17
SEEDS = range(0, 60, 4)


def cut(seed, k=40):
    ph = np.linspace(0, N - 1, k * (N - 1) + 1); return ph, tail_fringe(ph, np.full_like(ph, 0.97), N, seed)


def breaks(ph, c):
    """where a break's foot lies, and how deep it is: deeper than anything a loose strand or a group's side does"""
    T = TAIL_FRINGE; deep = c > T['side'] + T['step'] + 0.6 * T['fine']; i = np.nonzero(np.diff(np.r_[0, deep, 0]))[0].reshape(-1, 2); return [(ph[a + int(c[a:b].argmax())], c[a:b].max()) for a, b in i]


@pytest.mark.parametrize('seed', SEEDS)
def test_the_two_outer_rays_stay_whole_and_no_break_runs_far_in(seed):
    ph, c = cut(seed); assert c[0] == 0 and c[-1] == 0 and c.min() >= 0
    assert c.max() < 0.16, c.max()      # (at 0.23 two of three fringed tails looked injured to a blind judge, 27 Dec)


@pytest.mark.parametrize('seed', SEEDS)
def test_most_of_the_edge_is_whole(seed):
    """a fringe is a few breaks in an edge, not an edge of breaks"""
    ph, c = cut(seed); assert np.median(c) < 0.04, np.median(c); assert np.mean(c > 0.08) < 0.08, np.mean(c > 0.08)


def test_breaks_are_neither_even_in_depth_nor_in_place():
    """one or two breaks are plain on every tail, and over many tails the gaps between them differ by more than a third of their mean (a comb: 0)"""
    n, gaps = [], []
    for s in SEEDS:
        b = breaks(*cut(s)); n.append(len(b)); at = [q for q, _ in b]; gaps += list(np.diff(at))
    assert min(n) >= 1 and max(n) <= 5, n; assert np.std(gaps) > 0.33 * np.mean(gaps), gaps


def spread(seed):
    """how much the loose ends' spacing differs (its spread over its mean), how much their length does, and how many they are"""
    ph, c = cut(seed, 120); top = np.nonzero((c[1:-1] < c[:-2]) & (c[1:-1] <= c[2:]))[0] + 1; w = np.diff(ph[top]); return np.std(w) / np.mean(w), np.std(c[top]), len(top)


def test_loose_strands_are_not_a_saw(monkeypatch):
    """the loose ends' spacing and their length differ; with strands all as broad as the next (planted) it is a saw, and this sees it"""
    S = np.array([spread(s) for s in SEEDS]); assert S[:, 0].mean() > 0.3 and S[:, 0].min() > 0.2, S[:, 0]; assert S[:, 1].min() > 0.008, S[:, 1]; assert S[:, 2].min() > N, S[:, 2]
    monkeypatch.setitem(TAIL_FRINGE, 'hair', (0.3, 0.3)); T = np.array([spread(s) for s in SEEDS]); assert T[:, 0].mean() < 0.7 * S[:, 0].mean(), (T[:, 0], S[:, 0])


def test_no_two_fish_wear_alike():
    a, b = cut(5)[1], cut(6)[1]; assert np.abs(a - b).max() > 0.05
