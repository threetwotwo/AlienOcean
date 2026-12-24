#!/usr/bin/env python3
"""Shells and worn coral stubs on the key frame garden's sand (floor thread, 24 Dec 2026).

The Debris Maker's own meshes (life/debris_maker/world/handover_v82/sketch_bake.json: grown shells in four stages of wear, broken coral), as pieces of the
garden's pack. A wave rolls loose pieces off the crests: they come to rest in the hollows and against the stones, a few together, and the middle of the lane
stays clean. Even scatter reads as litter (FLOOR.md, 23 Dec).

  python3 tools/floor/garden_shells.py <pack dir> <sand.glb> <sketch_bake.json> <out dir> [--shells 20] [--stubs 14] [--seed 3]
-> out/mesh/debris_*.glb and out/shells.json: pieces for the pack's scene.json (group "life"). --into: writes them into the pack itself, over the ones before.
"""
import argparse, base64, json, os
import numpy as np, trimesh
from scipy.interpolate import LinearNDInterpolator
from scipy.ndimage import binary_opening, distance_transform_edt, gaussian_filter
from scipy.spatial import cKDTree

ap = argparse.ArgumentParser(); ap.add_argument('pack'); ap.add_argument('sand'); ap.add_argument('bake'); ap.add_argument('out')
ap.add_argument('--shells', type=int, default=20); ap.add_argument('--stubs', type=int, default=14); ap.add_argument('--seed', type=int, default=3)
ap.add_argument('--picture', default='', help='the garden drawn from its own camera: corals reach further over the sand than their feet tell, so what the picture shows as sand counts as open, and the pieces gather at its rims')
ap.add_argument('--into', action='store_true'); a = ap.parse_args(); rng = np.random.default_rng(a.seed)
# kind | stage | variant, how often, size as the bake names it (its `b`, m; these come out 3.5 to 6 cm long). Mostly fresh and broken ones: a shell lies on lagoon
# sand about two years before it is buried (core/world/shell_beds.gd). The filmed and crusted stages read as dark dashes on this pale sand
SHELLS = [('cockle|fresh|0', 4, .045), ('cockle|fresh|1', 3, .042), ('cockle|broken|1', 2, .028), ('cone|fresh|0', 3, .032), ('top_shell|fresh|0', 3, .048)]
STUBS = [('crest_coral|broken|0', 4, .036), ('crest_coral|fresh|0', 2, .036), ('thicket|broken|0', 2, .044)]
LO, HI, CELL = np.array([-1.7, -.2]), np.array([1.9, 5.2]), .02      # the lane the picture sees

sc = json.load(open(os.path.join(a.pack, 'scene.json'))); sc['pieces'] = [p for p in sc['pieces'] if not p['piece'].startswith('debris_')]
m = trimesh.load(a.sand, force='mesh', process=False); v = np.c_[m.vertices[:, 0], -m.vertices[:, 2], m.vertices[:, 1]]; v = v[((v[:, :2] > LO - 1) & (v[:, :2] < HI + 1)).all(1)]
X, Y = np.meshgrid(np.arange(LO[0], HI[0], CELL), np.arange(LO[1], HI[1], CELL)); Z = LinearNDInterpolator(v[:, :2], v[:, 2])(X, Y)
gy, gx = np.gradient(gaussian_filter(Z, 1.5), CELL); hollow = np.clip((gaussian_filter(Z, 8) - Z) / .008, 0, 1)
feet, own = [], []
for p in sc['pieces']:
    T = np.array(p['places']).reshape(-1, 3, 4)
    if p['group'].startswith('stone'):
        s = trimesh.load(os.path.join(a.pack, p['file']), force='mesh', process=False); q = np.c_[s.vertices[:, 0], -s.vertices[:, 2], s.vertices[:, 1]]
        for t in T: w = q @ t[:, :3].T + t[:, 3]; feet.append(w[(w[:, :2] > LO - .5).all(1) & (w[:, :2] < HI + .5).all(1) & (w[:, 2] > -.6)])
    elif p['group'] == 'life': own.append(T[:, :2, 3])
feet = np.concatenate(feet); own = np.concatenate(own); Q = np.c_[X.ravel(), Y.ravel()]
over = feet[:, 2] - LinearNDInterpolator(Q, Z.ravel())(feet[:, :2]); feet = feet[over > 0]                        # the stones' skin over the sand
d = cKDTree(feet[:, :2]).query(Q)[0].reshape(X.shape); c = cKDTree(own).query(Q)[0].reshape(X.shape)
rest = np.exp(-np.maximum(d - .07, 0) / .16) * (d > .06) * (c > .10)                                             # against a stone, not inside it, not under a coral's foot
if a.picture:
    from PIL import Image
    im = np.asarray(Image.open(a.picture).convert('RGB').resize((1440, 810)), float) / 255; k = sc['camera']; e = np.array(k['position']); B = np.array(k['axes_columns_right_up_back']); w = (np.c_[Q, Z.ravel()] - e) @ B
    u = (720 + 720 * w[:, 0] / -w[:, 2] / k['tan_half_width']).astype(int); t = (405 - 405 * w[:, 1] / -w[:, 2] / k['tan_half_height']).astype(int); i = (w[:, 2] < 0) & (u >= 0) & (u < 1440) & (t >= 0) & (t < 810)
    px = im[np.clip(t, 0, 809), np.clip(u, 0, 1439)]; seen = i & (px[:, 0] > .5) & (px[:, 1] > .9 * px[:, 0]) & (px[:, 2] < .92 * px[:, 0]) & (px[:, 2] > .55 * px[:, 0])
    seen = binary_opening(seen.reshape(X.shape), iterations=2); d = distance_transform_edt(np.pad(seen, 1, constant_values=True))[1:-1, 1:-1] * CELL; rest = np.exp(-np.maximum(d - .05, 0) / .13) * (d > .035); c = np.where(seen, 1., 0); print('%.1f m2 of sand in the picture' % (seen.sum() * CELL ** 2))
share = (rest * (.25 + .75 * hollow) + .004 * hollow ** 2 * (c > .15) * (d > .06)); share[~np.isfinite(share)] = 0
spot = gaussian_filter(rng.normal(size=share.shape), 7); share *= np.clip(spot / spot.std(), 0, None) ** 2          # a few together, long stretches with none


def mesh(key):
    e = bake['meshes'][key + '|sketch']; pos = np.frombuffer(base64.b64decode(e['pos']), '<f4').reshape(-1, 3); idx = np.frombuffer(base64.b64decode(e['idx']), '<i4' if e['i32'] else '<u2').reshape(-1, 3)
    n = np.frombuffer(base64.b64decode(e['nrm']), 'i1').reshape(-1, 3) / 127.; col = np.frombuffer(base64.b64decode(e['col']), 'u1').reshape(-1, 4) / 255.
    return pos, idx, n, (col[:, :3] ** 2.2 * 255).round().astype('uint8'), e['b']


bake = json.load(open(a.bake)); out = a.pack if a.into else a.out; os.makedirs(os.path.join(out, 'mesh'), exist_ok=True); pieces, laid = [], []
for kinds, count in ((SHELLS, a.shells), (STUBS, a.stubs)):
    for k in rng.choice(len(kinds), count, p=np.array([q[1] for q in kinds]) / sum(q[1] for q in kinds)):
        key, _, b = kinds[k]; w = share.copy()
        for q in laid: w[np.hypot(X - q[0], Y - q[1]) < .05] = 0
        i = rng.choice(w.size, p=w.ravel() / w.sum()); x, y = X.ravel()[i], Y.ravel()[i]; b = b * np.exp(rng.uniform(-.3, .2))
        up = np.array([-gx.ravel()[i], -gy.ravel()[i], 1.]) + np.r_[rng.normal(0, .22, 2), 0]; up /= np.linalg.norm(up); yaw = rng.uniform(0, 2 * np.pi)
        f = np.array([np.cos(yaw), np.sin(yaw), 0]); f -= up * (f @ up); f /= np.linalg.norm(f); laid.append((x, y, Z.ravel()[i] - .22 * b, key, b, np.stack([f, np.cross(up, f), up], 1)))
for key in sorted({q[3] for q in laid}):
    pos, idx, n, col, b0 = mesh(key); name = 'debris_' + key.replace('|', '_'); file = 'mesh/%s.glb' % name; mine = [q for q in laid if q[3] == key]; k = max(q[4] for q in mine) / b0
    trimesh.Trimesh(np.c_[pos[:, 0], pos[:, 2], -pos[:, 1]] * k, idx, vertex_normals=np.c_[n[:, 0], n[:, 2], -n[:, 1]], vertex_colors=np.c_[col, np.full(len(col), 255, 'uint8')], process=False).export(os.path.join(out, file))
    pieces.append(dict(piece=name, group='life', file=file, triangles_picture=len(idx), triangles_file=len(idx), count=len(mine),
        places=[np.c_[R * (b / b0 / k), [x, y, z]].round(5).ravel().tolist() for x, y, z, _, b, R in mine]))
if a.into: sc['pieces'] += pieces; json.dump(sc, open(os.path.join(a.pack, 'scene.json'), 'w'))
else: json.dump(pieces, open(os.path.join(out, 'shells.json'), 'w'))
print('%d pieces, %d kinds, %d triangles; from a stone p50 %.2f m, in the open (over .5 m) %d' % (len(laid), len(pieces), sum(p['count'] * p['triangles_file'] for p in pieces),
    np.median([d[int(round((q[1] - LO[1]) / CELL)), int(round((q[0] - LO[0]) / CELL))] for q in laid]), sum(d[int(round((q[1] - LO[1]) / CELL)), int(round((q[0] - LO[0]) / CELL))] > .5 for q in laid)))
