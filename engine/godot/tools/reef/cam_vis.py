#!/usr/bin/env python3
"""cam_vis.py: how much of each reef colony a manifest camera actually sees (rock skin + table canopies occlude).
Used before building a round (lead 19 Dec, gc093: changes hidden behind the shelf lip or under the canopy moved 0.04-0.27 % of pixels).
usage: cam_vis.py <skin.json> <grow.json> <cam> [--keep keep.json] [--rows 0,0:12,0,0:15 | --all] [--min 0.0]
  cam = key | wide | player | gate (layout frame, manifest cams)
Prints per row: kind, layout xy z, drawn r, screen sx sy, visible fraction of 9 sample points (top + 8 round the crown at 0.6 H), px radius at 1080 tall.
Also importable: Vis(skin, keep).frac(cam, row) / .frac_point(cam, p_skin, r, h).
"""
import json, math, sys
import numpy as np, trimesh
Y = 0.92806851863861; C0, S0 = math.cos(-Y), math.sin(-Y)
DS = 1.17
CAMS = {'gate': ([1.19, 3.32, 0.95], [1.57, 11.2, 1.05], 50), 'player': ([0.5, -1.5, 1.5], [-4.86, 5.73, -0.35], 60),
        'key': ([0, 0, 1.05], [-0.25, 3.0, 0.58], 44), 'wide': ([1.6, -0.6, 1.15], [-2.9, 8.4, -0.14], 46)}
HK = {'sponge': 1.5, 'staghorn': 1.5, 'leather': 1.0, 'table': 0.8, 'brain': 0.7, 'brain_dome': 0.6, 'crust': 0.3, 'wall_plates': 0.6,
      'cup_coral': 1.2, 'finger': 1.6, 'wall_whip': 3.0, 'boulder': 0.8}

def lay(X, Yl):   # skin xy -> layout xy
    return (C0 * (X - 24) + S0 * (-Yl - 20), -(-S0 * (X - 24) + C0 * (-Yl - 20)))
def skin(lx, ly, lz):   # layout -> skin frame (x = godot x, y = -godot z, z = godot y - 2.4)
    c, s = math.cos(-Y), math.sin(-Y); u, w = lx, -ly
    gx, gz = 24 + c * u - s * w, 20 + s * u + c * w
    return np.array([gx, -gz, lz - 2.4])

class Vis:
    def __init__(self, skin_path, keep_path=None):
        S = json.load(open(skin_path))
        P = np.array(S['pos'], float).reshape(-1, 3); I = np.array(S['idx'], int).reshape(-1, 3)
        tris = [P[I]]
        K = json.load(open(keep_path)) if keep_path else S
        for it in K.get('keep_items', []):   # table canopies: one quad per occupied 5 cm column at its lowest point
            u = it.get('under')
            if not u: continue
            st, nx = u['step'], u['nx']
            for k, z in enumerate(u['zmin']):
                if z > 1e8: continue
                ix, iy = k % nx, k // nx; x0, y0 = u['x0'] + ix * st, u['y0'] + iy * st
                a, b, c, d = [x0, y0, z], [x0 + st, y0, z], [x0 + st, y0 + st, z], [x0, y0 + st, z]
                tris.append(np.array([[a, b, c], [a, c, d]]))
        T = np.concatenate(tris)
        self.mesh = trimesh.Trimesh(vertices=T.reshape(-1, 3), faces=np.arange(len(T) * 3).reshape(-1, 3), process=False)
        self.ray = self.mesh.ray
    def cam(self, name):
        at, lk, fov = CAMS[name]; e = skin(*at); l = skin(*lk); f = l - e; f /= np.linalg.norm(f)
        r = np.cross(f, [0, 0, 1]); r /= np.linalg.norm(r); u = np.cross(r, f)
        return e, f, r, u, math.tan(math.radians(fov / 2))
    def screen(self, name, p):
        e, f, r, u, t = self.cam(name); d = p - e; z = d @ f
        return (d @ r) / z / t / (16 / 9), (d @ u) / z / t, z
    def frac_point(self, name, p, R, H):
        e, f, rr, uu, t = self.cam(name)
        pts = [p + np.array([0, 0, H])] + [p + np.array([0.6 * R * math.cos(a), 0.6 * R * math.sin(a), 0.6 * H]) for a in np.arange(8) * math.pi / 4]
        pts = np.array(pts); d = pts - e; dist = np.linalg.norm(d, axis=1); d /= dist[:, None]
        z = (pts - e) @ f; sx = ((pts - e) @ rr) / z / t / (16 / 9); sy = ((pts - e) @ uu) / z / t
        inf = (z > 0.2) & (abs(sx) < 1) & (abs(sy) < 1)
        loc, ri, _ = self.ray.intersects_location(np.repeat(e[None], len(pts), 0), d, multiple_hits=False)
        hit = np.full(len(pts), np.inf)
        for L, i in zip(loc, ri): hit[i] = min(hit[i], np.linalg.norm(L - e))
        vis = inf & (hit > dist - 0.04)
        return float(vis.mean())
    def frac(self, name, row):
        R = DS * row[7]; p = np.array(row[1:4], float)
        return self.frac_point(name, p, R, HK.get(row[0], 1.0) * R)

if __name__ == '__main__':
    a = sys.argv[1:]; sk, gr, cam = a[0], a[1], a[2]
    kp = a[a.index('--keep') + 1] if '--keep' in a else None
    V = Vis(sk, kp); G = json.load(open(gr))
    sel = []
    if '--rows' in a:
        for t in a[a.index('--rows') + 1].split(','):
            pass
        spec = a[a.index('--rows') + 1]
        for t in spec.split(';'):
            ck, ids = t.split(':'); sel += [(ck, int(i)) for i in ids.split('/')]
    else:
        sel = [(ck, i) for ck, v in G['cells'].items() for i in range(len(v))]
    mn = float(a[a.index('--min') + 1]) if '--min' in a else 0.0
    for ck, i in sel:
        o = G['cells'][ck][i]
        if o[7] <= 0 or o[0] == 'halimeda': continue
        sx, sy, z = V.screen(cam, np.array(o[1:4], float))
        if z < 0.2 or abs(sx) > 1.05 or abs(sy) > 1.05: continue
        fr = V.frac(cam, o)
        if fr < mn: continue
        x, y = lay(o[1], o[2]); _, _, _, _, t = V.cam(cam)
        print('%s %d %s (%.2f,%.2f) z %.2f r %.3f sx %.2f sy %.2f vis %.2f px %.0f' % (ck, i, o[0], x, y, o[3] + 2.4, DS * o[7], sx, sy, fr, DS * o[7] / z / t * 540))
