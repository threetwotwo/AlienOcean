"""Thick lips bend evenly (titan triggerfish, 2 Jan): under each corner of her lower lip the skin turned 48 degrees within a millimetre, a notch: the fold behind the lips laid bare the body's own first guess of a distance, and
the rolls were thicker than their bend was round."""
import os

import numpy as np

from creature_maker import face, form, record

REC = os.path.join(os.path.dirname(__file__), '..', 'records', 'balistoides_viridescens.json')


def test_no_notch_under_the_corners_of_a_thick_lower_lip():
    F = face.Face(form.Form(record.adapt(REC)))
    z, x = np.arange(0.024, 0.046, 0.001), np.linspace(-0.005, 0.06, 500)
    for y in (-0.008, -0.014):
        d = F.sd(np.stack(np.broadcast_arrays(x[None], y, z[:, None]), -1).reshape(-1, 3)).reshape(len(z), -1)
        i = np.argmax(d < 0, 1); r = np.arange(len(z)); a, b = d[r, i - 1], d[r, i]
        line = x[i - 1] + (x[1] - x[0]) * a / (a - b)      # where the skin lies, a line across the lip
        turn = np.diff(np.degrees(np.arctan2(np.diff(line), 0.001)))
        assert np.abs(turn).max() < 12, (y, turn.round(1))


def test_the_record_says_how_plainly_the_jaw_bones_show():
    """mouth.chin was written in two records and never read: a leathery triggerfish had a deep furrow and two ridges under her chin"""
    assert record.adapt(REC)['mouth']['chin'] == 0.15
