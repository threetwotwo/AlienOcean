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
def circ(s): x, y, R = map(float, s.split(',')); return x, y, R
a = sys.argv[1:]; out, base = a[0], json.load(open(a[1])); cols = rows(base); log = {'base': len(cols)}
i = 2
while i < len(a):
    op, val = a[i], a[i + 1]; i += 2
    if op == '--region':
        name, c, src = val.split(':'); x, y, R = circ(c); S = rows(json.load(open(src)))
        n0 = len(cols); cols = [r for r in cols if not inside(r, x, y, R)]; inn = [r for r in S if inside(r, x, y, R)]; cols += inn
        log[name] = {'from': src.split('/')[-1], 'dropped': n0 - len(cols) + len(inn), 'taken': len(inn)}
    elif op == '--clear':
        x, y, R = circ(val); n0 = len(cols); cols = [r for r in cols if not inside(r, x, y, R)]; log['clear ' + val] = n0 - len(cols)
    elif op == '--add':
        ks = None
        if val.rsplit(':', 1)[1][:1].isalpha(): val, kk = val.rsplit(':', 1); ks = set(kk.split(','))     # --add <grow>:x,y,r:<kind,...> takes only those kinds (one accent group as its own lever)
        src, c = val.rsplit(':', 1); x, y, R = circ(c); inn = [r for r in rows(json.load(open(src))) if inside(r, x, y, R) and (ks is None or r[0] in ks)]; cols += inn; log['add ' + c + (' ' + ','.join(sorted(ks)) if ks else '')] = len(inn)
    elif op == '--skin':     # re-check every kept colony on the CURRENT skin (layout items move between rounds; locked lists come from older skins):
        # world rule R16 hard ground (substrate.py: sand-rooted non-sand-dwellers go), keep_free spheres of placed items (centre inside the item bounds radius goes; skin 13 Dec: items seated hard like the rig)
        # and floating (no skin within 0.35 m goes). Crust is exempt from the keep check: a draped encruster at an item's foot is its collar (lead r7m grounding ask), not a clash
        import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from substrate import Ground, SAND_OK
        sk = json.load(open(val)); G = Ground(sk); KF = sk.get('keep_free', []); why = {'sand': 0, 'keep': 0, 'none': 0}; kept = []
        for r in cols:
            if not r[0] in SAND_OK and r[0] != 'crust' and any((r[1] - k[0]) ** 2 + (r[2] - k[1]) ** 2 + (r[3] - k[2]) ** 2 < k[3] ** 2 for k in KF): why['keep'] += 1; continue
            v, _ = G.verdict(r)
            if v == 'none' or (v == 'sand' and r[0] not in SAND_OK): why[v] += 1; continue
            kept.append(r)
        cols = kept; log['skin ' + val.split('/')[-1]] = why
seen = set(); cols = [r for r in cols if not (tuple(r) in seen or seen.add(tuple(r)))]     # overlapping --add circles take a colony once
cells = {}
for r in cols: cells.setdefault('%d,%d' % (math.floor(r[1] / 64), math.floor(-r[2] / 64)), []).append(r)
g = dict(base); g['cells'] = cells; g['total'] = len(cols); g['composed'] = log
json.dump(g, open(out, 'w')); print('COMPOSED', json.dumps(log))
