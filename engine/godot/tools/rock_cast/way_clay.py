#!/usr/bin/env python3
"""way_clay.py 0.1.0 (rock cast, 27 Dec 2026): every landmark of a laid way in clay, on the real ground, from where she swims 13 m before it. Seconds instead of the ten minutes of a game picture, so look here first.

Drawn on a flat floor, as the first sheets were, the landmarks looked well set while in the game a quarter of each hung over the hillside.
usage: way_clay.py <way.json from rock_way.py> <level folder> <pieces folder> <sheet.jpg> [--bank bank.glb from sand_bank.py] [--way out] [--radius 19]
"""
import argparse, json, math, os, sys
import numpy as np
from PIL import Image
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__))]
import yard
from rock_way import Way, read_glb, Sand
ROCK, SAND = [0.62, 0.52, 0.42], [0.80, 0.78, 0.71]


def normals(P, F): n = np.zeros_like(P); [np.add.at(n, F[:, k], np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])) for k in range(3)]; return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
def body(path):      # welded: the file splits its corners along the seams of its picture
    P, F, _ = read_glb(path); P, i = np.unique(P.astype(float), axis=0, return_inverse=True); F = i.ravel()[F]; return P, normals(P, F), np.ones(len(P)), F
def ground(sand, c, r, h=0.25):
    a = np.arange(-r, r + h / 2, h); n = len(a); x, y = (q.ravel() for q in np.meshgrid(a, a)); P = np.stack([x, y, sand(x + c[0], y + c[1])], 1); i = (np.arange(n - 1)[:, None] * n + np.arange(n - 1)).ravel(); F = np.concatenate([np.stack([i, i + 1, i + n + 1], 1), np.stack([i, i + n + 1, i + n], 1)]); return P, normals(P, F), np.ones(len(P)), F


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('laid', 'level', 'pieces', 'sheet')]; ap.add_argument('--bank'); ap.add_argument('--way', default='out'); ap.add_argument('--radius', type=float, default=19); a = ap.parse_args()
    way = Way(json.load(open(os.path.join(a.level, 'profile.json')))['ways'][a.way]); sand = Sand(a.level); S = json.load(open(a.laid))['stones']; N = sorted({s['piece'] for s in S}); M = [body(os.path.join(a.pieces, n + '.glb')) for n in N]; B = body(a.bank) if a.bank else None; P = []
    for s in S:
        if s['role'] not in ('mark', 'gate'): continue
        c = np.array(s['at']).reshape(3, 4)[:, 3]; t = np.arange(0, way.len, 0.5); m = t[np.argmin([np.linalg.norm(way.at(k)[:2] - c[:2]) for k in t])]; g = ground(sand, c, a.radius); up = np.array([c[0], c[1], g[0][:, 2].min() - 0.5]); g[0][:, 2] -= up[2]      # the drawing's own flat floor lies under the ground
        I = [(N.index(q['piece']), A[:, :3], A[:, 3] - up) for q in S for A in [np.array(q['at']).reshape(3, 4)] if np.linalg.norm(A[:2, 3] - c[:2]) < a.radius]; P.append(yard.draw(M + [g] + ([(*B[:3], B[3][(np.linalg.norm(B[0][B[3][:, 0], :2] - c[:2], axis=1) < a.radius - 2)])] if B else []), I + [(len(N), np.eye(3), np.zeros(3))] + [(len(N) + 1, np.eye(3), -up)] * bool(B), tuple(way.at(max(m - 13, 0))[:3] - up), (0, 0, float(c[2] + 1.0 - up[2])), 50, 560, 350, cols=[ROCK] * len(I) + [SAND] * (1 + bool(B)), haze=0.004))
    P += [np.full_like(P[0], 255)] * (len(P) % 2); Image.fromarray(np.vstack([np.hstack([np.pad(q, ((0, 6), (0, 6), (0, 0)), constant_values=255) for q in P[k:k + 2]]) for k in range(0, len(P), 2)])).save(a.sheet, quality=90)


if __name__ == '__main__': main()
