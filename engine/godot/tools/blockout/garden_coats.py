#!/usr/bin/env python3
"""garden_coats.py 0.2.0 (25 Dec 2026): a stone that stands in several places wears in each the colour of the corals that grow on it there.
A piece with coats has maps T_<piece>_BC4_<family>.png (tools/reef_rock/finish_head.py, record key `coats`). Its largest place keeps the piece's own map; every
other one gets the family that most of its corals belong to, so a moved ledge or a new coral field changes the coat with the next run of calm_garden_level.py.
usage: garden_coats.py <scene.json>   writes the coats into a scene that stands already
"""
import collections, glob, json, os, struct, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); GODOT = os.path.join(HERE, '../..'); sys.path.insert(0, os.path.join(HERE, '../reef_rock'))
from kin import family
PIECES = os.path.join(GODOT, 'assets/world/lagoon_keyframe/style_nemo')
ANY = {'gold', 'green', 'rose', 'violet'}      # (a low ledge never takes its corals' colour: rose under pink corals read as meat, green in the sun as a toy block, 27 Dec: it wears the rock thread's brown, "earth")
REACH = 0.35      # m: a coral this near the stone's skin stands on it


def points(piece):
    """The corners of its drawn mesh, x right, y away, z up."""
    b = open(os.path.join(PIECES, piece + '.glb'), 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]; a = j['accessors'][j['meshes'][0]['primitives'][0]['attributes']['POSITION']]; v = j['bufferViews'][a['bufferView']]
    p = np.frombuffer(B, np.float32, a['count'] * 3, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, 3); return np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1)


def lay(stones, reef):
    from scipy.spatial import cKDTree
    C = [(q[3], q[7], q[11], family(r['file'])) for r in reef if family(r['file']) for q in r['at']]; X = np.array([c[:3] for c in C]); F = [c[3] for c in C]; said = []
    size = lambda s: np.linalg.norm(np.array(s['at']).reshape(3, 4)[:, 0])
    for piece in sorted({s['piece'] for s in stones}):
        have = {os.path.basename(f)[:-4].rsplit('_', 1)[1] for f in glob.glob(os.path.join(PIECES, 'baked/T_%s_BC4_*.png' % piece))} & ANY; at = [s for s in stones if s['piece'] == piece]; V = points(piece) if have else None
        for s in at:
            s.pop('coat', None)
            if '_ledge_' in piece or '_ridge_' in piece: s['coat'] = 'earth'; continue
            if not have or s is max(at, key=size): continue
            A = np.array(s['at']).reshape(3, 4); d, _ = cKDTree(V @ A[:, :3].T + A[:, 3]).query(X); n = collections.Counter(F[i] for i in np.flatnonzero(d < REACH) if F[i] in have)
            if n: s['coat'] = n.most_common(1)[0][0]; said.append('%s at %.0f, %.0f %s' % (piece, *(V @ A[:, :3].T + A[:, 3]).mean(0)[:2], s['coat']))
    return said


if __name__ == '__main__':
    d = json.load(open(sys.argv[1])); print('\n'.join(lay(d['stones'], d['reef']))); json.dump(d, open(sys.argv[1], 'w'), separators=(',', ':'))
