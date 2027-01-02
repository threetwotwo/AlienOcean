"""a mark read on a silver fish says how much of the mirror shows through it (shine) and that its colour is as read (own_hue); both words reach the maker's record.
Until 2 Jan they were dropped on the way, and every mark on a sweeper's side was matt paint on a mirror."""
from species_tracer import coats


def test_shine_and_own_hue_reach_the_record():
    O = [[[0.2, -0.1], [0.3, -0.1], [0.3, 0.1], [0.2, 0.1]]]
    m = coats._mark(dict(name='sac', shine=0.9, own_hue=True), [88, -7, 8], O, 'planted')
    assert m['shine'] == 0.9 and m['own_hue'] is True
    m = coats._mark(dict(name='sac'), [88, -7, 8], O, 'planted')
    assert 'shine' not in m and 'own_hue' not in m
