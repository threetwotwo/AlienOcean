#!/usr/bin/env python3
"""The calm garden as a level to play (sandboxes/calm_garden): reads the garden lead's scene and writes the place, its ground and its record.

  python3 tools/blockout/calm_garden_level.py --scene <plans/look/keyframe_in_game/big_shapes_dec24/level> --world <plans/open_world_map/src/world_v313.npz>
      --debris <life/debris_maker/world/handover_v82/sketch_bake.json>

Writes   sandboxes/calm_garden/scene.json    every stone, coral, soft coral and shell with its places (adapters/godot/scene_place.gd reads it)
         sandboxes/calm_garden/ground.b64    the ground's height every metre
         assets/world/calm_garden/*.glb      the ground as drawn (near = the picture's own sand, far = the map's), and the scene's own small meshes
The arrangement belongs to the garden lead: never move a thing here, run this again after each of their rounds. What the level itself says (animals, light, ways,
where she starts) stands in profile.json by hand, but for its "ground" and "ways", which this fills in.
Frame of all of it: the key picture's, x right, y away, z up, z = 0 at the sea's surface."""
import argparse, base64, json, os, sys, tarfile
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from calm_garden_ground import DEPTH, WAY_IN, WAY_OUT, Ground, from_map, write
import garden_coats
import garden_light
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../../tools/floor'))
import garden_ground
HERE = os.path.dirname(os.path.abspath(__file__)); GODOT = os.path.normpath(os.path.join(HERE, '../..')); BOX = os.path.join(GODOT, 'sandboxes/calm_garden'); OWN = 'assets/world/calm_garden/'
# pieces the level's living animals bring or need the room of (thread Sb1k, 24 Dec: the clownfish family's own anemone, and the stone face where their eggs lie): [name, x, y]
OUT = [['anemone_magnifica_1', -.76, -.10], ['anemone_magnifica_1', -.39, -.12], ['anemone_magnifica_1', -.31, -.08], ['anemone_magnifica_2', -.45, -.21], ['anemone_magnifica_2', -.35, -.26]]
SHELL_M = 14.0                                # m: a shell is no longer drawn past this


def places(t, gone):
    """Its places in the level's frame, and which of the scene's own places they are."""
    q = np.array(t['places'], float).reshape(-1, 3, 4); keep = np.abs(np.linalg.det(q[:, :, :3])) > 1e-9      # a place of size nothing = taken out by the lead
    for i, p in enumerate(q):
        for g in OUT:
            if g[0] == t['name'] and np.hypot(p[0, 3] - g[1], p[1, 3] - g[2]) < .012: keep[i] = False; gone.append(g)
    q = q[keep]; q[:, :, :3] *= t.get('fit', 1.0) if 'soft_life' not in t else t['soft_life'].get('fit', 1.0); q[:, 2, 3] -= DEPTH; return np.round(q.reshape(len(q), 12), 4).tolist(), np.flatnonzero(keep)


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('--scene', required=True); ap.add_argument('--world', required=True); ap.add_argument('--debris', help='life/debris_maker/world/handover_v82/sketch_bake.json: with it the sand is laid from the scene (banks, seam, ripples); without it the lead\'s sand lies as it came')
    a = ap.parse_args()
    d = json.load(open(os.path.join(a.scene, 'garden_scene.json'))); os.makedirs(os.path.join(GODOT, OWN), exist_ok=True); own = os.path.join(GODOT, OWN); stamp = {}
    with tarfile.open(os.path.join(a.scene, 'garden_pack_only.tar')) as t:
        for m in t.getmembers():
            n = os.path.basename(m.name)
            if m.isfile() and n == 'sand.json': stamp = json.load(t.extractfile(m))
            elif m.isfile() and n.endswith('.glb'): open(os.path.join(own if n != 'sand.glb' else '/tmp', n), 'wb').write(t.extractfile(m).read())
    G = Ground('/tmp/sand.glb', a.world, canyons=os.path.join(GODOT, 'sandboxes/canyons/profile.json'))
    if a.debris:
        extra, files = garden_ground.lay(G, d['things'], a.debris, DEPTH); d['things'] += extra; stamp['lag'] = True      # the coarse grain in the seam
        for n, b in files.items(): open(os.path.join(own, n), 'wb').write(b)
    gone, reef, stones, soft = [], [], [], []
    for t in d['things']:
        at, kept = places(t, gone) if t['kind'] != 'sand' else ([], [])
        if not at: continue
        f = t.get('file', '').replace('PACK ONLY: mesh/', OWN)
        if t['kind'] == 'stone': stones += [{'piece': os.path.basename(f)[:-4], 'at': p, **{k: t[k] for k in ('skin',) if k in t}} for p in at]
        elif 'soft_life' in t: soft.append({'kind': t['soft_life']['kind'], 'dye': t['soft_life'].get('dye', ''), 'at': at})
        else: reef.append({'file': f, 'start': t.get('start_m_at_scale_1', [0]), 'solid': t['kind'] != 'shell' and 'softo' not in f, 'to': SHELL_M if t['kind'] == 'shell' else 0, 'at': at, **{k: [t[k][i] for i in kept] for k in ('clump', 'role') if k in t}})
    assert len(gone) == len(OUT), 'not found in the scene: %s' % [g for g in OUT if g not in gone]
    by = {}      # one entry a file: the same coral under two names is one batch
    for r in reef:
        e = by.setdefault(r['file'], dict(r, **{k: [] for k in ('at', 'clump', 'role') if k in r}))
        for k in ('at', 'clump', 'role'):
            if k in r: e[k].extend(r[k])
    print('coats: ' + '; '.join(garden_coats.lay(stones, list(by.values()))))
    groups, light = garden_light.lay(list(by.values())); print('light and dark: %d groups, %.2f to %.2f of their paint' % (groups, light.min(), light.max()))
    json.dump({'schema': 'scene-place/1', 'what': 'written by tools/blockout/calm_garden_level.py from the garden lead\'s scene: never by hand', 'stones': stones, 'reef': list(by.values()), 'soft': soft, 'sand': stamp}, open(os.path.join(BOX, 'scene.json'), 'w'), separators=(',', ':'))
    near, far = G.meshes(); write(os.path.join(own, 'ground_near.glb'), near); write(os.path.join(own, 'ground_far.glb'), far)
    x, y = np.arange(-94, 155), np.arange(-99, 115); X, Y = np.meshgrid(x, y); h = np.round(G.at(np.c_[X.ravel(), Y.ravel()]) * 100).astype('<i2'); open(os.path.join(BOX, 'ground.b64'), 'w').write(base64.b64encode(h.tobytes()).decode())
    p = os.path.join(BOX, 'profile.json'); r = json.load(open(p)); r['ground'] = {'file': 'ground.b64', 'nx': len(x), 'ny': len(y), 'x0': int(x[0]), 'y0': int(y[0]), 'cell': 1.0, 'even': True, 'drawn': ['res://' + OWN + 'ground_near.glb', 'res://' + OWN + 'ground_far.glb']}
    r['ways'] = {k: np.round(np.c_[from_map(w), np.array(w)[:, 3]], 2).tolist() for k, w in (('in', WAY_IN), ('out', WAY_OUT))}
    open(p, 'w').write('{\n' + ',\n'.join('%s: %s' % (json.dumps(k), json.dumps(v, ensure_ascii=False)) for k, v in r.items()) + '\n}\n')
    print('%d stones, %d corals and shells of %d kinds, %d soft corals; ground %d + %d triangles' % (len(stones), sum(len(r['at']) for r in by.values()), len(by), sum(len(s['at']) for s in soft), len(near[1]), len(far[1])))
    for k, w in zip(('in', 'out'), G.ways): print('way %s: free water under her line %.1f to %.1f m' % ((k,) + tuple(np.percentile(w[:, 2] - G.at(w[:, :2]), [0, 100]))))


if __name__ == '__main__': main()
