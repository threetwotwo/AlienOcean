"""what was made faster gives the same numbers"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from creature_maker import rig
from creature_maker.maps import dilate


def whole_maps(A, M, n=12):
    """dilate as it was up to 25 Dec"""
    A = A.copy(); M = M.copy()
    for _ in range(n):
        acc = np.zeros_like(A); cnt = np.zeros(M.shape)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            sh = np.roll(np.roll(M, dy, 0), dx, 1); acc += np.roll(np.roll(A * M[..., None], dy, 0), dx, 1); cnt += sh
        new = (~M) & (cnt > 0); A[new] = acc[new] / cnt[new][:, None]; M = M | new
    return A


def test_dilate_at_the_front_is_dilate():
    r = np.random.default_rng(0); A = r.random((160, 160, 3)); M = np.zeros((160, 160), bool); M[20:70, 30:140] = M[150:, :20] = M[100, 3:150:3] = True
    assert np.array_equal(dilate(A, M), whole_maps(A, M)); assert np.array_equal(dilate(A, np.zeros_like(M)), A)


def test_the_linkage_is_kept_for_one_fish_only(monkeypatch):
    asked = []; monkeypatch.setattr(rig, 'link_of', lambda C, rec, V: asked.append(1) or len(asked)); C, rec = {}, {}
    assert rig._link(C, rec, None) == rig._link(C, rec, None) == 1; assert rig._link(C, {}, None) == 2; C['rig_fault'] = 'x'; assert rig._link(C, rec, None) == 3 == rig._link(C, rec, None)
