"""A small mouth at the blunt end of a pout (record lips.tall, mouth.loops): a thick ring of lip round a slit shorter than the lips are tall, most of it across the front (form._lips, cage/mouth.py plan, pout_rows)."""
import json, os
import numpy as np
import pytest
from creature_maker.cage import CageBuilder, mouth, mouth_crossings
from creature_maker.chart import Chart
from creature_maker.form import Form, LIP_H_CAP
from creature_maker.record import adapt

TREV = os.path.join(os.path.dirname(__file__), '..', '..', 'tracer', 'tests', 'data', 'trevally_record.json'); SMALL = 0.08      # (its mouth cut to this share of its length: a slit across the blunt front of its head)


@pytest.fixture(scope='module')
def mouths(tmp_path_factory):
    out = {}
    for name, tall, loops in (('plain', None, None), ('pout', 1.0, 8)):
        D = json.load(open(TREV)); R = D['record']; S = np.array(R['mouth']['seam'], float); R['mouth']['seam'] = (S[0] + (S - S[0]) * [SMALL, .3 * SMALL]).tolist(); R['jaw'].pop('maxilla', None)      # (no upper jaw that slides out: a pout's stays still)
        if tall: R.setdefault('lips', {})['tall'] = tall; R['mouth']['loops'] = loops
        p = tmp_path_factory.mktemp('pout') / f'{name}.json'; p.write_text(json.dumps(D)); rec = adapt(str(p)); F = Form(rec); out[name] = rec, F, CageBuilder(F, Chart(F), rec, None, lip_gap=mouth.GAP_THIN).build()
    return out


def test_its_lips_may_be_as_tall_as_the_slit_is_long(mouths):
    """the slit's length is taken over the skin, its run across the front in it. Planted: without the word the same mouth has lips of a fraction of that."""
    H = {k: max(F.LIPS['up'][0].max(), F.LIPS['lo'][0].max()) for k, (_, F, _) in mouths.items()}; L = np.linalg.norm(np.diff(mouths['pout'][1].LIPS['L3'], axis=0), axis=1).sum(); side = float(np.ptp(mouths['pout'][1].LIPS['L3'][:, 0]))
    assert H['plain'] <= LIP_H_CAP * max(side, L) + 1e-9 and 1.5 * H['plain'] < H['pout'] <= L + 1e-9


def test_the_slit_crosses_the_front_with_points_of_its_own(mouths):
    M = mouths['pout'][2].mouth; f = np.array(M.LIPF[:M.jr + 1]); assert (f < .99).sum() >= 3 and (np.diff(f[:4]) > 0).all() and M.lip_rows
    P = np.array(M.LIP3); n = len(P); j = np.arange(1, n // 2); assert np.abs(P[n - j] - P[j] * [1, 1, -1]).max() < 1e-9      # both sides alike


def test_nothing_crosses_and_no_cell_is_turned(mouths):
    B = mouths['pout'][2]; assert mouth_crossings(B) == 0 and B.mouth.loops_turned == 0


def test_it_has_the_loops_the_record_asks_for(mouths):
    n = {k: len(B.mouth.MROWS) for k, (_, _, B) in mouths.items()}; assert n['pout'] >= 8 and n['pout'] > n['plain']


def test_a_record_without_the_words_keeps_its_mouth(mouths):
    r, F, B = mouths['plain']; assert 'tall' not in r['lips'] and 'loops' not in r['mouth'] and not F.LIPS['blunt']
