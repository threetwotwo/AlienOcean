#!/usr/bin/env python3
"""sand_bank.py 0.2.4 (rock cast, 27 Dec 2026): the sand that has drifted against the rocks of a level.

Rock that meets the sand along a clean line looks set down on it, however deep it sits (three fresh looks at the way's landmarks, 27 Dec: "no sand is banked against any base"). The old reef kit gave each rock a skirt of its own
(tools/lagoon_dress/export_pieces.py habitat.bank); a rock of the cast lies on any side, so here the bank is grown for the place: one for all stones that stand together, over the ground as it is drawn there.
  How high: two fifths of the rock beside it, 34 cm at most, and more on the upper side of a slope, where creeping sand is held. It fills what lies hollow near the ground, runs under the rock, and ends under the drawn sand, so no edge shows. Rock that stands less than 20 cm over the ground goes under (THIN), but for forty centimetres round a coral, whose rock has to show: crumbs of it lay on the sand like pale discs, and the low lobes of a ledge like something spilt.
  Where corals stand it stays low (a laid file with a "reef", as a garden's scene): drifted as high as elsewhere it drew the sand up over the ledge's rim, and 54 corals of the calm garden looked as if they grew out of sand again (rooted.py --seen).
  Shaded sand never lies level with the ground under it, and the drift goes on right under the rock: both let the bare ground through as bright shards with hard corners.
  UV2.x: the shade of the rock on it, 1 = open (look/ground_surface.gdshader contact_k). UV2.y = 2 over the fine sand, whose ripples are built as height: a drift with drawn ripples on top showed its outline there.

usage: sand_bank.py <laid.json: {"stones": [{"piece", "at"}]}> <level folder> <pieces folder> <out.glb> [--corals: the laid file is a scene with its "reef"] [--only v8_head_cast,v8_head_ledge]
Put the file last in the level's ground "drawn". It is lit, drawn and solid as the rest of the sand.
"""
import argparse, json, os, struct, sys
import numpy as np
from scipy import ndimage as ND
from scipy.interpolate import LinearNDInterpolator
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock'), os.path.join(HERE, '..', 'reef')]
from finish_head import write_glb
from rock_way import Cast, lay_down
C, SHARE, MOST, LEAST, ROOF, CLEAR, THIN, LIE, FLAKE = 0.09, 0.40, 0.34, 0.03, 0.06, 0.003, 0.20, 0.30, 0.04      # m: a cell; bank in shares of the rock; its height; rock higher than this over the ground is a roof; shaded sand over the ground; rock lower than this over the ground goes under
KINDS = {5121: (np.uint8, 255.0), 5123: (np.uint16, 65535.0), 5125: (np.uint32, 1.0), 5126: (np.float32, 1.0)}


def drawn(path):
    """A ground mesh: places, normals, colours, triangles, Z up."""
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + n]); B = b[28 + n:]; q = J['meshes'][0]['primitives'][0]
    def get(i):
        x = J['accessors'][i]; v = J['bufferViews'][x['bufferView']]; t, k = KINDS[x['componentType']]; w = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[x['type']]; a = np.frombuffer(B, np.uint8, offset=v.get('byteOffset', 0) + x.get('byteOffset', 0)); s = v.get('byteStride', np.dtype(t).itemsize * w)
        return np.lib.stride_tricks.as_strided(np.frombuffer(a.tobytes(), t), (x['count'], w), (s, np.dtype(t).itemsize)) / k
    up = lambda P: np.stack([P[:, 0], -P[:, 2], P[:, 1]], 1).astype(float); a = q['attributes']; c = get(a['COLOR_0']); return up(get(a['POSITION'])), up(get(a['NORMAL'])), np.c_[c, np.ones((len(c), 4 - c.shape[1]))], get(q['indices']).reshape(-1, 3).astype(np.int64)


def groups(boxes, near=1.6):      # what stands together gets one bank
    g = []
    for i, (lo, hi) in enumerate(boxes):
        own = [q for q in g if any((boxes[j][0] - near < hi).all() and (boxes[j][1] + near > lo).all() for j in q)]; g = [q for q in g if q not in own] + [sum(own, []) + [i]]
    return g


def living(reef, a, n, G, up=0.35):      # the cells where a coral's body comes within a hand of the ground, and how free the sand is to rise there: 0 in them, 1 a third of a metre away; to close over crumbs of rock: 1 a hand away; to close over the low parts of a ledge: 1 at forty centimetres
    m = np.zeros(G.shape, bool)
    for V in reef:
        if (V[:, :2].max(0) < a).any() or (V[:, :2].min(0) > a + C * n).any(): continue
        q = ((V[:, :2] - a) / C).round().astype(int); k = (q >= 0).all(1) & (q < n).all(1); q, z = q[k], V[k, 2]; k = z < G[q[:, 1], q[:, 0]] + up; m[q[k, 1], q[k, 0]] = True
    d = ND.distance_transform_edt(~m) * C if m.any() else np.full(G.shape, 9.0); return np.clip((d - 0.09) / 0.35, 0, 1), np.clip((d - 0.05) / 0.10, 0, 1), np.clip((d - 0.20) / 0.25, 0, 1)


def bank(shells, ground, tree, rng, reef=()):
    P, N, col, F = ground; a = np.min([v[:, :2].min(0) for v, _ in shells], 0) - 1.8; b = np.max([v[:, :2].max(0) for v, _ in shells], 0) + 1.8; n = ((b - a) / C).astype(int) + 1; shape = (n[1], n[0])
    def layer(meshes):
        lo, hi = np.full(shape, 99.0), np.full(shape, -99.0)
        for v, f in meshes: lay_down(v, f, a[0], a[1], C, lo, hi)
        return lo, hi
    k = ((P[F, :2].max(1) > a) & (P[F, :2].min(1) < b)).all(1); G = layer([(P, F[k])])[1]; fine = np.full((3 * n[1] - 2, 3 * n[0] - 2), -99.0); lay_down(P, F[k], a[0], a[1], C / 3, np.full(fine.shape, 99.0), fine); bare = G < -90; G[bare] = 0; lo, hi = layer(shells); lo, hi = lo - G, hi - G
    foot = (lo < ROOF) & (hi > -0.03) & ~bare
    if not foot.any(): return None
    d, near = ND.distance_transform_edt(~foot, return_indices=True); d *= C; high = ND.maximum_filter(np.where(foot, np.clip(hi, 0, 1.5), 0), int(0.5 / C) | 1); high = ND.gaussian_filter(high[tuple(near)], 3)
    gy, gx = np.gradient(ND.gaussian_filter(G, 8), C); dy, dx = np.gradient(ND.gaussian_filter(d, 3)); up = (dx * gx + dy * gy) / np.maximum(np.hypot(dx, dy), 0.2) / 0.45      # 1 = straight up a slope of 24 degrees from the rock
    r = ND.gaussian_filter(rng.normal(size=shape), 7); r /= r.std(); free, near_free, far_free = living(reef, a, n, G); H = ND.gaussian_filter(np.clip(SHARE * high, LEAST, MOST) * np.clip(1 + 0.45 * np.clip(up, -1, 1) + 0.22 * r, 0.45, 1.6) * free, 2) * free; W = 0.30 + 3.2 * H
    cover = lambda low: ND.gaussian_filter(ND.grey_dilation(np.where((hi > -0.03) & (hi < low), hi + 0.02, 0), 3), 0.8); h = ND.gaussian_filter(H * np.clip(1 - d / W, 0, 1) ** 2, 1.0); h = np.max([h, cover(ROOF) * near_free, cover(THIN) * far_free], 0)
    y, x = np.mgrid[-10:11, -10:11] * C; fan = ND.gaussian_filter(ND.grey_dilation(h, structure=-LIE * np.hypot(x, y)), 1.0) * far_free; h = np.maximum(h, fan)      # no front steeper than sand can lie: a lobe closed over had one of 40 degrees, and the sun drew the teeth of its cells on it
    lab, k_ = ND.label((hi > h) & (hi > -0.03)); crumb = (np.bincount(lab.ravel(), minlength=k_ + 1) < 12) & (np.r_[0, ND.maximum(hi - h, lab, range(1, k_ + 1))] < 0.07) if k_ else np.zeros(1, bool); crumb[0] = False; h = np.maximum(h, ND.gaussian_filter(ND.grey_dilation(np.where(crumb[lab], hi + 0.03, 0), 3), 0.8) * near_free)      # a tip of rock smaller than a hand that comes through alone reads as a shard
    down = 0.05 * np.clip((d - 0.8 * W) / (0.3 * W), 0, 1) * np.clip(1 - fan / 0.01, 0, 1); live = ((d < 1.15 * W) | ND.binary_dilation(fan > 0.002, iterations=2)) & ~bare      # (also right under the rock: left open there, a hollow of the ledge at her start showed the bare ground through the drift, and the drift's own cut edge)
    dark = 1 - 0.42 * np.exp(-d / (0.10 + 0.25 * np.clip(high, 0, 1))) * np.clip(high / 0.4, 0, 1) * np.clip((0.8 * W - d) / (0.4 * W), 0, 1); over = ND.gaussian_filter(((lo > ROOF) & (hi > -90) & (lo < 0.9)).astype(float), 1.5); dark = np.minimum(dark, 1 - 0.45 * over); dark[foot] = np.minimum(dark[foot], 0.62)
    for _ in range(3): c = np.maximum(fine - ND.map_coordinates(G + h, np.mgrid[:3 * n[1] - 2, :3 * n[0] - 2] / 3.0, order=1) + CLEAR, 0); c[fine < -90] = 0; h = h + ND.maximum_filter(c, 7)[::3, ::3] * np.clip((1 - dark) / 0.04, 0, 1)      # shaded sand lies clear of the ground everywhere between its corners: level with it, the bare ground came through in bright shards
    rock = np.full(fine.shape, -99.0)
    for v, f in shells: lay_down(v, f, a[0], a[1], C / 3, np.full(fine.shape, 99.0), rock)
    for _ in range(4):      # rock that lies level with the sand comes through between its corners in flakes: each smaller than a hand is covered
        c = rock - ND.map_coordinates(G + h, np.mgrid[:3 * n[1] - 2, :3 * n[0] - 2] / 3.0, order=1); lab, k_ = ND.label((c > -0.002) & (rock > -90))
        if not k_: break
        few = np.bincount(lab.ravel(), minlength=k_ + 1) < FLAKE / (C / 3) ** 2; few[0] = False; h = h + ND.maximum_filter(np.where(few[lab], c + 0.012, 0), 7)[::3, ::3]
    j, i = np.nonzero(live); ids = np.full(shape, -1); ids[j, i] = np.arange(len(j)); q = np.stack([ids[:-1, :-1], ids[:-1, 1:], ids[1:, 1:], ids[1:, :-1]], -1).reshape(-1, 4); q = q[(q >= 0).all(1)]; V = np.stack([a[0] + i * C, a[1] + j * C, (G + h - down)[j, i]], 1)      # its edge dives under the drawn sand, but is lit as if it lay on it: lit as it dives, it drew a ring round every rock
    K = np.unique(F[k]); own = LinearNDInterpolator(P[K, :2], np.c_[N, col][K]); like = own(V[:, :2]); m = tree.query(V[:, :2])[1]; like = np.where(np.isfinite(like), like, np.c_[N, col][m]); base = like[:, :3]; base /= np.maximum(base[:, 2:], 0.2); hy, hx = np.gradient(h, C); flat = np.clip((0.8 * W - d) / (0.45 * W), 0, 1); flat = (flat * flat * (3 - 2 * flat))[j, i]; nn = base - np.stack([hx[j, i] * flat, hy[j, i] * flat, 0 * V[:, 2]], 1);      # where it ends it is lit exactly as the ground: a tilt of three degrees there drew its outline, seen when zoomed in
    nn /= np.linalg.norm(nn, axis=1, keepdims=True)
    return V, nn, like[:, 3:], dark[j, i], np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('laid', 'level', 'pieces', 'out')]; ap.add_argument('--corals', action='store_true'); ap.add_argument('--only', default='v8_head_cast,v8_head_ledge,v8_head_ridge'); a = ap.parse_args(); res = os.path.join(HERE, '..', '..')
    S = [s for s in json.load(open(a.laid))['stones'] if s['piece'].startswith(tuple(a.only.split(',')))]; cast = Cast(a.pieces); g = [drawn(p.replace('res:/', res)) for p in json.load(open(os.path.join(a.level, 'profile.json')))['ground']['drawn'][:2]]
    near = g[0][0][:, :2].min(0) + 0.5, g[0][0][:, :2].max(0) - 0.5; far = ~((g[1][0][:, :2] > near[0]) & (g[1][0][:, :2] < near[1])).all(1); o = len(g[0][0]); T = g[1][3]; ground = [np.concatenate([g[0][k], g[1][k]]) for k in range(3)] + [np.concatenate([g[0][3], T[far[T].any(1)] + o])]; tree = cKDTree(ground[0][:, :2] + 1e4 * np.r_[np.zeros(o), ~far][:, None])      # the fine sand where it lies, the wide one beyond
    shells = []
    for s in S: A = np.array(s['at'], float).reshape(3, 4); v, f = cast.shell(s['piece']); shells.append((v @ A[:, :3].T + A[:, 3], f))
    out = []; rng = np.random.default_rng(3); reef = []
    if a.corals: from perch import points; R = json.load(open(a.laid))['reef']; reef = [points(f if os.path.exists(f) else e['file'].replace('res:/', res)) @ M[:, :3].T + M[:, 3] for e in R if '/kf_' in e['file'] for f in [os.path.join(res, e['file']).replace('.glb', '_l1.glb')] for M in np.array(e['at'], float).reshape(-1, 3, 4)]
    for q in groups([(v[:, :2].min(0), v[:, :2].max(0)) for v, _ in shells]):
        b = bank([shells[i] for i in q], ground, tree, rng, reef)
        if b is not None: out.append(b)
    n = np.cumsum([0] + [len(b[0]) for b in out]); V, N, col, dark = (np.concatenate([b[k] for b in out]) for k in range(4)); F = np.concatenate([b[4] + o for b, o in zip(out, n)]); y = lambda P: np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1)
    write_glb(a.out, [{'name': 'sand_bank', 'POSITION': y(V), 'NORMAL': y(N), 'COLOR_0': col, 'TEXCOORD_0': V[:, :2], 'TEXCOORD_1': np.c_[dark, np.where(((V[:, :2] > near[0]) & (V[:, :2] < near[1])).all(1), 2.0, dark)], 'F': F}]); print('%s: %d banks for %d stones, %d triangles' % (a.out, len(out), len(S), len(F)))


if __name__ == '__main__': main()
