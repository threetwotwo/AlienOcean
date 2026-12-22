#!/usr/bin/env python3
"""Low heads 0.1.0 (lagoon floor thread, 22 Dec 2026): the hard ground under the corals that stand out on open sand, grown by the reef rock's own grower
(engine/godot/tools/reef_rock), so every stone in the lagoon is one hand. A low head is a patch reef that never got far: two beds and a shoulder, most of
it under the sand. Nothing is authored here but the sites: where the corals stand, how much room they need, how high the stone comes up.

usage: low_heads.py --floor <layered_floor build> --manifest <layout> --level <lagoon_base> --pieces <style_nemo> --yaw 53.17 --rock <reef_rock folder> --out <dir>
       [--try 1,2,3]   clay pictures of these seeds for every site and form, nothing else (try.jpg; a few seconds each)
writes head_<k>.npz (V layout metres, z over the sand at the site's middle; F; C linear paint) + heads.json. game_floor.py --heads <dir> sets them in the sand.
Needs numba, xatlas (the rock maker's requirements)."""
import argparse, json, math, os, sys, time
import numpy as np
from scipy import ndimage
from scipy.spatial import ConvexHull
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, 'v08')]
import coral_base as CB, game_floor as GF, layered_floor as LF

VERSION = '0.1.0'
RISE = (0.12, 0.22)          # m: the highest stone over the sand at a small / a wide site
SUNK = 0.33                  # share of the head under the sand: its wide lower bed is awash, only the high parts of its rim come through
ROOM = (0.08, 0.19)          # m: stone past the corals' own feet, least and most, uneven round the rim
TILT = 2.4                   # x the maker's own dip: an old low head has settled, so one side of its beds stands out as a step and the other runs under the sand
CELL = 0.02                # m at the size it is grown at (the maker grows a small head at bommie size)
TRIS_M2, TRIS = 5000, (1500, 6000)
PICK = {0: ('low', 2), 1: ('lowdome', 2), 2: ('lowdome', 2), 3: ('low', 1), 4: ('lowdome', 1), 5: ('low', 1)}   # site -> form, seed: chosen by eye from --try


def site(k, fs, rng):
    """What a group of corals asks of its stone, in the rock maker's own words (site.py)."""
    P = np.vstack([f['b'] for f in fs]); P = P[ConvexHull(P).vertices]; P = np.vstack([P + t * (np.roll(P, -1, 0) - P) for t in np.linspace(0, 1, 40)[:-1]]); c = (P.min(0) + P.max(0)) / 2; Q = P - c; r, a = np.hypot(*Q.T), np.arctan2(Q[:, 1], Q[:, 0]); o = []
    ph = rng.uniform(0, 6.28, 3)
    for t in np.radians(np.arange(0, 360, 10)):       # the reach of the feet as seen from the middle: a foot covers what lies between it and the middle
        w = np.cos(a - t); s = np.abs(np.sin(a - t)) * r; m = (w > 0) & (s < 0.07); far = float((r[m] * w[m]).max()) if m.any() else 0.06
        o.append(far + ROOM[0] + (ROOM[1] - ROOM[0]) * (0.5 + 0.25 * (math.sin(2 * t + ph[0]) + 0.6 * math.sin(3 * t + ph[1]) + 0.4 * math.sin(5 * t + ph[2]))))
    o = np.array(o); o = ndimage.gaussian_filter1d(o, 0.8, mode='wrap')
    H = RISE[0] + (RISE[1] - RISE[0]) * min(1.0, max(0.0, (o.mean() - 0.2) / 0.35)); sand = H * SUNK / (1 - SUNK); H += sand; seats = []
    for n, f in enumerate(sorted(fs, key=lambda f: -len(f['b']))):
        b = f['b']; m = (b.min(0) + b.max(0)) / 2; seats.append(dict(p=f['item'], at=[float(v) for v in m - c], z=float(H * (0.88, 0.70, 0.78)[n % 3]), r=float(min(0.22, 0.42 * np.ptp(b, 0).mean()))))
    return dict(name=f'floor_head_{k}', item=k, seed=1, top=float(H), outline=[float(v) for v in o], seats=seats, masses=[]), c, sand


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for n in ('floor', 'manifest', 'level', 'pieces', 'rock', 'out'): ap.add_argument('--' + n, required=True)
    ap.add_argument('--yaw', type=float, required=True); ap.add_argument('--try', dest='tries', default=''); a = ap.parse_args(); os.makedirs(a.out, exist_ok=True)
    sys.path.insert(0, a.rock); import compose, grow_head, finish_head, trimesh
    man = json.load(open(a.manifest)); fz = np.load(os.path.join(a.floor, 'fields.npz')); G = LF.Grid(tuple(float(v) for v in fz['bounds']), float(fz['res']))
    laid = GF.rock_fit(G, GF.World(man, a.yaw), GF.Level(a.level), LF, man, a.pieces)[1]; groups = CB.colonies(G, LF, man, a.pieces, LF.raster_rock(G, [q[:2] for q in laid])[0], GF.KNOLL)
    quiet = lambda *q: None; rows = []; out = []
    for k, fs in enumerate(groups):
        s, c, sand = site(k, fs, np.random.default_rng(100 + k)); small = min(1.0, float(np.mean(s['outline'])) / 1.35)
        def grown(form, seed, cell): rec = compose.compose(s, seed, 0.0, form=form); rec['sand'] = sand * (rec.get('grown_at') or 1); rec['dip'] = [TILT * q for q in rec['dip']]; return rec, grow_head.grow(rec, seed, cell * small, quiet)
        if a.tries:
            from clay import shot; from PIL import Image
            R = max(s['outline']); row = Image.new('RGB', (420 * 2 * len(a.tries.split(',')), 260)); x = 0
            for form in ('low', 'lowdome'):
                for seed in map(int, a.tries.split(',')):
                    rec, g = grown(form, seed, 0.03); row.paste(shot(g['d'].astype(np.float32), g['lo'] - [0, 0, sand], float(g['h']), (0.6 * R, -3.2 * R, 1.5 * R), (0, 0, 0.05), 34, W=418, H=258), (x, 0)); x += 420
            rows.append(row); print(k, [f['item'] for f in fs], 'over the sand %.2f outline %.2f-%.2f' % (s['top'] - sand, min(s['outline']), R), flush=True); continue
        t0 = time.time(); form, seed = PICK[k]; rec, g = grown(form, seed, CELL); area = math.pi * np.mean(np.square(s['outline'])) * 1.6
        finish_head.finish(g, rec, s['name'], a.out, int(np.clip(TRIS_M2 * area, *TRIS)), 512, col=False, log=quiet)
        m = list(trimesh.load(os.path.join(a.out, s['name'] + '.glb'), process=False).geometry.values())[0]; V = np.asarray(m.vertices); V = np.c_[V[:, 0], -V[:, 2], V[:, 1]] + [*c, -sand]
        np.savez(os.path.join(a.out, f'head_{k}.npz'), V=V, F=np.asarray(m.faces), C=np.asarray(m.visual.vertex_colors)[:, :3] / 255.0, at=c)
        for t in ('_BC', '_N', '_ORM'): os.remove(os.path.join(a.out, f"T_{s['name']}{t}.png"))      # its paint is on the vertices: a knee-high stone needs no map of its own
        out.append(dict(k=k, items=[f['item'] for f in fs], at=[round(float(v), 3) for v in c], form=form, seed=seed, above=round(float(s['top'] - sand), 3), tris=len(m.faces))); print(out[-1], '%.0f s' % (time.time() - t0), flush=True)
    if rows:
        o = Image.new('RGB', (rows[0].width, 260 * len(rows))); [o.paste(r, (0, 260 * i)) for i, r in enumerate(rows)]; o.save(os.path.join(a.out, 'try.jpg'), quality=88); return
    json.dump(dict(version=VERSION, manifest=man['version'], heads=out), open(os.path.join(a.out, 'heads.json'), 'w'), indent=1)


if __name__ == '__main__': main()
