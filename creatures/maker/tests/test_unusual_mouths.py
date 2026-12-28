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


def test_a_great_eyes_skin_joins_the_gill_cover(tmp_path):
    """the eye's patch of a great-eyed fish reaches down to the gill slit: its skin hangs on the cover's edge, not on the body's lip under the cover (25 Dec: a dark slit up a glassy sweeper's cheek)."""
    from creature_maker.record import adapt
    from creature_maker.form import Form
    from creature_maker.chart import Chart
    from creature_maker.cage import build_cage
    raw = json.load(open(REC)); E = raw['record']['skeleton']['eye']; E['R'] *= 1.3; E['orbitR'] *= 1.3; E['y'] -= 8; E['u'] += 3; p = str(tmp_path / 'e.json'); json.dump(raw, open(p, 'w'))
    rec = adapt(p); form = Form(rec); B = build_cage(form, Chart(form), rec); own = [set(f) for f, t in zip(B.mesh.faces, B.mesh.ftag) if t in ('eye', 'mouth')]
    cover, lip = ({int(v) for s in B.gill.slits for v in s[k]} for k in 'AB')
    assert sum(bool(f & cover) for f in own) >= 2, 'the eye of this record does not reach the slit: the test tests nothing'
    assert not any(f & lip for f in own)


def test_minute_teeth_are_a_band_not_needles(monkeypatch):
    """a row with crown 'villiform' has no solids and is handed to the lining's map; the canines beside it stay."""
    from creature_maker.cage import teeth as T
    row = dict(n=20, len=0.3, wid=0.1, lean=0, **{'from': 0.04, 'to': 0.85, 'in': 0.0}); seam = [[8.0 * t, -2.0 * t * t, 0.0] for t in np.linspace(0, 1, 8)]
    R = lambda **k: dict(mouth=dict(seam=seam), teeth=dict(jaws=dict(up=dict(rows=[dict(row, **k)], canines=[dict(at=0.05, len=1.2)]), lo=dict(rows=[dict(row, **k)]))))
    v = R(crown='villiform'); assert len(T.slots(v, True)) == 1 and T.slots(v, False) == [] and T.bands(v) == dict(up=[(0.04, 0.85)], lo=[(0.04, 0.85)])
    n = len(T.slots(R(), False)); assert 17 < n < 20; monkeypatch.setattr(T, 'SHED', 0.0)      # (a tooth or two shed)
    assert len(T.slots(R(), False)) == 20 and T.bands(R()) == dict(up=[], lo=[])


def test_a_light_organ_is_a_bean():
    """a hand's fifteen clicks become a smooth closed curve of the same area and middle, with no corner."""
    from creature_maker.light_organ import bean
    a = 2 * np.pi * np.arange(15) / 15; rng = np.random.default_rng(3); E = np.c_[9 * np.cos(a), 3 * np.sin(a)] * (1 + 0.12 * rng.uniform(-1, 1, (15, 1))) + [20, -9]
    def corner(P): d = np.roll(P, -1, 0) - P; h = np.unwrap(np.arctan2(d[:, 1], d[:, 0])); return np.degrees(np.abs(np.diff(h))).max()
    area = lambda P: abs(P[:, 0] @ np.roll(P[:, 1], -1) - P[:, 1] @ np.roll(P[:, 0], -1)) / 2
    S = bean(E, 120); assert corner(S) < 20 < 30 < corner(E) and abs(area(S) / area(E) - 1) < 0.02 and np.linalg.norm(S.mean(0) - [20, -9]) < 0.8


def test_a_light_organ_moves_with_the_skin_it_sits_on():
    """its front end follows the cheek the jaws push out, its rear the still skin behind; with everything moving alike it moves alike."""
    from creature_maker.light_organ import ride
    x, y = np.meshgrid(np.linspace(-2, 2, 60), np.linspace(-1, 1, 30)); V = np.c_[x.ravel(), y.ravel(), 0 * x.ravel()]
    a = 2 * np.pi * np.arange(24) / 24; o = dict(V=np.c_[np.cos(a), 0.4 * np.sin(a), 0 * a + 0.05], r=0.7); w = ride(o, V); assert np.allclose(w.sum(1), 1)
    m = w @ (V[:, 0] < 0).astype(float); assert m[12] > 0.95 and m[0] < 0.05 and np.abs(np.diff(m)).max() < 0.5
