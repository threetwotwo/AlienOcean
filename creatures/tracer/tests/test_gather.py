"""The photo finder: originals, the large ones first."""
import json
from species_tracer import read_living as RL


def test_the_large_originals_come_first(tmp_path, monkeypatch):
    ph = lambda i, w: dict(id=i, license_code='cc-by', url=f'https://x/{i}/square.jpg', original_dimensions=dict(width=w, height=w // 2) if w else None)
    obs = [dict(id=1, user=dict(login='a'), photos=[ph(11, 800)]), dict(id=2, photos=[ph(12, 2048), ph(13, None)]), dict(id=3, photos=[ph(14, 1600)])]; asked = []
    monkeypatch.setattr(RL, '_get', lambda u: asked.append(u) or (json.dumps(dict(results=obs)).encode() if 'observations' in u else b'jpg'))
    rows = RL.gather('Zanclus cornutus', str(tmp_path), n=4); assert [r['photo'] for r in rows] == [12, 14, 11, 13]
    assert all(u.endswith('original.jpg') for u in asked[1:]) and (tmp_path / '12.jpg').exists()
