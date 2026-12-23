#!/usr/bin/env python3
"""install.py 0.3.0 (reef rock, 23 Dec 2026): puts the finished pieces of a list into the game: the store, the checkout, the lock file and, with --layout, a layout that names them.
Without --layout nothing in the game changes: the pieces are there for whoever builds the floor and the corals on them; the layout follows with those.
A store piece is never overwritten: a name that is there already with other bytes stops the run before anything is written.
usage (repo root): python3 engine/godot/tools/reef_rock/install.py <list.json> <folder with the finished pieces> [--layout engine/godot/world_dress/lagoon_v8.json --version 0.5.0] [--coat] [--store /mnt/project-files] [--dry]
  Every piece = <name>.glb and T_<name>_{BC2,N,ORM}.png (BC2 = the coat the game reads, world_dress/dress_cell.gd COAT). --coat: only the colour maps of pieces that are in the game already; their older coats leave the lock file. The game reads style_nemo/<name>.glb and, for the baked copy, style_nemo/baked/ (dress_cell.gd _style_piece, _bake_dir).
  The store re-encodes PNGs on upload, so md5 and bytes in the lock are read back from the store: run `python3 tools/fetch_assets.py --check` afterwards.
"""
import argparse, hashlib, json, os, re, shutil, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from batch import swap
KEY = 'assets/world/lagoon_keyframe/style_nemo/'
COAT = re.search(r'const COAT := "T_%s_(\w+)\.png"', open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../world_dress/dress_cell.gd')).read()).group(1)


def md5(p): return hashlib.md5(open(p, 'rb').read()).hexdigest()


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('list'); ap.add_argument('pieces', nargs='+'); ap.add_argument('--layout'); ap.add_argument('--version'); ap.add_argument('--store', default='/mnt/project-files'); ap.add_argument('--coat', action='store_true'); ap.add_argument('--dry', action='store_true'); a = ap.parse_args()
    if bool(a.layout) != bool(a.version): sys.exit('--layout and --version go together')
    rows = [w for w in json.load(open(a.list)) if 'piece' in w]; todo = []
    for w in rows:
        n = w['piece']; d = next((q for q in a.pieces if os.path.exists(os.path.join(q, n + '.glb'))), None)
        if d is None: sys.exit('no finished piece ' + n)
        if not a.coat: todo += [(os.path.join(d, n + '.glb'), KEY + n + '.glb'), (os.path.join(d, n + '.glb'), KEY + 'baked/' + n + '.glb')]
        todo += [(os.path.join(d, 'T_%s_%s.png' % (n, t)), KEY + 'baked/T_%s_%s.png' % (n, t)) for t in ((COAT,) if a.coat else (COAT, 'N', 'ORM'))]
    clash = [k for s, k in todo if os.path.exists(os.path.join(a.store, k)) and (a.coat or k.endswith('.glb') and md5(os.path.join(a.store, k)) != md5(s))]
    if clash: sys.exit('in the store with other bytes, give the new growth a new name: ' + ', '.join(clash))
    print(len(rows), 'pieces,', len(todo), 'files, %.0f MB' % (sum(os.path.getsize(s) for s, _ in todo) / 1e6))
    if a.dry: return
    for s, k in todo:
        for root in (a.store, 'engine/godot'): t = os.path.join(root, k); os.makedirs(os.path.dirname(t), exist_ok=True); os.path.exists(t) or shutil.copyfile(s, t)
    time.sleep(12)   # the store is a network mount: a file read back at once may be the local copy
    new = {}
    for s, k in todo:
        q = os.path.join(a.store, k); p = 'engine/godot/' + k
        new[p] = dict(path=p, md5=md5(q), bytes=os.path.getsize(q), store='project files ' + os.path.dirname(k) + '/', built_by='engine/godot/tools/reef_rock (grown; row in heads_lagoon.json)')
    lock = json.load(open('assets.lock.json')); old = {'engine/godot/' + KEY + 'baked/T_%s_BC%s.png' % (w['piece'], q) for w in rows for q in ('', *range(2, 100))} - set(new); lock['files'] = [f for f in lock['files'] if f['path'] not in old]; lock['files'] = [new.pop(f['path'], f) for f in lock['files']]; lock['files'] += list(new.values())
    with open('assets.lock.json', 'w') as f: json.dump(lock, f, indent=1)
    if not a.layout: return print('in the store and the lock file; no layout changed')
    swap(json.load(open(a.list)), a.layout, a.layout); m = json.load(open(a.layout)); m['version'] = a.version
    with open(a.layout, 'w') as f: json.dump(m, f, indent=1)
    print('layout', a.version)


if __name__ == '__main__': main()
