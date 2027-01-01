#!/usr/bin/env python3
"""sand_bank.py 0.9.2 (rock cast, 1 Jan 2027): the sand that has drifted against the rocks of a level.

Rock that meets the sand along a clean line looks set down on it, however deep it sits (three fresh looks at the way's landmarks, 27 Dec: "no sand is banked against any base"). The old reef kit gave each rock a skirt of its own
(tools/lagoon_dress/export_pieces.py habitat.bank); a rock of the cast lies on any side, so here the bank is grown for the place: one for all stones that stand together, over the ground as it is drawn there.
  How high: two fifths of the rock beside it, 34 cm beside a boulder, a metre under a cliff, and more on the upper side of a slope, where creeping sand is held. It fills what lies hollow near the ground, runs under the rock, thins out until it lies along the ground, and only there ends under the drawn sand, so no edge shows (gone under while still 4 degrees steep, it drew a line: the light jumped by a twentieth). Rock that stands less than 6 cm over the ground goes under: crumbs of it lay on the sand like pale discs; of a rock as big as an island whole patches that nowhere stand 28 cm out.
  Where corals stand it stays low (a laid file with a "reef", as a garden's scene): drifted as high as elsewhere it drew the sand up over the ledge's rim, and 54 corals of the calm garden looked as if they grew out of sand again (rooted.py --seen).
  Shaded sand never lies level with the ground under it, and the drift goes on right under the rock: both let the bare ground through as bright shards with hard corners.
  It ends where its height AND its shade have run out, and over its last four cells it takes on the ground's own slope and light: a drift that still wore 6 % of the rock's shade at its edge drew a jagged stair on the sand of her start (0.8.2).
  UV2.x: the shade of the rock on it, 1 = open (look/ground_surface.gdshader contact_k). UV2.y = 2 over the fine sand, whose ripples are built as height: a drift with drawn ripples on top showed its outline there.

  With corals (--corals) four rules of the calm garden's own round hold too (0.2.4, joined 27 Dec): rock that stands less than 20 cm over the ground goes under (THIN), but for forty centimetres round a coral, whose rock has to show; a tip of rock smaller than a hand is covered; no front is steeper than sand can lie (LIE); rock level with the sand, which comes through it in flakes, goes under (FLAKE; since 0.8.1 beside every island rock too, for whole slivers: SLIVER). An island rock is laid there with the same small cells as a ledge: it is a low bed under corals, not a cliff.
  One rock of a finished garden changed (--keep): only the drifts of the stones that stand with the changed ones are laid anew; every other drift stays as it is, to the last corner.

  One side (0.9.0): "lee": [x, y the water goes to, share of a rock's height the sand reaches on that side, on the other, at most in m, how dark the seam at the rock is (left out: .22)] in the laid file or the --also plan, e.g. [0.75, -0.66, 0.95, 0.35, 0.6]. The sand then climbs a bed in tongues up to a hand under its corals' feet, instead of keeping 40 cm from each.

  A wall of the Canyons (--wall <folder of its raw parts>, 0.8.9) gets its drift as well; laid.json may then name no stone.

usage: sand_bank.py <laid.json: {"stones": [{"piece", "at"}], "clear": [[x, y, r], ...] no drift within r of these (a root's foot, a den; a fourth number = over how many metres it thins out, 1.4 if left out, .7 beside a low bed), "dunes": [[x, y, r, high], ...] sand that must lie here, "over": [x0, y0, x1, y1] the ground it is worked out on, as the last run printed it: give it when a stone changes, so that every drift away from that stone stays as it was (without it the grid shifts with the stones, and 23 fallen stones thirty metres off lay under new sand)}> <level folder> <pieces folder> <out.glb> [--corals: the laid file is a scene with its "reef"] [--only v8_head_cast,v8_head_ledge] [--keep old_bank.glb --was old_scene.json] [--beside old_bank.glb: the laid file holds new stones only, and the old drift stays to the millimetre under and beside theirs (corals stand on the rock's foot there); --was names the old stones, for the count of open edges] [--also plan.json: "clear" and "dunes" from there, for a scene file that a tool writes whole]
A level whose ground is only its grid (the Coral Trees) needs nothing more: the drift lies on the grid. Put the file last in the level's ground "drawn", or in the part's own "ground" (blockout_level.gd "beside"). It is lit, drawn and solid as the rest of the sand.
"""
import argparse, json, os, struct, sys
import numpy as np
from scipy import ndimage as ND
from scipy.interpolate import LinearNDInterpolator
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock'), os.path.join(HERE, '..', 'reef')]
from finish_head import write_glb
from rock_way import Cast, Sand, lay_down
SHARE, MOST, LEAST, ROOF, CLEAR, LOW, THIN, LIE, FLAKE, HAND = 0.40, 0.34, 0.03, 0.06, 0.003, 0.28, 0.20, 0.30, 0.04, 0.06      # bank in shares of the rock; its height beside a boulder, m; rock higher than this over the ground is a roof; shaded sand over the ground; a patch of an island rock lower than this goes under; with corals: rock lower than this goes under; how steep a drift may stand; m2 of rock level with the sand that go under; how far under a coral's foot sand stays, m
SLIVER = 0.5, 0.10      # m2, m: a patch of an island rock smaller and lower than this goes under: a hand's breadth of it, dusted with sand, lay before the leaning trees like cut paper (27 Dec)
REST = 33      # degrees
UP = 0.45      # how steeply a drift may rise from a coral's foot over its bed. At LIE it crept out over the level rock so flat that a strip two hands wide lay less than 5 cm out of the sand: it wore the sand's colour without the sand's light, a grey slab (28 Dec)
TOE = 0.08      # m: thinner than this the drift runs out flat
SKY, LINE = 0.55, 0.22      # the shade is painted on the sand and dims the sun there too, which the rock's own shadow does already: so of the sky's light that is hidden only the sky's share of all light goes; and a narrow dark seam where rock and sand touch
KINDS = {5121: (np.uint8, 255.0), 5123: (np.uint16, 65535.0), 5125: (np.uint32, 1.0), 5126: (np.float32, 1.0)}


def drawn(path):
    """A ground mesh: places, normals, colours, triangles, Z up."""
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + n]); B = b[28 + n:]; q = J['meshes'][0]['primitives'][0]
    def get(i):
        x = J['accessors'][i]; v = J['bufferViews'][x['bufferView']]; t, k = KINDS[x['componentType']]; w = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[x['type']]; a = np.frombuffer(B, np.uint8, offset=v.get('byteOffset', 0) + x.get('byteOffset', 0)); s = v.get('byteStride', np.dtype(t).itemsize * w)
        return np.lib.stride_tricks.as_strided(np.frombuffer(a.tobytes(), t), (x['count'], w), (s, np.dtype(t).itemsize)) / (k if w > 1 else 1)
    up = lambda P: np.stack([P[:, 0], -P[:, 2], P[:, 1]], 1).astype(float); a = q['attributes']; c = get(a['COLOR_0']); return up(get(a['POSITION'])), up(get(a['NORMAL'])), np.c_[c, np.ones((len(c), 4 - c.shape[1]))], get(q['indices']).reshape(-1, 3).astype(np.int64)


def whole(path):      # every corner of a drift this program wrote, as it stands in the file
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + n]); B = b[28 + n:]; q = J['meshes'][0]['primitives'][0]
    def get(i): x = J['accessors'][i]; w = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[x['type']]; return np.frombuffer(B, KINDS[x['componentType']][0], x['count'] * w, J['bufferViews'][x['bufferView']].get('byteOffset', 0)).reshape(-1, w)
    return {k: get(i) for k, i in q['attributes'].items()} | {'F': get(q['indices']).reshape(-1, 3).astype(np.int64)}


def grid(sand):
    """The ground of a level that has no drawn meshes: its grid as blockout_kit.gd draws it, each cell cut from its north-east to its south-west corner (cut the other way a drift lies up to a hand under the sand it is meant to lie on)."""
    g, Z = sand.g, sand.Z; ny, nx = Z.shape; y, x = np.mgrid[:ny, :nx]; P = np.stack([g['x0'] + x * g['cell'], g['y0'] + y * g['cell'], Z], -1).reshape(-1, 3).astype(float); dy, dx = np.gradient(Z, g['cell']); N = np.stack([-dx, -dy, np.ones(Z.shape)], -1).reshape(-1, 3); N /= np.linalg.norm(N, axis=1, keepdims=True)
    a = (y * nx + x)[:-1, :-1].ravel(); return P, N, np.ones((len(P), 4)), np.concatenate([np.stack([a, a + 1, a + nx + 1], 1), np.stack([a, a + nx + 1, a + nx], 1)])


def seen_ground(near, far, reach=0.16, beside=0.6):
    """The ground as it is seen where a fine sheet lies over a wide one: of each only what lies on top. The fine sheet of the calm garden is no rectangle but a strip along her way; taken for one, the sand beside it was "no ground", and a drift 24 cm high was cut off there in a row of teeth (0.8.4). Where the two meet, some cells find neither: bank() closes them, or the drift gets small holes. The wide sheet is cut out under the fine one: where it has no corner within `beside`, the fine one can't dive under it (measured against corners up to 30 m away, 30,000 corners of her way's sand were "buried", and drifts beside the ledge at (-3, -31) were cut off 8 cm high, 0.8.5)."""
    T = cKDTree(near[0][:, :2]); W = cKDTree(far[0][:, :2]); d, i = T.query(far[0][:, :2]); under = (d < reach) & (near[0][i, 2] > far[0][:, 2] - 0.02); q, j = W.query(near[0][:, :2], 3); w = 1 / np.maximum(q, 1e-3) ** 2; dives = near[0][:, 2] < (far[0][j, 2] * w).sum(1) / w.sum(1) - 0.10; dives &= q[:, 0] < beside
    o = len(near[0]); tri = [near[3][~dives[near[3]].all(1)], far[3][~under[far[3]].all(1)] + o]; hid = np.r_[dives, under]; up = T.data[~dives]; top = cKDTree(up)
    return [np.concatenate([near[k], far[k]]) for k in range(3)] + [np.concatenate(tri)], cKDTree(np.r_[near[0], far[0]][:, :2] + 1e4 * hid[:, None]), lambda V: top.query(V[:, :2])[0] < reach


def groups(boxes, near=1.6):      # what stands together gets one bank
    g = []
    for i, (lo, hi) in enumerate(boxes):
        own = [q for q in g if any((boxes[j][0] - near < hi).all() and (boxes[j][1] + near > lo).all() for j in q)]; g = [q for q in g if q not in own] + [sum(own, []) + [i]]
    return g


def living(reef, a, n, G, C, up=0.35):      # the cells where a coral's body comes within a hand of the ground, and how free the sand is to rise there: 0 in them, 1 a third of a metre away; to close over crumbs of rock: 1 a hand away; to close over the low parts of a bed: 1 at forty centimetres
    m = np.zeros(G.shape, bool)
    for V in reef:
        if (V[:, :2].max(0) < a).any() or (V[:, :2].min(0) > a + C * n).any(): continue
        q = ((V[:, :2] - a) / C).round().astype(int); k = (q >= 0).all(1) & (q < n).all(1); q, z = q[k], V[k, 2]; k = z < G[q[:, 1], q[:, 0]] + up; m[q[k, 1], q[k, 0]] = True
    d = ND.distance_transform_edt(~m) * C if m.any() else np.full(G.shape, 9.0); return np.clip((d - 0.09) / 0.35, 0, 1), np.clip((d - 0.05) / 0.10, 0, 1), np.clip((d - 0.20) / 0.25, 0, 1)


def feet(reef, roots, a, n, G, C, hi):
    """How high sand may lie round the corals: a hand under the foot of each, where it holds on to its rock, and up from there no steeper than sand lies; under its low branches a finger's breadth of water stays. So a drift climbs a bed's face right beside them and none looks grown out of it (28 Dec; before, sand stayed off everything within 40 cm of a coral, and as a bed's edge is where they stand, every bed kept a bare step: "coral clumps sit on bare slabs like displays")."""
    z = np.full(G.shape, 9.0)
    for V, o in zip(reef, roots):
        if (V[:, :2].max(0) < a).any() or (V[:, :2].min(0) > a + C * n).any(): continue
        q = ((V[:, :2] - a) / C).round().astype(int); k = (q >= 0).all(1) & (q < n).all(1); q, h, r = q[k], V[k, 2], np.hypot(*(V[k, :2] - o[:2]).T)
        if not len(q): continue
        g = G[q[:, 1], q[:, 0]]; k = (h - g > np.maximum(hi[q[:, 1], q[:, 0]], 0) - 0.02) & (h - g < 1.2); q, h, r, g = q[k], h[k], r[k], g[k]
        if not len(q): continue
        w = np.percentile(r, 90); near = r < max(0.12, 0.35 * w); lim = h - np.where(near, HAND, 0.03); np.minimum.at(z, (q[:, 1], q[:, 0]), lim - g)
    m = int(1.4 / C); y, x = np.mgrid[-m:m + 1, -m:m + 1] * C; return ND.grey_erosion(z, structure=-UP * np.clip(np.hypot(x, y) - 0.14, 0, None), mode='nearest')


def crevice(shows, tall, C):
    """How dark the seam may be, 0.2 to 1: rock that stands two hands out of the sand leaves a crevice at its foot, a bed that runs out under it leaves none. (One dark seam for all: the sand on a bed's flat end, which takes its shade from the seam, turned to a grey slab)"""
    return np.clip(ND.gaussian_filter(ND.maximum_filter(np.where(shows, tall, 0), max(3, int(0.24 / C) | 1)), 0.05 / C) / 0.22, 0.2, 1)

def thick(h): return (h + np.sqrt(h * h + 4 * TOE * h)) / 2      # what h must be for the drift to stand that high once its toe has run out flat (h * h / (h + TOE), below)


def stands(blocks, a, n, G, C):
    """Where rock stands in the sand or hangs low over it, and how high it goes up from there without a gap. The lowest and highest rock of a column do not tell: under an arch that has rock below the sand too, all looked solid, and the sand of the whole gate lay in shade (27 Dec)."""
    y, x = np.mgrid[:n[1], :n[0]]; p = np.stack([a[0] + x.ravel() * C, a[1] + y.ravel() * C, G.ravel()], 1); low = np.full(len(p), 9.0); top = np.zeros(len(p)); on = np.ones(len(p), bool)
    for z in np.r_[0.0, 0.25, 0.5, 0.75, np.arange(1.0, 5.2, 0.4)]:
        i = np.flatnonzero(on | (z <= 0.75)); d = np.full(len(p), 9.0); d[i] = np.min([k.far(p[i] + [0, 0, z], M, at) for k, M, at in blocks], axis=0)
        if z <= 0.75: low = np.minimum(low, np.where(d < 0.12, z, 9.0)); on = low < 9
        else: on &= d < 0.12
        top[on & (d < 0.12)] = z
    return low.reshape(G.shape), top.reshape(G.shape)


def slide(G, h, C):
    """Sand stands no steeper than REST: what is piled higher slides down, over ground that is as steep as that without a halt. Banks a metre high beside an island rock stood at 55 degrees (27 Dec); no sand does, and the ground's surface, which takes a steep place for bare hard ground (look/world_surface.gdshaderinc, from 37 degrees on), drew a grey scribbled smudge there."""
    h = h.copy(); t = np.tan(np.radians(REST)) * C
    for _ in range(int(80 / C)):
        most = 0.0
        for y, x in ((0, 1), (1, 0), (1, 1), (1, -1)):
            a = np.s_[:h.shape[0] - y, max(-x, 0):h.shape[1] - max(x, 0)], np.s_[y:, max(x, 0):h.shape[1] - max(-x, 0)]; f = (G + h)[a[0]] - (G + h)[a[1]]; go = np.sign(f) * np.clip(np.abs(f) - t * np.hypot(x, y), 0, None) / 4; go = np.clip(go, -h[a[1]] / 2, h[a[0]] / 2); h[a[0]] -= go; h[a[1]] += go; most = max(most, np.abs(go).max())
        if most < 0.0015: break
    return ND.gaussian_filter(h, 0.7)


def blown(dunes, a, n, C):
    """Sand the place asks for, as heights over its ground: [x, y, r, high] = a low round dune. It closes over the end of a bed that would lie on the sand like a finger, or over a thin sheet of rock in her way."""
    X, Y = np.meshgrid(a[0] + np.arange(n[0]) * C, a[1] + np.arange(n[1]) * C); h = np.zeros(X.shape)
    for x, y, r, high in dunes: k = np.clip(1 - np.hypot(X - x, Y - y) / r, 0, 1); h = np.maximum(h, high * k * k * (3 - 2 * k))
    return h


def hidden(rock, sand, C):
    """The share of the sky that rock takes from the sand beside it: how high it stands in sixteen directions, seen from there. A share of the nearest rock's height, as before, drew a grey smudge a metre wide round a stone no higher than a hand, and one over rock the drift had closed over (27 Dec)."""
    t = np.zeros(sand.shape); n = 16
    for k in range(n):
        up = np.zeros(sand.shape); c, q = np.cos(2 * np.pi * k / n), np.sin(2 * np.pi * k / n)
        for r in np.r_[0.12, 0.2, 0.35, 0.55, 0.8, 1.2, 1.7, 2.4, 3.4]:
            y, x = round(q * r / C), round(c * r / C)
            if x or y: m = np.full(sand.shape, -99.0); h, w = sand.shape; m[max(-y, 0):h - max(y, 0), max(-x, 0):w - max(x, 0)] = rock[max(y, 0):h - max(-y, 0), max(x, 0):w - max(-x, 0)]; up = np.maximum(up, (m - sand) / (C * np.hypot(x, y)))
        t += up ** 2 / (1 + up ** 2) / n
    return ND.gaussian_filter(np.clip(t, 0, 0.58), 1)


def near_top(v, f, ground):      # of a rock as big as an island only what comes near the sand is laid out in cells
    P = ground[0]; g = P[cKDTree(P[:, :2]).query(v[:, :2])[1], 2]; k = (v[:, 2] > g - 1.0)[f].any(1); u, q = np.unique(f[k], return_inverse=True); return v[u], q.reshape(-1, 3)


def bed(h, over_low, hi, near_free, far_free, C):
    """A low bed of rock under corals (the calm garden, 27 Dec): its lobes of less than a hand's length go under, but for the rock round a coral (a lobe, not the foot of a face that goes on up: asked cell by cell, every place where a face passed 20 cm got a sharp peak of sand, 0.8.3); the drift over them stands no steeper than sand can lie; and a tip that comes through alone, smaller than a hand, goes under too."""
    low = ND.gaussian_filter(ND.grey_dilation(np.where((hi > -0.03) & (hi < THIN) & (ND.maximum_filter(hi, 5) < THIN + 0.03), hi + 0.02, 0), 3), 0.8) * far_free; h = np.maximum(h, low); y, x = np.mgrid[-10:11, -10:11] * C; fan = ND.gaussian_filter(ND.grey_dilation(h, structure=-LIE * np.hypot(x, y)), 1.0) * far_free; h = np.maximum(h, fan)
    lab, k = ND.label((hi > h) & (hi > -0.03)); crumb = (np.bincount(lab.ravel(), minlength=k + 1) < 12) & (np.r_[0, ND.maximum(hi - h, lab, range(1, k + 1))] < 0.07) if k else np.zeros(1, bool); crumb[0] = False; tip = ND.gaussian_filter(ND.grey_dilation(np.where(crumb[lab], hi + 0.03, 0), 3), 0.8) * near_free
    return np.max([over_low, low, tip], 0), np.maximum(h, tip)


def flakes(h, G, shells, a, C, free):      # rock that lies level with the sand comes through between its corners in flakes: each smaller than a hand is covered
    n = h.shape; at = np.mgrid[:3 * n[0] - 2, :3 * n[1] - 2] / 3.0; rock = np.full(at.shape[1:], -99.0)
    for v, f in shells: lay_down(v, f, a[0], a[1], C / 3, np.full(rock.shape, 99.0), rock)
    for _ in range(4):
        c = rock - ND.map_coordinates(G + h, at, order=1); lab, k = ND.label((c > -0.002) & (rock > -90))
        if not k: break
        big = np.bincount(lab.ravel(), minlength=k + 1) * (C / 3) ** 2; few = big < FLAKE; few = few | ((big < SLIVER[0]) & (np.r_[0, ND.maximum(c, lab, range(1, k + 1))] < SLIVER[1])) if C > 0.1 else few; few[0] = False; h = h + ND.gaussian_filter(ND.maximum_filter(np.where(few[lab], c + 0.03 if C > 0.1 else c + 0.012, 0), 13 if C > 0.1 else 7), 2 if C > 0.1 else 0)[::3, ::3] * (free if C > 0.1 else 1)
    return h


def bank(shells, ground, tree, rng, reef=(), blocks=(), clear=(), dunes=(), over=(), lee=(), roots=()):
    P, N, col, F = ground; C = 0.09 if len(reef) or max(np.ptp(np.concatenate([v[:, :2] for v, _ in shells]), axis=0)) < 18 else 0.2; roof = ROOF if C < 0.1 else 0.9      # m, a cell: beside a rock as big as an island a wider one will do, and there sand has filled what hangs less than .9 m over it (else its lowest lobes lie on the sand like drops, or a foot looks set on a table), and it goes on up to the middle of a round belly (.38 below)
    if len(reef): shells = [near_top(v, f, ground) for v, f in shells]
    a = np.min([v[:, :2].min(0) for v, _ in shells], 0) - 4; b = np.max([v[:, :2].max(0) for v, _ in shells], 0) + 4; a, b = (np.minimum(a, over[:2]), np.maximum(b, over[2:])) if len(over) else (a, b); print('worked out "over": %s' % json.dumps([float(x) for x in (*a, *b)])); n = ((b - a) / C).astype(int) + 1; shape = (n[1], n[0])
    def layer(meshes):
        lo, hi = np.full(shape, 99.0), np.full(shape, -99.0)
        for v, f in meshes: lay_down(v, f, a[0], a[1], C, lo, hi)
        return lo, hi
    k = ((P[F, :2].max(1) > a) & (P[F, :2].min(1) < b)).all(1); G = layer([(P, F[k])])[1]; fine = np.full((3 * n[1] - 2, 3 * n[0] - 2), -99.0); lay_down(P, F[k], a[0], a[1], C / 3, np.full(fine.shape, 99.0), fine); bare = G < -90; seam = bare & ND.binary_closing(np.pad(~bare, 2), np.ones((3, 3)))[2:-2, 2:-2]; G[seam] = G[tuple(q[seam] for q in ND.distance_transform_edt(bare, return_distances=False, return_indices=True))]; bare &= ~seam; G[bare] = 0; lo, hi = layer(shells); lo, hi = lo - G, hi - G
    foot = (lo < roof) & (hi > -0.03) & ~bare
    if blocks: low, top = stands(blocks, a, n, G, C); foot &= low <= roof; hi = np.where(foot, np.minimum(hi, top + 0.4), hi); lo = np.where((lo < roof) & ~foot, 99.0, lo)
    if not foot.any(): return None
    d, near = ND.distance_transform_edt(~foot, return_indices=True); d *= C; high = ND.maximum_filter(np.where(foot, np.clip(hi, 0, 5), 0), int(0.5 / C) | 1); high = ND.gaussian_filter(high[tuple(near)], 3)
    gy, gx = np.gradient(ND.gaussian_filter(G, 8), C); dy, dx = np.gradient(ND.gaussian_filter(d, 3)); up = (dx * gx + dy * gy) / np.maximum(np.hypot(dx, dy), 0.2) / 0.45      # 1 = straight up a slope of 24 degrees from the rock
    flat = np.zeros(shape, bool)
    if C > 0.1:      # a patch of rock that shows but nowhere stands a hand's length over the sand looks like spilt paint: it goes under, whole
        lab, cnt = ND.label((hi > 0) & foot, np.ones((3, 3))); tall = np.r_[99.0, ND.maximum(hi, lab, np.arange(1, cnt + 1))] if cnt else np.array([99.0]); flat = tall[lab] < LOW; flat[lab == 0] = False
    r = ND.gaussian_filter(rng.normal(size=shape), 7); r /= r.std(); free, near_free, far_free = living(reef, a, n, G, C); H = ND.gaussian_filter(np.clip(np.minimum(SHARE * high, MOST) + 0.2 * np.clip(high - MOST / SHARE, 0, None), LEAST, None) * np.clip(1 + 0.45 * np.clip(up, -1, 1) + 0.22 * r, 0.45, 1.6) * free, 2) * free; W = 0.30 + 3.2 * H
    if lee:      # the water comes from one side: in the rock's lee sand lies up to `share` of its height and trails off, on the other side it is scoured. The whole place leans one way then, and beds come out of the sand on one side and show their broken edge on the other
        gy, gx = np.gradient(ND.gaussian_filter(np.clip(hi, -0.1, 1.2), 3), C); s = -(gx * lee[0] + gy * lee[1]) / np.maximum(np.hypot(gx, gy), 0.08); near_s = s[tuple(near)]; s = ND.gaussian_filter(np.where(foot, s, near_s), 4); s = np.clip(0.5 + 0.9 * s, 0, 1); s = s * s * (3 - 2 * s); share = lee[3] + (lee[2] - lee[3]) * s
        may = feet(reef, roots, a, n, G, C, np.where(foot, hi, -9.0)) if len(reef) else np.full(shape, 9.0); swell = ND.gaussian_filter(rng.normal(size=shape), 0.55 / C); swell = np.clip(1 + 0.42 * swell / swell.std(), 0.6, 1.8)      # tongues: here it stops at half the face, a step farther it runs over the edge and onto the bed
        H = ND.gaussian_filter(np.minimum(share * high * swell, lee[4] if len(lee) > 4 else 0.45), 2); H = thick(np.minimum(H, np.maximum(may, 0))); W = (0.30 + 3.2 * H) * (0.8 + 0.8 * s)
    h = ND.gaussian_filter(H * np.clip(1 - d / (0.95 * W), 0, 1) ** (1.6 if lee else 2.4), 1.0); over_low = ND.gaussian_filter(ND.grey_dilation(np.where((hi > -0.03) & (hi < 0.06), hi + 0.02, 0), 3), 0.8) * near_free; h = np.maximum(h, over_low); h = np.maximum(h, ND.gaussian_filter(ND.grey_dilation(np.where(flat, hi + 0.10, 0), 5), 1.2)) if flat.any() else h; h = np.maximum(h, ND.gaussian_filter(ND.grey_dilation(np.where((lo > 0) & (lo < roof) & foot, lo + 0.38, 0), 5), 2.2)) if C > 0.1 else h; h = np.maximum(h, blown(dunes, a, n, C)); h = slide(G, h, C) if C > 0.1 else h
    if len(reef): over_low, h = bed(h, over_low, hi, near_free, far_free, C)
    if lee: h = np.minimum(h, np.maximum(thick(np.maximum(may, 0)), over_low))
    stay = np.ones(shape)
    for x, y, r, *out in clear: open_ = np.clip((np.hypot(a[0] + np.arange(n[0]) * C - x, (a[1] + np.arange(n[1]) * C - y)[:, None]) - r) / (out[0] if out else 1.4), 0, 1); open_ = open_ * open_ * (3 - 2 * open_); h = h * open_; over_low = over_low * open_; stay = stay * open_      # a place that must stay as it is (a root's foot, a den): the drift thins out over 1.4 m before it (over .8 m its edge stood steeper than sand can)
    h = np.maximum(h * h / (h + TOE), over_low)
    if C < 0.1:      # a low bit of rock that comes through alone, by less than a hand, looks like a flat scrap of paint on the sand: it goes under, whole (1 Jan, two judges)
        through = foot & (hi > h - 0.02); lab, cnt = ND.label(through, np.ones((3, 3))); scrap = np.zeros(shape, bool)
        if cnt: scrap = ((np.bincount(lab.ravel(), minlength=cnt + 1) * C * C < 0.15) & (np.r_[9.0, ND.maximum(hi - h, lab, np.arange(1, cnt + 1))] < 0.08))[lab] & through
        if scrap.any(): h = np.maximum(h, ND.gaussian_filter(ND.grey_dilation(np.where(scrap, hi + 0.06, 0), 9), 1.5) * near_free)
    shows = foot & ~flat & (hi > h + 0.05); dark = 1 - np.clip((0.8 * W - d) / (0.4 * W), 0, 1) * (SKY * hidden(np.where(shows, hi, -9.0) + G, G + h, C) + (lee[5] if len(lee) > 5 else LINE) * (crevice(shows, hi - h, C) if lee else 1) * (np.exp(-ND.distance_transform_edt(~shows) * C / 0.12) if shows.any() else 0))
    over = ND.gaussian_filter(((lo > roof) & (hi > -90) & (lo < 0.9)).astype(float), 1.5); dark = np.minimum(dark, 1 - 0.45 * over); dark[shows] = np.minimum(dark[shows], 0.62)
    lies = ((h > 0.001) | foot | ((dark < 0.99) & (stay > 0.5))) & (ND.distance_transform_edt(foot) * C < (99 if C < 0.1 else 8 * C)); off = ND.distance_transform_cdt(~lies, 'chessboard'); live = (off <= 2) & ~bare; down = 0.025 * off; rim = np.clip((ND.distance_transform_edt(lies) - 1) / 4, 0, 1); rim = rim * rim * (3 - 2 * rim); dark = 1 - (1 - dark) * rim      # it thins out until it lies along the ground, then runs two cells on, under the drawn sand: cut off where it was still 2 cm thick, its edge stood out as a stair of cells, a jagged line on the sand. (Under a boulder it goes right through: left open there, a hollow of the ledge at her start showed the bare ground through the drift. Under an island 1.6 m are enough)
    for _ in range(3): c = np.maximum(fine - ND.map_coordinates(G + h, np.mgrid[:3 * n[1] - 2, :3 * n[0] - 2] / 3.0, order=1) + CLEAR, 0); c[fine < -90] = 0; h = h + ND.maximum_filter(c, 7)[::3, ::3] * np.clip((1 - dark) / 0.04, 0, 1)      # shaded sand lies clear of the ground everywhere between its corners: level with it, the bare ground came through in bright shards
    if len(reef) or C > 0.1: h = flakes(h, G, shells, a, C, near_free * stay)
    for _ in range(4 if C < 0.1 else 0): even = ND.gaussian_filter(h, 1.5); h = np.where((h > even + 0.008) & ((hi < even) | (ND.maximum_filter(hi, 5) > even + 0.10)), even + 0.008, h)      # a crest of a hand's width stands as a spike before the rock: it settles, but where it hides a crumb of rock that would come through alone
    if C < 0.1: y, x = np.mgrid[-4:5, -4:5] * C; even = ND.gaussian_filter(h, 1.5); left = np.where(h > even + 0.008, h, -9.0); h = np.maximum(h, np.where(h > 0.001, ND.grey_dilation(left, structure=-0.22 * np.hypot(x, y)), 0))      # and what must stay high gets a round back
    j, i = np.nonzero(live); ids = np.full(shape, -1); ids[j, i] = np.arange(len(j)); q = np.stack([ids[:-1, :-1], ids[:-1, 1:], ids[1:, 1:], ids[1:, :-1]], -1).reshape(-1, 4); q = q[(q >= 0).all(1)]; V = np.stack([a[0] + i * C, a[1] + j * C, (G + h - down)[j, i]], 1)      # its edge dives under the drawn sand, but is lit as if it lay on it: lit as it dives, it drew a ring round every rock
    K = np.unique(F[k]); own = LinearNDInterpolator(P[K, :2], np.c_[N, col][K]); like = own(V[:, :2]); m = tree.query(V[:, :2])[1]; like = np.where(np.isfinite(like), like, np.c_[N, col][m]); base = like[:, :3]; base /= np.maximum(base[:, 2:], 0.2); hy, hx = np.gradient(h, C); hy = hy * rim; hx = hx * rim; nn = base - np.stack([hx[j, i], hy[j, i], 0 * V[:, 2]], 1); nn /= np.linalg.norm(nn, axis=1, keepdims=True)
    return (V, nn, like[:, 3:], dark[j, i], np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])), (a, C, np.where(bare, np.nan, G + h), dark[tuple(ND.distance_transform_edt(shows, return_indices=True)[1])] if shows.any() and not shows.all() else dark)      # (on the rock itself: the shade of the sand beside it)


def rise(tops, sand, path, c=0.2, beside=None):
    """How much higher the drawn sand lies than the level's own grid, round every rock: what the rock's skin needs to run into it without a line (look/rock_surface.gdshader bank_map). Little file: x, z of its corner, cell, width, height (5 floats), then pairs of halves: the rise, and how light the sand is there (1 = open), so that sand on the rock is no darker than the sand beside it: with one number for all, .58, a low rock's foot was grey, like a ghost of the rock."""
    lo = np.min([q[0] for q in tops], 0); hi = np.max([a + C * np.array(h.shape)[::-1] for a, C, h, _ in tops], 0); n = np.ceil((hi - lo) / c).astype(int) + 1; X, Y = np.meshgrid(lo[0] + np.arange(n[0]) * c, lo[1] + np.arange(n[1]) * c); R = np.zeros(X.shape); L = np.ones(X.shape); G = sand(X.ravel(), Y.ravel()).reshape(X.shape)
    for a, C, h, light in tops:
        q = [(Y - a[1]) / C, (X - a[0]) / C]; inn = (q[0] >= 0) & (q[1] >= 0) & (q[0] <= h.shape[0] - 1) & (q[1] <= h.shape[1] - 1); edge = np.minimum(np.minimum(q[0], h.shape[0] - 1 - q[0]), np.minimum(q[1], h.shape[1] - 1 - q[1])) * C; v = ND.map_coordinates(np.nan_to_num(h, nan=-99), [k[inn] for k in q], order=1); d = v - G[inn]; R[inn] = np.where(np.abs(d) < 3, d, 0) * np.clip(edge[inn], 0, 1); L[inn] = np.minimum(L[inn], 1 - (1 - ND.map_coordinates(light, [k[inn] for k in q], order=1)) * np.clip(edge[inn], 0, 1))      # it fades out at the edge of its patch
    if beside:      # an older drift that stays: the higher of the two, the darker of the two
        b = open(beside, 'rb').read(); x, z, c0, w, k = np.frombuffer(b, '<f4', 5); w, k = int(w), int(k); q = np.frombuffer(b, '<f2', offset=20).reshape(k, w, 2)[::-1].astype(float); at = np.array([x, -z - (k - 1) * c0]); a_ = np.minimum(lo, at); e = np.maximum(lo + (n - 1) * c, at + (np.array([w, k]) - 1) * c0); n2 = np.ceil((e - a_) / c - 1e-3).astype(int) + 1; X, Y = np.meshgrid(a_[0] + np.arange(n2[0]) * c, a_[1] + np.arange(n2[1]) * c); own = lambda f, o, s_, none: ND.map_coordinates(f, [(Y - o[1]) / s_, (X - o[0]) / s_], order=1, mode='constant', cval=none); R = np.maximum(own(R, lo, c, 0), own(q[..., 0], at, c0, 0)); L = np.minimum(own(L, lo, c, 1), own(q[..., 1], at, c0, 1)); lo, n = a_, n2
    R = R[::-1]; L = L[::-1]; open(path, 'wb').write(np.array([lo[0], -(lo[1] + (n[1] - 1) * c), c, n[0], n[1]], '<f4').tobytes() + np.stack([R, L], -1).astype('<f2').tobytes()); print('%s: %d x %d, up to %.2f m' % (path, n[0], n[1], R.max()))      # (rows run north to south, as the game's z does)


def laid(old, shells=()):
    """The drifts that stay (--keep) as rise() wants them: with only the new ones in its file, every other rock of the place was told that no sand has drifted there, and no sand ran up over its foot (28 Dec).
    shells: the stones that stand in them. A drift goes on under its rock, and there it is dark; what the rock's skin has to know is the shade of the open sand beside it, as bank() says it. Read straight from the file, a kept rock wore sand half as light as the sand at its foot (0.9.1)."""
    if not len(old['F']): return []      # (every drift is laid anew)
    V = old['POSITION'][:, [0, 2, 1]].astype(float) * [1, -1, 1]; F = old['F']; lab = connected_components(coo_matrix((np.ones(2 * len(F)), (F[:, [0, 1]].ravel(), F[:, [1, 2]].ravel())), (len(V),) * 2), False)[1]; out = []; C = 0.09
    for q in range(lab.max() + 1):
        k = lab == q
        if k.sum() < 60: continue      # (a crumb of a drift: its neighbour's edge)
        f = F[k[F[:, 0]]]; a = V[k, :2].min(0); n = np.ceil((V[k, :2].max(0) - a) / C).astype(int) + 1; h = np.full((n[1], n[0]), -99.0); lay_down(V, f, *a, C, np.full(h.shape, 99.0), h); light = np.full(h.shape, -99.0); lay_down(np.c_[V[:, :2], old['TEXCOORD_1'][:, 0]], f, *a, C, np.full(h.shape, 99.0), light); out.append((a, C, np.where(h < -90, np.nan, h), np.where(light < -90, 1.0, light)))
        a, C, h, light = out[-1]; top = np.full(h.shape, -99.0)
        for v, t in shells: lay_down(v, t[((v[t][:, :, :2].max(1) > a) & (v[t][:, :, :2].min(1) < a + C * n)).all(1)], *a, C, np.full(h.shape, 99.0), top)
        shows = top > np.nan_to_num(h, nan=-99) + 0.05
        if shows.any() and not shows.all(): out[-1] = (a, C, h, light[tuple(ND.distance_transform_edt(shows, return_indices=True)[1])])
    return out


def beside(shells, was, S, W, ground, near=2.5):
    """Which stones' drifts must be laid anew when some of a finished place's stones have changed, and which corners of the old drift go with them: the changed ones, whatever stood in one bank with a stone that is gone, and what stands within `near` of a new one where that comes near the sand."""
    P = lambda v, f: near_top(v, f, ground)[0][:, :2]; key = lambda s: (s['piece'], *np.round(s['at'], 4)); new, old = [key(s) for s in S], [key(s) for s in W]; tn, to = [P(*q) for q in shells], [P(*q) for q in was]
    bank_of = groups([(v[:, :2].min(0), v[:, :2].max(0)) for v, _ in was]); far = cKDTree(np.concatenate([p for p, k in zip(tn, new) if k not in old] + [p for p, k in zip(to, old) if k not in new]))
    go = [q for q in bank_of if any(len(to[i]) and far.query(to[i])[0].min() < near for i in q)]; gone = {i for q in go for i in q}; again = [i for i, k in enumerate(new) if k not in old or old.index(k) in gone]; T = cKDTree(np.concatenate(to)); who = np.repeat(np.arange(len(to)), [len(p) for p in to])
    return again, lambda V: np.isin(who[T.query(V[:, :2])[1]], list(gone))


def open_ends(P, F, ground, rocks=(), C=0.06, most=0.01):
    """Corners on a drift's edge that stand more than a centimetre over the drawn sand: 0 is right. Where it is not, the drift is cut off in the open and shows as a row of teeth (0.8.4). An edge inside a rock does not count: under an island the drift ends on purpose, and 96 corners half a metre deep in the leaning trees' rocks were reported as cut (0.8.6)."""
    u, i = np.unique(np.round(P, 3), axis=0, return_inverse=True); i = i.ravel(); e, c = np.unique(np.sort(i[np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])], 1), axis=0, return_counts=True); q = u[np.unique(e[c == 1])]
    a, b = P[:, :2].min(0) - 0.5, P[:, :2].max(0) + 0.5; n = ((b - a) / C).astype(int) + 1; G = np.full((n[1], n[0]), -99.0); T = ground[3]; X = ground[0][T, :2]; lay_down(ground[0], T[((X.max(1) > a) & (X.min(1) < b)).all(1)], a[0], a[1], C, np.full(G.shape, 99.0), G)
    k = ((q[:, :2] - a) / C).round().astype(int); g = ND.maximum_filter(G, 3)[k[:, 1], k[:, 0]]; q = q[(g > -90) & (q[:, 2] - g > most)]
    for r, M, at in rocks if len(q) else (): q = q[r.far(q, M, at) > 0]
    return q


def standing(raw):
    """A wall of tools/blockout/wall_solid.py as a shell on the garden's map: its solid parts, joined. It is no stone of the cast and has no .sdf, so of a drift's edge under it nothing is known: "edges cut off" counts those too."""
    sys.path.insert(0, os.path.join(HERE, '..', 'blockout')); import glob, re, first_cave_light as FC, wall_solid as WS
    at = WS.sand(); V, F, n = [], [], 0
    for f in sorted(q for q in glob.glob(os.path.join(raw, '*.raw')) if re.search(r'solid_\d+\.raw$', q)): v, _, _, t = FC.read(f); V.append(np.c_[at(v, 0), at(v, 1), v[:, 2]]); F.append(t + n); n += len(v)
    V, F = np.concatenate(V).astype(float), np.concatenate(F).astype(np.int64); return V[::7], V, F


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('laid', 'level', 'pieces', 'out')]; ap.add_argument('--corals', action='store_true'); [ap.add_argument(x) for x in ('--keep', '--was', '--also', '--beside', '--wall')]; ap.add_argument('--apart', action='store_true'); ap.add_argument('--only', default='v8_head_cast,v8_head_ledge,v8_head_ridge'); a = ap.parse_args(); res = os.path.join(HERE, '..', '..')
    mine = lambda path: [s for s in json.load(open(path))['stones'] if s['piece'].startswith(tuple(a.only.split(',')))]; S = mine(a.laid); cast = Cast(a.pieces)
    if a.wall: cast.m['wall'] = standing(a.wall); S = [{'piece': 'wall', 'at': [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0]}] + S
    names = json.load(open(os.path.join(a.level, 'profile.json')))['ground'].get('drawn', [])[:2]
    if names:
        g = [drawn(p.replace('res:/', res)) for p in names]; ground, tree, fine = seen_ground(*g)
    else: ground = grid(Sand(a.level)); fine = lambda V: np.zeros(len(V), bool); tree = cKDTree(ground[0][:, :2])
    from isle_build import Rock; field = {n: Rock(os.path.join(a.pieces, n + '.sdf'), 2.0) for n in {s['piece'] for s in S} if os.path.exists(os.path.join(a.pieces, n + '.sdf'))}
    def lie(rows): return [(v @ A[:, :3].T + A[:, 3], f) for s in rows for A in [np.array(s['at'], float).reshape(3, 4)] for v, f in [cast.shell(s['piece'])]]
    shells = lie(S); old = None
    if a.keep:
        again, gone = beside(shells, lie(mine(a.was)), S, mine(a.was), ground); stay = [q for i, q in enumerate(shells) if i not in again]; S, shells = [S[i] for i in again], [shells[i] for i in again]; old = whole(a.keep); V = old['POSITION'] * [1, 1, -1]; lab = connected_components(coo_matrix((np.ones(2 * len(old['F'])), (old['F'][:, [0, 1]].ravel(), old['F'][:, [1, 2]].ravel())), (len(V),) * 2), False)[1]; V = V[:, [0, 2, 1]]
        out_ = np.bincount(lab, gone(V)) / np.bincount(lab) > .5; k = ~out_[lab]; f = old['F'][k[old['F'][:, 0]]]; u, q = np.unique(f, return_inverse=True); print('kept as they are: %d of %d corners; laid anew: %d stones' % (len(u), len(V), len(S))); old = {n: v[u] for n, v in old.items() if n != 'F'} | {'F': q.reshape(-1, 3)}
    out = []; tops = []; rng = np.random.default_rng(3); reef = []; roots = []; also = json.load(open(a.also or a.laid))
    if a.corals: from perch import points; R = json.load(open(a.laid))['reef']; reef = [points(f if os.path.exists(f) else e['file'].replace('res:/', res)) @ M[:, :3].T + M[:, 3] for e in R if '/kf_' in e['file'] for f in [os.path.join(res, e['file']).replace('.glb', '_l1.glb')] for M in np.array(e['at'], float).reshape(-1, 3, 4)]
    if a.corals: roots = [M[:, 3] for e in R if '/kf_' in e['file'] for M in np.array(e['at'], float).reshape(-1, 3, 4)]
    if a.corals:      # a large anemone sits on rock as a coral does, though it is no coral: the sand stays under its foot
        for e in json.load(open(a.laid)).get('soft', []):
            for M in np.array(e['at'], float).reshape(-1, 3, 4) if 'anemone' in e['kind'] else ():
                k = np.linalg.norm(M[:, 0]); t = np.linspace(0, 2 * np.pi, 12, endpoint=False)
                if k >= 0.5: reef.append(np.concatenate([M[:, 3] + r * k * np.stack([np.cos(t), np.sin(t), 0 * t], 1) for r in (0.12, 0.3, 0.42)])); roots.append(M[:, 3])
    for q in groups([(v[:, :2].min(0), v[:, :2].max(0)) for v, _ in shells]):
        M = [np.array(S[i]['at'], float).reshape(3, 4) for i in q]; rng = np.random.default_rng(3) if also.get('over') else rng; b = bank([shells[i] for i in q], ground, tree, rng, reef, [(field[S[i]['piece']], m[:, :3], m[:, 3]) for i, m in zip(q, M)] if all(S[i]['piece'] in field for i in q) else (), *(also.get(w, []) for w in ('clear', 'dunes', 'over', 'lee')), roots=roots)
        if b is not None: out.append(b[0]); tops.append(b[1])
    tops += laid(old, stay) if old else []      # (--keep; --beside has a file of its own)
    rise(tops, Sand(a.level), os.path.splitext(a.out)[0] + '.sand', beside=a.beside and os.path.splitext(a.beside)[0] + '.sand'); old = whole(a.beside) if a.beside else old; n = np.cumsum([0] + [len(b[0]) for b in out]); V, N, col, dark = (np.concatenate([b[k] for b in out]) for k in range(4)); F = np.concatenate([b[4] + o for b, o in zip(out, n)]); y = lambda P: np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1)
    new = {'POSITION': y(V), 'NORMAL': y(N), 'COLOR_0': col, 'TEXCOORD_0': V[:, :2], 'TEXCOORD_1': np.c_[dark, np.where(fine(V), 2.0, dark)], 'F': F}
    if old and not a.apart: new = {n: np.concatenate([old[n], v + (len(old['POSITION']) if n == 'F' else 0)]) for n, v in new.items()}
    write_glb(a.out, [{'name': 'sand_bank'} | new]); print('%s: %d banks for %d stones, %d triangles' % (a.out, len(out), len(S), len(new['F']))); bad = open_ends(new['POSITION'][:, [0, 2, 1]] * [1, -1, 1], new['F'], ground, [(f, m[:, :3], m[:, 3]) for s in S + (mine(a.was) if a.beside and a.was else []) for f in [field.get(s['piece']) or (os.path.exists(os.path.join(a.pieces, s['piece'] + '.sdf')) and Rock(os.path.join(a.pieces, s['piece'] + '.sdf'), 2.0))] if f for m in [np.array(s['at'], float).reshape(3, 4)]]); print('edges cut off in the open: %d corners%s' % (len(bad), '' if not len(bad) else ', the first at ' + str(bad[0].round(2))))


if __name__ == '__main__': main()
