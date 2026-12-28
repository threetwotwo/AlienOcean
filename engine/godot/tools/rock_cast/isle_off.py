#!/usr/bin/env python3
"""isle_off.py 0.3.0 (rock cast, 28 Dec 2026): named parts of a grown island rock break off along the rock's own joints; --necks finds those that hang on a thin neck. Everything else stays to the millimetre.

For a rock that is right but for one part that sticks out. The cliff on the way out of the calm garden wore a cap over a dark seam: from the front a brow, from the side an animal's head. Laid sixteen other ways the cap stayed on top.
Growing it anew with another record moves everything (and near thin parts even the cell size makes another rock), so the break is made in the field it was finished from, and only the ground round the break is worn again.
  WHY --necks: a knob on a neck is what turned rocks into heads, seals, snakes, fingers and floating stones (Gary, 28 Dec, on the canyon wall: "are these floating rocks?": they hung on necks hidden in the haze). Real rock breaks there first.
usage: isle_off.py <cast.json's piece: its "from" (the field) and "off"> <fields folder> <out.npz>       then ../reef_rock/finish_head.py and rock_field.py, as cast.py does (cast.py calls this by itself)
  "off": [[0 joint | 1 joint | 2 bed, side, where, middle, middle, half, half, tilt, tilt, depth], ...] as isle_grow.split() reads them, along the three directions the rock splits in, in metres from its middle
  "mend": [[x, y, z, r], ...] closes a small hole through a thin part before anything breaks (0.3.0). Only where the picture asks for it: a break had left the arch's leg with a hole right at its foot, and it seemed to stand on two threads.
isle_off.py --necks <piece.sdf> [1.8]: lists every part that hangs on a neck narrower than 1.8 m, with the row for "off" that breaks it there. Look at the rock before and after: a thin fin can be the best of it.
"""
import json, math, os, sys
import numpy as np
from scipy import ndimage
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
import isle_grow as I
G, unit = I.G, I.unit
ROOM, EDGE = 2.0, 0.6      # m round the break that are worked on; so wide the new skin goes over into the old one


def ways(r): t = math.radians(r.get('turn', 12)); q = t + math.radians(r.get('between', 76)); ln = r.get('lean', 0.22); return np.array([unit([math.cos(t), math.sin(t), ln]), unit([math.cos(q), math.sin(q), -0.7 * ln]), unit([0.05, -0.04, 1])])


def mend(d, lo, h, balls):
    """Closes a hole that goes right through where the rock is thin ("mend": [[x, y, z, r], ...], the rock's own frame): rock flows in from the rim, so no plug shows."""
    d = d.copy()
    for x, y, z, r in balls:
        a = np.maximum(((np.array([x, y, z]) - 4 * r - lo) / h).astype(int), 0); b = np.minimum(((np.array([x, y, z]) + 4 * r - lo) / h).astype(int) + 1, d.shape); w = tuple(slice(i, j) for i, j in zip(a, b)); S = np.pad(d[w] > 0, 1); k = r / h; full = ndimage.distance_transform_edt(ndimage.distance_transform_edt(~S) <= k) > k      # closed by a ball of that size: what the ball cannot leave is filled
        q = [np.arange(i, j) * h + l for i, j, l in zip(a, b, lo)]; far = np.sqrt((q[0][:, None, None] - x) ** 2 + (q[1][None, :, None] - y) ** 2 + (q[2][None, None, :] - z) ** 2); e = G.redistance(np.where(full, 1.0, -1.0)[1:-1, 1:-1, 1:-1].astype(np.float32) * h, h, 0.8); e = G.blur(e, max(1, round(0.12 / h))); in_ = np.clip((3.2 * r - far) / (0.6 * r), 0, 1).astype(np.float32); d[w] = np.maximum(d[w], e * in_ - (1 - in_) * 9)
    return d.astype(np.float32)


def off(d, lo, h, r, rows, log=print):
    M = ways(r); Q = np.array(rows, float); P = []
    for q in Q:
        a = int(q[0]); b1, b2 = (a + 1) % 3, (a + 2) % 3
        for s in (0, 1):
            for i in (-1, 1):
                for j in (-1, 1): c = np.zeros(3); c[a] = q[2] + q[1] * s * q[9]; c[b1] = q[3] + i * q[5]; c[b2] = q[4] + j * q[6]; P.append(np.linalg.solve(M, c))
    P = np.array(P); a = np.maximum(np.floor((P.min(0) - ROOM - lo) / h).astype(int), 0); b = np.minimum(np.ceil((P.max(0) + ROOM - lo) / h).astype(int), d.shape); w = tuple(slice(i, j) for i, j in zip(a, b)); old = d[w].astype(np.float32); l = lo + a * h
    e = G.redistance(I.split(old, l, h, M, Q, 0.5, r['seed'] + 500), h, 1.2); gone = (old > 0) & (e < 0); near = np.clip(1.5 - ndimage.distance_transform_edt(~ndimage.binary_dilation(gone, iterations=2)) * h / EDGE, 0, 1).astype(np.float32)
    if r.get('frail'): e = G.redistance(I.stout(e, h, 0.5 * r['frail']), h, 1.2)
    for k, wear, bed, pit, swell, s in ((r.get('coarse', 4.0), r.get('wear', 0.26), r.get('bed', 0.42), r.get('pit', 0.5), r.get('swell', 0.022), 200), (r.get('fine', 1.7), 0.12, 0.36, 0.45, 0.016, 300)):      # the same wear the whole rock had, wide and then a hand wide
        b1, b2 = G.blur(e, max(1, round(0.08 / h))), G.blur(e, max(2, round(wear / h))); e = G.redistance(k * I.late(e / k, b1 / k, b2 / k, l / k, h / k, r['seed'] + s, bed, M[2], 0.03, pit, swell), h, 0.6)
    e = 0.7 * e + 0.3 * G.blur(e, 1); d = d.copy(); d[w] = np.where(near > 0, np.minimum(old, 9) * (1 - near) + e * near, old); d[w] = np.where(near > 0, np.minimum(d[w], np.where(old < 0, old, 9)), d[w])      # nothing grows
    lab, m = ndimage.label(d > 0); n = np.bincount(lab.ravel()); n[0] = 0
    if m > 1: d = np.where((lab > 0) & (lab != n.argmax()), -h, d)
    log('broken off: %.1f m3, and %.1f m3 that only it held; %d cells of %d touched' % (gone.sum() * h ** 3, (n.sum() - n.max()) * h ** 3, (near > 0).sum(), d.size)); return d.astype(np.float32)


def necks(d, lo, h, neck=1.8, most=40.0, least=0.4, out_=1.2):
    """What hangs on a neck narrower than this: the part a ball that wide cannot reach from the rock's body. -> its size (m3), its places, those of its neck, largest first. A thin edge of a bed is as narrow, but it holds along its whole foot: only what stands out farther than 1.2 times the width of its neck hangs."""
    S = np.pad(d > 0, 2); core, m = ndimage.label(ndimage.distance_transform_edt(S) * h > neck / 2); n = np.bincount(core.ravel()); n[0] = 0; body = np.isin(core, np.where(n * h ** 3 > most / 4)[0]); reach = ndimage.distance_transform_edt(~body) * h <= neck / 2 + 1.5 * h; lab, _ = ndimage.label(S & ~reach, np.ones((3, 3, 3))); out = []
    for i, w in enumerate(ndimage.find_objects(lab), 1):
        v = np.count_nonzero(lab[w] == i) * h ** 3
        if v < least or v > most: continue
        w = tuple(slice(max(a.start - 2, 0), a.stop + 2) for a in w); q = lab[w] == i; t = ndimage.binary_dilation(q, iterations=2) & reach[w] & S[w]; o = np.array([a.start - 2 for a in w])
        if not t.any(): continue
        P, N = (np.argwhere(q) + o) * h + lo, (np.argwhere(t) + o) * h + lo; far = float(np.linalg.norm(P - N.mean(0), axis=1).max() / math.sqrt(len(N) * h * h / 2))
        if far > out_: out.append((v, P, N))
    return sorted(out, key=lambda q: -q[0])


def rows(parts, M):
    """A break for each: across its neck, along the one of the rock's three directions it sticks out in."""
    out = []
    for v, P, N in parts:
        D = M @ (P.mean(0) - N.mean(0)); a = int(np.abs(D).argmax()); q, n = P @ M.T, N @ M.T; s = float(np.sign(D[a])); b = [(a + 1) % 3, (a + 2) % 3]; at = float(np.median(n[:, a])); lo, hi = q[:, b].min(0), q[:, b].max(0)
        out.append([a, s, round(at, 2), *np.round((lo + hi) / 2, 2).tolist(), *np.round((hi - lo) / 2 + 0.4, 2).tolist(), 0.05, -0.05, round(float((s * (q[:, a] - at)).max()) + 0.6, 2)])
    return out


def broken(w, fields):
    g = np.load(os.path.join(fields, w['from'])); lo, h = np.array(g['lo'], float), float(g['h']); d = g['d'].astype(np.float32) * (float(g['step']) if 'step' in g.files else 1.0); d = off(mend(d, lo, h, w['mend']) if w.get('mend') else d, lo, h, w['grow'], w['off']); return dict(d=d, lo=lo, h=h)


if __name__ == '__main__' and sys.argv[1] == '--necks':
    b = open(sys.argv[2], 'rb').read(); q = np.frombuffer(b, '<f4', 8); n = q[4:7].astype(int); d = -(np.frombuffer(b, np.uint8, offset=32).reshape(n[2], n[1], n[0]).transpose(2, 0, 1)[:, ::-1].astype(np.float32) / 127.5 - 1); lo = np.array([q[0], -(q[2] + (n[2] - 1) * q[3]), q[1]])      # (the file speaks the game's axes)
    k = {w['piece']: w for w in json.load(open(os.path.join(HERE, 'cast.json')))}.get(os.path.basename(sys.argv[2])[:-4]); L = necks(d, lo, float(q[3]), *map(float, sys.argv[3:4]))
    for (v, P, N), row in zip(L, rows(L, ways(k['grow'])) if k else [''] * len(L)): print('%.1f m3 at %s, stands out %.1f m, neck %.1f m2: %s' % (v, np.round(P.mean(0), 1).tolist(), np.linalg.norm(P - N.mean(0), axis=1).max(), len(N) * float(q[3]) ** 2 / 2, row))
elif __name__ == '__main__': w = {q['piece']: q for q in json.load(open(os.path.join(HERE, 'cast.json')))}[sys.argv[1]]; np.savez(sys.argv[3], **broken(w, sys.argv[2]))
