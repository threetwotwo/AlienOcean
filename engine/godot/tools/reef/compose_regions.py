#!/usr/bin/env python3
"""REGION LOCKS (lagoon v8, coherence lead 13 Dec 21:14Z: every regrow moved every region at once, so a round's win in one place was lost in another):
compose one grow from per-region colony lists of earlier builds. Each region keeps the exact colonies of its best build; a round regrows one named region.
compose_regions.py <out grow.json> <base grow.json> [--region name:x,y,r:<grow.json>]... [--clear x,y,r]... [--add <grow.json>:x,y,r]... [--skin <current skin.json>] (last)
  x, y, r in the lagoon layout frame (metres). --region: base colonies inside the circle go, the source grow's colonies inside it come in.
  --clear: colonies inside go (a new placed layout item). --add: colonies of that grow inside the circle are added (a regrown spot).
Frame: skin x = godot x, y = -godot z; layout -> godot = R_y(yaw) (x, z, -y) + anchor (24, 0, 20), yaw 0.92806851863861 (manifest anchor)."""
import json, math, sys
YAW, AX, AZ = 0.92806851863861, 24.0, 20.0
def lay(X, Y):
    gx, gz = X - AX, -Y - AZ; c, s = math.cos(-YAW), math.sin(-YAW)
    return c * gx + s * gz, -(-s * gx + c * gz)
def rows(g): return [r for k in g['cells'] for r in g['cells'][k]]
def inside(r, x, y, R): p = lay(r[1], r[2]); return math.hypot(p[0] - x, p[1] - y) < R
def tomb(r): r = list(r); r[7] = 0; return r     # a dropped colony stays in its slot with r 0 (build_cells skips it): build_cells seeds each colony's mesh and yaw by its index in the
# cell list, so deleting rows re-rolled every later colony (reef v066/v067: sponges turned, new blades, crown changed outside the regrown region; lead 14 Dec)
def live(cs): return sum(1 for r in cs if r[7] > 0)
def circ(s): x, y, R = map(float, s.split(',')); return x, y, R
a = sys.argv[1:]; out, base = a[0], json.load(open(a[1])); cols = rows(base); log = {'base': len(cols)}; SCHOOL_ROOM = []
i = 2
while i < len(a):
    op, val = a[i], a[i + 1]; i += 2
    if op == '--region':
        name, c, src = val.split(':'); x, y, R = circ(c); S = rows(json.load(open(src)))
        n0 = live(cols); cols = [tomb(r) if inside(r, x, y, R) else r for r in cols]; inn = [r for r in S if live([r]) and inside(r, x, y, R)]; cols += inn
        log[name] = {'from': src.split('/')[-1], 'dropped': n0 - live(cols) + len(inn), 'taken': len(inn)}
    elif op == '--clear':
        x, y, R = circ(val); n0 = live(cols); cols = [tomb(r) if inside(r, x, y, R) else r for r in cols]; log['clear ' + val] = n0 - live(cols)
    elif op == '--add':
        ks = None
        if val.rsplit(':', 1)[1][:1].isalpha(): val, kk = val.rsplit(':', 1); ks = set(kk.split(','))     # --add <grow>:x,y,r:<kind,...> takes only those kinds (one accent group as its own lever)
        src, c = val.rsplit(':', 1); x, y, R = circ(c); inn = [r for r in rows(json.load(open(src))) if inside(r, x, y, R) and (ks is None or r[0] in ks)]; cols += inn; log['add ' + c + (' ' + ','.join(sorted(ks)) if ks else '')] = len(inn)
    elif op == '--thin':     # --thin x,y,r:share:nzmax:zmin  drop share of the colonies in the circle whose normal nz < nzmax and base z (layout, m) > zmin (hashed, stable)
        c, sh, nzm, zmin = val.split(':'); x, y, R = circ(c); sh, nzm, zmin = float(sh), float(nzm), float(zmin); n0 = live(cols)
        hsh = lambda r: (int(abs(r[1]) * 1000) * 73856093 ^ int(abs(r[2]) * 1000) * 19349663) % 1000 / 1000
        cols = [tomb(r) if (inside(r, x, y, R) and r[6] < nzm and r[3] + base.get('surface_y', 2.4) > zmin and hsh(r) < sh) else r for r in cols]; log['thin ' + val] = n0 - live(cols)
    elif op == '--scale':     # --scale x,y,r:q:factor  colonies in the circle at or above the q quantile of drawn size grow by factor (hero colonies bolder)
        c, q, f = val.split(':'); x, y, R = circ(c); q, f = float(q), float(f); inn = [r for r in cols if inside(r, x, y, R) and r[0] not in ('halimeda', 'crust')]
        if inn:
            th = sorted(r[7] for r in inn)[int(q * (len(inn) - 1))]; nsc = 0
            for r in inn:
                if r[7] >= th: r[7] = round(r[7] * f, 4); nsc += 1
            log['scale ' + val] = nsc
    elif op == '--grass':     # --grass <fields.npz>  sand dwellers only inside the floor's seagrass pockets (grass_ok >= 0.5; lead r7n: sprigs on bare sand)
        GC = None
        if val.count(':'): val, gc = val.split(':'); GC = circ(gc)     # --grass <fields.npz>:x,y,r applies the rule only inside that circle (a region round)
        import numpy as np; F_ = np.load(val); b0 = F_['bounds']; rs = float(F_['res']); go = F_['grass_ok']; n0 = live(cols)
        def gok(r):
            lx, ly = lay(r[1], r[2]); j, i = int((lx - b0[0]) / rs), int((ly - b0[1]) / rs)
            return 0 <= i < go.shape[0] and 0 <= j < go.shape[1] and go[i, j] >= 0.5
        cols = [r if r[0] not in ('halimeda', 'turtle_grass', 'seagrass') or gok(r) or (GC and not inside(r, *GC)) else tomb(r) for r in cols]; log['grass'] = n0 - live(cols)
    elif op == '--school_room':     # --school_room x,y,r  inside this circle school volumes (keep spheres r >= 1.4, manifest schools 1.5 m) don't remove colonies: an authored
        # region round dresses a rock that already stands inside the school's sphere (lead 14 Dec school head: v067 brain/finger fell to the school keep). Item spheres still apply
        SCHOOL_ROOM.append(circ(val)); log['school_room ' + val] = 1
    elif op == '--skin':     # re-check every kept colony on the CURRENT skin (layout items move between rounds; locked lists come from older skins):
        # world rule R16 hard ground (substrate.py: sand-rooted non-sand-dwellers go), keep_free spheres of placed items (centre inside the item bounds radius goes; skin 13 Dec: items seated hard like the rig)
        # and floating (no skin within 0.35 m goes). Crust is exempt from the keep check: a draped encruster at an item's foot is its collar (lead r7m grounding ask), not a clash
        import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from substrate import Ground, SAND_OK
        sk = json.load(open(val)); G = Ground(sk); KF = sk.get('keep_free', []); why = {'sand': 0, 'keep': 0, 'none': 0}; kept = []
        for r in cols:
            if not live([r]): kept.append(r); continue
            room = any(inside(r, *c) for c in SCHOOL_ROOM)
            if not r[0] in SAND_OK and r[0] != 'crust' and any((r[1] - k[0]) ** 2 + (r[2] - k[1]) ** 2 + (r[3] - k[2]) ** 2 < k[3] ** 2 and not (room and k[3] >= 1.4) for k in KF): why['keep'] += 1; kept.append(tomb(r)); continue
            v, _ = G.verdict(r)
            if v == 'none' or (v == 'sand' and r[0] not in SAND_OK): why[v] += 1; kept.append(tomb(r)); continue
            kept.append(r)
        cols = kept; log['skin ' + val.split('/')[-1]] = why     # kept holds tombstones in place too
seen = set(); cols = [tomb(r) if live([r]) and (tuple(r) in seen or seen.add(tuple(r))) else r for r in cols]     # overlapping --add circles take a colony once
cells = {}
for r in cols: cells.setdefault('%d,%d' % (math.floor(r[1] / 64), math.floor(-r[2] / 64)), []).append(r)
g = dict(base); g['cells'] = cells; g['total'] = live(cols); g['composed'] = log
json.dump(g, open(out, 'w')); print('COMPOSED', json.dumps(log))
