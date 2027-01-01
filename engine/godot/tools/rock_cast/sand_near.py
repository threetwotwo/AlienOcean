#!/usr/bin/env python3
"""sand_near.py 0.1.0 (rock cast, 2 Jan 2027): one rock of a finished way changed, so its sand is laid anew, and the sand everywhere else stays as it was approved.
sand_bank.py --keep can only part drifts that do not touch. Where the whole way is one drift (the calm garden's way out) every rock's sand moved by a hand, also at rocks nobody had changed. This takes the new drift inside an oval round the changed rock, the old one outside, and runs one into the other.
usage (in engine/godot): sand_near.py <old drift.glb> <new drift.glb> <out.glb> x y rx ry [--soft 4]      (.sand files beside each; then reseat.py for the stones, only those near the rock move)"""
import argparse, os, sys
import numpy as np
from scipy.interpolate import LinearNDInterpolator
from scipy.ndimage import map_coordinates
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__))]
import sand_bank as B


def share(x, y, a): r = np.hypot((x - a.x) / a.rx, (y - a.y) / a.ry); t = np.clip((1 - r) * min(a.rx, a.ry) / a.soft, 0, 1); return t * t * (3 - 2 * t)      # 1 = the new drift


def lay(a):
    o, n = B.whole(a.old), B.whole(a.new); xy = lambda q: q['POSITION'][:, [0, 2]] * [1, -1]; P = xy(n); w = share(P[:, 0], P[:, 1], a)[:, None]; out = {k: np.array(v) for k, v in n.items()}
    was = LinearNDInterpolator(xy(o), np.c_[o['POSITION'][:, 1], o['NORMAL'], o['COLOR_0'].astype(float), o['TEXCOORD_1']])(P); ok = np.isfinite(was[:, 0]); w = np.where(ok[:, None], w, 1.0); was[~ok] = 0; c = n['COLOR_0'].shape[1]
    mix = lambda k, v: (w * n[k] + (1 - w) * v).astype(n[k].dtype)
    out['POSITION'][:, 1] = mix('POSITION', np.repeat(was[:, :1], 3, 1))[:, 1]; N = mix('NORMAL', was[:, 1:4]); out['NORMAL'] = (N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)).astype(np.float32); out['COLOR_0'] = mix('COLOR_0', was[:, 4:4 + c]); u = mix('TEXCOORD_1', was[:, 4 + c:]); two = np.where(w[:, 0] > .5, n['TEXCOORD_1'][:, 1], was[:, 5 + c]); u[:, 1] = np.where(two > 1.5, 2.0, u[:, 0]); out['TEXCOORD_1'] = u
    B.write_glb(a.out, [{'name': 'sand_bank'} | out]); s = [os.path.splitext(f)[0] + '.sand' for f in (a.old, a.new, a.out)]; b, d = (open(f, 'rb').read() for f in s[:2]); H, G = (np.frombuffer(q, '<f4', 5) for q in (b, d)); R, S = (np.frombuffer(q, '<f2', offset=20).reshape(int(h[4]), int(h[3]), -1).astype(np.float32) for q, h in ((b, H), (d, G)))
    j, i = np.mgrid[:S.shape[0], :S.shape[1]]; x, z = G[0] + i * G[2], G[1] + j * G[2]; q = [(z - H[1]) / H[2], (x - H[0]) / H[2]]; W = share(x, -z, a)[..., None]; old = np.stack([map_coordinates(R[..., k], q, order=1, mode='constant') for k in range(R.shape[2])], -1)
    open(s[2], 'wb').write(d[:20] + (W * S + (1 - W) * old).astype('<f2').tobytes()); m = out['POSITION'][:, 1] - was[:, 0]; print('%d corners, %d stand as before (within 2 cm), the rest moves by %.2f m at most' % (len(P), (np.abs(m[ok]) < .02).sum(), np.abs(m[ok]).max()))


if __name__ == '__main__':
    p = argparse.ArgumentParser(); [p.add_argument(k) for k in ('old', 'new', 'out')]; [p.add_argument(k, type=float) for k in ('x', 'y', 'rx', 'ry')]; p.add_argument('--soft', type=float, default=4.0); lay(p.parse_args())
