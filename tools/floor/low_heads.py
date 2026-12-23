#!/usr/bin/env python3
"""Low heads 0.3.0 (lagoon floor thread, 22 Dec 2026): the hard ground under the corals that stand out on open sand, grown by the reef rock's own grower
(engine/godot/tools/reef_rock), so every stone in the lagoon is one hand. A low head is two or three old massive corals that grew into one another and died:
each a broad low dome, widest under the sand, worn smooth on top, its own knobs still on the flanks, borers' pits in one patch. 0.1.0 used the maker's
low beds: critics read their undercut rims as slabs laid on the sand. Nothing is authored here but the sites: where the corals stand, how much room they
need, how high the stone comes up.

usage: low_heads.py --floor <layered_floor build> --manifest <layout> --level <lagoon_base> --pieces <style_nemo> --yaw 53.17 --rock <reef_rock folder> --out <dir>
       [--try 1,2,3]   clay pictures of these seeds for every site, nothing else (try.jpg; a few seconds each)
writes head_<k>.npz (V layout metres, z over the sand at the site's middle; F; C linear paint) + heads.json. game_floor.py --heads <dir> sets them in the sand.
Needs numba, xatlas (the rock maker's requirements)."""
import argparse, json, math, os, sys, time
import numpy as np
from scipy import ndimage
from scipy.spatial import ConvexHull, cKDTree
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, 'v08')]
import coral_base as CB, game_floor as GF, layered_floor as LF

VERSION = '0.3.0'
RISE = (0.09, 0.15)          # m: the highest stone over the sand at a small / a wide site
RISE_OWN, AGE = (0.035, 0.09), (0.90, 1.35)   # m: the same under a coral with a stone of its own (coral_base OWN): by the coral's height, since an old tall one has built more under itself
ROOM_OWN = (0.02, 0.07)      # m: ROOM there, so that neighbours keep sand between their stones
PLATE, PLATE_RIM = 2.4, 0.12   # under such a coral the dome is this steep (1.25 elsewhere) below the same level cap, and rounds off over this share of its reach: the coral built this
                             # stone, so it is level to the edge of its foot and rolls off after (a round dome lay up to 10 cm lower there and the foot hung in the water)
SUNK = 0.45                  # share of the head under the sand: its widest part is down there, so what shows only narrows upward
ROOM = (0.05, 0.12)          # m: stone past the corals' own feet, least and most, uneven round the rim
LIP = 0.025                  # m: such a stone past its coral's foot
SPREAD_OWN = 1.15            # SPREAD under a coral with a stone of its own: neighbours stay apart under the sand too
SPREAD = 1.6                 # x the stone's reach at the sand: room for its widest part under the sand (the maker cuts a rock off at its outline)
CELL = 0.02                # m at the size it is grown at (the maker grows a small head at bommie size)
TRIS_M2, TRIS = 9000, (2500, 9000)
KNOB, KNOB_H = 0.060, 0.015   # m: the old colony's own knobs, how far apart and how high: on its flanks and in its seams; the tops are worn smooth
GROOVE = 0.45                # how much darker the grooves and pits are: turf and shade sit there
BURIED = 0.10                # m under the sand: deeper triangles are never seen and are not drawn
PITS, PIT_R = 9, (0.012, 0.034)   # borers' pits a head and their size, all in one patch
PICK = {0: 2, 1: 3, 2: 4, 3: 1, 4: 3, 5: 1, 6: 3, 7: 2}   # site -> seed: chosen by eye from --try


def site(k, fs, rng):
    """What a group of corals asks of its stone, in the rock maker's own words (site.py)."""
    P = np.vstack([f['b'] for f in fs]); P = P[ConvexHull(P).vertices]; P = np.vstack([P + t * (np.roll(P, -1, 0) - P) for t in np.linspace(0, 1, 40)[:-1]]); c = (P.min(0) + P.max(0)) / 2; Q = P - c; r, a = np.hypot(*Q.T), np.arctan2(Q[:, 1], Q[:, 0]); o = []
    reach = []; ph = rng.uniform(0, 6.28, 3); room = ROOM_OWN if fs[0]['own'] else ROOM
    for t in np.radians(np.arange(0, 360, 10)):       # the reach of the feet as seen from the middle: a foot covers what lies between it and the middle
        w = np.cos(a - t); s = np.abs(np.sin(a - t)) * r; m = (w > 0) & (s < 0.07); far = float((r[m] * w[m]).max()) if m.any() else 0.06; reach.append(far)
        o.append(far + room[0] + (room[1] - room[0]) * (0.5 + 0.25 * (math.sin(2 * t + ph[0]) + 0.6 * math.sin(3 * t + ph[1]) + 0.4 * math.sin(5 * t + ph[2]))))
    o = np.array(o); o = ndimage.gaussian_filter1d(o, 0.8, mode='wrap')
    H = RISE_OWN[0] + (RISE_OWN[1] - RISE_OWN[0]) * CB.sstep(*AGE, fs[0]['tall']) if fs[0]['own'] else RISE[0] + (RISE[1] - RISE[0]) * min(1.0, max(0.0, (o.mean() - 0.2) / 0.35)); sand = H * SUNK / (1 - SUNK); H += sand; seats = []
    for n, f in enumerate(sorted(fs, key=lambda f: -len(f['b']))):
        b = f['b']; m = (b.min(0) + b.max(0)) / 2; seats.append(dict(p=f['item'], at=[float(v) for v in m - c], z=float(H * (0.88, 0.70, 0.78)[n % 3]), r=float(min(0.22, 0.42 * np.ptp(b, 0).mean()))))
    return dict(name=f'floor_head_{k}', item=k, seed=1, top=float(H), outline=[float(v) for v in o], reach=reach, seats=seats, masses=[]), c, sand


def dome(rec, s, fs, c, sand, rng):
    """The maker's low head with its beds taken away: two or three old colonies that grew into one another, each a broad low dome that is widest under the
    sand. No bed, so no ledge and no rim to stand up like a plinth; the maker's wear, pits and coat stay."""
    own = fs[0]['own']; H = s['top']; R = float(np.mean(s['outline'])); base = -0.6 * R; lobes = []      # deep-seated: at the sand a flank already leans in
    at = [(np.array(f['b'].min(0) + f['b'].max(0)) / 2 - c, float(np.ptp(f['b'], 0).max() / 2)) for f in sorted(fs, key=lambda f: -len(f['b']))][:3]
    for k, (p, r) in enumerate(at): lobes.append((p, 1.05 * max(0.55 * R, r + (0.0 if own else 0.10)), H * (1.0, 0.80, 0.90)[k]))
    a = rng.uniform(0, 2 * math.pi)
    while len(lobes) < 3:              # shoulders where no coral stands: lower, off to a side
        k = len(lobes); a += rng.uniform(1.7, 2.6); lobes.append((np.array([math.cos(a), math.sin(a)]) * R * rng.uniform(0.50, 0.66), 1.05 * R * rng.uniform(0.50, 0.66), sand + (H - sand) * (0.62, 0.40)[k - 1] ))
    rec = dict(rec, masses=[dict(id=f'lobe {k}', at=[float(v) for v in p], r=float(r), stand=float(1.06 * h), n=3, tilt=0.0 if own else 0.05, z=float(base), ku=float((PLATE if own and k == 0 else 1.25) * (h - base) / r), kd=1.2, rim=(PLATE_RIM if own and k == 0 else 0.3) * R, dish=0.0, clone=900 + k) for k, (p, r, h) in enumerate(lobes)])
    rec['undercut'] = dict(rec['undercut'], depth=0.0, z=-9.0); rec['notches'] = []; rec['hollow'] = 0.0; rec['foot_n'] = 0; rec['outline'] = [(SPREAD_OWN if own else SPREAD) * q for q in s['outline']]
    return rec


def fitted(g, s):
    """Under a coral with a stone of its own the stone's top follows the foot, LIP wider all round: the coral built it, so no part of the foot stands past its edge."""
    d, h, lo = g['d'], float(g['h']), np.asarray(g['lo'], float); x, y, z = (lo[i] + h * np.arange(d.shape[i]) for i in range(3)); X, Y = np.meshgrid(x, y, indexing='ij')
    t = np.arctan2(Y, X) % (2 * math.pi); e = np.interp(t, np.radians(np.arange(0, 361, 10)), np.r_[s['reach'], s['reach'][0]]) + LIP
    side = (e - np.hypot(X, Y))[:, :, None] + 0.25 * np.maximum(s['top'] - z, 0)[None, None, :]; cap = (1.03 * s['top'] - z)[None, None, :]      # leans out a little on the way down
    def soft(a, b, k): m = np.maximum(k - np.abs(a - b), 0) / k; return np.minimum(a, b) - m * m * k / 4
    return dict(g, d=(-soft(-d, -soft(side, np.broadcast_to(cap, d.shape), 0.04), 0.05)).astype(np.float32))


def weathered(g, sand, rng):
    """Detail where something causes it: knobs of the dead colony on the flanks, worn off the top; borers' pits in one patch low on one side."""
    d, h, lo = g['d'], float(g['h']), np.asarray(g['lo'], float); I = np.argwhere(np.abs(d) < 0.05); P = I * h + lo; v = d[tuple(I.T)].astype(float); gz = np.gradient(ndimage.gaussian_filter(d, 0.03 / h), h)
    up = np.clip(-gz[2][tuple(I.T)] / (np.sqrt(sum(q[tuple(I.T)] ** 2 for q in gz)) + 1e-6), -1, 1)
    top = P[np.abs(v) < h]; keep, big = np.zeros((0, 3)), np.zeros(0)        # knobs of every size sit side by side on the surface itself: old ones wide, late ones small
    for q in top[rng.permutation(len(top))]:
        w = KNOB * rng.uniform(0.40, 1.25)
        if not len(keep) or np.min(np.linalg.norm(keep - q, axis=1) - 0.42 * (big + w)) > 0: keep, big = np.vstack([keep, q]), np.r_[big, w]
    dist, near = cKDTree(keep).query(P, k=min(6, len(keep))); r = np.min(dist / (0.60 * big[near]), axis=1); w = big[near][np.arange(len(P)), np.argmin(dist / big[near], axis=1)] / KNOB
    f = rng.uniform(0, 6, 3); size = w * np.clip(0.70 + 0.65 * np.sin(P[:, 0] * 8 + f[0]) * np.sin(P[:, 1] * 8 + f[1]) + 0.3 * np.sin(P[:, 0] * 17 + f[2]), 0, 1)      # in patches: elsewhere a crust has grown over them
    flank = np.clip((0.97 - up) / 0.14, 0, 1); shade = 1 - GROOVE * np.clip(1.6 * r - 0.8, 0, 1) * flank * np.clip(size, 0, 1); v += KNOB_H * (np.sqrt(np.clip(1 - r * r, 0, 1)) - 0.55) * flank * size
    side = top[(top[:, 2] > sand + 0.02) & (top[:, 2] < sand + 0.10)]
    if len(side):
        c = side[rng.integers(len(side))]; by = side[np.linalg.norm(side - c, axis=1) < 0.16]
        for q in by[rng.permutation(len(by))[:PITS]]: pr = PIT_R[0] + (PIT_R[1] - PIT_R[0]) * rng.uniform() ** 2; e = np.linalg.norm(P - q, axis=1) - pr; k = 0.012; shade = np.minimum(shade, 1 - GROOVE * np.clip(-e / (0.5 * pr), 0, 1)); m = np.maximum(k - np.abs(v - e), 0) / k; v = np.minimum(v, e) - m * m * k / 4
    d = d.copy(); d[tuple(I.T)] = v; return dict(g, d=ndimage.gaussian_filter(d, 0.5).astype(np.float32), groove=(P, shade))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for n in ('floor', 'manifest', 'level', 'pieces', 'rock', 'out'): ap.add_argument('--' + n, required=True)
    ap.add_argument('--yaw', type=float, required=True); ap.add_argument('--try', dest='tries', default=''); ap.add_argument('--only', type=int, nargs='*', help='grow these sites again, keep the others as they are in --out'); a = ap.parse_args(); os.makedirs(a.out, exist_ok=True)
    sys.path.insert(0, a.rock); import compose, grow_head, finish_head, trimesh, fast_simplification
    man = json.load(open(a.manifest)); fz = np.load(os.path.join(a.floor, 'fields.npz')); G = LF.Grid(tuple(float(v) for v in fz['bounds']), float(fz['res']))
    laid = GF.rock_fit(G, GF.World(man, a.yaw), GF.Level(a.level), LF, man, a.pieces)[1]; groups = CB.colonies(G, LF, man, a.pieces, LF.raster_rock(G, [q[:2] for q in laid])[0], GF.KNOLL)
    quiet = lambda *q: None; rows = []; out = []; old = {h['k']: h for h in json.load(open(os.path.join(a.out, 'heads.json')))['heads']} if a.only else {}
    for k, fs in enumerate(groups):
        if a.only and k not in a.only: out.append(dict(old[k], items=[f['item'] for f in fs])); continue      # the stone stays, its coral may have a new name
        s, c, sand = site(k, fs, np.random.default_rng(100 + k)); small = min(1.0, float(np.mean(s['outline'])) / 1.35)
        def grown(seed, cell): rec = dome(compose.compose(s, seed, 0.0, form='lowdome'), s, fs, c, sand, np.random.default_rng(900 + 10 * k + seed)); rec['sand'] = sand * (rec.get('grown_at') or 1); return rec, weathered((lambda g: fitted(g, s) if fs[0]['own'] else g)(grow_head.grow(rec, seed, cell * small, quiet)), sand, np.random.default_rng(700 + 10 * k + seed))
        if a.tries:
            from clay import shot; from PIL import Image
            R = max(s['outline']); row = Image.new('RGB', (420 * len(a.tries.split(',')), 260)); x = 0
            for seed in map(int, a.tries.split(',')):
                rec, g = grown(seed, 0.03); row.paste(shot(g['d'].astype(np.float32), g['lo'] - [0, 0, sand], float(g['h']), (0.6 * R, -3.2 * R, 1.5 * R), (0, 0, 0.05), 34, W=418, H=258), (x, 0)); x += 420
            rows.append(row); print(k, [f['item'] for f in fs], 'over the sand %.2f outline %.2f-%.2f' % (s['top'] - sand, min(s['outline']), R), flush=True); continue
        t0 = time.time(); seed = PICK[k]; rec, g = grown(seed, CELL); area = math.pi * np.mean(np.square(s['outline'])) * 1.6
        finish_head.finish(g, rec, s['name'], a.out, 60000, 512, col=False, log=quiet)      # the maker's coat on a fine mesh; it is cut to size here, once what lies buried is gone
        m = list(trimesh.load(os.path.join(a.out, s['name'] + '.glb'), process=False).geometry.values())[0]; V = np.asarray(m.vertices); V = np.c_[V[:, 0], -V[:, 2], V[:, 1]]; C = np.asarray(m.visual.vertex_colors)[:, :3] / 255.0
        C = C * g['groove'][1][cKDTree(g['groove'][0]).query(V)[1]][:, None]; w = trimesh.Trimesh(V, m.faces, process=False); w.merge_vertices(merge_tex=True, merge_norm=True); f = w.faces[(w.vertices[w.faces][:, :, 2] > sand - BURIED).any(1)]
        v, f = fast_simplification.simplify(w.vertices.astype(np.float32), f.astype(np.int32), target_count=int(np.clip(TRIS_M2 * area, *TRIS))); near = cKDTree(V).query(v, k=4)[1]
        np.savez(os.path.join(a.out, f'head_{k}.npz'), V=v + [*c, -sand], F=f, C=C[near].mean(1), at=c)
        for t in ('_BC', '_N', '_ORM'): os.remove(os.path.join(a.out, f"T_{s['name']}{t}.png"))      # its paint is on the vertices: a knee-high stone needs no map of its own
        out.append(dict(k=k, items=[f['item'] for f in fs], at=[round(float(v), 3) for v in c], seed=seed, above=round(float(s['top'] - sand), 3), tris=len(f))); print(out[-1], '%.0f s' % (time.time() - t0), flush=True)
    if rows:
        o = Image.new('RGB', (rows[0].width, 260 * len(rows))); [o.paste(r, (0, 260 * i)) for i, r in enumerate(rows)]; o.save(os.path.join(a.out, 'try.jpg'), quality=88); return
    json.dump(dict(version=VERSION, manifest=man['version'], heads=out), open(os.path.join(a.out, 'heads.json'), 'w'), indent=1)


if __name__ == '__main__': main()
