"""cellfit inverts record.cells_rgb: colours the model makes come back within 1 dE; colours it cannot make say so."""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..'))
from creature_maker.cellfit import cells_lab, fit_cells  # noqa: E402


def test_round_trip_pigment():
    lab = cells_lab(dict(M=0.4, X=0.3, Lc=0.9))
    f = fit_cells(lab)
    assert f['dE'] < 1.0 and f['reachable']


def test_blue_needs_iridophores():
    f = fit_cells([75.0, -5.0, -18.0])
    assert f['irid'] and f['dE'] < 1.0


def test_out_of_gamut_black_is_reported():
    f = fit_cells([1.0, 0.0, 0.0], irid=False)
    assert not f['reachable'] and f['dE'] > 5
