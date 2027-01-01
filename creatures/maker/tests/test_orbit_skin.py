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


def test_the_sockets_own_wall_stays_behind_the_ball():
    """its floor ring stands as wide as the rim and well under it, as the skin behind a cowfish's brow does: lifted with it, the lid of every fish got a second, ragged edge on the clear eye (28 Dec)"""
    C, V, e, turn, r, rise = ring(); floor = V[e < 1.01] * 1.01 - [0, 0, 0.26 * r]; W0 = np.concatenate([V, floor]); on = np.ones(len(W0), bool); wall = np.arange(len(W0)) >= len(V)
    W, _ = near.orbit_skin(C, W0, on, 1.0, wall); rho = np.hypot(W[wall, 0], W[wall, 1]) / r
    assert (W[wall, 2] / r < near._dome(rho, rise) - 0.1).all() and np.allclose(W[~wall], near.orbit_skin(C, V, on[~wall], 1.0, wall[~wall])[0])
    assert not np.allclose(W, near.orbit_skin(C, W0, on)[0])      # (planted: not told which is the wall, it lifts it)


def test_the_sockets_own_wall_hangs_on_its_rim():
    """a wall that goes straight down a hair outside the eye's circle was taken for a turret's skin, far off the deeper it lay, and stayed behind its rim, folded under the brow (longhorn cowfish, 1 Jan)"""
    C, V, e, turn, r, rise = ring(); rim = V[e < 1.01]
    for out in (0.997, 1.003):
        rows = [rim * out - [0, 0, d * r] for d in (0.05, 0.1, 0.15)]; W0 = np.concatenate([V] + rows); wall = np.arange(len(W0)) >= len(V); go = (near.orbit_skin(C, W0, np.ones(len(W0), bool), 1.0, wall, BROW)[0] - W0)[wall].reshape(3, -1, 3) / r
        assert np.abs(go - go[:1]).max() < 0.01, out


def test_a_row_of_skin_that_crosses_the_eyes_circle_has_no_step():
    """over a cowfish's eye the roof falls away, and the brow's second row runs in over the eye's own circle there: its depth counted outside the circle and not inside, so one point to the next it jumped: two dark scratches in the brow (1 Jan)"""
    C, V, e, turn, r, rise = ring(); q = np.radians(np.linspace(60, 120, 241)); rho = np.linspace(0.985, 1.015, len(q)); row = np.stack([rho * np.cos(q), rho * np.sin(q), np.full(len(q), -0.12)], 1) * r; W0 = np.concatenate([V, row]); new = np.arange(len(W0)) >= len(V)
    for brow in (None, BROW):
        W, _ = near.orbit_skin(C, W0, np.ones(len(W0), bool), 1.0, np.zeros(len(W0), bool), brow, np.tile([0, 0, 1.0], (len(W0), 1))); step = np.linalg.norm(np.diff((W - W0)[new], axis=0), axis=1) / r
        assert step.max() < 4 * np.median(step) + 0.004, (brow, step.max(), np.median(step))


def test_a_turrets_wall_goes_down_outside_the_clear_eye():
    """a cowfish's eye stands on a turret: behind it the skin goes straight down. All of that wall was as near to the eye's middle as the lip is, so it was drawn in and up with it, and the clear eye's foot stood out behind its own lid"""
    C, V, e, turn, r, rise = ring(); V = V.copy(); behind = np.minimum(turn, 360 - turn) < 30; deep = np.clip((e - 1.05) / 0.5, 0, 1.2)
    out = np.where(e < 1.05, e, 1.05 + 0.02 * deep); V[behind, 0] = (r * out * np.cos(np.radians(turn)))[behind]; V[behind, 1] = (r * out * np.sin(np.radians(turn)))[behind]; V[behind, 2] = -r * deep[behind]
    foot = 1.10; D = C['eyes'][0]['shells']['dome']['V']; D[:64, :2] *= foot; D[:64, 2] = -0.07 * r      # (its foot wider than the turret, a little down it: as the cowfish's)
    W, _ = near.orbit_skin(C, V, np.ones(len(V), bool), 1.0, np.zeros(len(V), bool)); rho = np.hypot(W[:, 0], W[:, 1]) / r; low = behind & (W[:, 2] / r < -0.07) & (W[:, 2] / r > -0.25); far = behind & (V[:, 2] < -0.9 * r)
    assert low.any() and (rho[low] > foot - 0.02).all() and np.abs(W[far] - V[far]).max() < 0.02 * r, (rho[low], np.abs(W[far] - V[far]).max() / r)


BROW = dict(over=0.34, high=0.16, turn=-5)


def test_a_brow_covers_the_top_of_the_eye():
    """Gary 28 Dec on the boxfish: "in real life the brows are a tiny bit more pronounced and cover the top of the eyes": its edge runs nearly straight over the ball, lies on it, is as thick as said, and falls to the snout"""
    C, V, e, turn, r, rise = ring(); on = np.ones(len(V), bool); N = np.tile([0, 0, 1.0], (len(V), 1)); W, _ = near.orbit_skin(C, V, on, brow=BROW, N=N); bare, _ = near.orbit_skin(C, V, on); edge = e < 1.01; X, Y, Z = W.T / r; top = edge & (np.abs(turn - 90) < 25)
    assert abs(Y[top].mean() - 0.66) < 0.03 and np.ptp(Y[top]) < 0.12 and Y[top & (X < 0)].mean() < Y[top & (X > 0)].mean() - 0.01      # (the snout lies toward -x)
    assert (Z[edge] > near._dome(np.hypot(X, Y)[edge], rise)).all() and Z[top].max() + 0.6 * BROW['high'] < Z[np.abs(turn - 90) < 25].max() < Z[top].max() + 1.2 * BROW['high']
    low = (turn > 190) & (turn < 350); assert np.allclose(W[low], bare[low]) and np.allclose(W[e > near.ORBIT_OUT[1] + 0.01], V[e > near.ORBIT_OUT[1] + 0.01])


def test_a_brow_is_round_from_the_rim_itself_on():
    """the opening's rim lies a little inside the eye's own circle; begun at the circle the brow had a step under its edge, and dark stitches in it"""
    C, V, e, turn, r, rise = ring(); q = np.radians(90.0); rho = np.r_[np.arange(0.93, 1.0, 0.018), np.arange(1.0, 1.1, 0.02)]; t = np.radians(np.arange(0, 360, 5)); P = np.concatenate([np.stack([a * np.cos(t), a * np.sin(t), 0 * t], 1) for a in rho] + [V[e > 1.12] / r]) * r
    W, _ = near.orbit_skin(C, P, np.ones(len(P), bool), brow=BROW, N=np.tile([0, 0, 1.0], (len(P), 1))); mid = [k * len(t) + 18 for k in range(len(rho))]; Y, Z = W[mid, 1] / r, W[mid, 2] / r; steep = np.degrees(np.arctan2(np.diff(Y), np.diff(Z)))      # along the brow's middle, from the rim up: how far the skin has turned
    assert (np.diff(steep) > -4).all() and steep[0] < 30 and (np.diff(Z) > 0).all()


def test_a_brow_on_the_roofs_edge_is_a_ridge_on_the_roof():
    """a cowfish's eye stands at the edge of the flat roof of its box: skin only pushed outward there was a loose sheet over the eye, dented in the middle"""
    C, V, e, turn, r, rise = ring(); V = V.copy(); a = np.abs(turn - 90); roof = a < 60; q = (e - 1)[roof]; fall = np.cos(np.radians(a[roof] * 1.5)); V[roof] = np.stack([np.cos(np.radians(turn[roof])) * (1 + q * (1 - fall)), np.sin(np.radians(turn[roof])) * (1 + q * (1 - fall)) + 0.03 * q, -q * fall], 1) * r
    N = np.tile([0, 0, 1.0], (len(V), 1)); N[roof] = np.stack([0 * fall, np.sin(fall * np.pi / 2), np.cos(fall * np.pi / 2)], 1); W, _ = near.orbit_skin(C, V, np.ones(len(V), bool), brow=BROW, N=N); mid = (a < 8) & (e > 1.05) & (e < 1.5)
    assert 0.12 * r < (W[mid, 1] - V[mid, 1]).max() < 1.1 * BROW['high'] * r and (W[mid, 2] - V[mid, 2]).max() > 0.2 * r      # up off the roof as far as it is thick (it stood up more than twice that, a lump beside the horn), and out over the eye


def test_a_brows_words_are_known(tmp_path):
    import glob, json, os, pytest; from creature_maker.record import adapt
    D = json.load(open(sorted(glob.glob(os.path.join(os.path.dirname(__file__), '..', 'records', '*.json')))[0])); p = str(tmp_path / 'r.json')
    def said(brow): D['record']['eye'] = dict(D['record'].get('eye') or {}, brow=brow); json.dump(D, open(p, 'w')); return adapt(p)['eye']['brow']
    assert said(dict(BROW, _origin='read on photos')) == BROW
    with pytest.raises(ValueError): said(dict(up=1))
