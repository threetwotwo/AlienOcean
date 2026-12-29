"""How far a fish's own bones let it go (record jaw.linkage.cover, skull): a boxfish's head and gill covers are one shell, only the slit opens a crack (29 Dec 2026)."""
import json, os
from creature_maker import head_clip, pose
from creature_maker.record import adapt
R = os.path.join(os.path.dirname(__file__), '..', '..', 'tracer', 'tests', 'data', 'trevally_record.json')


def test_a_shell_says_how_far_its_cover_swings(tmp_path):
    D = json.load(open(R)); r = D['record']; plain = adapt(R); r['jaw'].setdefault('linkage', {}).update(cover=4.0, skull=0.0); p = tmp_path / 'r.json'; p.write_text(json.dumps(D)); shell = adapt(str(p))
    assert pose.flare_of(plain) == pose.FLARE_REAL and pose.flare_of(shell) == 4.0
    for q in (plain, shell): q.pop('hyoid', None)      # (the throat's bar needs the cage; it is not what is asked)
    a, b = head_clip.reach(None, plain), head_clip.reach(None, shell); assert a['cover'] == pose.FLARE_REAL and b['cover'] == 4.0 and b['skull'] == 0.0 and a['jaw'] == b['jaw']


def test_a_fish_without_a_size_is_not_built(tmp_path):
    """the outline's units were taken for millimetres without a word: two fish of 3 and 8 cm stood in the files as 16 cm, and got maps for that size"""
    import pytest
    from creature_maker.build import build
    D = json.load(open(R)); D['record'].pop('size', None); p = tmp_path / 'r.json'; p.write_text(json.dumps(D))
    with pytest.raises(ValueError, match='size.SL_mm'): build(str(p), str(tmp_path / 'o'), res=64, dense_form=False, log=lambda *a: None)
