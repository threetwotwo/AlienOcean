"""The canyon walls' feet (27 Dec 2026). canyons_level.py drops what lies under the sand face by face, so where the sand was moved later the last faces stood over it as a row of saw teeth.
Here every open lower edge that is not well under the sand goes straight down until it is.
  python3 tools/blockout/wall_feet.py <raw folder> <out folder> [pieces that begin with, by commas: wall,room]      writes the pieces it changed, with their _col and _shade"""
import base64, json, os, sys
import numpy as np
from scipy.ndimage import map_coordinates
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import canyons_level as CL, first_cave_light as FC
DEEP = 1.0      # m under the sand a foot ends

def feet(v, n, K, t, ground, reach=2.0):      # -> (v, n, K, t), how many edges went down
    _, w = np.unique(np.round(v, 3), axis=0, return_inverse=True); w = w.ravel(); E = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]); q = np.sort(w[E], 1); _, back, c = np.unique(q, axis=0, return_inverse=True, return_counts=True); E = E[(c[back.ravel()] == 1) & (q[:, 0] != q[:, 1])]
    g = ground(v[:, 0], v[:, 1]); over = v[:, 2] - g; a, b = E.T; go = (np.minimum(over[a], over[b]) > -DEEP * .6) & (np.maximum(over[a], over[b]) < reach) & (np.hypot(*(v[a] - v[b])[:, :2].T) > .02); E = E[go]
    if not len(E): return (v, n, K, t), 0
    use, r = np.unique(E, return_inverse=True); r = r.reshape(-1, 2) + len(v); p = v[use].copy(); p[:, 2] = np.minimum(p[:, 2], g[use] - DEEP); m = n[use] * [1, 1, 0]; m /= np.linalg.norm(m, axis=1, keepdims=True) + 1e-6
    a, b = E.T; c, d = r.T; return (np.r_[v, p], np.r_[n, m], np.r_[K, K[use]], np.r_[t, np.c_[b, a, c], np.c_[b, c, d]]), len(E)

def main():
    RAW, OUT = sys.argv[1:3]; begin = tuple((sys.argv[3:4] or ['wall,room'])[0].split(',')); os.makedirs(OUT, exist_ok=True); L = json.load(open(os.path.join(CL.HERE, 'sandboxes/canyons/profile.json'))); g = L['ground']
    G = np.frombuffer(base64.b64decode(open(os.path.join(CL.HERE, 'sandboxes/canyons/ground.b64')).read()), '<i2').reshape(g['ny'], g['nx']) / 100.; ground = lambda x, y: map_coordinates(G, [np.asarray(y) - g['y0'], np.asarray(x) - g['x0']], order=1, mode='nearest')
    for p in L['ledges']['parts']:
        if not p.startswith(begin): continue
        for s in ('', '_col', '_shade'):
            q = FC.read(os.path.join(RAW, p + s + '.raw')); new, k = feet(*q, ground)
            if k: CL.raw(os.path.join(OUT, p + s + '.raw'), *new)
            if not s: print('%-10s %4d edges of its foot went down, %d faces more' % (p, k, len(new[3]) - len(q[3])))

if __name__ == '__main__': main()
