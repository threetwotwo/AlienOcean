#!/usr/bin/env python3
"""way_part.py 0.2.0 (rock cast, 27 Dec 2026): a plan of big rocks (isle_build.py, rock_fall.py) as a part of a level, in a file of its own.

A level's scene.json is written whole from its lead's scene, never by hand; what others add beside it would be gone after the next round. So the rocks of a way stand in their own file, which the level's profile names in one line
("beside": ["way_out.json"], blockout/blockout_level.gd). It holds the stones, the rubble, the sand drifted against them, the ways that lead through (the level's own way of that name went where rock stands now) and the pools of sun that lift each goal.

usage: way_part.py <plan.json> <level folder> <pieces folder> <out.json> <sand.glb> [--pools pools.json] [--way out]      --way none = rocks that stand round something (isle_under.py): no way of their own is written
Eases what turns harder than TURN on the low way, as far as rock and sand leave room, thins both ways to the corners that count, writes the file, then the sand (sand_bank.py). Prints the sharpest turn and the least room, before and after.
"""
import argparse, json, os, subprocess, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); GODOT = os.path.normpath(os.path.join(HERE, '../..')); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from isle_build import Rock
from rock_way import Sand
TURN, ROOM, UNDER, TRUE = 34, 1.5, 1.2, 0.12      # degrees within 6 m; m to rock; m of water under her; m the thinned line may leave the full one


def even(w, step=0.8): s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(w, axis=0), axis=1))]; q = np.linspace(0, s[-1], int(s[-1] / step) + 1); return np.c_[[np.interp(q, s, w[:, k]) for k in range(3)]].T


def turns(w, reach=3.0): s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(w, axis=0), axis=1))]; at = lambda q: np.c_[[np.interp(q, s, w[:, k]) for k in range(3)]].T; b = at(s) - at(s - reach); a = at(s + reach) - at(s); return np.degrees(np.arccos(np.clip((a * b).sum(1) / np.maximum(np.linalg.norm(a, axis=1) * np.linalg.norm(b, axis=1), 1e-9), -1, 1))) * ((s > reach) & (s < s[-1] - reach))


def ease(w, room, sand):
    w = even(w); first = (turns(w).max(), room(w).min())
    for _ in range(400):
        t = turns(w); hard = np.convolve(t > TURN, np.ones(9), 'same') > 0; hard[[0, -1]] = False
        if not hard.any(): break
        q = w.copy(); q[1:-1] += 0.5 * ((w[:-2] + w[2:]) / 2 - w[1:-1]); q = np.where(hard[:, None], q, w); ok = (room(q) > np.minimum(ROOM, room(w))) & (q[:, 2] - sand(q[:, 0], q[:, 1]) > UNDER); w = np.where(ok[:, None], q, w)
    print('low way: sharpest turn %.0f degrees, rock %.2f m away before; %.0f and %.2f after' % (*first, turns(w).max(), room(w).min())); return w


def thin(w):      # the corners that count (Douglas and Peucker)
    if len(w) < 3: return w
    a, b = w[0], w[-1]; d = b - a; t = np.clip(((w - a) @ d) / max(d @ d, 1e-9), 0, 1); far = np.linalg.norm(w - a - t[:, None] * d, axis=1); i = int(far.argmax()); return np.array([a, b]) if far[i] < TRUE else np.concatenate([thin(w[:i + 1])[:-1], thin(w[i:])])


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('plan', 'level', 'pieces', 'out', 'sand')]; ap.add_argument('--pools'); ap.add_argument('--way', default='out'); a = ap.parse_args(); D = json.load(open(a.plan)); sand = Sand(a.level); have = {}
    rows = [(have.setdefault(s['piece'], Rock(os.path.join(a.pieces, s['piece'] + '.sdf'))), np.array(s['at'], float).reshape(3, 4)) for s in D['stones']]; room = lambda p: np.min([k.far(p, M[:, :3], M[:, 3]) for k, M in rows], axis=0)
    ways = {}
    if a.way != 'none':
        low = ease(np.array(D['way'], float)[:, :3], room, sand)
        for n, w in ((a.way, low), (a.way + '_high', even(np.array(D['high'], float)[:, :3]))): w = thin(w); r = np.clip(room(w) - 0.6, 1.0, 5.0); ways[n] = np.round(np.c_[w, r, r], 2).tolist(); print('%s: %d points' % (n, len(w)))
    keep = lambda q, ks: {k: q[k] for k in ks if k in q and q[k] not in ('', [])}; own = 'res://' + os.path.relpath(os.path.abspath(a.sand), GODOT)
    part = {'schema': 'scene-place/1', 'what': 'big rocks, their rubble and sand: written by tools/rock_cast/way_part.py, named by "beside" in profile.json', 'ground': [own], 'pools': json.load(open(a.pools)) if a.pools else json.load(open(a.out)).get('pools', []) if os.path.exists(a.out) else [],
            **({'ways': ways} if ways else {}), 'stones': [keep(s, ('piece', 'at', 'coat', 'scars', 'word', 'role')) for s in D['stones']], 'rubble': [keep(r, ('piece', 'coat', 'fresh', 'at')) for r in D.get('rubble', [])], **{k: D[k] for k in ('clear', 'dunes') if k in D}}
    open(a.out, 'w').write('{\n' + ',\n'.join('%s: %s' % (json.dumps(k), json.dumps(v, separators=(',', ':'))) for k, v in part.items()) + '\n}\n')
    subprocess.run([sys.executable, os.path.join(HERE, 'sand_bank.py'), a.out, a.level, a.pieces, a.sand, '--only', ','.join(sorted(have))], check=True)


if __name__ == '__main__': main()
