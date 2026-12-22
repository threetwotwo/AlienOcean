#!/usr/bin/env python3
"""cam_share.py 0.1.0 (22 Dec 2026, lead's Blender-vs-game parity ask): the share of a manifest camera's frame each reef colony really covers.
Rays through every pixel against the built reef GLB (real meshes, colony by colony) and the rock skin + table canopies as occluders.
usage: cam_share.py <skin.json> <keep.json> <cam> <W> <out.npz> <tag>:<reef.glb>:<rows.json> [more tags]
  rows.json = build_cells.gd --glb_rows ([cell, row, mesh, level, triangles] in the GLB's triangle order).
Writes per tag: an id image (index into rows, -1 none), first-hit distance, vertex colour (linear) and normal at the hit. Layout pieces (kf_) other than tables do not occlude: shares behind the
foreground staghorns read a little high."""
import sys, json, struct, math, numpy as np
import cam_vis
def glb(p):
    b = open(p, 'rb'); b.seek(12); n, _ = struct.unpack('<II', b.read(8)); J = json.loads(b.read(n)); n2, _ = struct.unpack('<II', b.read(8)); B = b.read(n2)
    pr = J['meshes'][0]['primitives'][0]
    def acc(i):
        a = J['accessors'][i]; v = J['bufferViews'][a['bufferView']]; T = {5126: '<f4', 5125: '<u4', 5123: '<u2', 5121: 'u1'}[a['componentType']]; k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        o = v.get('byteOffset', 0) + a.get('byteOffset', 0); st = v.get('byteStride', 0); isz = np.dtype(T).itemsize * k
        if st in (0, isz): r = np.frombuffer(B, T, a['count'] * k, o).reshape(-1, k)
        else: r = np.lib.stride_tricks.as_strided(np.frombuffer(B, 'u1', offset=o), (a['count'], isz), (st, 1)).copy().view(T).reshape(-1, k)
        return r.astype(np.float32) / ({'u1': 255., '<u2': 65535.}.get(T, 1.) if a.get('normalized') else 1.) if T != '<u4' and k > 1 else r
    assert len(J['meshes'][0]['primitives']) == 1
    I = acc(pr['indices']).reshape(-1, 3) if 'indices' in pr else np.arange(J['accessors'][pr['attributes']['POSITION']]['count']).reshape(-1, 3)
    return acc(pr['attributes']['POSITION']), I.astype(np.int64), acc(pr['attributes']['COLOR_0'])[:, :3]
if __name__ == '__main__':
    import trimesh
    sk, kp, cam, W, out = sys.argv[1:6]; W = int(W); H = W * 9 // 16
    V = cam_vis.Vis(sk, kp); at, lk, fov = cam_vis.CAMS[cam]
    e = np.array([at[0], at[2], -at[1]], float); l = np.array([lk[0], lk[2], -lk[1]], float); f = l - e; f /= np.linalg.norm(f)
    r = np.cross(f, [0, 1, 0]); r /= np.linalg.norm(r); u = np.cross(r, f); t = math.tan(math.radians(fov / 2))
    X, Y = np.meshgrid((np.arange(W) + .5) / W * 2 - 1, 1 - (np.arange(H) + .5) / H * 2)
    D = (f + X[..., None] * t * 16 / 9 * r + Y[..., None] * t * u).reshape(-1, 3); D /= np.linalg.norm(D, axis=1)[:, None]; O = np.repeat(e[None], len(D), 0)
    def first(m):
        loc, ri, ti = m.ray.intersects_location(O, D, multiple_hits=False); d = np.full(len(D), np.inf); q = np.full(len(D), -1); d[ri] = np.linalg.norm(loc - e, axis=1); q[ri] = ti; return d, q
    P = V.mesh.vertices; x, y = cam_vis.lay(P[:, 0], P[:, 1]); d0, q0 = first(trimesh.Trimesh(np.stack([x, P[:, 2] + 2.4, -y], 1), V.mesh.faces, process=False))
    R = {'rock_d': d0.reshape(H, W)}
    for a in sys.argv[6:]:
        tag, g, rj = a.split(':'); P, I, C = glb(g); rows = json.load(open(rj)); nt = np.array([q[4] for q in rows]); assert nt.sum() == len(I), (nt.sum(), len(I))
        m = trimesh.Trimesh(P, I, process=False); d, q = first(m); vis = np.isfinite(d) & (d < d0 + .02)
        own = np.searchsorted(np.cumsum(nt), q, side='right'); own[~vis] = -1
        col = np.zeros((len(q), 3), np.float32); col[vis] = C[I[q[vis]]].mean(1)
        R[tag + '_id'] = own.reshape(H, W); R[tag + '_col'] = col.reshape(H, W, 3); R[tag + '_d'] = d.reshape(H, W); print(tag, 'reef share %.2f %%' % (100 * vis.mean()), 'colonies seen', len(set(own[vis])))
    np.savez_compressed(out, **R)
