#!/usr/bin/env python3
"""sand_waves.py 0.3.0 (caves thread, 29 Dec 2026; 2 Jan 2027): sand that water has worked on, for one stretch of a level: the drifts against its rocks (sand_bank.py), low dunes and real ripples, as one mesh.

Why: a level's ground is a grid of one metre, sloped as evenly as sand can lie. Seen from close by it is a smooth bowl, and the ripples the shader paints are a hand wide and gone after a few metres (the First Cave's way out: four judges,
unasked, missed ripples there). Here the form itself is built: water that surges along the way she swims raises crests across it, steep on the lee side, forked and broken, high in the open and gone beside a rock, where it eddies.

usage: sand_waves.py <level folder> <bank.sand of sand_bank.py> <plan.json> <out.glb>      "rocks": 1 in the plan writes <out>.sand beside it, which lets the rocks wear the sand at their feet (scene_place.gd _bank); in a cave's shade that sand came out too pale
plan: {"over": [x0, y0, x1, y1], "along": [[x, y], ...] the way the water surges, "wave": [m, high m], "dune": [m, high m], "cell": m, "calm": [[x, y, r], ...] no waves there, "drift": m, how high sand leans on a rock at most, "stones": [[x, y, m across], ...] sand lies up against them, "bare": [[x, y, r], ...] no sand added there}
"""
import argparse, base64, json, os, sys
import numpy as np
from scipy import ndimage as ND
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock'), os.path.join(HERE, '..', 'reef')]
from finish_head import write_glb


def noise(shape, wide, seed):      # smooth, mean 0, spread 1
    n = ND.gaussian_filter(np.random.default_rng(seed).standard_normal(shape), wide, mode='wrap'); return (n - n.mean()) / n.std()


def crest(p):      # one wave, 0 to 1: a long rise, a rounded crest, a short lee
    p = p % 1.0; up = 0.68; return np.where(p < up, 0.5 - 0.5 * np.cos(np.pi * (p / up) ** 1.25), 0.5 + 0.5 * np.cos(np.pi * (p - up) / (1 - up)))


def grown(shape, C, m, dx, dy, steps=260, seed=4):
    """Ripples, 0 to 1, that grow as sand's do: waves about m long rise out of chance, line up across the water (dx, dy) and meet in forks where two sets do not fit (the Swift-Hohenberg equation, with a smoothing along the crests). An even pattern bent by noise looked combed at first, and like a fingerprint bent more."""
    pad = int(1.0 / C); n = (shape[0] + 2 * pad, shape[1] + 2 * pad); px, py = np.pad(dx, pad, mode='edge'), np.pad(dy, pad, mode='edge'); k0 = 2 * np.pi / m; kx = 2 * np.pi * np.fft.rfftfreq(n[1], C); ky = 2 * np.pi * np.fft.fftfreq(n[0], C)[:, None]
    lin = 0.7 - (1 - (kx ** 2 + ky ** 2) / k0 ** 2) ** 2; dt = 0.25; u = 0.3 * np.random.default_rng(seed).standard_normal(n); gr = lambda f: np.gradient(f, C)
    for _ in range(steps):
        fy, fx = gr(u); s = -py * fx + px * fy; sy, sx = gr(s); u = np.fft.irfft2((np.fft.rfft2(u + dt * (-u ** 3 + 1.0 * (-py * sx + px * sy) / k0 ** 2))) / (1 - dt * lin), n)      # -py, px: along the crest
    u /= np.percentile(np.abs(u), 97); I, J = np.mgrid[:n[0], :n[1]].astype(float); lean = 0.13 * m / C * u; u = ND.map_coordinates(u, [I - lean * py, J - lean * px], order=1, mode='nearest')      # each leans with the water: a long rise, a short lee
    return np.clip(0.5 + 0.5 * u, 0, 1)[pad:-pad, pad:-pad]


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('level', 'bank', 'plan', 'out')]; a = ap.parse_args(); q = json.load(open(a.plan)); C = q.get('cell', 0.1)
    g = json.load(open(os.path.join(a.level, 'profile.json')))['ground']; G = np.frombuffer(base64.b64decode(open(os.path.join(a.level, g['file'])).read()), '<i2').reshape(g['ny'], g['nx']) / 100.0
    x0, y0, x1, y1 = q['over']; X, Y = np.meshgrid(np.arange(x0, x1 + C / 2, C), np.arange(y0, y1 + C / 2, C))
    at = lambda F, ox, oy, c: ND.map_coordinates(F, [(Y - oy) / c, (X - ox) / c], order=1, mode='nearest')
    ground = at(G, g['x0'], g['y0'], g['cell'])
    gx_, gy_ = (X - g['x0']) / g['cell'], (Y - g['y0']) / g['cell']; i_, j_ = np.floor(gx_).astype(int), np.floor(gy_).astype(int); u_, v_ = gx_ - i_, gy_ - j_; q0, q1, q2, q3 = G[j_, i_], G[j_, i_ + 1], G[j_ + 1, i_], G[j_ + 1, i_ + 1]      # the drawn ground is two flat triangles a metre: the lower of its two possible folds
    folds = np.where(u_ > v_, q0 + u_ * (q1 - q0) + v_ * (q3 - q1), q0 + v_ * (q2 - q0) + u_ * (q3 - q2)), np.where(u_ + v_ < 1, q0 + u_ * (q1 - q0) + v_ * (q2 - q0), q3 + (1 - u_) * (q2 - q3) + (1 - v_) * (q1 - q3)); low = np.minimum(*folds); top_ = np.maximum(*folds)
    twist = np.zeros(G.shape); tw = np.abs(G[:-1, :-1] - G[1:, :-1] - G[:-1, 1:] + G[1:, 1:]) / 4
    for j, i in ((0, 0), (0, 1), (1, 0), (1, 1)): twist[j:j + tw.shape[0], i:i + tw.shape[1]] = np.maximum(twist[j:j + tw.shape[0], i:i + tw.shape[1]], tw)
    ground = ground + np.minimum(at(twist, g['x0'], g['y0'], g['cell']), 0.3)      # the level draws two flat triangles a metre: between its corners they stand this much over the even curve, and came through as white slivers
    ground = ground + ND.gaussian_filter(np.clip(ND.gaussian_filter(ground, 0.7 / C) - ground, 0, 0.25), 0.3 / C)      # the grid's flat metre-wide facets are filled round, never cut: the level's own ground lies under this
    raw = open(a.bank, 'rb').read(); bx, bz, bc, nx, ny = np.frombuffer(raw[:20], '<f4'); nx, ny = int(nx), int(ny); B = np.frombuffer(raw[20:], '<f2').reshape(ny, nx, 2).astype(float)[::-1]; by = -(bz + (ny - 1) * bc)      # (its rows run with z, north to south)
    rise, light = at(B[..., 0], bx, by, bc), at(B[..., 1], bx, by, bc); top = q.get('drift', 0.35); rise = top * (1 - np.exp(-np.maximum(rise, 0) / top))      # sand leans on a rock and does not drown it: as sand_bank.py lays it beside a cliff, a metre and more, a whole ledge was gone but for a torn strip
    way = np.array(q['along'], float); t = np.r_[0, np.cumsum(np.hypot(*np.diff(way, axis=0).T))]; s = np.linspace(0, t[-1], 400); line = np.c_[np.interp(s, t, way[:, 0]), np.interp(s, t, way[:, 1])]; line = ND.gaussian_filter1d(line, 25, axis=0, mode='nearest')
    d = np.gradient(line, axis=0); d /= np.hypot(*d.T)[:, None]; far, k = cKDTree(line).query(np.c_[X.ravel(), Y.ravel()], 24); w = 1 / (far + 1.5) ** 2; w /= w.sum(1, keepdims=True)
    along = ((((np.c_[X.ravel(), Y.ravel()][:, None] - line[k]) * d[k]).sum(-1) + s[k]) * w).sum(1).reshape(X.shape); along = ND.gaussian_filter(along, 0.6 / C)      # metres the water has come; crests lie across it
    m, high = q['wave']; M, H = q['dune']
    free = np.clip((light - 0.4) / 0.25, 0, 1) * np.clip(1.5 - rise / 0.4, 0.35, 1)
    for x, y, r in q.get('calm', []): free = np.minimum(free, np.clip((np.hypot(X - x, Y - y) - r) / 0.8, 0, 1))
    free = ND.gaussian_filter(free, 0.25 / C); edge = np.clip(np.minimum.reduce([X - x0, x1 - X, Y - y0, y1 - Y]) / 2.0, 0, 1); edge = edge * edge * (3 - 2 * edge)
    sg = np.hypot(*np.gradient(along, C)); even = np.clip((1.55 - sg) / 0.35, 0, 1) * np.clip((sg - 0.45) / 0.2, 0, 1); free = free * ND.gaussian_filter(even, 0.25 / C)      # ripples keep their distance: where the way's inner bend would crowd them they die out
    big = crest((along + 0.55 * noise(X.shape, 1.6 / C, 5)) / M) * np.clip(0.75 + 0.3 * noise(X.shape, 1.8 / C, 7), 0.15, 1.2)
    patch = np.clip(0.75 + 0.55 * noise(X.shape, 1.1 / C, 11), 0.0, 1.15)      # patches of ripples with calmer sand between them
    gy, gx = np.gradient(along, C); g_ = np.maximum(np.hypot(gx, gy), 1e-6); turn = 0.3 * noise(X.shape, 1.4 / C, 23); ux, uy = gx / g_, gy / g_; fine = grown(X.shape, C, m, ux * np.cos(turn) - uy * np.sin(turn), ux * np.sin(turn) + uy * np.cos(turn)) * patch * (0.55 + 0.45 * big)
    heap = np.zeros(X.shape)
    for x, y, r in q.get('stones', []): e = np.hypot(X - x, Y - y) / r; heap = np.maximum(heap, 0.26 * r * np.exp(-(e / 0.95) ** 2)); fine = fine * np.clip((e - 0.5) / 0.9, 0, 1)      # sand lies up against every stone, and none ripples right beside it
    bare = np.ones(X.shape)
    for x, y, r in q.get('bare', []): bare = np.minimum(bare, np.clip((np.hypot(X - x, Y - y) - r) / 1.2, 0, 1))      # a low ledge that half goes under wears the sand's pale colour in flakes: there it lies thin and even, a finger over the ground (until 2 Jan 2027 it was left out there, and the level's own ground showed in the hole: a flat pale patch with a cut edge in the middle of the ripples)
    h = (rise + edge * (0.03 + free * (H * big + high * fine)) + edge * heap) * bare; V3 = ground + h - 0.02; thin = np.maximum(ND.gaussian_filter(top_, 0.3 / C), top_) + 0.012
    ease = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1)); V3 = ease(bare) * V3 + (1 - ease(bare)) * thin; w = ease(np.minimum.reduce([X - x0, x1 - X, Y - y0, y1 - Y]) / 1.2); V3 = w * V3 + (1 - w) * np.minimum(low - 0.06, V3)      # where it ends it dives under the drawn ground. It ended on the raised ground, 10 to 30 cm in the air, cut along the grid like saw teeth (seen only when she swam past, 2 Jan 2027)
    on = ND.binary_dilation(w > 0) | (w > 0); rim = on & ~ND.binary_erosion(on, np.ones((3, 3)), border_value=0); hang = (V3 - low)[rim].max(); assert hang < 0, 'the sand ends %.2f m over the ground' % hang; print('its edge lies at least %.2f m under the ground' % -hang); idx = np.full(X.shape, -1); idx[on] = np.arange(on.sum())
    V = np.c_[X[on], Y[on], V3[on]]; gy, gx = np.gradient(V3, C); N = np.stack([-gx, -gy, np.ones_like(gx)], -1); N /= np.linalg.norm(N, axis=-1, keepdims=True)
    q00, q10, q01, q11 = idx[:-1, :-1], idx[:-1, 1:], idx[1:, :-1], idx[1:, 1:]; ok = (np.stack([q00, q10, q01, q11]) >= 0).all(0); F = np.concatenate([np.stack([q00, q10, q11], -1)[ok], np.stack([q00, q11, q01], -1)[ok]])
    hollow = np.clip((ND.gaussian_filter(V3, 0.2 / C) - V3) / 0.02, 0, 1); dark = (np.clip(light, 0, 1) * (1 - q.get('hollow', 0.3) * hollow))[on]      # a trough sees a little less of the sky
    y = lambda P: np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1); col = np.ones((len(V), 4), np.float32)
    write_glb(a.out, [{'name': 'sand_waves', 'POSITION': y(V), 'NORMAL': y(N[on]), 'COLOR_0': col, 'TEXCOORD_0': V[:, :2], 'TEXCOORD_1': np.c_[dark, dark], 'F': F}])
    np.savez(os.path.splitext(a.out)[0] + '.npz', X=X, Y=Y, Z=V3, light=light) if q.get('keep') else None; c = 0.2; Xs, Ys = np.meshgrid(np.arange(x0, x1, c), np.arange(y0, y1, c)); pick = lambda A: ND.map_coordinates(A, [(Ys - y0) / C, (Xs - x0) / C], order=1, mode='nearest')[::-1]; R = pick(np.maximum(h - 0.02, 0)); L = pick(light)
    if q.get('rocks'): open(os.path.splitext(a.out)[0] + '.sand', 'wb').write(np.array([x0, -Ys[-1, 0], c, Xs.shape[1], Xs.shape[0]], '<f4').tobytes() + np.stack([R, L], -1).astype('<f2').tobytes())
    print('%s: %d triangles; drifts up to %.2f m, dunes and ripples up to %.2f m, steepest %.0f degrees' % (a.out, len(F), rise.max(), (h - rise).max(), np.degrees(np.arctan(np.hypot(gx, gy)[on].max())))); np.save('/tmp/waves.npy', np.stack([V3, h, np.clip(light, 0, 1)]))


if __name__ == '__main__': main()
