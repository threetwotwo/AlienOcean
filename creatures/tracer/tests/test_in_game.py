"""A colour read off a living fish arrives in the game as it was read."""
import numpy as np
from skimage.color import lab2rgb
from species_tracer import in_game as G


def plain(D): return {k: G.arrives(G.lin(np.clip(lab2rgb(np.array(v['lab'], float)[None, None])[0, 0], 0, 1))) for k, v in G.places(D['record']).items()}      # the light and film alone, no maker


def record(): return dict(record=dict(paint=dict(ground=dict(back=dict(lab=[84, -6, 60]), belly=dict(lab=[97, -1, 0])), fins=dict(caudal=dict(lab=[78, 2, 55], tip_lab=[80, 0, 50])), marks=[dict(name='ink', lab=[9, 0, 1])])))


def test_the_film_turns_a_lemon_toward_orange():
    a = plain(record())['ground', 'back']; h = lambda v: np.degrees(np.arctan2(v[2], v[1])); assert h(np.array([84, -6, 60])) - h(a) > 3


def test_turned_colours_arrive_as_read():
    D, (before, after) = G.turn(record(), look=plain, share=1.0); a = plain(D)['ground', 'back']; assert after < .5 * before and np.hypot(*(a[1:] - [-6, 60])) < 4
    P = D['record']['paint']; assert P['marks'][0]['lab'] == [9, 0, 1]; f = P['fins']['caudal']; assert np.allclose(np.array(f['tip_lab']) - [80, 0, 50], np.array(f['lab']) - [78, 2, 55], atol=.11)          # black stays, a fin's tip goes with it


def test_a_turned_record_is_not_turned_twice():
    D, _ = G.turn(record(), look=plain); E, off = G.turn(D, look=plain); assert off is None and E == D


def test_half_the_turn_is_taken_so_a_yellow_holds_in_the_shade():
    lab = lambda share: np.array(G.turn(record(), look=plain, share=share)[0]['record']['paint']['ground']['back']['lab']); read = np.array(record()['record']['paint']['ground']['back']['lab'], float)
    assert np.allclose(lab(G.SHARE) - read, G.SHARE * (lab(1.0) - read), atol=0.11) and 0.3 < G.SHARE < 0.8
