"""A clear ball as high as the record says, the shine out of a pupil's depth, and the raised grains of a skin without scales (a longhorn cowfish's face, 30 Dec 2026)."""
import copy, json, os
import numpy as np
import pytest
from creature_maker.cage.eye import cap, dome_mesh, frame, plain_dome, redome, IRIS_OVER
from creature_maker.coat import skin
from creature_maker.eye_look import maps as M
from creature_maker.record import adapt

REC = os.path.join(os.path.dirname(__file__), '..', 'records', 'lactoria_cornuta.json')


def ball(rise, r=0.05, n=(0.2, 0.1, 0.97), rows=9, m=32):      # a dome as cage/eye.dome_mesh lays it, its top last
    n = np.array(n) / np.linalg.norm(n); a = np.cross([0, 1, 0], n); a /= np.linalg.norm(a); b = np.cross(n, a); c = np.array([0.15, 0.2, 0.1]); seat = -0.004; V, UV, N = [], [], []
    for t in np.r_[np.repeat(np.linspace(1, 0, rows)[:-1], m), 0]:
        th = 2 * np.pi * len(V) / m; d = np.cos(th) * a + np.sin(th) * b; z, out = cap(np.array(t * IRIS_OVER), rise); out = min(float(out), 1.0); V.append(c + n * seat + r * (t * IRIS_OVER * d + z * n)); UV.append([0.5 + t / 2 * np.cos(th), 0.5 + t / 2 * np.sin(th)]); N.append(n * np.sqrt(1 - out ** 2) + d * out)
    return dict(c=c.tolist(), n=n.tolist(), r=r, optics=dict(iris_seat=seat), shells=dict(dome=dict(V=np.array(V).tolist(), UV=UV, N=np.array(N).tolist())))


def test_a_finished_eye_gets_the_height_its_record_asks_for_and_keeps_its_foot():
    e, want = ball(0.38), ball(0.62); redome(e, 0.62); d, w = e['shells']['dome'], want['shells']['dome']
    assert np.abs(np.subtract(d['V'], w['V'])).max() < 1e-9 and np.abs(np.subtract(d['N'], w['N'])).max() < 1e-6      # the same ball as one laid that high from the start
    was = ball(0.38)['shells']['dome']; assert np.linalg.norm(np.subtract(d['V'], was['V']), axis=1)[-1] == pytest.approx(0.24 * 0.05, rel=1e-6)      # (and it did move: its top by the difference)
    once = copy.deepcopy(e); redome(e, 0.62); assert e == once      # said twice, laid once


def test_level_0_has_the_same_ball_with_few_points():
    """level 0's eye was the flat iris shell, and the engine drew it as if it stood as high as the ball: from ahead the pupil slid under the front of the rim (1 Jan 2027, every fish)."""
    from creature_maker.checks import EYE_TRIS_MAX
    for n in ((0.2, 0.1, 0.97), (0.5, 0.15, -0.85)):
        e = ball(0.62, n=n); q = np.linspace(-np.pi, np.pi, 181); rho = e['r'] * (1 + 0.06 * np.cos(2 * q)); loop = dict(dense=(q, rho, 0 * q, None), ph=q[:-1:6], rho=rho[:-1:6])
        d = dome_mesh(e, loop, 0.62); m = plain_dome(d); V, N, UV = (np.array(m[k]) for k in ('V', 'N', 'UV')); F = np.array(m['F']); D = np.array(d['V']); ax = np.array(e['n']); c = np.array(e['c'])
        assert len(F) <= EYE_TRIS_MAX and np.abs(np.linalg.norm(N, axis=1) - 1).max() < 1e-9
        assert (np.einsum('ij,ij->i', np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), N[F[:, 0]]) > 0).all()      # its faces look out, on either side of the head
        mid = np.concatenate([V, V[F].mean(1), (V[F] + V[np.roll(F, 1, 1)]).reshape(-1, 3) / 2]); uv = np.concatenate([UV, UV[F].mean(1), (UV[F] + UV[np.roll(F, 1, 1)]).reshape(-1, 2) / 2])
        t = 2 * np.hypot(*(uv - 0.5).T) * IRIS_OVER; up = ((mid - c) @ ax - e['optics']['iris_seat']) / e['r']; want = np.array([float(cap(np.array(min(x, IRIS_OVER)), 0.62)[0]) for x in t])
        assert np.abs(up - want).max() < 0.13      # the surface is where the engine takes it to be: on the ball, within an eighth of the eye's radius (the flat shell: .62 off in the middle)
        assert np.abs(V[:24] - np.array([D[:64][int(i * 64 / 24)] * (1 - i * 64 / 24 % 1) + D[(int(i * 64 / 24) + 1) % 64] * (i * 64 / 24 % 1) for i in range(24)])).max() < 1e-12      # its foot is the near ball's own: no gap to the skin


def test_a_record_says_how_high_the_ball_stands_and_nonsense_is_refused(tmp_path):
    R = json.load(open(REC)); at = tmp_path / 'record.json'; said = lambda: (at.write_text(json.dumps(R)), adapt(str(at)))[1]
    R['record']['eye'].pop('dome', None); R['record']['scales'].pop('granules', None); a = said(); assert 'dome' not in a['eye'] and 'granules' not in a['scales']      # unsaid, nothing changes
    R['record']['eye']['dome'] = 0.62; R['record']['scales']['granules'] = dict(size=0.008, high=1.3, pale=0.4, _origin='x'); a = said(); assert a['eye']['dome'] == 0.62 and a['scales']['granules'] == dict(size=0.008, high=1.3, pale=0.4)
    for where, word in (('eye', dict(dome=1.4)), ('eye', dict(dome=0.05)), ('scales', dict(granules=dict(high=1.0))), ('scales', dict(granules=dict(size=0.008, colour=1)))):
        keep = copy.deepcopy(R['record'][where]); R['record'][where].update(word)
        with pytest.raises(ValueError): said()
        R['record'][where] = keep


def test_grains_lie_close_none_alike_and_leave_the_coat_as_light_as_it_was():
    size = 0.008; g = np.stack(np.meshgrid(np.arange(300) / 1500, np.arange(300) / 1500, indexing='ij'), -1).reshape(-1, 2); P = np.c_[g, 0.1 + 0.2 * g[:, 0]]; up, tip = skin.granules(P, size)
    assert abs(up.mean()) < 0.02 and up.max() > 0.6 and abs(tip.mean() - skin.TIPS) < 0.03 and tip.min() >= 0 and tip.max() <= 1
    U = up.reshape(300, 300); I = U[1:-1, 1:-1]; top = (I > 0.1) & np.all([I >= U[1 + a:299 + a, 1 + b:299 + b] for a in (-1, 0, 1) for b in (-1, 0, 1)], 0); many = top.sum() / (0.2 ** 2 * np.sqrt(1.04) / size ** 2); high = I[top]
    assert 0.35 < many < 1.1 and high.std() / high.mean() > 0.25      # about one to a grain's width, and of uneven height
    assert (tip[up > 0.6] > 0.9).all() and (tip[up < 0.0] == 0).all()      # the pale is on the tops and nowhere else


def test_a_pupil_shines_from_its_depth_and_its_edge_stays_dark():
    x, y, s, th = M.grid(256); q = s / 0.5; said = dict(rgb='#1b4a9e', much=0.32); D = M.shine_back(said, x, y, q); L = D @ np.array([0.2126, 0.7152, 0.0722])
    assert D[..., 2].max() > 2 * D[..., 0].max() and L[q < 0.5].mean() > 6 * L[(q > 0.9) & (q < 1)].mean() and np.abs(L[q >= 1]).max() < 1e-9      # its own colour, gone before the edge, none outside
    assert L[(q < 0.5) & (y < 0)].mean() > 1.1 * L[(q < 0.5) & (y > 0)].mean()      # from under the middle
    assert np.allclose(M.shine_back(dict(said, much=0.64), x, y, q), 2 * D)
    for bad in (dict(much=1), dict(rgb='#1b4a9e', bright=2)):
        with pytest.raises(ValueError): M.shine_back(bad, x, y, q)
