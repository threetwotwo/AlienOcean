"""A fin as clear as glass has no pink in its skin: the rays carry the colour (README, Style `fin.band`)."""
import json, pathlib

RECORDS = pathlib.Path(__file__).resolve().parents[1] / 'records'
CLEAR = 0.6         # under this film a fin is see-through (creature_maker.fins)
PALE = 20.0         # a skin with less colour than this is clear skin and no pigment (a squirrelfish's yellow, a clownfish's orange are pigment)
WARM = 3.5          # the reddest clear skin there may be (Lab a*)
REDDENED = {('paracirrhites_forsteri', 'pelvic')}      # its skin is measured rosy, thick and close-rayed


def pink_webs(name, fins):
    out = []
    for fin, v in fins.items():
        if not isinstance(v, dict) or not v.get('film') or v['film'] >= CLEAR or (name, fin) in REDDENED: continue
        for word in ('lab', 'tip_lab'):
            if word in v and v[word][1] > WARM and abs(v[word][2]) < PALE: out.append((name, fin, word))
    return out


def test_clear_skin_is_colourless():
    bad = []
    for p in sorted(RECORDS.glob('*.json')):
        r = json.loads(p.read_text()).get('record')
        if isinstance(r, dict): bad += pink_webs(p.stem, (r.get('paint') or {}).get('fins') or {})
    assert not bad, f'pink glass before blue water reads violet: {bad}'


def test_a_pink_web_is_caught():
    assert pink_webs('x', {'caudal': {'film': 0.5, 'lab': [82, 5, 9]}})
    assert not pink_webs('x', {'caudal': {'film': 0.5, 'lab': [82, -3, 4]}, 'anal': {'film': 0.9, 'lab': [82, 30, 9]}})
