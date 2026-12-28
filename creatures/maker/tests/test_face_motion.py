"""The face at work (faces thread, 23 Dec 2026): the skin over the upper jaw unfolds below the preorbital and leaves what lies on that bone alone, the lips do not cut into each
other at the corner, the throat hangs in one line behind the chin, the jaw muscle swells, and the export says where the water goes in and out. Each with its planted fault."""
import json
import numpy as np
import pytest

from creature_maker import head_clip as HC, pose, pose_head as H, rig
from creature_maker.record import adapt
from test_maker import TREV, _cage



@pytest.fixture(scope='module')
def fish(tmp_path_factory):
    C, V, rec, form, B = _cage(json.load(open(TREV)), tmp_path_factory.mktemp('face'), 'face'); return dict(C, bones=rec['bones'], head_end=rig.head_end(rec)), V, rec, form


def test_the_skin_on_the_bone_stays(fish):
    """above the preorbital's edge no skin goes with the upper jaw (a stripe under the eye does not kink); the old band (planted: dragged_cheek) took it along."""
    C, V, rec, _ = fish; wm, wp, L = H.upper_jaw_rig(C, V, rec); skin = np.array(sorted(set(v for f, t in zip(C['faces'], C['ftag']) if t in ('body', 'mouth', 'eye') for v in f) - pose.eye_held(C)))
    x, y = V[skin, 0], V[skin, 1]; eye = rec['eye']; r = eye['d'] / 2; near = skin[(x > eye['x'] - 3 * r) & (x < eye['x'] + r) & (y > H.sheath_line(L, rec, x) + 0.008)]; assert len(near) > 3
    sw = lambda W: float((W[0] + W[1] + W[2]['corner'])[near].max()); assert sw((wm, wp, L)) < 0.02 < 0.05 < sw(H.upper_jaw_rig(dict(C, rig_fault='dragged_cheek'), V, rec)), (sw((wm, wp, L)), sw(H.upper_jaw_rig(dict(C, rig_fault='dragged_cheek'), V, rec)))


def test_the_floor_hangs_in_one_line(fish):
    """GP3, read along the skin: no dent behind the chin with the mouth open, nor in a strike with the throat's own drop on top; planted: the floor held by the jaw."""
    C, V, rec, _ = fish; assert pose.stress(C, V, rec, gape_steps=[], flare_steps=())['GP3_pass']; assert not pose.stress(dict(C, rig_fault='jaw_floor'), V, rec, gape_steps=[], flare_steps=())['GP3_pass']


def test_the_cheek_muscle_swells(fish):
    """it stands out by CHEEK_SWELL at a hard bite, sinks when stretched, and nothing outside the cheek stirs."""
    C, V, rec, form = fish; from creature_maker.face import cheek_of
    c, r = cheek_of(rec); P = np.array([[c[0], c[1], form.half_width(c[0]) if hasattr(form, 'half_width') else np.interp(c[0], *np.array(rec['outline']['hw']).T)]]); d = lambda k: float(HC.cheek_move(rec, P, k)[0, 2] - P[0, 2])
    assert abs(d(1) - HC.CHEEK_SWELL) < 1e-6 and d(-0.7) < 0; far = V[np.abs(V[:, 0] - c[0]) > 3 * r[0]]; assert np.abs(HC.cheek_move(rec, far, 1) - far).max() < 1e-5


def test_the_water_goes_in_at_the_mouth(fish):
    """extras.head_motion.water: the opening grows with the gape and moves forward and down, the slit lies behind it on the side."""
    C, V, rec, _ = fish; X = HC.extras(rec, rig.bones(C, V, rec), HC.reach(C, rec), 1.0, C, V); m = np.array(X['water']['mouth_m']); g = X['water']['gill_m']
    assert (np.diff(m[:, 2]) > 0).all() and m[-1, 2] > 0.4 * np.radians(rec['gape_deg']) * (rec['mouth']['line'][-1][0] - rec['mouth']['line'][0][0]) and m[-1, 1] < m[0, 1] and m[-1, 0] <= m[0, 0] + 0.01
    assert g[0] > m[0, 0] + 0.1 and g[2] > 0.02 and 'water' not in HC.extras(rec, rig.bones(C, V, rec), HC.reach(C, rec), 1.0)


def test_each_tooth_has_its_own_socket():
    """fangs do not grow through each other, and nothing too small to be told from its neighbour is built (cage/teeth.py). Planted: CROWDED"""
    from creature_maker.cage import teeth as T
    S = [(0.04, 0.0, 0.016, 0.72, 0.0, 12.0, 'fang'), (0.09, 0.0, 0.0136, 0.72, 0.0, 8.0, 'fang'), (0.14, 0.0, 0.007, 0.8, -5.0, 0.0, None), (0.5, 0.0, 0.005, 0.8, 0.0, 0.0, None), (0.3, 0.004, 0.001, 0.9, 0.0, 0.0, None)]
    def gap(R): return min((b[0] - a[0]) * 0.1 / (0.5 * (a[2] * a[3] + b[2] * b[3])) for a, b in zip(sorted(R), sorted(R)[1:]))
    st = dict(too_small=0, no_room=0); R = T.socketed(S, 0.1, 1.0, st)
    assert gap(R) > 1.1 and st['too_small'] == 1 and max(r[0] for r in R) == 0.5, (R, st)
    T.CROWDED = True
    try: assert gap(T.socketed(S, 0.1, 1.0, dict(too_small=0, no_room=0))) < 0.7
    finally: T.CROWDED = False


def test_a_fang_tapers_from_the_gum(monkeypatch):
    """a canine narrows evenly to its end, a biting tooth stays stout (cage/teeth.py). Planted: the canine with the biting teeth's outline, the snapper's four pegs of 24 Dec."""
    from creature_maker.cage import teeth as T
    J = dict(rows=[dict(n=5, len=0.3, lean=0, **{'from': 0.2, 'to': 0.8})], canines=[dict(at=0.05, len=0.6, curve=0, lean=20)]); K = [q[6] for q in T._slots(J, lambda t: 1.0, {}, 12.0)]; assert K.count('fang') == 1 and K[0] == 'fang'      # (told by what it is, not by its hook: one that points forward is a fang too)
    def width(fang, at):
        P = np.array(T.cone(np.zeros(3), np.array([0, 1.0, 0]), np.array([1.0, 0, 0]), 1.0, 0.2, 0.0, 6, fang)[0]); h = np.unique(P[:, 1].round(6)); return np.interp(at, h, [np.ptp(P[np.isclose(P[:, 1], y, atol=1e-5), 2]) for y in h]) / np.ptp(P[P[:, 1] < 0, 2])
    ok = lambda: width(True, 0.5) < 0.7 and width(True, 0.8) < 0.4 and width(True, 0.2) > 0.8
    assert ok() and width(False, 0.45) > 0.85
    monkeypatch.setattr(T, 'FANG', T.BLUNT); assert not ok()


def test_an_incisor_is_square_ended_and_flat(monkeypatch):
    """a record row with crown 'incisor' gives flat plates as wide near their end as at the gum, in one even edge (cage/teeth.py INCISOR). Planted: drawn as the cones they were on 24 Dec, a sergeant major with
    a shark's mouth."""
    from creature_maker.cage import teeth as T
    def shape():
        P = np.array(T.cone(np.zeros(3), np.array([0, 1.0, 0]), np.array([1.0, 0, 0]), 1.0, 0.5, 0.0, 4, False, 'incisor')[0]); w = lambda y0, y1, k: np.ptp(P[(P[:, 1] > y0) & (P[:, 1] < y1), k])
        return w(0.75, 0.97, 2) / w(-1, 0, 2), w(-1, 0, 0) / w(-1, 0, 2)
    a, b = shape(); assert a > 0.8 and b < 0.6, (a, b)
    R = lambda **k: dict(mouth=dict(seam=[[8.0 * t, -2.0 * t * t, 0.0] for t in np.linspace(0, 1, 8)]), teeth=dict(jaws=dict(up=dict(rows=[dict(n=20, len=0.3, wid=0.6, lean=0, **{'from': 0.04, 'to': 0.8}, **k)], canines=[]))))
    spread = lambda **k: np.std([q[2] for q in T.slots(R(**k), True, 12.0)]); assert spread(crown='incisor') < 0.6 * spread()
    monkeypatch.setattr(T, 'INCISOR', T.BLUNT); assert shape()[0] < 0.8


def test_a_rows_tallest_teeth_stand_in_front(monkeypatch):
    """a lower jaw is thin at its tip and deep at the cheek; its biting teeth are tallest in front all the same (cage/teeth.py: one size a row). Planted: each by the depth under it (24 Dec)."""
    from creature_maker.cage import teeth as T
    x = np.linspace(0, 1, 8); R = dict(mouth=dict(seam=[[8.0 * t, -2.0 * t * t, 0.0] for t in x]), jaw=dict(dentary=[[8.0 * t, -2.0 * t * t - 0.3 - 2.5 * t] for t in x]),
             teeth=dict(jaws=dict(lo=dict(rows=[dict(n=20, len=0.3, wid=0.6, lean=0, **{'from': 0.04, 'to': 0.8})], canines=[]))))
    def lead(): S = sorted(T.slots(R, False, 12.0), key=lambda q: q[0]); h = [q[2] for q in S]; k = len(h) // 3; return np.mean(h[:k]) / np.mean(h[-k:])
    assert lead() > 1.1, lead()
    monkeypatch.setattr(T, 'LOCAL', True); assert lead() < 1.0


def test_a_row_is_filled_by_its_teeth_whatever_their_size(monkeypatch):
    """a style may draw teeth stouter: a row then holds as many as fit, side by side, with room between them everywhere and no hole as wide as two teeth (cage/teeth.py PITCH, STAGGER); a villiform band
    behind the biting row is not drawn as teeth. Planted: teeth thrown off their places by a share of the row's whole spacing (24 Dec, a clownfish's clusters)."""
    from creature_maker.cage import teeth as T
    seam = [[8.0 * t, -2.0 * t * t, 0.0] for t in np.linspace(0, 1, 8)]
    row = lambda n, ln, a, inn=0.0: dict(n=n, len=ln, wid=0.6, lean=0, **{'from': a, 'to': 0.8, 'in': inn})
    def gaps(widK, n=20):
        R = dict(mouth=dict(seam=seam), teeth=dict(widK=widK, jaws=dict(up=dict(rows=[row(n, 0.6, 0.04), row(36, 0.12, 0.04, 0.25)], canines=[]))))
        S = sorted(T.slots(R, True, 12.0)); assert all(q[1] == 0 for q in S); w = np.array([q[3] * q[2] for q in S]) / 12.0; p = np.array([q[0] for q in S]); return len(S), (np.diff(p) - 0.5 * (w[1:] + w[:-1])) / w.mean()
    a, b = gaps(1.5), gaps(2.5); assert a[0] > b[0] >= 5 and gaps(1.5, 6)[0] == 6      # stouter: fewer; never more than the record's
    assert all(g.min() > 0 and g.max() < 2.0 for _, g in (a, b)), (a, b)      # (where one tooth is shed)
    monkeypatch.setattr(T, 'SHED', 0.0); a, b = gaps(1.5), gaps(2.5); assert all(g.min() > 0 and g.max() < 1.3 for _, g in (a, b)), (a, b)
    monkeypatch.setattr(T, 'STAGGER', 2.5); assert gaps(1.5)[1].min() < 0
