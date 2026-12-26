#!/usr/bin/env python3
"""way_clay.py 0.2.0 (rock cast, 27 Dec 2026): every landmark of a laid way in clay, on the real ground, from where she swims before it (13 m; 18 m for an island rock of isle_build.py). Seconds instead of the ten minutes of a game picture, so look here first.

Drawn on a flat floor, as the first sheets were, the landmarks looked well set while in the game a quarter of each hung over the hillside.
usage: way_clay.py <way.json from rock_way.py> <level folder> <pieces folder> <sheet.jpg> [--bank bank.glb from sand_bank.py] [--way out] [--radius 19] [--small folder of the rubble's pieces] [--walk low:6,low:30,high:46: a map and what she sees ahead at each of these places]
A piece that is not finished yet is drawn from its block of distances (<piece>.sdf), so a place can be tried before any rock is made for the game.
"""
import argparse, json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__))]
import yard
from rock_way import Way, read_glb, Sand
ROCK, SAND = [0.62, 0.52, 0.42], [0.80, 0.78, 0.71]
WATER = 0.045      # how fast things fade with distance, as measured in the game's own pictures (isle_build.py FAR): clay in clear air promises views nobody gets


def normals(P, F): n = np.zeros_like(P); [np.add.at(n, F[:, k], np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])) for k in range(3)]; return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
def body(path):      # welded: the file splits its corners along the seams of its picture
    if path.endswith('.sdf'): from isle_build import Rock; from skimage.measure import marching_cubes; k = Rock(path, 0.0); q, F = marching_cubes(k.d, 0.0)[:2]; q = k.lo + q * k.c; P = np.stack([q[:, 0], -q[:, 2], q[:, 1]], 1)
    else: P, F, _ = read_glb(path)
    P, i = np.unique(P.astype(float), axis=0, return_inverse=True); F = i.ravel()[F]; return P, normals(P, F), np.ones(len(P)), F
def ground(sand, c, r, h=0.25):
    a = np.arange(-r, r + h / 2, h); n = len(a); x, y = (q.ravel() for q in np.meshgrid(a, a)); P = np.stack([x, y, sand(x + c[0], y + c[1])], 1); i = (np.arange(n - 1)[:, None] * n + np.arange(n - 1)).ravel(); F = np.concatenate([np.stack([i, i + 1, i + n + 1], 1), np.stack([i, i + n + 1, i + n], 1)]); return P, normals(P, F), np.ones(len(P)), F


def walk(shots, way, two, sand, M, N, S, falls, out, W=960, H=540):
    """The way as she swims it: a map from above, then what she sees ahead at each shot ("low:6" = 6 m along the low way, "high:46"; "fall:0" = the first heap of rubble and the face it broke off)."""
    A = [np.array(q['at']).reshape(3, 4) for q in S]; pts = [(('high' if two else 'low') if k == 'high' else k, float(m)) for k, m in (q.split(':') for q in shots.split(','))]; col = dict(low=(235, 140, 40), high=(40, 110, 215), fall=(120, 120, 120)); font = lambda z: ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', z)
    X = np.concatenate([y.P[:, :2] for y in (way, two) if y]); lo, hi = X.min(0) - 14, X.max(0) + 14; k = W / (hi[0] - lo[0]); h = int(k * (hi[1] - lo[1])); gx, gy = np.meshgrid(lo[0] + (np.arange(W) + 0.5) / k, hi[1] - (np.arange(h) + 0.5) / k); g = sand(gx.ravel(), gy.ravel()).reshape(gx.shape); u, v = np.gradient(g, 1 / k)
    top = np.full(g.shape, -99.0)
    for q, a in zip(S, A): V = M[N.index(q['piece'])][0] @ a[:, :3].T + a[:, 3]; i, j = ((V[:, 0] - lo[0]) * k).astype(int), ((hi[1] - V[:, 1]) * k).astype(int); f = (i >= 0) & (i < W) & (j >= 0) & (j < h); np.maximum.at(top, (j[f], i[f]), V[f, 2])
    from scipy.ndimage import grey_closing; top = grey_closing(top, 7); rock = top > g + 0.1; ru, rv = np.gradient(np.where(rock, top, g), 1 / k); shade = np.clip(0.86 + 0.32 * (0.6 * rv - 0.6 * ru), 0.45, 1.12)[..., None]; im = Image.fromarray(np.clip(np.where(rock[..., None], np.array([168, 140, 112]), np.array([236, 230, 212]) * (0.80 + 0.018 * np.clip(g + 14, 0, 12))[..., None]) * shade, 0, 255).astype(np.uint8)); dr = ImageDraw.Draw(im); at = lambda p: ((p[0] - lo[0]) * k, (hi[1] - p[1]) * k)
    for y, c in ((two, 'high'), (way, 'low')):
        if y: dr.line([at(p) for p in y.P], fill=col[c], width=7, joint='curve')
    P = [np.asarray(im)]
    for n, (c, m) in enumerate(pts, 1):
        y = two if c == 'high' else way; e = y.at(m)[:3] if c != 'fall' else None
        if c == 'fall': f = falls[int(m)]; e = np.array(f['eye']); f = 0.86 * np.array(f['middle']) + 0.14 * np.array(f['from'])
        a = at(e); dr.ellipse([a[0] - 21, a[1] - 21, a[0] + 21, a[1] + 21], fill=(255, 255, 255), outline=col[c], width=5); dr.text(a, str(n), fill=(20, 20, 20), font=font(26), anchor='mm'); d = y.at(min(m + 14, y.len))[:3] - e if c != 'fall' else 1.3 * (f - e); gr = ground(sand, e + 0.8 * d, 48, 0.4); up = np.array([*(e + 0.8 * d)[:2], gr[0][:, 2].min() - 0.5]); gr[0][:, 2] -= up[2]
        f = Image.fromarray(yard.draw(M + [gr], [(N.index(q['piece']), b[:, :3], b[:, 3] - up) for q, b in zip(S, A)] + [(len(N), np.eye(3), np.zeros(3))], tuple(e + [0, 0, 0.6] - up), tuple(e + d + [0, 0, 0.9] - up), 70, W, H, cols=[ROCK] * len(S) + [SAND], haze=WATER)); q = ImageDraw.Draw(f); q.ellipse([18, 18, 66, 66], fill=(255, 255, 255), outline=col[c], width=6); q.text((42, 42), str(n), fill=(20, 20, 20), font=font(28), anchor='mm'); P.append(np.asarray(f))
    P[0] = np.asarray(im); Image.fromarray(np.vstack([np.pad(q, ((0, 8), (0, 0), (0, 0)), constant_values=255) for q in P])).save(out, quality=88)


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('laid', 'level', 'pieces', 'sheet')]; ap.add_argument('--bank'); ap.add_argument('--walk'); ap.add_argument('--small', default=''); ap.add_argument('--way', default='out'); ap.add_argument('--radius', type=float, default=19); a = ap.parse_args()
    way = Way(json.load(open(os.path.join(a.level, 'profile.json')))['ways'][a.way]); sand = Sand(a.level); L = json.load(open(a.laid)); S = L['stones'] + [{'piece': r['piece'], 'at': m, 'role': 'fall'} for r in L.get('rubble', []) for m in r['at']]; way = Way(L['way']) if 'way' in L else way; two = Way(L['high']) if L.get('high') else None; S = sum(([dict(q), dict(q, high=True)] if two and 'm' in q and q['role'] in ('fork', 'gate') else [q] for q in S), []); N = sorted({s['piece'] for s in S}); M = [body(next((f for f in (os.path.join(a.pieces, n + '.sdf'), os.path.join(a.pieces, n + '.glb'), os.path.join(a.small, n + '.sdf'), os.path.join(a.small, n + '.glb')) if os.path.exists(f)), '')) for n in N]; B = body(a.bank) if a.bank else None; P = []
    if a.walk: return walk(a.walk, way, two, sand, M, N, [q for q in S if not q.get('high')], L.get('falls', []), a.sheet)
    for s in S:
        if 'm' not in s and s['role'] not in ('mark', 'gate'): continue
        c = np.array(s['at']).reshape(3, 4)[:, 3]; t = np.arange(0, way.len, 0.5)
        if 'm' in s: y = two if s.get('high') else way; n = y.at(s['m'])[:3]; d = np.array(y.dir(s['m'])); side = 0 if s['role'] == 'gate' else np.sign(d[0] * (c[1] - n[1]) - d[1] * (c[0] - n[0])); eye = y.at(max(s['m'] - 18, 0))[:3]; to = n + [-d[1] * side * 5, d[0] * side * 5, 0.5]; c = n      # the rock's own middle lies deep in the sand: look at what stands beside the way
        else: eye = way.at(max(t[np.argmin([np.linalg.norm(way.at(k)[:2] - c[:2]) for k in t])] - 13, 0))[:3]; to = c + [0, 0, 1.0]
        g = ground(sand, c, a.radius); up = np.array([c[0], c[1], g[0][:, 2].min() - 0.5]); g[0][:, 2] -= up[2]      # the drawing's own flat floor lies under the ground
        I = [(N.index(q['piece']), A[:, :3], A[:, 3] - up) for q in S if not q.get('high') for A in [np.array(q['at']).reshape(3, 4)] if np.linalg.norm(A[:2, 3] - c[:2]) < a.radius + 20 * ('m' in s)]; b = [(*B[:3], B[3][(np.linalg.norm(B[0][B[3][:, 0], :2] - c[:2], axis=1) < a.radius - 2)])] if B else []
        P.append(yard.draw(M + [g] + b, I + [(len(N), np.eye(3), np.zeros(3))] + [(len(N) + 1, np.eye(3), -up)] * bool(B), tuple(eye - up), tuple(to - up), 60 if 'm' in s else 50, 560, 350, cols=[ROCK] * len(I) + [SAND] * (1 + bool(B)), haze=0.004))
    P += [np.full_like(P[0], 255)] * (len(P) % 2); Image.fromarray(np.vstack([np.hstack([np.pad(q, ((0, 6), (0, 6), (0, 0)), constant_values=255) for q in P[k:k + 2]]) for k in range(0, len(P), 2)])).save(a.sheet, quality=90)


if __name__ == '__main__': main()
