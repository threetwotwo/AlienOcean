"""What the maker calls the distance to a flank is the distance (2 Jan 2027). On a thin tall body it grew 1.8 to 2.5 times as fast as the way to the skin, and the foot of a young batfish's side fin, laid a hair off
the flank by that number, folded up."""
import os
import numpy as np
import pytest
from creature_maker.record import adapt
from creature_maker.form import Form

R = os.path.join(os.path.dirname(__file__), '..', 'records')


@pytest.mark.parametrize('name', ['platax_teira', 'thalassoma_lunare'])
def test_a_step_of_that_length_lands_on_the_flank(name):
    f = Form(adapt(os.path.join(R, name + '.json'))); ax = np.linspace(.4, .6, 5); z = []
    for u in ax:      # (from half a body's height off the flank inward: points at four known depths of the field, at mid height)
        t = np.linspace(.001, .3, 1200); q = np.c_[np.full_like(t, u), np.zeros_like(t), t]; d = f.sd_flank(q); k = int(np.argmax(d > 0)); z += [[u, 0, t[k] + o] for o in (.003, .006, .012)]
    P = np.array(z); d = f.sd_flank(P); e = 4e-4; g = np.stack([f.sd_flank(P + e * np.eye(3)[k]) - d for k in range(3)], -1) / e; n = g / np.linalg.norm(g, axis=1)[:, None]
    assert (d > 0).all() and np.linalg.norm(g, axis=1).max() < 1.15 and np.abs(f.sd_flank(P - n * d[:, None])).max() < .0015
