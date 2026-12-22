"""clay.py (reef rock, 22 Dec 2026): a picture of a grown field straight from the field: sun with shadow, sky with occlusion, sand plane at z -0.06.
Form can be judged in two seconds, before any mesh, map or game. shot() = one view."""
import math
import numpy as np
from numba import njit, prange
import grid as G


@njit(parallel=True, cache=True, fastmath=True)
def render(f, lo, h, eye, fw, rt, up, W, H, tn, sun, D):
    im = np.zeros((H, W, 3), np.float32)
    for y in prange(H):
        for x in range(W):
            u = (2 * (x + .5) / W - 1) * tn * W / H; v = (1 - 2 * (y + .5) / H) * tn
            dx, dy, dz = fw[0] + u * rt[0] + v * up[0], fw[1] + u * rt[1] + v * up[1], fw[2] + u * rt[2] + v * up[2]; l = math.sqrt(dx * dx + dy * dy + dz * dz); dx /= l; dy /= l; dz /= l
            t0 = 0.0; t1 = 60.0
            for a, (o, d) in enumerate(((eye[0], dx), (eye[1], dy), (eye[2], dz))):   # where the ray enters and leaves the field
                b0 = lo[a] + h; b1 = lo[a] + (f.shape[a] - 2) * h; dd = d if abs(d) > 1e-9 else 1e-9; q0 = (b0 - o) / dd; q1 = (b1 - o) / dd
                t0 = max(t0, min(q0, q1)); t1 = min(t1, max(q0, q1))
            hit = False; t = t0; ts = ((-.06 - eye[2]) / dz) if dz < -1e-6 else 1e9; px = py = pz = 0.0
            if t0 < t1:
                for s in range(200):
                    px = (eye[0] + dx * t - lo[0]) / h; py = (eye[1] + dy * t - lo[1]) / h; pz = (eye[2] + dz * t - lo[2]) / h
                    d = -G.at(f, px, py, pz)
                    if d < 0.0015: hit = True; break
                    t += max(d * .8, .002)
                    if t > t1: break
            if hit and t > ts: hit = False
            if hit: nx, ny, nz = G.grad(f, px, py, pz, 1.0); al = .55
            elif ts < 80: t = ts; px = (eye[0] + dx * t - lo[0]) / h; py = (eye[1] + dy * t - lo[1]) / h; pz = (-.06 - lo[2]) / h; nx, ny, nz = 0., 0., 1.; al = .62
            else: im[y, x] = .75; continue
            c = max(nx * sun[0] + ny * sun[1] + nz * sun[2], 0.)
            if c > 0 and G.trace(f, h, px + nx * 1.2, py + ny * 1.2, pz + nz * 1.2, sun[0], sun[1], sun[2], 5., -1e9) < 4.9: c = 0.
            s = 0.; w = 0.
            for q in range(len(D)):
                e = D[q, 0] * nx + D[q, 1] * ny + D[q, 2] * nz
                if e <= 0: continue
                s += e * min(G.trace(f, h, px + nx * 1.2, py + ny * 1.2, pz + nz * 1.2, D[q, 0], D[q, 1], D[q, 2], 1.6, -1e9) / 1.6, 1.); w += e
            a = s / max(w, 1e-6) if w > 0 else 0.; sk = .5 + .5 * nz
            im[y, x, 0] = al * (.95 * c + (.30 * sk + .10) * a); im[y, x, 1] = al * (.92 * c + (.33 * sk + .10) * a); im[y, x, 2] = al * (.86 * c + (.40 * sk + .11) * a)
    return im


def shot(d, lo, h, eye, look, vfov, W=640, H=400, sun=(-.35, .25, .9)):
    from PIL import Image
    eye = np.array(eye, float); fw = np.array(look, float) - eye; fw /= np.linalg.norm(fw); rt = np.cross(fw, [0, 0, 1.]); rt /= np.linalg.norm(rt); up = np.cross(rt, fw)
    s = np.array(sun, float); s /= np.linalg.norm(s)
    im = render(d, np.array(lo, float), h, eye, fw, rt, up, W, H, math.tan(math.radians(vfov / 2)), s, G.dirs(24).astype(np.float64)); return Image.fromarray((np.clip(im, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8))


def ring(npz, out, eye_z=1.4, dist=1.5, n=8, sea=None):
    """A walk round the piece at a swimmer's eye height, and with `sea` again from above the water: one plain side is easily missed, and a face in it is not."""
    from PIL import Image
    r = np.load(npz); d = r['d'].astype(np.float32); h = float(r['h']); lo = np.array(r['lo'], float); s = np.argwhere(d[:, :, int((.2 - lo[2]) / h):].max(2) > 0) * h; cx, cy = lo[:2] + (s.min(0) + s.max(0)) / 2; R = np.ptp(s, axis=0).max() / 2
    rows = [(lo, eye_z)] + ([(lo - [0, 0, sea], 1.6)] if sea else []); o = Image.new('RGB', (480 * (n // 2), 300 * 2 * len(rows)))
    for j, (L, z) in enumerate(rows):
        for i in range(n):
            a = 2 * math.pi * (i + .3) / n; o.paste(shot(d, L, h, (cx + dist * R * math.cos(a), cy + dist * R * math.sin(a), z), (cx, cy, min(.45 * (L[2] + h * d.shape[2]), z + .4)), 40, 480, 300), (480 * (i % (n // 2)), 300 * (2 * j + i // (n // 2))))
    o.save(out, quality=88)


if __name__ == '__main__':   # clay.py <grown.npz> <out.jpg> [height of the sea, m]
    import sys
    ring(sys.argv[1], sys.argv[2], sea=float(sys.argv[3]) if len(sys.argv) > 3 else None)
