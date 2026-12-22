#!/usr/bin/env python3
"""site.py 0.1.0 (reef rock, 22 Dec 2026): the building site of one rock: what the layout asks of it, as the start of a grower record.
From the layout manifest and today's piece at that place it reads: the outline (36 radii, 10 degrees apart, above the sand), the height, and every
coral that stands on it with its seat (place, height, room it needs). Frame: the item's own, unturned scale 1 (the grown piece is placed with s 1.0,
same place and turn). The masses (which colony stands where, how high) are left empty: they are authored, or the grower founds them itself.
usage: site.py <manifest.json> <pieces dir> <item number> [more item numbers folded into the same rock] [--name N] [--out rec.json]
"""
import argparse, json, math, os, struct
import numpy as np, trimesh

def read_glb(path):
    """every triangle a piece draws (collision skins left out), z up"""
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + n]); B = b[28 + n:]
    DT = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}; NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
    def acc(k):
        a = J['accessors'][k]; v = J['bufferViews'][a['bufferView']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); d = np.dtype(DT[a['componentType']]); c = NC[a['type']]
        st = v.get('byteStride', 0) or c * d.itemsize
        return np.lib.stride_tricks.as_strided(np.frombuffer(B, np.uint8)[o:], (a['count'], c * d.itemsize), (st, 1)).copy().view(d).reshape(-1, c)
    out = []
    for nd in J['nodes']:
        if 'mesh' not in nd or '_COL' in nd['name'] or '_TRI' in nd['name']: continue
        pr = J['meshes'][nd['mesh']]['primitives'][0]; V = acc(pr['attributes']['POSITION']).astype(float); F = acc(pr['indices']).reshape(-1, 3).astype(int)
        out.append(trimesh.Trimesh(np.c_[V[:, 0], -V[:, 2], V[:, 1]], F, process=True))
    return trimesh.util.concatenate(out)

def turn(r): c, s = math.cos(r), math.sin(r); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])

def site(man, pieces, ids, name):
    it = man['items']; base = it[ids[0]]; R = turn(base.get('rot', 0)); at = np.array([*base['at'][:2], 0.0]); parts = []
    for i in ids:
        e = it[i]; f = next(q for q in (os.path.join(pieces, d, e['p'] + '.glb') for d in ('style_nemo/baked', 'style_nemo', '')) if os.path.exists(q))
        m = read_glb(f); m.vertices = (m.vertices * e.get('s', 1.0) @ turn(e.get('rot', 0)).T + np.array(e['at']) - at) @ R; parts.append(m)
    m = trimesh.util.concatenate(parts); np.random.seed(0); S, _ = trimesh.sample.sample_surface(m, 200000); S = S[S[:, 2] > 0]
    b = ((np.degrees(np.arctan2(S[:, 1], S[:, 0])) + 5) // 10).astype(int) % 36; r = np.hypot(S[:, 0], S[:, 1])
    out = np.array([np.quantile(r[b == i], .999) if (b == i).any() else np.nan for i in range(36)]); ok = np.isfinite(out); out = np.interp(np.arange(36), np.flatnonzero(ok), out[ok], period=36)
    ray = trimesh.ray.ray_triangle.RayMeshIntersector(m); seats = []
    for k, e in enumerate(it):
        if e['p'].startswith(('v8_', 'SB_', 'LG_')) or 'seagrass' in e['p']: continue
        l = R[:2, :2].T @ (np.array(e['at'][:2]) - at[:2])
        if np.hypot(*l) > out.max(): continue
        hit, _, t = ray.intersects_location([[*l, 9.0]], [[0, 0, -1.0]], multiple_hits=False)
        if len(hit) and hit[0][2] > .03: seats.append({"p": e['p'], "item": k, "at": [round(float(x), 2) for x in l], "z": round(float(hit[0][2]), 2)})
    return {"name": name or base['p'], "item": ids[0], "seed": 1, "top": round(float(m.vertices[:, 2].max()), 2), "outline": [round(float(x), 2) for x in out], "seats": seats, "masses": []}, m

if __name__ == '__main__':
    a = argparse.ArgumentParser(); a.add_argument('manifest'); a.add_argument('pieces'); a.add_argument('items', type=int, nargs='+'); a.add_argument('--name', default=''); a.add_argument('--out'); a = a.parse_args()
    rec, m = site(json.load(open(a.manifest)), a.pieces, a.items, a.name)
    print(f"{rec['name']}: top {rec['top']} m, outline {min(rec['outline'])}-{max(rec['outline'])} m, seats " + (', '.join(f"{s['p']} z {s['z']}" for s in rec['seats']) or 'none'))
    if a.out: json.dump(rec, open(a.out, 'w'), indent=1)
