#!/usr/bin/env python3
"""garden_look.py 0.1.0 (garden picture lead, 26 Dec 2026): a garden's scene from any eye in ten seconds, without the game. A picture of the game takes five minutes on a cloud machine; this one shows which shape stands where, which colours meet, what is bare and what stands
against the water, so an arrangement can be tried ten times before it is drawn once. Every coral wears its own body and paint as points, lit from the sun's side, with the water's haze. NOT in it: shadows, the net of light, the skins, the mirror overhead. Never judge light or finish by it.

usage: garden_look.py <place folder or scene.json> <shots.json> <view> <out.png> [x0 y0 x1 y1]      shots.json = the file of level_stills.gd ("places": [[name, eye, to], ...], "eye": true = .4 m above); the box is a part of its 1280 x 720 picture, drawn larger
       garden_look.py --who <scene> <shots.json> <view> x,y [x,y ...]     which corals stand at these places of a 1280 x 720 picture of the game (75 degree lens), nearest first: how far, file, seat, size, width in m
"""
import json, os, sys
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); GODOT = os.path.dirname(os.path.dirname(HERE)); sys.path[:0] = [HERE, os.path.join(GODOT, 'tools', 'reef', 'kit')]
import garden_step as g
from dye import Glb
HAZE, FAR, ROCK, SAND, SUN = np.array([.012, .27, .42]), 26.0, [.16, .085, .10], [.50, .40, .265], g.norm(np.array([-.45, -.55, .75]))


class Look:
    def __init__(s, eye, to, box):
        s.eye = eye; s.f = g.norm(to - eye); s.r = g.norm(np.cross(s.f, [0, 0, 1])); s.u = np.cross(s.r, s.f); s.z = 1280 / (box[2] - box[0]); s.w, s.h = 1280, int((box[3] - box[1]) * s.z); s.F = 469 * s.z; s.c = (640 - box[0]) * s.z, (360 - box[1]) * s.z; s.X, s.C = [], []; s.rng = np.random.default_rng(1)

    def on(s, V, I, n, by=None):
        """n points spread over a body's faces, with each one's face and way out"""
        T = V[I]; m = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); a = np.linalg.norm(m, axis=1); p = a if by is None else a * by(T.mean(1)); n = n if isinstance(n, int) else n(p); i = s.rng.choice(len(I), n, p=p / p.sum()); w = s.rng.random((n, 2)); o = w.sum(1) > 1; w[o] = 1 - w[o]
        return T[i, 0] + w[:, :1] * (T[i, 1] - T[i, 0]) + w[:, 1:] * (T[i, 2] - T[i, 0]), m[i] / np.maximum(a[i], 1e-12)[:, None], i, m

    def add(s, P, N, c, lit=1.0):
        q = P - s.eye; z = q @ s.f; k = z > .35; q, z, N, c = q[k], z[k], N[k], c[k]; x = s.c[0] + s.F * (q @ s.r) / z; y = s.c[1] - s.F * (q @ s.u) / z; k = (x >= 0) & (x < s.w) & (y >= 0) & (y < s.h) & (np.einsum('ij,ij->i', N, -q) > 0); z = z[k]
        l = (.32 + .95 * np.clip(N[k] @ SUN, 0, 1) + .12 * N[k][:, 2]) * lit; h = np.clip(1 - np.exp(-z / 30), 0, .8)[:, None]; s.X.append(np.c_[x[k], y[k], z]); s.C.append((c[k] * l[:, None] * (1 - h) + HAZE * h).astype('f4'))

    def picture(s):
        X, C = np.concatenate(s.X), np.concatenate(s.C); o = np.argsort(-X[:, 2]); x, y, z, C = X[o, 0].astype(int), X[o, 1].astype(int), X[o, 2].astype('f4'), C[o]; C = np.clip(C.mean(1)[:, None] + (C - C.mean(1)[:, None]) * 1.35, 0, 1) ** (1 / 2.2); im = np.zeros((s.h, s.w, 3), 'f4'); im[:] = .05, .50, .65; D = np.full((s.h, s.w), 1e9, 'f4')
        for dx, dy in ((-1, -1), (1, -1), (-1, 1), (1, 1), (0, -1), (-1, 0), (1, 0), (0, 1), (0, 0)): Y, Q = np.clip(y + dy, 0, s.h - 1), np.clip(x + dx, 0, s.w - 1); k = z < D[Y, Q] + .02; im[Y[k], Q[k]] = C[k]; D[Y[k], Q[k]] = z[k]
        return Image.fromarray((im * 255).astype('uint8'))


def who(scene, shots, view, *spots):
    s = json.load(open(scene if scene.endswith('.json') else os.path.join(scene, 'scene.json'))); sh = json.load(open(shots)); v = {p[0]: p for p in sh['places']}[view]; up = np.array([0, 0, .4 if sh.get('eye') else 0]); L = Look(np.array(v[1]) + up, np.array(v[2]) + up, [0, 0, 1280, 720]); all_ = []
    for e in s['reef']:
        if 'light' not in e: continue
        w, h = g.size(e['file'])
        for m in e['at']:
            m = np.array(m).reshape(3, 4); k = np.linalg.norm(m[:, 0]); q = m[:, 3] + .45 * h * m[:, 2] - L.eye; z = q @ L.f
            if z > .3: all_.append((z, os.path.basename(e['file'])[:-4], np.round(m[:, 3], 2).tolist(), k, w * k, 640 + L.F * (q @ L.r) / z, 360 - L.F * (q @ L.u) / z))
    for spot in spots:
        X, Y = map(float, spot.split(',')); print(spot)
        for z, f, at, k, w, x, y in [c for c in sorted(all_) if np.hypot(c[5] - X, c[6] - Y) < .6 * L.F * c[4] / c[0] + 4][:6]: print('   %.1f m  %s  %s  x %.2f, %.2f m wide' % (z, f, at, k, w))


def main():
    if sys.argv[1] == '--who': return who(*sys.argv[2:])
    place, shots, view, out, *box = sys.argv[1:]; scene = place if place.endswith('.json') else os.path.join(place, 'scene.json'); garden = os.path.join(GODOT, 'sandboxes', 'calm_garden') if place.endswith('.json') else place; s = json.load(open(scene)); sh = json.load(open(shots)); v = {p[0]: p for p in sh['places']}[view]; up = np.array([0, 0, .4 if sh.get('eye') else 0])
    L = Look(np.array(v[1]) + up, np.array(v[2]) + up, [float(x) for x in box] or [0, 0, 1280, 720]); rng = L.rng; sand = g.Sand(garden, json.load(open(os.path.join(garden, 'profile.json')))['ground'])
    n = 900000; t = np.exp(rng.uniform(np.log(.6), np.log(40), n)); a = np.arctan2(L.f[1], L.f[0]) + rng.uniform(-1.1, 1.1, n); S = np.c_[L.eye[0] + t * np.cos(a), L.eye[1] + t * np.sin(a)]; L.add(np.c_[S, sand(S)], np.tile([0, 0, 1.0], (n, 1)), np.tile(SAND, (n, 1)))
    for q in s['stones']:
        m = np.array(q['at']).reshape(3, 4); V, I = g.read_glb(os.path.join(g.PIECES, q['piece'] + '.glb'))[:2]; V = V.astype(float) @ m[:, :3].T + m[:, 3]
        if np.linalg.norm(V - L.eye, axis=1).min() > FAR: continue
        I = np.array(I).reshape(-1, 3); P, N, i, m = L.on(V, I, lambda p: int(min(600000, p.sum() * L.F ** 2 * 1.2 + 5000)), lambda c: 1 / np.maximum(np.linalg.norm(c - L.eye, axis=1), .6) ** 2); L.add(P, N if np.einsum('ij,ij->i', V[I].mean(1) - V.mean(0), m).sum() > 0 else -N, np.tile(ROCK, (len(P), 1)))
    y_up = lambda q: q[:, [0, 2, 1]] * [1, -1, 1]      # the files stand y up, the scene z up
    for e in s['reef']:
        if 'light' not in e: continue
        w = g.size(e['file'])[0]; todo = []; path = os.path.join(GODOT, e['file'])[:-4]
        for m, l in zip(e['at'], e['light']):
            m = np.array(m).reshape(3, 4); k = np.linalg.norm(m[:, 0]); q = m[:, 3] - L.eye; z = q @ L.f; d = np.linalg.norm(q)
            if z > -.5 and d < FAR and abs(q @ L.r) < 1.6 * max(z, .5) + w * k + .5: todo.append((m, l, k, int(np.clip((L.F * w * k / max(d, .5)) ** 2 * 2.2, 300, 260000))))
        if not todo: continue
        n = max(t[3] for t in todo); lev = '' if n > 60000 else '_l1' if n > 8000 else '_l2'; G = Glb(path + (lev if os.path.exists(path + lev + '.glb') else '') + '.glb'); B = []
        for p in G.skins(): I = G.get(p['indices']).reshape(-1, 3).astype(int); P, N, i, _ = L.on(G.get(p['attributes']['POSITION']).astype(float), I, n); B.append((y_up(P), y_up(N), G.paint(p)[I[i, 0]]))
        P, N, K = (np.concatenate(b) for b in zip(*B))
        for m, l, k, n in todo: i = rng.choice(len(P), n, replace=False); L.add(P[i] @ m[:, :3].T + m[:, 3], N[i] @ (m[:, :3].T / k), K[i], .55 + .45 * l)
    for q in s['soft']:      # anemones as pale cushions
        for m in q['at'] if q['kind'] == 'anemone_magnifica' else []: m = np.array(m).reshape(3, 4); k = np.linalg.norm(m[:, 0]); n = int(np.clip((L.F * .6 * k / np.linalg.norm(m[:, 3] - L.eye)) ** 2, 200, 60000)); a = g.norm(rng.normal(size=(n, 3))); L.add(m[:, 3] + a * [.33 * k, .33 * k, .22 * k] + [0, 0, .1 * k], a, np.tile([.8, .55, .62], (n, 1)))
    L.picture().save(out); print(out)


if __name__ == '__main__': main()
