"""The view from straight ahead (front.py; Gary, 28 Dec: "Fish should have front view checks"): what a record says a living fish shows head-on is held against its form, and a fish nobody has looked at is never called good."""
import copy
import json
import os

HERE = os.path.dirname(__file__)


def test_a_head_is_as_wide_and_its_eyes_as_far_apart_as_in_life():
    from creature_maker.form import Form
    from creature_maker.front import check
    from creature_maker.record import adapt
    p = os.path.join(HERE, '../records/rhinecanthus_aculeatus.json'); D = json.load(open(p)); F = Form(adapt(p))
    assert all(ok for _, ok, _, _ in check(F, D)), check(F, D)
    P = copy.deepcopy(D); P['record']['front']['eyes'] *= .75; assert [ok for _, ok, _, _ in check(F, P)] == [True, False]      # (planted: the squirrelfish's fault, eyes a third too far apart)
    P['record'].pop('front'); assert [ok for _, ok, _, _ in check(F, P)] == [None, None]


def test_a_body_as_wide_as_a_box_is_not_cut_off():
    """a boxfish is .29 of its length to a side; the check looked .25 far and called it narrow (28 Dec). Its horns are no part of how deep it is."""
    import numpy as np
    from creature_maker.front import seen

    class Box:
        ex, HORNS, _orb = .3, ['a horn'], dict(zd=.2)

        def sd_full(self, P, cleft=False):
            q = np.abs(P - [.45, 0, 0]) - [.4, .3, .3]; d = q.max(-1)
            return np.minimum(d, np.abs(P - [.45, .4, .1]).max(-1) - .12) if self.HORNS else d
    b = Box(); R = seen(b, 1e6); assert abs(R['width'] - 1) < .03 and abs(R['eyes'] - 2 / 3) < .02, R
    assert b.HORNS == ['a horn']
