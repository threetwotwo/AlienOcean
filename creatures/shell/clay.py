#!/usr/bin/env python3
"""clay.py 0.1.0: a creature of creatures/shell in grey, in seconds, without a game engine: form and outline before colour. usage: clay.py BODY.glb OUT.png [--views side,front,top,q,back,under,face,left] [--w 900]
--over PHOTO --cut x,y,w,h --zoom z --trace ox,oy,px: the outline drawn over the photograph it was measured on (straight side view)"""
import argparse, json, struct
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, maximum_filter
def load(p):
    b = open(p, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]; T = {5126: '<f4', 5125: '<u4', 5123: '<u2'}; K = {'VEC3': 3, 'SCALAR': 1, 'VEC4': 4, 'VEC2': 2}
    def get(i): a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; return np.frombuffer(B, T[a['componentType']], a['count'] * K[a['type']], v['byteOffset']).reshape(a['count'], -1)
    m = j['meshes'][0]['primitives'][0]; u = j['nodes'][0]['extras']['alien_ocean']['unit_m']; g = lambda P: np.stack([-P[:, 2], -P[:, 0], P[:, 1]], -1); L = [(g(get(q['attributes']['POSITION'])) / u, get(q['indices']).reshape(-1, 3).astype(int), g(get(q['attributes']['NORMAL']))) for q in j['meshes'][0]['primitives']]; at = np.cumsum([0] + [len(q[0]) for q in L]); return np.concatenate([q[0] for q in L]), np.concatenate([q[1] + o for q, o in zip(L, at)]), np.concatenate([q[2] for q in L])
VIEW = {'side': (0, 1, .06), 'left': (0, -1, .06), 'front': (1, .12, .15), 'top': (-.02, .0, 1), 'q': (.75, .75, .42), 'back': (-.8, .6, .45), 'under': (.35, .5, -.8), 'face': (.8, .5, .2), 'low': (.75, .65, -.12), 'flat': (0, 1, 0)}
def draw(V, F, N, d, w, h, c, k, ss_=2):
    """c = the point in the middle, k = pixels a unit"""
    w, h, k = w * ss_, h * ss_, k * ss_; d = np.array(d, float); d /= np.linalg.norm(d); r = np.cross([0, 0, 1.], d) if abs(d[2]) < .95 else np.array([0, 1., 0]) * 1.; r = r - d * (r @ d); r /= np.linalg.norm(r); u = np.cross(d, r); X = np.stack([(V - c) @ r * k + w / 2, h / 2 - (V - c) @ u * k, (V - c) @ d], -1)
    a, b, e = X[F[:, 0]], X[F[:, 1]], X[F[:, 2]]; n = np.clip(np.ceil(np.maximum(np.maximum(np.linalg.norm((b - a)[:, :2], axis=1), np.linalg.norm((e - a)[:, :2], axis=1)), np.linalg.norm((e - b)[:, :2], axis=1)) * 1.05).astype(int), 1, 400); Z = np.full(w * h, -1e9); M = np.zeros((w * h, 3)); P, Q, D = [], [], []
    for m in np.unique(n):
        i = np.nonzero(n == m)[0]; s, t = np.meshgrid(np.arange(m + 1), np.arange(m + 1)); o = s + t <= m; s, t = s[o] / m, t[o] / m; wt = np.stack([1 - s - t, s, t], 0)
        for ch in np.array_split(i, max(1, len(i) * len(s) // 4000000)): x = np.einsum('ftc,tp->fpc', X[F[ch]], wt).reshape(-1, 3); nn = np.einsum('ftc,tp->fpc', N[F[ch]], wt).reshape(-1, 3); ij = np.round(x[:, :2]).astype(int); ok = (ij[:, 0] >= 0) & (ij[:, 0] < w) & (ij[:, 1] >= 0) & (ij[:, 1] < h); P.append(ij[ok, 1] * w + ij[ok, 0]); Q.append(x[ok, 2]); D.append(nn[ok].astype('f4'))
    P, Q, D = np.concatenate(P), np.concatenate(Q), np.concatenate(D); o = np.argsort(Q, kind='stable'); Z[P[o]] = Q[o]; M[P[o]] = D[o]; Z, M = Z.reshape(h, w), M.reshape(h, w, 3); on = Z > -1e8; M /= np.linalg.norm(M, axis=-1, keepdims=True) + 1e-9
    sun = np.array([.35, .3, .9]) + d * .5; sun /= np.linalg.norm(sun); sky = .5 + .5 * M[..., 2]; L = .30 + .30 * sky + .62 * np.clip(M @ sun, 0, 1); far = np.where(on, Z, np.nan); f = np.where(on, Z, Z[on].min() if on.any() else 0); occ = sum(np.clip((gaussian_filter(f * on, s) / (gaussian_filter(on * 1., s) + 1e-6) - f) / z, 0, .5) for s, z in ((6, .10), (22, .35))); L = L * (1 - .55 * np.clip(occ, 0, 1)); I = np.where(on, np.clip(L / 1.16, 0, 1) ** .9 * 215, 246)
    I = np.repeat(I[..., None], 3, -1).astype('u1'); s = lambda q: np.asarray(Image.fromarray(q).resize((w // ss_, h // ss_), Image.BOX)); return s(I), s((on * 255).astype('u1'))
if __name__ == '__main__':
    ap = argparse.ArgumentParser(); ap.add_argument('glb'); ap.add_argument('out'); ap.add_argument('--views', default='side,front,top,q,back,under'); ap.add_argument('--w', type=int, default=900); ap.add_argument('--over'); ap.add_argument('--cut'); ap.add_argument('--zoom', type=float, default=1); ap.add_argument('--trace'); ap.add_argument('--from', dest='way', default='side'); ap.add_argument('--at', default='-.45,1.15,5.2', help='x, z of the middle and how many units wide a view is'); a = ap.parse_args(); V, F, N = load(a.glb)
    if a.over:
        x, y, w, h = map(int, a.cut.split(',')); im = Image.open(a.over).convert('RGB').crop((x, y, x + w, y + h)).resize((int(w * a.zoom), int(h * a.zoom)), 1); w, h = im.size; ox, oy, k = map(float, a.trace.split(',')); V = V * [-1, 1, 1] if False else V; fr = a.way == 'front'; c = np.array([0, (w / 2 - ox) / k, (oy - h / 2) / k] if fr else [(ox - w / 2) / k, 0, (oy - h / 2) / k]); I, on = draw(V, F, N, (1, 0, 0) if fr else (0, 1, 0), w, h, c, k)
        I, on = I[:, ::1], on[:, ::1]; ed = (maximum_filter(on, 5) > 127) & (on < 128); P = np.asarray(im).copy(); P[ed] = (0, 255, 255); m = np.asarray(im).astype(float); g = np.where((on > 127)[..., None], I, m * .35 + 160).astype('u1'); Image.fromarray(np.concatenate([P, g], 0)).save(a.out, quality=92); raise SystemExit
    vs = a.views.split(','); h = int(a.w * .72); T = []
    from concurrent.futures import ThreadPoolExecutor
    def one(v): close = v == 'face'; x, z, wide = map(float, a.at.split(',')); c = np.array([.95, .05, 1.65]) if close and wide == 5.2 else np.array([x, .0, z]); return draw(V, F, N, VIEW[v], a.w, h, c, a.w / (1.9 if close and wide == 5.2 else wide))[0]
    with ThreadPoolExecutor(3) as pool: T = list(pool.map(one, vs))
    while len(T) % 2: T.append(np.full_like(T[0], 246))
    Image.fromarray(np.concatenate([np.concatenate(T[i:i + 2], 1) for i in range(0, len(T), 2)], 0)).save(a.out, quality=92)
