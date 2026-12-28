"""Side fins a record holds open (skeleton.pectoral.open): a fish that rows with them never folds them back (fins.paired_sheet, form.fin_lobe, checks PB, PF)."""
import json, os
import numpy as np
import pytest
from creature_maker import checks as K
from creature_maker.fins import PAIR_HUG, paired_sheet
from creature_maker.form import Form, LOBE_MAX, LOBE_OPEN
from creature_maker.record import adapt

DATA = os.path.join(os.path.dirname(__file__), '..', 'records'); FISH = 'chaetodon_auriga'      # (a deep body with a short side fin, as a boxfish has; any record will do)


@pytest.fixture(scope='module')
def pair(tmp_path_factory):
    out = {}
    for held in (None, 45.0):
        D = json.load(open(os.path.join(DATA, FISH + '.json'))); held and D['record']['skeleton']['pectoral'].update(open=held); p = tmp_path_factory.mktemp('open') / 'r.json'; p.write_text(json.dumps(D)); rec = adapt(str(p)); F = Form(rec)
        S = {n: (paired_sheet(F, rec['fins']['pectoral'], sg), rec['fins']['pectoral']) for n, sg in (('pectoral_L', 1), ('pectoral_R', -1))}; out[held] = rec, F, S
    return out


def built(S):
    fins = {}
    for n, (V, f) in S.items(): nr, nc = V.shape[:2]; fins[n] = dict(V=V.reshape(-1, 3), F=[[r * nc + i, r * nc + i + 1, (r + 1) * nc + i + 1, (r + 1) * nc + i] for r in range(nr - 1) for i in range(nc - 1)], fan_grid=dict(cols=nc, rows=nr, rays=int(f['rays'])))
    return dict(fins=fins)


def pose(q):
    rec, F, S = q; x = np.linspace(.01, .97, 200); return K.pectoral_pose_checks(built(S), np.stack([x, F.sec(x)[0], F.sec(x)[2]], -1), F, rec)


def test_it_stands_off_the_side_plane_as_the_record_says(pair):
    """45 degrees, both sides, and it is still the traced fin: as long, no crease, its own side. Planted: the same fin at rest reads far off that angle."""
    R = pose(pair[45.0]); assert R['PB2_pass'] and max(abs(v - 45) for v in R['PB2_open_deg']) < K.PB_OPEN_TOL and not {'PB1_pass', 'PB3_pass', 'PB4_pass'} & set(R)
    P = K.paired_fin_checks(pair[45.0][2], pair[45.0][1]); assert all(v for k, v in P.items() if k.endswith('_pass')), {k: v for k, v in P.items() if k[:3] in [q[:3] for q, w in P.items() if q.endswith('_pass') and not w]}
    rec, F, S = pair[None]; f = dict(rec['fins']['pectoral'], open=45.0); assert not pose((dict(rec, fins=dict(rec['fins'], pectoral=f)), F, {n: (V, f) for n, (V, _) in S.items()}))['PB2_pass']
    L, Rr = (pair[45.0][2][n][0] for n in ('pectoral_L', 'pectoral_R')); assert np.abs(L - Rr * [1, 1, -1]).max() < 1e-9


def test_a_fleshy_base_carries_it(pair):
    """the muscle that rows it stands out of the flank, higher than a folded fin's base may, and the fin's own base lies in it."""
    st = {k: q[1].LOBE['step'] for k, q in pair.items()}; assert st[None] <= LOBE_MAX and st[None] < st[45.0] <= LOBE_OPEN[0] and pose(pair[45.0])['PB5_pass']


def test_a_record_without_the_word_lays_its_fins_back(pair):
    rec, F, S = pair[None]; assert 'open' not in rec['fins']['pectoral']; V = S['pectoral_L'][0]; P = V.reshape(-1, 3); assert np.linalg.norm(P - F.foot(P), axis=1).max() < 1.3 * PAIR_HUG


def test_it_keeps_its_angle_where_the_flank_bulges_behind_it(pair, monkeypatch):
    """a long fin before a flank that widens touches it: it lies on the skin there and still stands as the record says. Planted: swung out until clear of it, the fin stood out like a wing (85 of 45 degrees, boxfish)."""
    from creature_maker import fins as X
    rec, F, S = pair[45.0]; f = dict(rec['fins']['pectoral']); wide = lambda x, y, z_on=F.z_on: np.abs(z_on(x, y)) + .5 * np.maximum(np.asarray(x) - f['x'], 0); monkeypatch.setattr(F, 'z_on', wide)      # (the same fish, its flank flaring behind the fin)
    monkeypatch.setattr(F, 'sd_body', lambda P: P[:, 2] - wide(P[:, 0], P[:, 1]))

    def angle():
        V = paired_sheet(F, f, 1); n = np.cross(V[8:, 1:] - V[7:-1, :-1], V[8:, :-1] - V[7:-1, 1:]).sum((0, 1)); return np.degrees(np.arccos(abs(n[2]) / np.linalg.norm(n))), V
    a, V = angle(); assert abs(a - 45) < 12, a
    P = V[4:].reshape(-1, 3); assert (P[:, 2] >= wide(P[:, 0], P[:, 1]) - 1e-9).all()      # never in the skin
    monkeypatch.setattr(X, 'OPEN_GIVE', 90.0); assert angle()[0] > a + 15
