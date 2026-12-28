#!/usr/bin/env python3
"""plug_grow.py 0.1.0 (rock cast, 28 Dec 2026): the piece of roof that fell: cut from a roof's own hole, broken in two, lying below it with the bands it had up there.

usage: plug_grow.py <roof field.npz> <place.json> <roof's row> <out.npz> --lie x,y,z (the slab's middle on the ground) [--turn 12] [--tilt 20] [--break x,y,nx,ny in the roof's own metres] [--apart .9] [--gap .12] [--dip .03,.05 --bands 7: as world_bands.py was run]
Writes event_grow.py's format in the place's metres (stone_skin.py paints it).
"""
import argparse, json, os, sys
import numpy as np
from scipy import ndimage as ND
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from event_grow import turn
from room_grow import noise, signed
from world_bands import Strata, wave


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(k) for k in ('roof', 'place', 'row', 'out')]; ap.add_argument('--lie', required=True); [ap.add_argument(k, type=float, default=v) for k, v in (('--turn', 12), ('--tilt', 20), ('--apart', .9), ('--gap', .12), ('--cell', .045))]; ap.add_argument('--break', dest='brk', default='0.9,-0.35,.66,.75'); ap.add_argument('--dip', default='.03,.05'); ap.add_argument('--bands', type=int, default=7); a = ap.parse_args(); num = lambda s: np.array([float(v) for v in s.split(',')])
    z = np.load(a.roof); s = z['d'] > 0; h0 = float(z['h']); lo0 = np.asarray(z['lo'], float); pl = s.any(2); hole = ND.binary_fill_holes(pl) & ~pl; lab, _ = ND.label(hole); c = np.bincount(lab.ravel()); c[0] = 0; H = lab == c.argmax(); ring = ND.binary_dilation(H, iterations=int(1.2 / h0)) & ~H
    fit = lambda v: (lambda i: np.linalg.lstsq(np.c_[i * h0 + lo0[:2], np.ones(len(i))], v[ring], rcond=None)[0])(np.argwhere(ring)); bot, top = fit(s.argmax(2) * h0 + lo0[2]), fit((s.shape[2] - s[:, :, ::-1].argmax(2)) * h0 + lo0[2])
    M = np.array(json.load(open(a.place))['stones'][int(a.row)]['at'], float).reshape(3, 4); rng = np.random.default_rng(3); h = a.cell; ij = np.argwhere(H) * h0 + lo0[:2]; mid = np.r_[ij.mean(0), 0]; mid[2] = (np.r_[mid[:2], 1] @ bot + np.r_[mid[:2], 1] @ top) / 2; R0 = np.r_[np.ptp(ij, 0) / 2 + 0.6, 1.9]; lo = mid - R0; n = np.ceil(2 * R0 / h).astype(int); X, Y, Z = np.meshgrid(*[(lo[k] + h * np.arange(n[k])).astype(np.float32) for k in range(3)], indexing='ij'); shape = X.shape
    big, small = noise(shape, 1.6, h, rng), noise(shape, 0.5, h, rng); plan = ND.map_coordinates(signed(H, h0), [((X - lo0[0]) / h0).ravel(), ((Y - lo0[1]) / h0).ravel()], order=1).reshape(shape)
    W = np.stack([X, Y, Z], -1).reshape(-1, 3) @ M[:, :3].T + M[:, 3]; dip = num(a.dip); S = Strata(-60, 20, a.bands); run = S.run(W[:, 2] + dip[0] * W[:, 0] + dip[1] * W[:, 1] + 0.30 * wave(W, 0.14, 3) + 0.05 * wave(W, 0.8, 4)).reshape(shape); bed = run.astype(int); f = run - bed; st = np.where(S.soft, -0.22, rng.uniform(-0.20, 0.16, len(S.soft))).astype(np.float32)
    d = np.minimum(plan - a.gap + st[bed] - 0.10 * np.abs(2 * f - 1) ** 8 + 0.16 * big + 0.05 * small, np.minimum(Z - (X * bot[0] + Y * bot[1] + bot[2]), (X * top[0] + Y * top[1] + top[2]) - Z) + 0.20 * big + 0.05 * small); q = num(a.brk); cut = (X - q[0]) * q[2] + (Y - q[1]) * q[3] + 0.16 * big + 0.06 * small + 0.10 * rng.uniform(-1, 1, len(S.soft))[bed]
    lie = num(a.lie); G = M[:, :3] / np.linalg.norm(M[:, 0]); n2 = np.ceil(np.array([9.0, 9.0, 5.0]) / h).astype(int); l2 = lie - np.array([4.5, 4.5, 2.6]); out = np.full(n2, -9.0, np.float32); OR, OF = np.zeros(n2, np.float32), np.zeros(n2, np.float32)
    for sg in (-1, 1):
        p = signed(np.minimum(d, sg * cut) > 0, h); p = ND.gaussian_filter(np.maximum(signed(p > 0.13, h) + 0.13, p - 0.09), 0.9); fr = np.clip(1 - np.abs(np.minimum(np.abs(cut), np.abs(plan - a.gap))) / 0.14, 0, 1) * 0.8
        T = turn([a.tilt * (1 if sg < 0 else -0.55), 0, 0]) @ turn([0, 0, a.turn + (0 if sg < 0 else 14)]) @ G; mv = np.array([q[2], q[3], 0]) * (a.apart / 2 * sg); src = mid; dst = lie + T @ mv + np.array([0, 0, -0.10 if sg > 0 else 0])      # the smaller half tips the other way and slid a little
        A = T.T; off = (A @ (l2 - dst) + src - lo) / h; go = lambda v, cv: ND.affine_transform(v.astype(np.float32), A, off, output_shape=tuple(n2), order=1, cval=cv); p2, r2, f2 = go(p, -9.0), go(run, 0), go(fr, 0); t = p2 > out; out = np.where(t, p2, out); OR = np.where(t, r2, OR); OF = np.where(t, f2, OF); print('part', sg, round(float((p > 0).sum() * h ** 3), 1), 'm3')
    np.savez(a.out, d=np.clip(out, -.6, .6), lo=l2, h=h, run=OR, fresh=OF, soft=S.soft, thick=S.thick, tone=S.tone, kind=S.kind, young=np.zeros(n2, np.uint8), owner=np.zeros(n2, np.int8))


if __name__ == '__main__': main()
