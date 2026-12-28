#!/usr/bin/env python3
"""way_grey.py 0.1.0 (rock cast, 28 Dec 2026): the whole way in plain grey as she sees it, both ways, there and back, so that every outline she passes can be judged, not only those of a few chosen views.

Gary, 28 Dec: "big picture wise, how are we doing. silhouttes, function, traversal." Grey takes away colour, coral and light, which excuse a bad shape. The water is the game's (way_clay.WATER): what it hides there is hidden here.
Rocks, fallen stones, the drifted sand, the garden's own stones and the level's walls are drawn; corals are not.
usage: way_grey.py <level folder> <pieces folder> <out folder> [--part way_out.json] [--walls walls.f32 of level_walls.gd] [--step 8] [--ways out,out_high] [--views "name:x,y,z:x,y,z;..."] [--size 640x360] [--new piece=field.npz: that piece from a field not finished yet]
Writes <way>_<go|back>_<metres>.png, sheets of eight, and views.json: what stands in each picture (piece, number in the part's list, share of the picture, metres away).
"""
import argparse, json, os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy import ndimage as ND
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
import yard
from rock_fall import Drifted
from rock_way import Sand, Way
from way_clay import WATER, body, ground, normals
NECK, HOLE = 1.8, (0.35, 2.6)      # m: a neck narrower than this carries a head; a hole of this size is an eye, a mouth, a window
NEAR = 62.0      # m: beyond it the water hides everything
FOV = 104      # degrees across, as wide as her own eye in the game's stills: at 70, as until 28 Dec 2026, a rock stood twice as large in the grey picture as she sees it, and formations were chosen too small
GREY, FLOOR = [0.55] * 3, [0.80] * 3
W = {}


def grown(path):      # a field that is not finished yet: a break can be judged a minute after it was thought of
    from skimage.measure import marching_cubes
    q = np.load(path); d, h = q['d'][::2, ::2, ::2].astype(np.float32) * (float(q['step']) if 'step' in q.files else 1.0), 2 * float(q['h']); P, F = marching_cubes(np.pad(np.clip(d, -h, h), 1, constant_values=-h), 0.0)[:2]; P = (P.astype(float) - 1) * h + q['lo']; c = P[F]; v = np.einsum('ij,ij->', c[:, 0], np.cross(c[:, 1], c[:, 2])); F = F if v > 0 else F[:, ::-1]; return P, normals(P, F), np.ones(len(P)), F


def load(a):
    J = lambda f: json.load(open(os.path.join(a.level, f))); D = J(a.part); g = Sand(a.level); G = [f.split('res://')[-1] for f in D['ground']]; root = os.path.abspath(os.path.join(a.pieces, *['..'] * 4)); sand = Drifted(g, os.path.join(root, os.path.splitext(G[0])[0] + '.sand')); M, I, name = {}, [], []
    new = dict(q.split('=') for q in a.new.split(',') if q)
    rows = [(s['piece'], s['at'], 'rock %d' % i) for i, s in enumerate(D['stones'])] + [(r['piece'], m, 'fall') for r in D['rubble'] for m in r['at']] + [(s['piece'], s['at'], 'garden %d' % i) for i, s in enumerate(J('scene.json')['stones']) if s['at'][3] > -8]
    for p, at, n in rows:
        f = next((q for q in (os.path.join(a.pieces, p + '.glb'),) if os.path.exists(q)), None)
        if f is None: print('not here:', p); continue
        if p not in M: M[p] = len(M), grown(new[p]) if p in new else body(f)
        A = np.array(at, float).reshape(3, 4); I.append((M[p][0], A[:, :3], A[:, 3])); name.append((n, p))
    m = [q[1] for q in sorted(M.values(), key=lambda q: q[0])]
    if a.walls:
        T = np.fromfile(a.walls, '<f4').reshape(-1, 3); P, i = np.unique(np.round(T, 3), axis=0, return_inverse=True); F = i.reshape(-1, 3); P = P.astype(float); I.append((len(m), np.eye(3), np.zeros(3))); name.append(('wall', 'wall')); m.append((P, -normals(P, F), np.ones(len(P)), F[:, ::-1]))
    W.update(m=m, I=I, name=name, sand=sand, size=a.size, reach=[np.linalg.norm(q[0], axis=1).max() for q in m])


def faults(on, Z, ids, f, who):
    """What reads wrong in one rock's outline, by the size it has there: a KNOB hangs on a neck (a ball of NECK metres cannot reach it from the body, and it stands out farther than its neck is wide): heads, thumbs, trunks;
    a HOLE small enough for an eye or a mouth with water or sand behind it; a WORM = a patch of its own that is long, low and thin: rock that only just comes through the sand. -> [kind, who, x, y in the picture, metres long, metres away]"""
    out = []; near = Z < 42; on = on & near      # (beyond that the water takes it)
    lab, m = ND.label(on, np.ones((3, 3)))
    for k, w in enumerate(ND.find_objects(lab), 1):
        w = tuple(slice(max(a.start - 1, 0), a.stop + 1) for a in w); q = lab[w] == k
        if q.sum() < 60: continue
        z = float(np.median(Z[w][q])); px = f / z; o = (w[0].start, w[1].start); H, W_ = q.shape; cut = lambda a: a[0].start + o[0] < 2 or a[1].start + o[1] < 2 or a[0].stop + o[0] > ids.shape[0] - 2 or a[1].stop + o[1] > ids.shape[1] - 2
        say = lambda kind, a, size: out.append([kind, who, int(o[1] + (a[1].start + a[1].stop) / 2), int(o[0] + (a[0].start + a[0].stop) / 2), round(size, 1), round(z, 1)])
        full = ND.binary_fill_holes(q); Zw = Z[w]; front = (ids[w] >= 0) & ~q & (Zw < ND.maximum_filter(np.where(q, Zw, 0), 5) - 0.3)      # what stands before it: a piece cut off by that is no knob
        hl, _ = ND.label(full & ~q)
        for j, a in enumerate(ND.find_objects(hl), 1):
            if np.median(Zw[a][hl[a] == j]) < z: continue      # a stone that lies before it
            s = np.hypot(a[0].stop - a[0].start, a[1].stop - a[1].start) / px
            if HOLE[0] < s < HOLE[1]: say('hole', a, s)
        deep = ND.distance_transform_edt(np.pad(full, 1))[1:-1, 1:-1] / px; thick, long_ = 2 * ND.distance_transform_edt(np.pad(q, 1)).max() / px, np.hypot(H, W_) / px
        if thick < 2.2 and long_ > 2.5 * thick and long_ > 2 and not cut(w): say('worm', (slice(0, H), slice(0, W_)), long_); continue
        core, c = ND.label(deep > NECK / 2)
        if not c: continue
        n = np.bincount(core.ravel()); n[0] = 0; body = core == n.argmax(); back = ND.distance_transform_edt(~body) / px <= NECK / 2 + 1.5 / px; rest, _ = ND.label(full & ~back)
        for j, a in enumerate(ND.find_objects(rest), 1):
            p = rest[a] == j; a2 = tuple(slice(max(t.start - 2, 0), t.stop + 2) for t in a); neck = (ND.binary_dilation(rest[a2] == j, iterations=2) & back[a2] & full[a2]).sum() / 2 / px; far = np.hypot(*p.shape) / px
            if p.sum() / px ** 2 > 0.5 and neck > 0 and far > 1.2 * neck and not cut(a) and not (ND.binary_dilation(rest[a2] == j, iterations=2) & front[a2]).any(): say('knob', a, far)
    return out


def one(v):
    n, e, to = v; e, to = np.array(e, float), np.array(to, float); w, h = W['size']; f = (to - e) / np.linalg.norm(to - e); m, I, name = [], [], []; low = 99.0
    for (k, A, p), q in zip(W['I'], W['name']):
        P, N, O, F = W['m'][k]; s = np.linalg.norm(A[:, 0])
        if q[0] != 'wall' and (np.linalg.norm(p - e) - W['reach'][k] * s > NEAR or (p - e) @ f < -W['reach'][k] * s): continue
        if q[0] == 'wall': c = P[F[:, 0]] - e; F = F[(np.linalg.norm(c, axis=1) < NEAR) & (c @ f > -1)]
        if len(F): m.append((P, N, O, F)); I.append((len(m) - 1, A, p)); name.append(q)
    c = e + 0.45 * NEAR * f; g = ground(W['sand'], c, NEAR, 0.35); up = np.array([c[0], c[1], g[0][:, 2].min() - 0.5]); g[0][:, 2] -= up[2]; o = [(k, A, p - up) for k, A, p in I]
    im, ids, Z = yard.draw(m + [g], o + [(len(m), np.eye(3), np.zeros(3))], e - up, to - up, FOV, w, h, cols=[GREY] * len(o) + [FLOOR], haze=WATER, sky=(0.42,) * 3, ids='depth')
    im = np.repeat(im.mean(2, keepdims=True).astype(np.uint8), 3, 2); seen = {}
    for i in np.unique(ids[ids >= 0]):
        if i < len(name) and (ids == i).mean() > 0.002: q = seen.setdefault(' '.join(name[i]), [0, 999]); q[0] = round(q[0] + float((ids == i).mean()), 4); q[1] = round(min(q[1], float(np.linalg.norm(I[i][2] - e))), 1)
    bad = [q for i in np.unique(ids[ids >= 0]) if i < len(name) and name[i][0].startswith('rock') for q in faults(ids == i, Z, ids, 0.5 * w / np.tan(np.radians(35)), name[i][0])]
    return n, im, seen, bad


def ahead(p, q): d = q - p; r = np.linalg.norm(d[:2]); d[2] = np.clip(d[2], -0.36 * r, 0.27 * r); return p + d + [0, 0, .6]      # her camera never tips as steeply as the high way climbs


def views(D, names, step):
    out = []
    for n in names:
        w = Way(D['ways'][n])
        for m in np.arange(0, w.len - 3, step): p, q = w.at(m)[:3], w.at(min(m + 12, w.len))[:3]; out.append(('%s_go_%03d' % (n, m), p + [0, 0, .5], ahead(p, q)))
        for m in np.arange(w.len, 3, -step): p, q = w.at(m)[:3], w.at(max(m - 12, 0))[:3]; out.append(('%s_back_%03d' % (n, m), p + [0, 0, .5], ahead(p, q)))
    return out


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('level', 'pieces', 'out')]; ap.add_argument('--part', default='way_out.json'); ap.add_argument('--walls'); ap.add_argument('--mark', action='store_true', help='ring what faults() finds'); ap.add_argument('--new', default='', help='piece=field.npz,...: draw this piece from an unfinished field'); ap.add_argument('--step', type=float, default=8); ap.add_argument('--ways', default='out,out_high'); ap.add_argument('--views'); ap.add_argument('--size', default='640x360'); a = ap.parse_args(); a.size = tuple(map(int, a.size.split('x'))); os.makedirs(a.out, exist_ok=True)
    load(a); V = [(q.split(':')[0], *(tuple(map(float, k.split(','))) for k in q.split(':')[1:])) for q in a.views.split(';')] if a.views else views(json.load(open(os.path.join(a.level, a.part))), a.ways.split(','), a.step); font = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 20)
    with ProcessPoolExecutor(3) as ex: R = list(ex.map(one, V))      # (forked: the meshes are shared)
    for n, im, *_ in R: Image.fromarray(im).save(os.path.join(a.out, n + '.png'))
    json.dump({n: dict(eye=np.round(v[1], 2).tolist(), to=np.round(v[2], 2).tolist(), seen=s, bad=b) for (n, _, s, b), v in zip(R, V)}, open(os.path.join(a.out, 'views.json'), 'w'), indent=1)
    C = {}; [C.setdefault((b[1], b[0]), []).append(n) for n, _, _, bad in R for b in bad]; print('views with a fault: %d of %d' % (sum(bool(r[3]) for r in R), len(R))); [print('  %s %s: %d in %d views' % (*k, len(q), len(set(q)))) for k, q in sorted(C.items())]
    for k in range(0, len(R), 8):
        P = []
        for n, im, _, bad in R[k:k + 8]: q = Image.fromarray(im); [ImageDraw.Draw(q).ellipse([b[2] - 14, b[3] - 14, b[2] + 14, b[3] + 14], outline=dict(knob=(230, 40, 40), hole=(40, 90, 240), worm=(240, 150, 0))[b[0]], width=2) for b in bad if a.mark]; ImageDraw.Draw(q).text((8, 6), n, fill=(255, 255, 0), font=font, stroke_width=2, stroke_fill=(0, 0, 0)); P.append(np.pad(np.asarray(q), ((0, 6), (0, 6), (0, 0)), constant_values=255))
        P += [np.full_like(P[0], 255)] * (len(P) % 2); Image.fromarray(np.vstack([np.hstack(P[i:i + 2]) for i in range(0, len(P), 2)])).save(os.path.join(a.out, 'sheet_%02d.jpg' % (k // 8)), quality=88)


if __name__ == '__main__': main()
