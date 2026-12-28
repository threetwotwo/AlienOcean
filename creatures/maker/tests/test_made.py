"""Which maker and which record made a fish (creature_maker/made.py), and what keeps a finished pack from being stable."""
import json, os, shutil, struct
from creature_maker import made

REC = os.path.join(made.RECORDS, 'zanclus_cornutus.json')


def pack(folder, note, head=made.HEAD, clips=made.CLIPS):
    js = json.dumps(dict(nodes=[dict(extras=dict(alien_ocean=dict(swim=dict(made=note, head_motion={k: 1 for k in head}))))], animations=[dict(name=c) for c in clips])).encode(); js += b' ' * (-len(js) % 4)
    os.makedirs(folder, exist_ok=True); open(os.path.join(folder, 'fish_near.glb'), 'wb').write(struct.pack('<4sII', b'glTF', 2, 20 + len(js)) + struct.pack('<I4s', len(js), b'JSON') + js); return folder


def test_a_frozen_copy_of_the_maker_is_the_same_maker_and_a_changed_one_is_not(tmp_path, monkeypatch):
    own = made.maker(); d = tmp_path / 'creature_maker'; shutil.copytree(made.HERE, d, ignore=shutil.ignore_patterns('__pycache__')); monkeypatch.setattr(made, 'HERE', str(d))
    assert made.maker() == own
    with open(d / 'form.py', 'a') as f: f.write('\n')
    assert made.maker() != own


def test_a_records_number_follows_its_values_not_its_layout(tmp_path):
    D = json.load(open(REC)); p = tmp_path / 'r.json'; json.dump(D, open(p, 'w'), indent=2); assert made.record(p) == made.record(REC)
    D['record']['skeleton']['eye']['pupil'] = 0.123; json.dump(D, open(p, 'w')); assert made.record(p) != made.record(REC)


def test_a_pack_says_what_keeps_it_from_being_stable(tmp_path):
    n = made.note(REC); say = lambda *a, **k: made.faults(pack(str(tmp_path / 'p'), *a, **k))
    assert say(dict(build=n, export=n)) == []
    assert 'what made it' in say(None)[0]
    assert any('two makers' in q for q in say(dict(build=None, export=n)))
    assert any('another maker' in q for q in say(dict(build=dict(n, maker='x'), export=dict(n, maker='x'))))
    assert any('not in the repo' in q for q in say(dict(build=dict(n, record='x'), export=dict(n, record='x'))))
    assert say(dict(build=n, export=n), head=made.HEAD[:-1], clips=made.CLIPS[1:]) == ['lacks water, breathe_loop']


def test_a_build_leaves_its_note(tmp_path, monkeypatch):
    """the build itself writes made.json, as its last step (28 Dec: a note written from the wrong function ended two 12 minute builds with an error)."""
    from creature_maker import build as BUILD
    BUILD.build(os.path.join(made.RECORDS, 'beryx_splendens.json'), str(tmp_path), res=256, dense_form=False, log=lambda *a: None)
    assert made.read(str(tmp_path), os.path.join(made.RECORDS, 'beryx_splendens.json'))['build'] == made.note(os.path.join(made.RECORDS, 'beryx_splendens.json'))
