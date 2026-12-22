#!/usr/bin/env python3
"""choose.py 0.1.0 (reef rock, 22 Dec 2026): tries seeds for places of a list and shows them side by side, so a head is picked by its numbers and by eye.
One quick growth per seed (2.5 cm, no maps): the pass numbers of check_head.py and three clay views (open side, 100 and 220 degrees round).
usage: choose.py <list.json> <layout.json> <pieces folder> <work dir> --only 23,26 --seeds 1,2,3,4 [--forms table,twins] [--cell .025] [--want 2]
  --want: go on to the next form once this many seeds have passed
writes <work>/try_<item>.jpg (one row per try, in the order of the printed lines) and <work>/try_<item>.json
"""
import argparse, json, math, os, subprocess, sys, time
import numpy as np
from PIL import Image
from check_head import check
from clay import shot
from compose import compose, form_of
from finish_head import mesh_of
from grow_head import grow
HERE = os.path.dirname(os.path.abspath(__file__))


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('list', 'layout', 'pieces', 'work')]; ap.add_argument('--only', required=True); ap.add_argument('--seeds', default='1,2,3,4'); ap.add_argument('--forms', default=''); ap.add_argument('--cell', type=float, default=.025); ap.add_argument('--want', type=int, default=99); a = ap.parse_args()
    items = json.load(open(a.layout))['items']; rows = {w['item']: w for w in json.load(open(a.list))}; os.makedirs(a.work, exist_ok=True)
    for i in map(int, a.only.split(',')):
        w = rows[i]; site = os.path.join(a.work, 'site_%d.json' % i)
        if not os.path.exists(site): subprocess.run([sys.executable, os.path.join(HERE, 'site.py'), a.layout, a.pieces, str(i), '--name', w['piece'], '--out', site], check=True, stdout=subprocess.DEVNULL)
        site = json.load(open(site)); rot = items[i].get('rot', 0); R = max(max(site['outline']) * 1.05, site['top'] * .75); small = min(1, float(np.mean(site['outline'])) / 1.35); sheet = []; out = []
        for form in a.forms.split(',') if a.forms else [w.get('form')]:
            got = 0
            for seed in map(int, a.seeds.split(',')):
                if got >= a.want: break
                t0 = time.time(); q = lambda *k: None; rec = compose(site, seed, rot, form=form); g = grow(rec, seed, a.cell * small, q); d = g['d'].astype(np.float32); m, _ = mesh_of(d, g['lo'], g['h'], 16000); L = []; bad = check(m, None, rec, log=L.append)
                fail = '; '.join(' '.join(s.split()) for s in L if ' FAIL ' in s); form = rec['form']; print(i, w['piece'], form, seed, 'PASS' if not bad else fail[:240], '%.0f s' % (time.time() - t0), flush=True); out.append(dict(form=form, seed=seed, bad=bad, log=L)); got += not bad
                row = Image.new('RGB', (1500, 300))
                for k, az in enumerate((-70, 30, 150)): b = math.radians(az) - rot; row.paste(shot(d, g['lo'], float(g['h']), (math.cos(b) * R * 2.7, math.sin(b) * R * 2.7, min(site['top'] * .75, 1.3)), (0, 0, site['top'] * .45), 34, W=498, H=298), (k * 500, 0))
                sheet.append(row)
        o = Image.new('RGB', (1500, 300 * len(sheet))); [o.paste(r, (0, 300 * j)) for j, r in enumerate(sheet)]; o.save(os.path.join(a.work, 'try_%d.jpg' % i), quality=85); json.dump(out, open(os.path.join(a.work, 'try_%d.json' % i), 'w'))


if __name__ == '__main__': main()
