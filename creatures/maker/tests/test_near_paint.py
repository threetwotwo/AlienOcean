"""The close-up level's points slide along the skin as they are laid on the form; the coat stays where it was painted (cage/near.py paint_stays)."""
import numpy as np
from creature_maker.cage import near


def sheet(xs, ys, z=0.0):      # a flat sheet of quads, its map with cells of one size whatever their width on the skin
    n, m = len(xs), len(ys); V = np.array([[x, y, z] for y in ys for x in xs]); F = [[j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i] for j in range(m - 1) for i in range(n - 1)]
    U = [[[(i + a) / n, (j + b) / m] for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))] for j in range(m - 1) for i in range(n - 1)]; return V, F, U


def close_up():      # wide cells beside narrow ones, each cut in four, and the new points evened out as the level's are
    xs = np.cumsum([0, .04, .04, .004, .004, .04, .04]); ys = np.linspace(0, .1, 5); V0, F0, U0 = sheet(xs, ys); C = dict(faces=F0, uv=U0, ftag=['body'] * len(F0))
    half = lambda a: np.sort(np.r_[a, (a[1:] + a[:-1]) / 2]); V, F, _ = sheet(half(xs), half(ys)); n = len(xs) - 1; up = [(j // 2) * n + i // 2 for j in range(2 * len(ys) - 2) for i in range(2 * n)]
    U = [[[(i / 2 + a / 2) / len(xs), (j / 2 + b / 2) / len(ys)] for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))] for j in range(2 * len(ys) - 2) for i in range(2 * n)]
    x = V[:, 0].reshape(2 * len(ys) - 1, -1); x[:, 1:-1] = (x[:, :-2] + 2 * x[:, 1:-1] + x[:, 2:]) / 4; V[:, 0] = x.ravel(); return C, V0, V, F, U, up


def painted_at(C, V0, q):      # where on the sheet a place of the map was painted
    n = max(v for f in C['uv'] for u in f for v in [u[0]]); xs = np.unique(V0[:, 0].round(9)); ys = np.unique(V0[:, 1].round(9)); return np.c_[np.interp(q[:, 0], np.arange(len(xs)) / len(xs), xs), np.interp(q[:, 1], np.arange(len(ys)) / len(ys), ys)]


def test_a_mark_lies_where_it_was_painted_though_the_points_have_moved():
    C, V0, V, F, U, up = close_up(); off = lambda uv: max(np.linalg.norm(painted_at(C, V0, np.array(u, float)) - V[f][:, :2], axis=1).max() for f, u in zip(F, uv)); assert off(U) > 0.004      # as it was: the paint slid with the points
    uv, said = near.paint_stays(C, V0, V, F, U, ['body'] * len(F), up, np.ones(len(V), bool)); assert off(uv) < 2e-4 and said['short'] == 0 and said['left'] < 0.02 < said['slid']
    area = [0.5 * np.cross(np.r_[np.subtract(u[2], u[0]), 0], np.r_[np.subtract(u[3], u[1]), 0])[2] for u in uv]; assert min(area) > 0      # no face of the map turned over


def test_what_is_seated_by_hand_and_a_seam_keep_their_places():
    C, V0, V, F, U, up = close_up(); free = np.ones(len(V), bool); free[F[9]] = False; U = [[list(q) for q in u] for u in U]
    for k in range(3, len(F), 12): U[k] = [[a + 0.0, b + 2.0] for a, b in U[k]]      # (a column of cells on another sheet of the map: its corners have two places)
    uv, _ = near.paint_stays(C, V0, V, F, U, ['body'] * len(F), up, free); at = {w for k in range(3, len(F), 12) for w in F[k]} | set(F[9])
    for f, a, b in zip(F, uv, U):
        for w, p, q in zip(f, a, b):
            if w in at: assert np.allclose(p, q)
    assert any(not np.allclose(a, b) for a, b in zip(uv, U))


def test_near_a_slit_a_point_goes_only_part_of_the_way():      # (over a gill slit lies the map of the other shore: a triggerfish's slit took its paint from there and had a ragged edge, 28 Dec 2026)
    C, V0, V, F, U, up = close_up(); tags = ['body'] * len(F); whole, _ = near.paint_stays(C, V0, V, F, U, tags, up, np.ones(len(V))); half, said = near.paint_stays(C, V0, V, F, U, tags, up, np.full(len(V), 0.5))
    a, b, c = (np.array(q, float) for q in (U, half, whole)); assert np.allclose(b, (a + c) / 2) and np.abs(c - a).max() > 0.01 and said['short'] == said['of']


def test_a_point_on_a_crease_finds_its_way_over_it(monkeypatch):      # (at the root of a boxfish's tail the skin turns sharply; three points of a row stood still there while the rest went, and a round blue spot had teeth, 28 Dec 2026)
    def off(slide):
        C, V0, V, F, U, up = close_up(); fold = V0[3, 0]; rise = lambda x: 0.7 * np.abs(x - fold); V0[:, 2] = rise(V0[:, 0]); V[np.abs(V[:, 0] - fold) < 0.02, 0] += slide; V[:, 2] = rise(V[:, 0])
        uv, _ = near.paint_stays(C, V0, V, F, U, ['body'] * len(F), up, np.ones(len(V))); return max(np.linalg.norm(painted_at(C, V0, np.array(u, float)) - V[f][:, :2], axis=1).max() for f, u in zip(F, uv))
    slides = (-0.006, -0.003, 0.003, 0.006); assert max(map(off, slides)) < 4e-4
    monkeypatch.setattr(near, 'STUCK', np.inf); assert max(map(off, slides)) > 0.002      # as it was


def test_a_spot_over_the_middle_of_the_back_stays_round(monkeypatch):      # (the two flanks are two islands of the map; the points where they meet stayed while the rows beside them went, and a spot in the middle of a boxfish's forehead became a heart with a drip, 2 Jan 2027)
    C, V0, V, F, U, up = close_up(); two = lambda uv, at: [[[a, b + (2.0 if k >= at else 0.0)] for a, b in u] for k, u in enumerate(uv)]; C['uv'] = two(C['uv'], 12); U = two(U, 48); seam = set(np.nonzero(np.abs(V[:, 1] - 0.05) < 1e-9)[0]); assert len(seam) == 13
    def off():
        uv, _ = near.paint_stays(C, V0, V, F, U, ['body'] * len(F), up, np.ones(len(V))); assert all((np.array(u)[:, 1] >= 2).all() == (k >= 48) for k, u in enumerate(uv))      # (each corner on its own island)
        e = np.array([np.linalg.norm(painted_at(C, V0, np.array(u, float) - [0, 2.0 * (k >= 48)]) - V[f][:, :2], axis=1).max() for k, (f, u) in enumerate(zip(F, uv))]); return e.max()
    assert off() < 2e-4; monkeypatch.setattr(near, '_hem', lambda *a: {}); assert off() > 0.004      # as it was
