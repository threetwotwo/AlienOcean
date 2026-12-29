"""A record that says skeleton.gills.step 0 has a gill opening without a cover (a box of bone with a slit): the checks of a cover's own edge are not applicable, the others still are."""
import json, os
import numpy as np
import pytest
from creature_maker import checks
from test_maker import _cage

TREV = os.path.join(os.path.dirname(__file__), '..', '..', 'tracer', 'tests', 'data', 'trevally_record.json')


@pytest.fixture(scope='module')
def cages(tmp_path_factory):
    out = {}
    for name, step in (('said', 0.0), ('nearly', 1e-5)):
        D = json.load(open(TREV)); D['record']['skeleton'].setdefault('gills', {})['step'] = step
        C, V, rec, F, _ = _cage(D, tmp_path_factory.mktemp('gills'), name); out[name] = C, V, F, rec
    return out


def edge(c):
    C, V, F, rec = c; R = {}
    R.update(checks.plate_rows_check(C, V, F)); R.update(checks.open_margin_check(C, V, F)); R.update(checks.gill_skin_check(C, V, F, rec)); R.update(checks.head_join_check(C, V, F, rec)); return R


def test_the_covers_own_edge_is_not_read(cages):
    """planted: a cover a hair high is still a cover, and still caught as one with no edge."""
    a, b = edge(cages['said']), edge(cages['nearly'])
    for k in ('PL1', 'PL3', 'GC2'): assert a[k + '_pass'] and a[k + '_note'] == checks.NO_COVER, (k, a)
    assert a['GJ1_note'] == checks.NO_COVER and a['GJ1_faults'] == []
    assert not checks.no_cover(cages['nearly'][2]) and not (b['PL1_pass'] and b['GC2_pass']) and 'GC2_note' not in b


def test_one_skin_and_no_dark_hole_are_still_asked(cages):
    C, V, F, rec = cages['said']; R = checks.head_join_check(C, V, F, rec); assert R['GJ1_crossings'] == 0 and R['GJ1_open_edges'] == 0
    row = next(p for p in C['plate_rows'] if p['name'] == 'gill cover'); m = [int(v) for v in row['margin'][2:-2]]
    W = V.copy(); W[m, 2] *= -.5; assert not checks.head_join_check(C, W, F, rec)['GJ1_pass']      # planted: the margin pushed through the trunk


def test_up_close_no_edge_is_rolled_where_there_is_no_cover(cages):
    """the close-up level turns a cover's edge into a soft lip that lies on the body (cage/near_mouth.py roll_covers); a slit's two shores are one flat skin. Planted: a cover a hair high keeps its rows."""
    from creature_maker.cage import near
    grid = dict(covers=[[1, 2]], skin=[3], flat=1); assert near.with_covers(grid, cages['said'][2]) == dict(covers=[], skin=[3], flat=0) and near.with_covers(grid, cages['nearly'][2]) is grid and near.with_covers(None, cages['said'][2]) is None
