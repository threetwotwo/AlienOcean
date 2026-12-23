#!/usr/bin/env python3
"""Coral base 0.4.0 (lagoon floor thread, 22 Dec 2026): the hard ground under the corals that stand out on the sand.

Nine rounds laid limestone sheets there (a decal, a puddle, a pillow), one a heap of pieces (clutter), one a smoothed bump on a height grid (a grey bun): a
height grid with noise can hold no ledge, no overhang and no broken face. The stone now comes from the reef rock's own grower (low_heads.py); this
module groups the corals, sets their stone in the sand and banks sand on it, most in the lee.

bases(...) -> dict(V, F, C (layout metres, linear), top = its height on the floor grid, drift = sand it gains, feet, list = a record each).
Called by game_floor.py. Needs numpy, scipy."""
import json, math, os
import numpy as np
from scipy import ndimage
import shed_rubble as SH

VERSION = '0.4.0'
JOIN = 0.35                  # m: footprints nearer than this share one stone
OWN = 0.45                   # m: a coral with a foot this wide has built a stone of its own and shares none (three pillars side by side stood on one long slab)
RIM, FALL = 0.07, 0.33       # sand has run up to this far (m) under the top of such a stone and falls away from it at this slope: on a bank its lower side stood 30 cm bare, a cut plinth
BANK, BANK_L = 0.04, 0.16    # m: sand banked on the flanks in the lee (next to none up-current), and how far it reaches
WET = np.array([0.50, 0.475, 0.60])   # 0.3.1 (22 Dec): the grown rocks' own warm grey-mauve (their coat x DressCell.GROWN_WARM reads .39 .29 .31), a little sandier; 0.47 left the domes tan beside them. the rock maker's paint is the stone as the maps hold it; the floor's vertex paint is drawn unwetted (shed_rubble TONE)
SAND = np.array([0.43, 0.41, 0.37])    # the film where the stone goes under: the pack's sand paint, wet (the game wets its sand, not the rock's paint)


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def colonies(G, LF, man, pieces_dir, rock_top, knoll):
    """The corals that stand on open sand, in groups that share one stone (footprints nearer than JOIN; a wide one, OWN, stands alone)."""
    feet = []
    for it in man['items']:
        if it.get('seat') != 'hard' or knoll in it.get('role', ''): continue
        x, y = it['at'][:2]
        if G.sample(rock_top, x, y)[0] > 0.05: continue
        V = LF.place(LF.load_glb(os.path.join(pieces_dir, it['p'] + '.glb'))[0], it); b = V[V[:, 2] < V[:, 2].min() + 0.12][:, :2]
        feet.append(dict(item=it['p'], x=x, y=y, b=b, own=float(np.ptp(b, 0).mean()) >= OWN, tall=float(V[:, 2].max())))
    group = list(range(len(feet)))
    for i, f in enumerate(feet):
        for j in range(i):
            if f['own'] or feet[j]['own']: continue
            if np.linalg.norm(f['b'][::7, None] - feet[j]['b'][None, ::7], axis=2).min() < JOIN: o, n = group[i], group[j]; group = [n if q == o else q for q in group]
    return [[f for f, q in zip(feet, group) if q == g] for g in sorted(set(group))]


def bases(G, LF, man, pieces_dir, sand, rock_top, knoll, heads, log=print):
    """Sets the grown heads (low_heads.py) in the sand and banks sand on them."""
    groups = colonies(G, LF, man, pieces_dir, rock_top, knoll); feet = [f for g in groups for f in g]; J = json.load(open(os.path.join(heads, 'heads.json')))
    if J['manifest'] != man['version'] or [h['items'] for h in J['heads']] != [[f['item'] for f in g] for g in groups]: raise SystemExit('the low heads were grown for another layout: run low_heads.py again')
    Vs, Fs, Cs, rec = [], [], [], []; o = 0; was = sand; own = {k for k, g in enumerate(groups) if g[0]['own']}
    for h in sorted(J['heads'], key=lambda h: (h['k'] not in own, -h['above'])):       # the high ones first: a lower neighbour stands on the sand they gathered
        z = np.load(os.path.join(heads, f"head_{h['k']}.npz")); V = z['V'].copy(); V[:, 2] += float(G.sample(sand, *z['at'])[0]); C = z['C'] * WET
        if h['k'] in own:
            t = LF.raster_rock(G, [(V, z['F'])])[0]; on = t > V[:, 2].max() - 0.05; far, (i, j) = ndimage.distance_transform_edt(~on, return_indices=True); sand = np.maximum(sand, np.where(on, -9, V[:, 2].max() - RIM - FALL * np.maximum(far * G.r - 0.06, 0)))
        film = sstep(0.02, 0.0, V[:, 2] - G.sample(sand, V[:, 0], V[:, 1]))[:, None] * 0.6; C = C * (1 - film) + SAND * film      # sand grains cling where it goes under
        Vs.append(V); Fs.append(z['F'] + o); Cs.append(np.c_[np.clip(C, 0, 1), np.ones(len(C))]); o += len(V)
        rec.append(dict(h, above_m=round(float((V[:, 2] - G.sample(sand, V[:, 0], V[:, 1])).max()), 3)))
    rec.sort(key=lambda r: r['k']); V, F = np.vstack(Vs), np.vstack(Fs); top = LF.raster_rock(G, [(V, F)])[0]
    log(f'coral bases: {len(rec)} under {len(feet)} colonies on open sand')
    rim = top > sand; dist = np.where(rim, -ndimage.distance_transform_edt(rim), ndimage.distance_transform_edt(~rim)) * G.r; b = ndimage.gaussian_filter(rim.astype(float), 0.12 / G.r)
    gy, gx = np.gradient(b); u = np.array(SH.CUR) / math.hypot(*SH.CUR); lee = -(gx * u[0] + gy * u[1]) / (np.hypot(gx, gy) + 1e-9)
    drift = ndimage.gaussian_filter(BANK * (0.5 + 0.5 * lee) * np.exp(-(dist / BANK_L) ** 2), 0.06 / G.r)
    on = np.zeros(sand.shape, bool)                   # where the colonies themselves stand
    for f in feet: i, j = (np.rint(v).astype(int) for v in G.ij(f['b'][:, 0], f['b'][:, 1])); on[i, j] = True
    return dict(drift=drift + ndimage.gaussian_filter(sand - was, 0.05 / G.r), feet=ndimage.binary_fill_holes(ndimage.binary_closing(on, iterations=2)), V=V, F=F, C=np.vstack(Cs), top=top, list=rec)
