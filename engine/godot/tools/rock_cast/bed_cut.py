#!/usr/bin/env python3
"""bed_cut.py 0.1.0 (rock cast, 28 Dec 2026): cuts beds into a rock that already stands: its outline stays, its faces get the ledges and grooves the arch and the stone wave have.

Layers that are only painted on a round rock look drawn with a pen (the big cliff, 28 Dec 2026). A bed is a step in the stone: a hard one stands out and throws a shadow, the soft one under it is washed back.
Everything goes inward from today's skin, at most "deep" m, so what the rock does for the picture stays (Gary, 28 Dec: "It helped to frame the scene"). Beds are the PLACE's: they come from the world's height at the stone's row, all tilt one way.
usage: bed_cut.py <piece.glb> <place.json> <row> <record.json> <out.npz> [--cell .1]      then stone_skin.py <out.npz>, rock_field.py
record (metres in the world): "dip" [x, y] rise a metre, "beds" [thickness of a hard bed, of the soft one over it, ...] from "start" (world height) upwards, repeated, each a little different; "deep" .35; "least" m: nothing thinner stays; "foot" = the sand's height where she passes, for low growth and silt; "keep" [[x, y, z, radius], ...] = left whole; "form" 0..1: colour follows the form, warm and light on worn tops, quiet and dark in hollows and under shelves, in place of free patches (two judges: "like camouflage"); "even" 0..1: how far the hard beds may stand back from each other, "grow" m: how far they stand out over today's face (both for deep roofs with shadow under them), "wander" .3: how much the beds wave; "melt" .5: how much of the rock's own small lumps goes; "floor": world height under which nothing is kept (what is always buried costs paper); "strata" seed: beds and colours of world_bands.py instead of "beds"; "knobs" {...}: old crust in lumps, see knobs(); "flutes" m: for dripstone, runnels down its sides in place of beds; "mottle" 0..1: light crests, dark hollows and patches in the paint, for rock seen from afar; "plum" 0..1: how strongly the lilac beds show; "eyes" [[x, y, z], ...]: her way: sides she never sees get a fifth of the paper; "keep" [[x, y, z, r], ...]: places that stay as they are; "add" [[x, y, z, rx, ry, rz], ...]: a little more stone there
"""
import argparse, json, os, sys
import numpy as np
from scipy import ndimage as nd
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from event_grow import signed


def even(d, cell):
    """the same skin with depths in metres on both sides. signed() alone asks each cell only in or out: a face nearly along the grid came out as stairs (rings like a map's height lines on the rock arch's foot, 2 Jan 2027); near the skin the field itself says where between two cells it runs"""
    s = signed(d > 0, cell); g = np.sqrt(sum(np.square(np.gradient(d, cell, axis=b)) for b in range(3))); n = d / np.maximum(g, 0.2); w = np.clip(2.5 - np.abs(s) / cell, 0, 1)
    return (w * np.clip(n, -2.5 * cell, 2.5 * cell) + (1 - w) * s).astype(np.float32)

from finish_head import read_glb
from room_grow import noise
from stone_skin import domes
import rock_field as RF


def knobs(d, W, w, E, o, cell, rng, roof=0.0):
    """The sea's own crust: rock that corals and tube worms have grown over for ages, in lumps from a fist to a head, packed close (reference/real_caves_dec28/005.jpg). Thick along the lips of the beds, with calm stone between. Single balls set on a face were warts; packed domes are a crust.
    o: "size" [large, small] width of the lumps in metres, "high" how far the large ones stand out, "share" 0..1 of the face that has any, "low": world height under which most of it is covered, "grit": how rough their skin is, "dice": another throw, when a lump sits where it reads as a nose, "worn" 0..1: how much of that grain the calm faces between them have too (without it they look blurred beside the lumps)"""
    n = d.shape; on = np.abs(d) < 0.5; f = noise(n, 2.4 / cell, 1.0, rng) + 0.5 * noise(n, 0.8 / cell, 1.0, rng); skin = np.abs(d) < cell; j = np.clip(np.searchsorted(E, w), 1, len(E) - 1); f = f + 0.7 * np.exp(-(np.minimum(np.abs(w - E[j]), np.abs(w - E[j - 1])) / 0.15) ** 2); m = np.clip((f - np.quantile(f[skin], 1 - o.get('share', 0.5))) / 0.7, 0, 1).astype(np.float32)
    if 'low' in o: m = np.maximum(m, np.clip((o['low'] - W[2]) / 1.0, 0, 1) * np.clip(0.62 + 0.45 * noise(n, 1.3 / cell, 1.0, rng), 0, 1)).astype(np.float32)      # under this world height nearly all of it: where she swims past
    m = np.maximum(m, roof * np.clip(0.75 + 0.45 * noise(n, 1.6 / cell, 1.0, rng), 0, 1)).astype(np.float32)      # a roof has no beds to show, so it lives by its crust
    P = np.stack([x[on] for x in W], 1).astype(np.float64); P += 0.10 * np.sin(2.3 * P[:, [1, 2, 0]] + 1.0); a, b = o.get('size', [0.55, 0.22]); g = m[on]; g = g * g * (3 - 2 * g); h = o.get('high', 0.2); d = d.copy(); D1, D2 = domes(P, a, 3 + o.get('dice', 0)), domes(P, b, 7 + o.get('dice', 0)); d[on] += g * (h * (D1 - 0.45) + 0.45 * h * (D2 - 0.45)); rough = np.zeros(n, np.float32); rough[on] = np.clip(np.maximum(1.5 * g, o.get('worn', 0.0)), 0, 1); cleft = np.zeros(n, np.float32); cleft[on] = np.clip(1.5 * g, 0, 1) * np.maximum(np.clip((0.55 - D1) / 0.45, 0, 0.2), 0.7 * np.clip((0.5 - D2) / 0.4, 0, 1))
    return nd.gaussian_filter(even(d, cell) * 0.4 + np.clip(d, -cell, cell) * 0.6, 0.6), rough, cleft


def cut(glb, at, r, cell):
    P, F = read_glb(glb)[:2]; M = np.array(at, float).reshape(3, 4); k = np.linalg.norm(M[:, 0]); h = cell / k; RF.REACH = 0.9 / k; lo, d = RF.block(P, F, 2 * h); RF.REACH = 1.5; d = np.clip(-d * k, -1.2, 1.2).astype(np.float32)      # deep in the rock is positive here, world metres
    z = sum(M[2, b] * (np.arange(d.shape[b]) * 2 * h + lo[b]).reshape([-1 if c == b else 1 for c in range(3)]) for b in range(3)) + M[2, 3]; on = np.argwhere((d > 0) & (z > r.get('floor', -1e9) - 0.5)); i0 = np.maximum(on.min(0) - 5, 0); i1 = np.minimum(on.max(0) + 6, d.shape); d = d[tuple(slice(a, b) for a, b in zip(i0, i1))]; lo = lo + i0 * 2 * h; d = nd.zoom(d, [(2 * m - 1) / m for m in d.shape], order=1)      # only what stands above the floor, twice as fine
    n = d.shape; X = np.meshgrid(*[np.arange(m) * h + l for m, l in zip(n, lo)], indexing='ij'); W = [sum(M[a, b] * X[b] for b in range(3)).astype(np.float32) + np.float32(M[a, 3]) for a in range(3)]; del X
    rng = np.random.default_rng(r.get('seed', 1)); q = nd.gaussian_filter(d, 0.3 / cell); d = d + r.get('melt', 0.5) * (q - d)      # the small lumps go, the form stays
    for x, y, z, a, b, c in r.get('add', []): e = (1 - np.sqrt(((W[0] - x) / a) ** 2 + ((W[1] - y) / b) ** 2 + ((W[2] - z) / c) ** 2)) * min(a, b, c); s = np.clip(0.5 + 0.5 * (d - e) / 0.5, 0, 1); d = e + (d - e) * s + 0.5 * s * (1 - s)
    w = W[2] - r['dip'][0] * W[0] - r['dip'][1] * W[1] + r.get('wander', 0.3) * noise(n, 9 / cell, 1.0, rng) + 0.05 * noise(n, 2.2 / cell, 1.0, rng)
    t = np.array(r['beds'], float); start = r['start']; T = []; pr = np.random.default_rng(r.get('seed', 1) + 100)      # the place's own dice: every rock cut with this record has the same beds in the same colours at the same height
    while start + sum(T) < start + 40: T += list(t * np.where(np.arange(len(t)) % 2 == 0, pr.uniform(0.75, 1.3, len(t)), pr.uniform(0.8, 1.2, len(t))))
    if 'strata' in r: from world_bands import Strata; S = Strata(-60, 20, r['strata']); T, start = S.thick, -60.0      # the beds of a place that has its band maps already
    T = np.array(T); E = start + np.cumsum(T); i = np.clip(np.searchsorted(E, w), 0, len(T) - 1); f = np.clip((w - (E - T)[i]) / T[i], 0, 0.9999).astype(np.float32); soft = S.soft if 'strata' in r else np.arange(len(T)) % 2 == 1
    back = np.where(soft, pr.uniform(0.55, 1.0, len(T)), pr.uniform(0.0, 0.6, len(T)) * r.get('even', 1.0)) * r.get('deep', 0.35); m = np.clip(0.72 + 0.45 * noise(n, 5 / cell, 1.0, rng), 0.25, 1.15)      # no bed is as deep all along
    # a hard bed is roundest at its lower lip; the soft one goes deepest right under the next hard one
    own = np.where(soft[i], back[i] * (0.35 + 0.65 * np.clip(f / 0.75, 0, 1) ** 1.5), back[i] + 0.10 * np.abs(2 * f - 1) ** 5)
    for x, y, z, a in r.get('keep', []): m = m * np.clip((np.sqrt((W[0] - x) ** 2 + (W[1] - y) ** 2 + (W[2] - z) ** 2) - a) / 0.8, 0, 1)
    tone = np.clip(0.52 + 0.34 * pr.normal(size=len(T)), 0.12, 0.95); kind = np.where(np.convolve(pr.normal(size=len(T) + 2), [0.5, 1, 0.5], 'valid') * 0.7 + 0.35 > 0.55, 0.50, 0.0); tone[soft] = 0.32; kind[soft] = 0.35
    if 'strata' in r: tone, kind = S.tone, S.kind
    kind = kind * r.get('plum', 1.0)
    # blocks gone from the hard beds' edges, along two old joints: large and few
    u = np.array(r.get('joint', [0.55, 1.95])); b = i // 2; gone = np.zeros(n, np.float32)
    for a in u: s = W[0] * np.cos(a) + W[1] * np.sin(a) + 0.18 * noise(n, 1.6 / cell, 1.0, rng); wd = 2.6; c = np.floor(s / wd + b * 0.37); g = np.abs(np.sin(c * 12.9898 + b * 78.233 + a * 9)) * 43.7 % 1.0; e = np.abs((s / wd + b * 0.37) % 1.0 - 0.5); gone = np.maximum(gone, (g < r.get('gone', 0.16)) * np.clip((0.5 - e) / 0.03, 0, 1))
    g = [np.gradient(nd.gaussian_filter(d, 2), axis=b) for b in range(3)]; up = sum(np.float32(M[2, b] / k) * g[b] for b in range(3)) / -np.sqrt(sum(x * x for x in g) + 1e-9); m = m * (1 - 0.85 * np.clip((np.abs(up) - 0.35) / 0.4, 0, 1)); roof = np.clip((-up - 0.35) / 0.3, 0, 1); del g      # what looks up keeps its height: beds are cut into sides, not into a top, nor into a roof: there one bed's edge runs round in a ring
    d = d + r.get('grow', 0.0) * np.clip((m - 0.2) / 0.3, 0, 1) * ~soft[i]
    bite = m * nd.gaussian_filter(own.astype(np.float32), 0.8) + 0.55 * r.get('deep', 0.35) * nd.gaussian_filter((gone * ~soft[i]).astype(np.float32), 0.9) * (m > 0.2)
    thin = nd.maximum_filter(d[::3, ::3, ::3], max(3, int(0.8 / cell / 3) * 2 + 1)); thin = nd.zoom(thin, [a / b for a, b in zip(n, thin.shape)], order=1); d = d - np.minimum(bite, 0.55 * np.maximum(thin, 0))      # where the rock is thin a bite stays shallow: a lip or a leg is never cut through
    d = even(d, cell) * 0.6 + np.clip(d, -cell, cell) * 0.4; d = nd.gaussian_filter(d, 1.0)      # the beds lie across the grid: sharper than this their edges come out as a saw
    if r.get('flutes', 0) > 0: d = d + r['flutes'] * (noise(n, np.array([0.30, 0.30, 3.0]) / cell, 1.0, rng) - 0.3); i = np.zeros(n, int); f = np.full(n, 0.5, np.float32)      # dripstone has no beds: water ran down it (the piece stands upright)
    rough = cleft = np.zeros(n, np.float32)
    if 'knobs' in r: d, rough, cleft = knobs(d, W, w, E, r['knobs'], cell, rng, roof)
    if r.get('least', 0): a = r['least'] / 2; q = even(even(d, cell) - a, cell) + a; d = np.minimum(d, q + 0.5 * a)      # twigs and flags thinner than this are broken off: a cut through a low crest left some
    if 'floor' in r: d = np.minimum(d, W[2] - r['floor'])
    l, c = nd.label(d > 0); s = np.bincount(l.ravel()) * cell ** 3 < 3.0; s[0] = False; d = np.where(s[l], -cell, d)      # crumbs go; two legs of one rock that only meet under the floor both stay
    return dict(d=np.clip(d, -0.6, 0.6).astype(np.float32) / k, lo=lo, h=h, run=(i + f).astype(np.float32), fresh=np.clip(nd.gaussian_filter(gone * 0.6 * ~soft[i], 1), 0, 1).astype(np.float32), soft=soft, thick=T / k, young=np.zeros(n, np.uint8), owner=np.zeros(n, np.int8), warm=0.5, joints=r.get('joints', 0.4), tone=tone, kind=kind, seam=r.get('seam', 0.5), scale=k, up=M[2, :3] / k, **(dict(foot=(r['foot'] - M[2, 3]) / k) if 'foot' in r else {}), mottle=r.get('mottle', 0.0), form=r.get('form', 0.0), **(dict(eyes=(np.array(r['eyes'], float) - M[:, 3]) @ np.linalg.inv(M[:, :3]).T, sight=r.get('sight', 14) / k) if 'eyes' in r else {}), **(dict(rough=rough, cleft=cleft, grit=r['knobs'].get('grit', 1.0)) if 'knobs' in r else {}))


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(q) for q in ('piece', 'place', 'row', 'record', 'out')]; ap.add_argument('--cell', type=float, default=0.07); a = ap.parse_args(); s = json.load(open(a.place))['stones'][int(a.row)]; o = cut(a.piece, s['at'], json.load(open(a.record)), a.cell); np.savez(a.out, **o); print(a.out, o['d'].shape, 'h %.3f' % o['h'], '%.0f m3' % ((o['d'] > 0).sum() * o['h'] ** 3), len(o['soft']), 'beds')


if __name__ == '__main__': main()
