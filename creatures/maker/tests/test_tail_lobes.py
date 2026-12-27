"""The two lobes of a tail differ (fins.uneven): an outline averaged over many photos comes out mirrored, and no living fish's tail is (27 Dec, Gary: "tails are rarely perfectly mirrored")."""
import numpy as np
from creature_maker import fins


def fork(n=60, tip=(0.30, 0.16), foot=0.14, root=0.03):
    """a forked tail, mirrored: lower lobe to upper."""
    a = np.array([[0.0, root], [0.06, root + 0.012], [0.18, 0.105], tip, [0.26, 0.10], [0.18, 0.04], [foot, 0.0]]); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(a, axis=0), axis=1))]; q = np.linspace(0, s[-1], n); up = np.stack([np.interp(q, s, a[:, k]) for k in (0, 1)], -1)
    return np.vstack([up * (1, -1), up[::-1][1:]])


def lobes(E):
    """each lobe's length from the root and its angle off straight back (degrees): upper, lower."""
    r = np.linalg.norm(E, axis=1); up = E[:, 1] > 0; i, j = int(np.argmax(np.where(up, r, 0))), int(np.argmax(np.where(up, 0, r))); return r[i], r[j], np.degrees(np.arctan2(E[i, 1], E[i, 0])), -np.degrees(np.arctan2(E[j, 1], E[j, 0]))


def off_mirror(E): M = E * (1, -1); return np.linalg.norm(E[:, None] - M[None], axis=-1).min(1).max()


def test_no_tail_is_its_own_mirror_image():
    E = fork(); root = np.zeros(2); assert off_mirror(E) < 1e-9; O = fins.uneven(E, root); up, low, a, b = lobes(O)
    assert off_mirror(O) > 0.015 and 1.03 < up / low < 1.12 and 5 < b - a < 11, (off_mirror(O), up / low, a, b)
    assert off_mirror(fins.uneven(E, root, False)) < 1e-9      # planted: as the average has it


def test_the_record_says_how_its_species_differs_and_the_stalk_is_left_alone():
    E = fork(); root = np.zeros(2); O = fins.uneven(E, root, dict(long=1.1, lean=5.0, fork=0.0, blunt=0.0)); up, low, a, b = lobes(O); assert abs(up / low - 1.1) < 0.02 and abs(a - b - 10) < 1.5
    near = lambda P: P[np.linalg.norm(P, axis=1) < 0.05]; d = np.linalg.norm(near(O)[:, None] - fins.uneven(E, root, False)[None], axis=-1); assert np.abs(np.interp(0.03, near(O)[near(O)[:, 1] > 0][::-1, 0], near(O)[near(O)[:, 1] > 0][::-1, 1]) - (0.03 + 0.006)) < 0.002, d.min(1).max()


def test_the_lower_lobe_ends_blunt_and_the_upper_one_sharp():
    def turn(P, up):      # how much of the outline lies within 0.02 of the tip: a sharp tip has little width there
        r = np.linalg.norm(P, axis=1) * (P[:, 1] > 0 if up else P[:, 1] < 0); t = P[int(np.argmax(r))]; q = P[np.abs(np.linalg.norm(P - t, axis=1) - 0.02) < 0.0025]; return np.linalg.norm(q[:, None] - q[None], axis=-1).max()
    O = fins.uneven(fork(), np.zeros(2), dict(long=1.0, lean=0.0, fork=0.0, blunt=1.0)); assert turn(O, False) > 1.15 * turn(O, True), (turn(O, False), turn(O, True))


def test_a_round_lobe_is_not_cut_off_in_straight_pieces():
    """a tail's rays end closer together where its margin turns (fins.margin_row turned): the sharpest corner left in what is drawn. Planted: evenly by length, as it was."""
    a = np.linspace(np.pi, 0, 60); lobe = np.vstack([np.stack([np.linspace(0, 0.05, 80), np.full(80, 0.004)], -1), np.stack([0.05 + 0.004 * np.sin(a), -0.004 * np.cos(a)], -1)[1:], np.stack([np.linspace(0.05, 0, 80), np.full(80, -0.004)], -1)[1:]]); O = fins.resample(lobe, fins.EDGE_FINE)
    def corner(share): P = fins.margin_row(O, fins.EDGE_RAYS, share); d = np.diff(P, axis=0); a = np.arctan2(d[:, 1], d[:, 0]); return np.degrees(np.abs(np.angle(np.exp(1j * np.diff(a))))).max()
    assert corner(fins.TIP_SHARE) < 35 < 60 < corner(0.0), (corner(fins.TIP_SHARE), corner(0.0))


def test_a_lobes_front_edge_turns_into_its_tip_without_a_corner():
    """... and the rows of a tail's card lie closer together toward its tips (fins.TAIL_ROWS): the front edge is its first ray, drawn through the rows. Planted: seven even rows, as every other fin has."""
    q = np.linspace(0, 1, 2000); edge = np.stack([0.055 * q, 0.02 * q - 0.006 * np.clip((q - 0.75) / 0.25, 0, 1) ** 2], -1)      # (straight for three quarters of the way, then it curves in to the tip)
    def off(rows): r = np.asarray(rows); P = np.stack([np.interp(r, q, edge[:, k]) for k in (0, 1)], -1); s = np.interp(q, r, P[:, 1]); return np.abs(s - edge[:, 1]).max()
    assert off(fins.TAIL_ROWS) < 0.5 * off(np.linspace(0, 1, fins.EDGE_ROWS + 1)) and np.all(np.diff(fins.TAIL_ROWS) > 0) and fins.TAIL_ROWS[0] == 0 and fins.TAIL_ROWS[-1] == 1, (off(fins.TAIL_ROWS), off(np.linspace(0, 1, 7)))
