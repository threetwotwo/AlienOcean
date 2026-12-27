"""coral_cast.py 0.1.0 (big corals, 27 Dec 2026): how often may one coral shape stand in a view before somebody sees it is the same one? The rock cast's copy test, for corals.
Gary: "Also wondering if we can use the same approach for corals too" (one good piece used again and again, turned, scaled, partly buried).
A coral cannot lie on any side: its living side looks up. So the ways to lay it are other ones than a rock's:
  copy    as it is                                  spin    turned on the spot
  lean    turned, leant up to 25 degrees (today's garden)     side    turned, leant 35 to 65 degrees out of a slope, 35 % sunk
  any     any side up (a rock's trick; wrong for a coral, here only to compare)
  sunk    turned, leant up to 25 degrees, 45 % sunk  grown   three bodies of the ONE shape run into each other: each turned, leant outward, other size, other depth
gives_away: how often two pictures of one shape are more alike than two shapes of the same kind (rock_cast/alike.py). .5 = never seen, 1 = always seen.
It only sorts: it called staghorns grown together safe, two blind judges found them more often than staghorns turned on the spot. Finding: project files plans/calm_garden_level/coral_reuse_dec27/README.md
usage: coral_cast.py <table.json>"""
import json, math, os, struct, sys
import numpy as np
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(H, '..', '..', 'rock_cast')); STORE = os.path.join(H, '..', '..', '..', 'assets/world/lagoon_keyframe/style_nemo')
import yard as Y, alike as K

KINDS = {'staghorn': ['kf_staghorn_a%d_gold_v218' % i for i in range(5)], 'thicket': ['kf_thicket_f%d_bluebell_v224' % i for i in range(5)], 'bush': ['kf_kit_bush_teal_o%d_v238' % i for i in (1, 3, 4, 6, 7)],
         'fingers': ['kf_kit_fingers_gold_%s_v240' % c for c in 'abc'] + ['kf_kit_fingers_gold_%s_v246' % c for c in 'def'], 'plate': ['kf_plate_a%d_violet_v225' % i for i in (1, 2, 3)] + ['kf_plate_b2_mint_v260', 'kf_plate_b3_mint_v260'],
         'dome': ['kf_dome_a%d_violet_v226' % i for i in (1, 2, 3)] + ['kf_dome_b1_mint_v226', 'kf_dome_b2_mint_v226'], 'fan': ['kf_fan_a%d_pink_v216' % i for i in (1, 2, 3, 4)] + ['kf_fan_b1_lavender_v216']}
WAYS = ('copy', 'spin', 'lean', 'sunk', 'side', 'grown', 'any')


def load(name, level=1):
    """A store piece as a clay mesh (points, normals, openness 1, triangles), z up, foot at 0."""
    b = open(os.path.join(STORE, name + ('_l%d' % level if level else '') + '.glb'), 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]; p = j['meshes'][0]['primitives'][0]
    def get(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = {5126: 'f4', 5125: 'u4', 5123: 'u2'}[a['componentType']]; k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]; w = np.dtype(t).itemsize * k
        return np.lib.stride_tricks.as_strided(np.frombuffer(B, t, offset=v.get('byteOffset', 0) + a.get('byteOffset', 0), count=1), (a['count'], k), (v.get('byteStride', w), np.dtype(t).itemsize)).copy()
    q = lambda a: np.stack([a[:, 0], -a[:, 2], a[:, 1]], 1).astype(np.float64); V, N = q(get(p['attributes']['POSITION'])), q(get(p['attributes']['NORMAL'])); return V, N, np.ones(len(V), np.float32), get(p['indices']).reshape(-1, 3).astype(np.int64)


def tilt(rng, lo, hi, to=None):
    a = rng.uniform(0, 2 * math.pi) if to is None else to; t = math.radians(rng.uniform(lo, hi)); ax = np.array([-math.sin(a), math.cos(a), 0]); X = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]]); return np.eye(3) + math.sin(t) * X + (1 - math.cos(t)) * X @ X


def lay(mesh, way, rng):
    """The bodies of one coral: [(matrix, place)], the ground at z = 0."""
    down = lambda M, s: np.array([0, 0, Y.seat(mesh, M, s)]); spin = Y.rot(rng.uniform(0, 360))
    if way == 'copy': return [(Y.rot(rng.uniform(-12, 12)), down(np.eye(3), .05))]
    if way == 'grown':
        w = np.ptp(mesh[0][:, :2], axis=0).mean(); a0 = rng.uniform(0, 6.28); o = []
        for i in range(3):
            a = a0 + i * 2.09 + rng.uniform(-.5, .5); k = (1.0, rng.uniform(.65, .9), rng.uniform(.45, .7))[i]; M = tilt(rng, 8, 34, a) @ Y.rot(rng.uniform(0, 360)) * k; o.append((M, down(M, rng.uniform(.1, .4)) + w * rng.uniform(.28, .42) * np.array([math.cos(a), math.sin(a), 0])))
        return o
    M = {'spin': lambda: spin, 'lean': lambda: tilt(rng, 5, 25) @ spin, 'sunk': lambda: tilt(rng, 5, 25) @ spin, 'side': lambda: tilt(rng, 35, 65) @ spin, 'any': lambda: K.any_way_up(rng)}[way](); return [(M, down(M, {'sunk': .45, 'side': .35, 'any': .2}.get(way, .05)))]


def join(mesh, bodies):
    V, N, A, T = mesh; P, Q = [], []
    for M, p in bodies: P.append(V @ M.T + p); n = N @ np.linalg.inv(M); Q.append(n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9))
    P = np.concatenate(P); T = np.concatenate([T + i * len(V) for i in range(len(bodies))]); T = T[P[T][:, :, 2].max(1) > 0]; u, i = np.unique(T, return_inverse=True); return P[u], np.concatenate(Q)[u], np.ones(len(u), np.float32), i.reshape(-1, 3)


def gives_away(meshes, way, n=28, seed=3):
    rng = np.random.default_rng(seed); L, who = [], []
    for q, m in enumerate(meshes):
        for _ in range(n):
            J = join(m, lay(m, way, rng)); s = max(0, -J[0][:, 2].min() / np.ptp(J[0][:, 2])); L.append(K.look(J, np.eye(3), sink=s, eye_up=.25)); who.append(q)
    L, who = np.array(L), np.array(who); i, j = np.triu_indices(len(L), 1); same = who[i] == who[j]; P = np.stack([i, j], 1); return K.auc(K.fits(L, P[same]), K.fits(L, P[~same]))


if __name__ == '__main__':
    o = {}
    for k, names in KINDS.items():
        M = [load(x) for x in names]; o[k] = {w: round(gives_away(M, w), 3) for w in WAYS}; print('%-9s' % k, o[k], flush=True)
    json.dump(o, open(sys.argv[1], 'w'), indent=1)
