"""A gill cover's edge is read in the order it was traced, and where it has come in under the throat further than the estimated isthmus the slit still runs on under the head (the silver sweeper, 29 Dec)."""
import json, os
import numpy as np
from creature_maker.record import adapt

R = os.path.join(os.path.dirname(__file__), '..', 'records')


def rear(name): return np.array(adapt(os.path.join(R, name + '.json'))['cover']['rear'], float)


def test_a_level_edge_keeps_its_order(tmp_path):
    """planted: sorted by height, the sweeper's edge jumped 7 % of the body length to and fro under its cheek"""
    E = rear('parapriacanthus_ransonneti'); k = int(np.argmax(E[:, 0])); assert (np.diff(E[k:, 0]) < 0).all() and np.linalg.norm(np.diff(E, axis=0), axis=1).max() < 0.03
    D = json.load(open(os.path.join(R, 'parapriacanthus_ransonneti.json'))); g = D['record']['skeleton']['gills']['opercle']; g['margin'] = g['margin'][::-1]
    p = str(tmp_path / 'up.json'); json.dump(D, open(p, 'w')); assert np.allclose(np.array(adapt(p)['cover']['rear'], float), E)      # (traced from below: the same edge)


def test_the_slit_runs_on_under_a_head_whose_edge_has_come_in_already():
    from creature_maker import ao_style
    from creature_maker.form import Form
    f = Form(adapt(os.path.join(R, 'parapriacanthus_ransonneti.json'), ao_style.record_style(ao_style.profile('nemo')))); v = f.vedge
    assert v is not None and v['xa'] < v['xc'] and v['za'] <= v['zc']
