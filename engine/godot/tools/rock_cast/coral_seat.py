#!/usr/bin/env python3
"""coral_seat.py 0.1.0 (rock cast, 29 Dec 2026): the corals follow a rock whose shape or skin was made anew, or that takes the place of others.

usage: coral_seat.py <scene.json> <out.json> --old piece[,piece] --was <folder with their .glb> --new piece --now <folder with its .glb> [--rows row,row] [--at x,y,z] [--coat c] [--fall] [--moved record.json] [--keep name@x,y ...]
  A coral stands on the old rock if its foot is within 16 cm of its skin. Then:
  - as it comes (the same rock, new skin): it goes to the nearest place on the new skin, as deep in it as before (the stone wave: 74 corals, 14 cm on average);
  - --fall (another rock in its place): it falls straight down onto the new one. Where the stone under its foot is steep it first moves up to 30 cm to where it lies level: on a slope the underside of the foot shows as a flat pad (24 of 50 did at her start, 29 Dec). --moved: "moved" in the record of low_beds.py, {name@x,y: [dx, dy]}, for what still hung over an edge.
  --keep: corals (name@x,y, with commas in between; a space parts them) that stand near the old rock but on another one.
  --rows with --at: these stone rows go out of the scene and the new piece comes in at --at, unturned.
Seams and debris (seam_, debris_) stay where they are: lay them anew with their own tools. It names every coral that is not on rock afterwards."""
import argparse, json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from scipy.spatial import cKDTree
from finish_head import read_glb

CELL = 0.025; mat = lambda q: np.array(q, float).reshape(3, 4); name = lambda e: os.path.basename(e['file'])[:-4]


def skin(folder, rows):      # middles and outward directions of all faces, in the level
    P, N = [], []
    for q in rows: V, F = read_glb(os.path.join(folder, q['piece'] + '.glb'))[:2]; m = mat(q['at']); T = (V.astype(float) @ m[:, :3].T + m[:, 3])[F.astype(int)]; P.append(T.mean(1)); N.append(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]))
    P, N = np.concatenate(P), np.concatenate(N); return P, N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-12)


class Top:      # the new rock from above
    def __init__(s, folder, row):
        from rock_way import lay_down
        V, F = read_glb(os.path.join(folder, row['piece'] + '.glb'))[:2]; m = mat(row['at']); V = V.astype(float) @ m[:, :3].T + m[:, 3]; s.o = V[:, :2].min(0) - 1; n = np.ceil((V[:, :2].max(0) + 1 - s.o) / CELL).astype(int); s.h = np.full((n[1], n[0]), -99.0); lay_down(V, F.astype(np.int64), s.o[0], s.o[1], CELL, np.full_like(s.h, 99.0), s.h)
    def at(s, x, y, r): i, j = int((x - s.o[0]) / CELL), int((y - s.o[1]) / CELL); q = max(2, int(r / CELL)); return s.h[max(j - q, 0):j + q + 1, max(i - q, 0):i + q + 1]
    def steep(s, x, y, r): w = s.at(x, y, r); return 9.0 if w.size == 0 or (w < -90).mean() > 0.05 else float(np.quantile(w, 0.95) - np.quantile(w, 0.05))
    def level(s, x, y, r):
        if not 0.10 <= s.steep(x, y, r) < 9: return x, y
        g = [(s.steep(x + a, y + b, r) + 0.12 * np.hypot(a, b), x + a, y + b) for a in np.arange(-0.30, 0.31, 0.05) for b in np.arange(-0.30, 0.31, 0.05) if np.hypot(a, b) <= 0.3]; return min(g)[1:]


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('scene', 'out')]; [ap.add_argument('--' + x, required=True) for x in ('old', 'was', 'new', 'now')]; [ap.add_argument('--' + x) for x in ('rows', 'at', 'coat', 'moved', 'keep')]; ap.add_argument('--fall', action='store_true'); a = ap.parse_args(); s = json.load(open(a.scene)); old = a.old.split(',')
    rows = [q for i, q in enumerate(s['stones']) if q['piece'] in old and (not a.rows or i in map(int, a.rows.split(',')))]; P, N = skin(a.was, rows); tree = cKDTree(P); on = lambda p: tree.query(p, distance_upper_bound=0.16)
    if a.at: x, y, z = map(float, a.at.split(',')); first = s['stones'].index(rows[0]); s['stones'] = [q for q in s['stones'] if q not in rows]; new = {'piece': a.new, 'at': [1, 0, 0, x, 0, 1, 0, y, 0, 0, 1, z], **({'coat': a.coat} if a.coat else {}), 'veil': 0}; s['stones'].insert(first, new); rows = [new]
    top = Top(a.now, rows[0]) if a.fall else None; B, NB = (None, None) if a.fall else skin(a.now, rows); near = None if a.fall else cKDTree(B); moved = json.load(open(a.moved))['moved'] if a.moved else {}; went, off = [], []
    for e in s['reef']:
        n = name(e)
        if n.startswith(('seam_', 'debris_')): continue
        flat = isinstance(e['at'][0], (int, float)); L = [mat(q).copy() for q in np.array(e['at'], float).reshape(-1, 12)]
        for M in L:
            p = M[:, 3].copy(); d, i = on(p); key = '%s@%.1f,%.1f' % (n[3:], p[0], p[1])
            if not np.isfinite(d) or key in (a.keep or '').split(): continue
            size = float(np.linalg.norm(M[:, 2]))
            if a.fall:
                by = moved.get(key, [0, 0]); x, y = p[0] + by[0], p[1] + by[1]
                if 'crust' not in n: x, y = top.level(x, y, 0.17 * min(size, 1.3))
                w = top.at(x, y, 0.09 * size); w = w[w > -90]
                if len(w) < 4: off.append(key); continue
                M[:, 3] = [x, y, np.quantile(w, 0.3) - (0.012 if 'crust' in n else 0.035 * size)]
            else: deep = min(float((p - P[i]) @ N[i]), -0.02); j = near.query(p)[1]; t = near.query_ball_point(B[j], 0.07 * size + 0.03); u = NB[t].mean(0); u /= np.linalg.norm(u) + 1e-9; out = np.sort((B[t] - B[j]) @ u); M[:, 3] = B[j] + u * (out[len(t) // 4] + deep)
            went.append(np.linalg.norm(M[:, 3] - p))
        L = [[round(float(v), 5) for v in M.reshape(-1)] for M in L]; e['at'] = [v for q in L for v in q] if flat else L
    json.dump(s, open(a.out, 'w'), separators=(',', ':')); print('%d corals set anew, %.2f m on average, %.2f at most; not on rock, left where they were: %s' % (len(went), np.mean(went), max(went), off or 'none'))


if __name__ == '__main__': main()
