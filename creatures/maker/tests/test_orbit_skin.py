"""The soft skin round the eye (cage/near.py orbit_skin): it lies in over the ball above, is next to flush below, never opens a gap behind the clear eye, and leaves the head beyond it alone."""
import numpy as np
from creature_maker.cage import near


def ring(rise=0.38, r=0.02):
    """a flat side of a head round an eye that looks out along z, its snout toward -x, and the eye's clear dome."""
    q = np.linspace(0, 2 * np.pi, 72, endpoint=False); e = np.arange(1.0, 2.6, 0.05); E, Q = np.meshgrid(e, q, indexing='ij')
    V = np.stack([E * np.cos(Q), E * np.sin(Q), 0 * E], -1).reshape(-1, 3) * r; d = np.linspace(1, 0.1, 10); w = np.linspace(-np.pi, np.pi, 64, endpoint=False)
    dome = np.concatenate([np.stack([x * np.cos(w), x * np.sin(w), 0 * w + near._dome(x, rise)], -1) for x in d] + [[[0, 0, rise]]]) * r      # (as cage/eye.py dome_mesh lays it: rings from its foot to its top)
    return dict(eyes=[dict(c=[0, 0, 0], n=[0, 0, 1], r=r, side=1, shells=dict(dome=dict(V=dome, rings=[64] * len(d))))]), V, E.ravel(), np.degrees(Q.ravel()) % 360, r, rise


def test_brow_over_the_ball_and_flush_under_it():
    C, V, e, turn, r, rise = ring(); W, made = near.orbit_skin(C, V, np.ones(len(V), bool)); high = W[:, 2] / r
    over, under = (abs(turn - 90) < 20) & (e < 1.4), (abs(turn - 270) < 20) & (e < 1.4)
    assert 0.12 < high[over].max() < 0.25 and high[under].max() < 0.6 * high[over].max()
    far = e > near.ORBIT_OUT[1] + 0.01; assert np.allclose(W[far], V[far]) and not made[far].any()


def test_no_gap_behind_the_clear_eye():
    C, V, e, turn, r, rise = ring()
    for much in (0.4, 1.0, 1.4):
        W, _ = near.orbit_skin(C, V, np.ones(len(V), bool), much); edge = e < 1.01; rho = np.hypot(W[edge, 0], W[edge, 1]) / r
        assert rho.max() < 1.0 and (W[edge, 2] / r > near._dome(rho, rise)).all(), much


def test_opening_has_a_corner_toward_the_snout():
    C, V, e, turn, r, rise = ring(); W, _ = near.orbit_skin(C, V, np.ones(len(V), bool)); edge = e < 1.01; rho = np.hypot(W[edge, 0], W[edge, 1]) / r; t = turn[edge]
    assert rho[abs(t - 200) < 12].mean() > rho[abs(t - 340) < 12].mean() + 0.015      # (the snout lies at 180 degrees, the corner a little under it)


def test_skin_that_falls_away_still_lies_on_the_ball():
    """behind a cowfish's brow the head falls away from the eye (its eye is higher than the roof of its box): the clear ball stood out through its own lid there, a dark step"""
    C, V, e, turn, r, rise = ring(); V = V.copy(); behind = np.abs(turn - 90) < 40; V[behind, 2] -= 2.6 * r * (e[behind] - 1)
    W, _ = near.orbit_skin(C, V, np.ones(len(V), bool)); rho = np.hypot(W[:, 0], W[:, 1]) / r; over = behind & (e > 1.01) & (rho < 1)
    assert over.any() and (W[over, 2] / r > near._dome(rho[over], rise) + 0.5 * near.ORBIT_SEAT).all()
    flat, _ = near.orbit_skin(C, ring()[1], np.ones(len(V), bool)); assert np.allclose(W[~behind], flat[~behind])      # (and nothing else moves)
