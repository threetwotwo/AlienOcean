#!/usr/bin/env python3
"""way_clay.py 0.2.0 (rock cast, 27 Dec 2026): every landmark of a laid way in clay, on the real ground, from where she swims before it (13 m; 18 m for an island rock of isle_build.py). Seconds instead of the ten minutes of a game picture, so look here first.

Drawn on a flat floor, as the first sheets were, the landmarks looked well set while in the game a quarter of each hung over the hillside.
usage: way_clay.py <way.json from rock_way.py> <level folder> <pieces folder> <sheet.jpg> [--bank bank.glb from sand_bank.py] [--way out] [--radius 19]
A piece that is not finished yet is drawn from its block of distances (<piece>.sdf), so a place can be tried before any rock is made for the game.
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
    if not os.path.exists(path): from isle_build import Rock; from skimage.measure import marching_cubes; k = Rock(path[:-4] + '.sdf', 0.0); q, F = marching_cubes(k.d, 0.0)[:2]; q = k.lo + q * k.c; P = np.stack([q[:, 0], -q[:, 2], q[:, 1]], 1); F = F[:, ::-1]
    else: P, F, _ = read_glb(path)
    P, i = np.unique(P.astype(float), axis=0, return_inverse=True); F = i.ravel()[F]; return P, normals(P, F), np.ones(len(P)), F
def ground(sand, c, r, h=0.25):
    a = np.arange(-r, r + h / 2, h); n = len(a); x, y = (q.ravel() for q in np.meshgrid(a, a)); P = np.stack([x, y, sand(x + c[0], y + c[1])], 1); i = (np.arange(n - 1)[:, None] * n + np.arange(n - 1)).ravel(); F = np.concatenate([np.stack([i, i + 1, i + n + 1], 1), np.stack([i, i + n + 1, i + n], 1)]); return P, normals(P, F), np.ones(len(P)), F


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('laid', 'level', 'pieces', 'sheet')]; ap.add_argument('--bank'); ap.add_argument('--way', default='out'); ap.add_argument('--radius', type=float, default=19); a = ap.parse_args()
    way = Way(json.load(open(os.path.join(a.level, 'profile.json')))['ways'][a.way]); sand = Sand(a.level); S = json.load(open(a.laid))['stones']; N = sorted({s['piece'] for s in S}); M = [body(os.path.join(a.pieces, n + '.glb')) for n in N]; B = body(a.bank) if a.bank else None; P = []
    for s in S:
        if 'm' not in s and s['role'] not in ('mark', 'gate'): continue
        c = np.array(s['at']).reshape(3, 4)[:, 3]; t = np.arange(0, way.len, 0.5)
        if 'm' in s: n = way.at(s['m'])[:3]; d = np.array(way.dir(s['m'])); side = 0 if s['role'] == 'gate' else np.sign(d[0] * (c[1] - n[1]) - d[1] * (c[0] - n[0])); eye = way.at(max(s['m'] - 18, 0))[:3]; to = n + [-d[1] * side * 5, d[0] * side * 5, 0.5]; c = n      # the rock's own middle lies deep in the sand: look at what stands beside the way
        else: eye = way.at(max(t[np.argmin([np.linalg.norm(way.at(k)[:2] - c[:2]) for k in t])] - 13, 0))[:3]; to = c + [0, 0, 1.0]
        g = ground(sand, c, a.radius); up = np.array([c[0], c[1], g[0][:, 2].min() - 0.5]); g[0][:, 2] -= up[2]      # the drawing's own flat floor lies under the ground
        I = [(N.index(q['piece']), A[:, :3], A[:, 3] - up) for q in S for A in [np.array(q['at']).reshape(3, 4)] if np.linalg.norm(A[:2, 3] - c[:2]) < a.radius + 20 * ('m' in s)]; b = [(*B[:3], B[3][(np.linalg.norm(B[0][B[3][:, 0], :2] - c[:2], axis=1) < a.radius - 2)])] if B else []
        P.append(yard.draw(M + [g] + b, I + [(len(N), np.eye(3), np.zeros(3))] + [(len(N) + 1, np.eye(3), -up)] * bool(B), tuple(eye - up), tuple(to - up), 60 if 'm' in s else 50, 560, 350, cols=[ROCK] * len(I) + [SAND] * (1 + bool(B)), haze=0.004))
    P += [np.full_like(P[0], 255)] * (len(P) % 2); Image.fromarray(np.vstack([np.hstack([np.pad(q, ((0, 6), (0, 6), (0, 0)), constant_values=255) for q in P[k:k + 2]]) for k in range(0, len(P), 2)])).save(a.sheet, quality=90)


if __name__ == '__main__': main()
