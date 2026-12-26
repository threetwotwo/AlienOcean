"""The garden's light on a paint, and the way back (creature_maker.garden_light); a record whose colours are what the picture is to show (paint.as_seen)."""
import copy
import numpy as np
import pytest
from creature_maker import ao_style, garden_light as g


# read off the card: 23 paints on a fish in the close studio, 26 Dec 2026 (the flank's side)
CARD = [([95, 9, 16], [96, -5, 25]), ([80, 0, 0], [91, 1, 17]), ([30, 0, 0], [34, 3, 8]), ([84, -7, 92], [90, -8, 85]), ([66, 45, 66], [69, 38, 66]), ([60, -35, 30], [70, -41, 45]),
        ([57, -11, -15], [68, -17, -2]), ([76, -12, -40], [83, -27, -20]), ([46, 16, -76], [54, 15, -66]), ([88, 15, 13], [92, 3, 24]), ([75, 20, 0], [83, 18, 15]), ([40, -10, 5], [46, -12, 16])]


@pytest.mark.parametrize('paint, picture', CARD)
def test_a_paint_is_seen_as_the_card_showed_it(paint, picture):
    assert np.abs(g.seen(paint) - picture).max() < 7


@pytest.mark.parametrize('want', [[92, 4, 5], [80, 5, 79], [86, -12, 82], [58, -2, -11], [76, -13, -27], [23, 5, -30], [50, 50, 14], [58, -32, 20]])
def test_the_paint_found_is_seen_as_the_wanted_colour(want):
    assert np.linalg.norm(g.seen(g.paint(want)) - want) < 4


def _record(**paint):
    c = lambda L: np.clip(ao_style.lab_rgb(np.array(L, float)), 0, 1).tolist()
    return dict(SL_mm=200, paint=dict(dict(back=c([80, 5, 79]), belly=c([92, 4, 9]), line=0.0, soft=0.3, fins={'caudal': c([83, -8, 81])}, fins_see={'caudal': False},
                                           grown=[dict(name='stripe', lab=[76, -13, -27], ring_lab=[30, 6, -14], heart=dict(lab=[90, -5, -7]), **{'class': 'lines'})]), **paint))


@pytest.mark.parametrize('silver', [False, True])
def test_a_record_of_seen_colours_arrives_as_written(silver):
    rec = ao_style.apply_record(_record(as_seen=True, silvery=silver), ao_style.profile('nemo')); P = rec['paint']; seen = lambda c: g.seen(ao_style.lab(np.asarray(c, float)))
    for got, want in ((P['back'], [80, 5, 79]), (P['belly'], [92, 4, 9]), (P['fins']['caudal'], [83, -8, 81])): assert np.linalg.norm(seen(got) - want) < 5
    m = P['grown'][0]
    for got, want in ((m['lab'], [76, -13, -27]), (m['ring_lab'], [30, 6, -14]), (m['heart']['lab'], [90, -5, -7])): assert np.linalg.norm(g.seen(got) - want) < 5


def test_a_record_without_the_word_is_developed_as_before():
    a = ao_style.apply_record(_record(silvery=False), ao_style.profile('nemo'))['paint']; b = ao_style.apply_record(_record(silvery=False, as_seen=True), ao_style.profile('nemo'))['paint']
    assert np.linalg.norm(ao_style.lab(np.asarray(a['back'])) - ao_style.lab(np.asarray(b['back']))) > 5


@pytest.mark.parametrize('silver', [False, True])
def test_a_mark_runs_out_as_softly_as_its_record_says(silver):
    """27 Dec: on a silver fish the style's own width stood over the record's fade_SL, and a trevally's gold sheen lay on its flank as a plate with an edge."""
    r = _record(as_seen=True, silvery=silver); m = r['paint']['grown'][0]; r['paint']['grown'] = [dict(m, fade_SL=0.06), dict(m, **{'class': 'bars'})]; a, b = ao_style.apply_record(r, ao_style.profile('nemo'))['paint']['grown']
    assert (a['_soften_SL'], a['_soften_gain']) == (0.06, 1.0) and b['_soften_SL'] < 0.01
