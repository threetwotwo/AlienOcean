"""mouths that are not a snapper's: falling steeply from the tip, right under a big eye, or tiny on a long snout (25 Dec 2026: flashlight fish, glassy
sweeper, barracuda, Moorish idol and filefish laid no lips, and their skin crossed itself as the mouth opened)."""
import copy, json
import numpy as np
import pytest
from test_maker import REC, _cage, _plain


def test_the_jaw_hangs_behind_the_mouths_corner(tmp_path):
    """a record whose joint lies between the lips (its skeleton from before the mouth was measured) gets it behind the corner, said in DEFAULTS; one behind the corner is kept."""
    from creature_maker.record import adapt
    raw = json.load(open(REC)); seam = np.array(raw['record']['mouth']['seam'], float); tip, cor = seam[0], seam[-1]; f = None
    def joint(at):
        r = copy.deepcopy(raw); r['record'].setdefault('skeleton', {})['jawJoint'] = [float(v) for v in tip + at * (cor - tip)] + [3.0]
        p = str(tmp_path / 'j.json'); json.dump(r, open(p, 'w')); out = adapt(p); ml = np.array(out['mouth']['line']); u = ml[-1] - ml[0]; return float((np.array(out['jaw_joint']) - ml[0]) @ u / (u @ u))
    assert joint(0.45) == pytest.approx(1.2, abs=0.03) and joint(0.75) == pytest.approx(1.2, abs=0.03)
    assert joint(1.05) == pytest.approx(1.05, abs=0.03) and joint(1.6) == pytest.approx(1.6, abs=0.03)


def test_the_ways_out_from_a_lip_start_on_the_lip(tmp_path):
    """between two columns too: read off as angle and radius apart they swung up to 1.2 lip heights off a steep lip beside the tip."""
    from creature_maker.cage.mouth import lip_ways, WAYS
    B = _plain(tmp_path)[4]; M = B.mouth; L = np.array(M.LIP3); n = M.jr
    for up, cols in ((True, np.arange(n + 1)), (False, np.arange(M.N // 2, n - 1, -1))):
        k = len(cols) - 1; PS = lip_ways(B, np.linspace(0, k, WAYS * k + 1), up)[1][:, 0]; q = L[cols]
        t = np.linspace(0, 1, 60)[:, None, None]; line = (q[:-1] * (1 - t) + q[1:] * t).reshape(-1, 3)
        off = np.linalg.norm(PS[:, None] - line[None], axis=2).min(1); assert off.max() < 0.25 * float(B.form.LIPS['up'][0][1]), off.max()


def test_a_steep_mouth_keeps_its_head_ring_off_the_eye(tmp_path):
    """the head ring over the snout goes round the eye: it is held back only where a column passes the lips themselves. (Held by the lip point of the same number,
    it ran 0.5 % SL inside the eye of this record: the proof fish with its eye further forward and its mouth line half as steep again.)"""
    from creature_maker.record import adapt
    from creature_maker.form import Form
    from creature_maker.chart import Chart
    from creature_maker.cage import CageBuilder, mouth, eye
    raw = json.load(open(REC)); S = raw['record']['mouth']['seam']; x0, y0 = S[0]; raw['record']['skeleton']['eye']['u'] *= 0.55
    raw['record']['mouth']['seam'] = [[x, y0 + 1.5 * (y - y0) - 0.5 * (x - x0)] for x, y in S]; p = str(tmp_path / 's.json'); json.dump(raw, open(p, 'w'))
    rec = adapt(p); form = Form(rec); B = CageBuilder(form, Chart(form), rec); B.blk = eye.blocks(B); mouth.plan(B); M, T = B.mouth, B.T
    P = np.array([form.loft_point(np.array([M.XK[j]]), np.array([T.TH[j]]))[0] for j in range(T.NT)])
    assert (np.hypot(P[:, 0] - form.ex, P[:, 1] - form.eyy) - form.er).min() > 0.004


def test_turned_quads_are_righted():
    """a ring stack with inner points thrown across their neighbours comes back with no quad turned, its ends untouched."""
    from creature_maker.cage.mouth import untangle, quads
    a = -2 * np.pi * np.arange(24) / 24; G = np.array([r * np.c_[np.cos(a), np.sin(a)] for r in (1.0, 1.3, 1.6, 1.9, 2.2)])
    if (quads(G) <= 0).all(): G = G[:, ::-1]
    assert (quads(G) > 0).all(); H = G.copy(); H[2, 5] = G[1, 7]; H[1, 12] = G[3, 12]; assert (quads(H) <= 0).any()
    R, bad = untangle(H, np.zeros(24, bool)); R = np.array(R); assert bad == 0 and (quads(R) > 0).all() and np.array_equal(R[0], G[0]) and np.array_equal(R[-1], G[-1])


def test_a_small_mouth_leaves_a_long_throat_alone(tmp_path, monkeypatch):
    """the upper jaw's bones let go of the mouth's wall with its distance from the lips, not ring by ring alone. Planted: ring by ring alone."""
    from creature_maker import pose_head
    raw = json.load(open(REC)); raw['record']['jaw'] = dict(maxKnob=[3.0, 4.0, 3.0], maxilla=[[3.5, 3.4, 3.0], [8.0, 2.8, 6.0], [13.0, 1.2, 8.0], [17.0, -0.8, 9.0]], linkage=dict(gape=30))
    C, V, rec, form, B = _cage(raw, tmp_path, 'throat'); O = C['openings']; ml = np.array(rec['mouth']['line']); size = np.ptp(ml[:, 0]); row = O['cavity_rows'][O['mouth_lining_rows'] + 1]
    def share(k):
        monkeypatch.setattr(pose_head, 'WALL_FAR', k); uj = pose_head.upper_jaw_rig(C, V, rec); return float((uj[0] + uj[1] + uj[2]['corner'])[row].max())
    at = float((V[row, 0].min() - ml[:, 0].max()) / size); assert at > 0 and share(1e9) > 0.0 and share(0.99 * at) == 0.0
