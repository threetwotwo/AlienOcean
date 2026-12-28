"""An eye that stands on a turret of skin (record eye.reach, eye.under): the skin rises to it close round the ball and not from half the cheek away (form._orbit). A record without the words is built as before."""
import json, os
import numpy as np
import pytest
from creature_maker.form import Form, SWELL_MAX, UNDER_EYE
from creature_maker.record import adapt

TREV = os.path.join(os.path.dirname(__file__), '..', '..', 'tracer', 'tests', 'data', 'trevally_record.json'); STANDS = 0.45      # (an eye standing well out, so there is a rise to shape)


@pytest.fixture(scope='module')
def heads(tmp_path_factory):
    out = {}
    for name, words in dict(plain={}, turret=dict(reach=1.7), under=dict(under=1.0), said=dict(reach=SWELL_MAX, under=UNDER_EYE[0])).items():
        D = json.load(open(TREV)); D['record'].setdefault('eye', {}).update(bulge=STANDS, **words); p = tmp_path_factory.mktemp('turret') / f'{name}.json'; p.write_text(json.dumps(D)); rec = adapt(str(p)); out[name] = rec, Form(rec)
    return out


def skin(F, turn, at):
    """half width of the head on a ray from the eye's middle: turn in degrees (90 = up), at in eye radii."""
    q = np.asarray(at, float) * F.er; return F.z_on(F.ex + q * np.cos(np.radians(turn)), F.eyy + q * np.sin(np.radians(turn)))


def test_the_rise_is_over_where_the_record_says(heads):
    """past the turret's foot lies the bare head; inside it the skin still meets the eye at the same height. Planted: without the word the skin there is still well up the rise."""
    P, T = heads['plain'][1], heads['turret'][1]; assert P._orb['L'].max() + 1 > 2.4 and T._orb['L'].max() + 1 <= 1.7 + 1e-9
    for turn in (90, 0, 180):
        rim, foot = (skin(P, turn, [1.02, 1.75]) - skin(T, turn, [1.02, 1.75])) / P.er; assert abs(rim) < .02 and foot > .06, (turn, rim, foot)
    far = [3.2, 3.6]; assert all(np.abs(skin(P, t, far) - skin(T, t, far)).max() < 1e-9 for t in (90, 0, 180))


def test_the_ball_itself_does_not_move(heads):
    P, T = heads['plain'][1], heads['turret'][1]; assert (P.ex, P.eyy, P.er) == (T.ex, T.eyy, T.er) and abs(P._orb['zd'] - T._orb['zd']) < .02 * P.er


def test_under_the_eye_it_can_stand_as_steep_as_over_it(heads):
    """eye.under is the slope under the eye as a share of the slope over it: at 1 its run is no longer than the rise there asks for. Straight over the eye next to nothing changes."""
    L = {k: F._orb['L'] for k, (_, F) in heads.items()}; n = len(L['plain']) - 1; up, low = n // 4, 3 * n // 4; assert L['under'][low] < .8 * L['plain'][low] and abs(L['under'][up] - L['plain'][up]) < .05 * L['plain'][up]


def test_a_record_without_the_words_is_built_as_before(heads):
    """not said and said at the maker's own numbers are one head, number for number."""
    r, P = heads['plain']; assert not {'reach', 'under'} & set(r['eye']); S = heads['said'][1]; assert np.array_equal(P._orb['L'], S._orb['L']) and np.array_equal(skin(P, 90, np.linspace(1, 4, 40)), skin(S, 90, np.linspace(1, 4, 40)))
