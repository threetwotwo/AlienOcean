"""The living fish's shape, read off photos of living adults by the machine: what living/<species>.json holds, without hand-marked points.

  python -m species_tracer.read_living gather "Zebrasoma flavescens" DIR [--n 60]     # photos with an open licence, best voted first (iNaturalist; measured only, never shipped)
  python -m species_tracer.read_living segment DIR [--record RECORD.json --enough 14]  # the fish cut out of each (BiRefNet, some 10 s and 7 GB a photo); stops when enough side views are found
  python -m species_tracer.read_living read RECORD.json DIR OUT.json [--sheet SHEET.jpg]
  python -m species_tracer.read_living score RECORD.json DIR LIVING.json               # how far from a shape read by hand, beside the record's own

How: the record's own outline (off one museum fish) is laid on every cut-out by place, size, turn and side. A cut-out it does not cover well is another fish, a school, or no side view, and is
left out (COST_MAX). Each one left is measured in the frame of living.py (mouth's front 0, tail's root 1). Fish turned toward the camera stand out of the bunch and are dropped (consensus);
the middle of the rest is the shape. Where a fin hides the body's edge the photos see the fin: there the edge runs between the low end of the bunch and the record's own edge, shifted to meet
the free edge on both sides (under_fins). The eye is only proposed: it is seen on the sheet, and `eye` goes into the file when most photos agree on its place.
"""
import json, os, sys, time, urllib.parse, urllib.request
import numpy as np
from PIL import Image, ImageDraw, ImageOps
from scipy import ndimage as ND
from .living import body

VERSION = '0.2.0'
OPEN = ('cc0', 'cc-by', 'cc-by-sa', 'cc-by-nc', 'cc-by-nc-sa')
UA = {'User-Agent': 'Mozilla/5.0 (compatible; photo-measure/0.1)'}
MODEL = 'https://github.com/danielgatis/rembg/releases/download/v0.0.0/BiRefNet-general-bb_swin_v1_tiny-epoch_232.onnx'      # the shared tracer's (plans/text_species/tools/silhouette.py)
GRID = 160                 # samples a body length while laying the outline on
COST_MAX = 0.20            # a cut-out more than this share of a body off the laid outline is no side view of this fish
SMALL = 180                # pixels: a smaller fish is not measured
ROUND = 4.0                # the cut-out's long spread against its short one, squared: under this the fit looks all the way round
FIN_OPEN = 0.2             # a fin the photo has folded counts this much against the fit
STRAY, STRAY_MIN = 2.0, 0.008      # a photo this many times farther from the middle than most, and at least so far (shares of the length), is dropped
LOW = 0.15                 # under a fin: this far up the bunch lies the edge (the folded fins)
BIG = 1500                 # px on its long side: a photo large enough to read a face from
LEAST = 5                  # fewer photos than this give no shape
TAUT, OUT = 1000.0, 0.2       # how stiff a body's edge is past the head, and how little counts what stands out beyond it
SNOUT, STALK = (0.015, 0.055), (0.895, 0.975)          # where a photo is held to the frame
X = np.linspace(0.02, 0.98, 97)


# ---------------------------------------------------------------- photos
def _get(u):
    for i in range(4):
        try: return urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=40).read()
        except OSError:
            if i == 3: raise
            time.sleep(1.5 * (i + 1))


def gather(latin, d, n=60):
    """the best open photos of a species: the originals (up to 2048 px; until 25 Dec the site's 1024 px copies: a fish 300 px long, whose face no one can read), the large ones first, the most liked of each kind ahead"""
    from concurrent.futures import ThreadPoolExecutor
    os.makedirs(d, exist_ok=True); rows = []
    is_ = lambda o, a, bad: any(q.get('controlled_attribute_id') == a and bad(q.get('controlled_value_id')) for q in o.get('annotations') or [])
    for page in range(1, 6):
        q = dict(taxon_name=latin, quality_grade='research', photos='true', photo_license=','.join(OPEN), per_page=100, page=page, order_by='votes')
        got = json.loads(_get('https://api.inaturalist.org/v1/observations?' + urllib.parse.urlencode(q)))['results']
        for o in got:
            if is_(o, 1, lambda v: v != 2) or is_(o, 17, lambda v: v == 19): continue          # young, dead
            rows += [dict(id=o['id'], photo=p['id'], license=p['license_code'], by=(o.get('user') or {}).get('login'), px=max((p.get('original_dimensions') or {}).get(k) or 0 for k in ('width', 'height')), url=p['url'].replace('square', 'original')) for p in o['photos'][:3] if p.get('license_code') in OPEN]
        if sum(r['px'] >= BIG for r in rows) >= 2 * n or len(got) < 100: break
        time.sleep(1)
    rows.sort(key=lambda r: r['px'] < BIG)          # (stable: the most liked stay ahead)

    def one(r):
        f = f"{d}/{r['photo']}.jpg"
        try:
            if not os.path.exists(f): data = _get(r['url']); open(f, 'wb').write(data)
            return r
        except OSError: return None
    with ThreadPoolExecutor(4) as ex: rows = [r for r in ex.map(one, rows[:n]) if r]
    json.dump(rows, open(d + '/rows.json', 'w'), indent=1); return rows


def segment(d, tpl=None, enough=14, threads=4):
    import onnxruntime as ort
    m = os.path.join(os.environ.get('U2NET_HOME', os.path.expanduser('~/.u2net')), 'birefnet-general-lite.onnx')
    if not os.path.exists(m): os.makedirs(os.path.dirname(m), exist_ok=True); urllib.request.urlretrieve(MODEL, m)
    so = ort.SessionOptions(); so.intra_op_num_threads = threads; so.enable_cpu_mem_arena = so.enable_mem_pattern = False; s = None; good = 0
    for r in json.load(open(d + '/rows.json')):
        f = f"{d}/{r['photo']}"
        if not os.path.exists(f + '.mask.png'):
            s = s or ort.InferenceSession(m, so, providers=['CPUExecutionProvider']); im = photo(d, r); a = np.asarray(im.resize((1024, 1024), Image.LANCZOS), np.float32) / 255
            a = ((a - [0.485, 0.456, 0.406]) / [0.229, 0.224, 0.225]).transpose(2, 0, 1)[None].astype(np.float32); y = s.run(None, {s.get_inputs()[0].name: a})[0][0, 0]
            Image.fromarray((255 / (1 + np.exp(-y.astype(np.float32)))).astype(np.uint8)).resize(im.size, Image.BILINEAR).save(f + '.mask.png')
        if tpl is not None:
            good += sum(q['cost'] < COST_MAX and q['L'] > SMALL for q in lay(tpl, d, r)); print(r['photo'], good, flush=True)
            if good >= enough: break


def photo(d, r): return ImageOps.exif_transpose(Image.open(f"{d}/{r['photo']}.jpg")).convert('RGB')


# ---------------------------------------------------------------- laying the record's outline on a cut-out
class Outline:
    """the record's own side view in living.py's frame, shares of the length"""
    def __init__(self, D):
        from creature_maker.shape import axis, edge_of
        from skimage.draw import polygon
        R = D['record']; O = R['outline']; SL = float(O['end']); ax = axis(R); u = np.linspace(0, 1, 201); mid = np.array([float(ax(x * SL)) for x in u]); sk = R['skeleton']
        self.x, self.top, self.bot = (u, *((np.array([float(edge_of(O[k])(x * SL)) for x in u]) - mid) / SL for k in ('top', 'bot')))
        at = lambda P: np.array([[p[0] / SL, (p[1] - float(ax(p[0]))) / SL] for p in P]); E = sk['eye']; self.eye = (*at([[E['u'], E['y']]])[0], E['R'] / SL)
        self.fins = {k: at(v['edge']) for k, v in {**{k: v for k, v in sk['median'].items() if isinstance(v, dict)}, 'pelvic': sk.get('pelvic') or {}}.items() if v.get('edge')}
        h = max(self.top.max(), -self.bot.min()) + 0.35; self.h = h; nx, ny = int(1.54 * GRID), int(2 * h * GRID); x0 = -0.12

        def fill(P): m = np.zeros((ny, nx), bool); m[polygon((h - P[:, 1]) * GRID, (P[:, 0] - x0) * GRID, m.shape)] = True; return m
        B = fill(np.r_[np.c_[u, self.top], np.c_[u, self.bot][::-1]]); F = np.any([fill(e) for e in self.fins.values()] or [np.zeros_like(B)], 0) & ~B; out = ~ND.binary_dilation(B | F, iterations=2)
        gx, gy = np.meshgrid(np.arange(nx), np.arange(ny)); self.P = np.stack([x0 + (gx + 0.5) / GRID, h - (gy + 0.5) / GRID], -1).reshape(-1, 2); self.b, self.f, self.o = (m.ravel().astype(np.float32) for m in (B, F, out))
        self.mid = self.P[(self.b + self.f) > 0].mean(0); self.area = (self.b.sum() + 0.7 * self.f.sum()) / GRID ** 2

    def edge(self, side): return np.interp(X, self.x, self.top if side == 'top' else self.bot)

    def under(self, side):
        """where a fin stands on this edge"""
        z = np.zeros(len(X), bool)
        for k, e in self.fins.items():
            if k != 'caudal' and (k[0] == 'd') == (side == 'top'): z |= (X >= e[:, 0].min() - 0.01) & (X <= e[:, 0].max() + 0.01)
        return z


def to_px(p, P, flip):
    """the outline's frame -> the photo's pixels: p = the snout's place, the log of the length, the turn"""
    L, c, s = np.exp(p[2]), np.cos(p[3]), np.sin(p[3]); x, y = P[:, 0] * flip, -P[:, 1]; return np.stack([p[0] + L * (c * x - s * y), p[1] + L * (s * x + c * y)], -1)


def fit(T, M):
    """the outline on one cut-out M (0 .. 1, small): (cost, p, flip); cost = bare body and fish past the outline, shares of the body"""
    from scipy.optimize import minimize
    core = M > 0.5; n0 = core.sum(); r = max(int(0.06 * np.sqrt(n0)), 1); o = ND.binary_opening(core, ND.iterate_structure(ND.generate_binary_structure(2, 1), r)); core = o if o.sum() > 0.5 * n0 else core          # (a trailing thread of a fin says nothing of where the body lies)
    ys, xs = np.nonzero(core); w, v = np.linalg.eigh(np.cov(xs, ys)); a = (np.arctan2(v[1, 1], v[0, 1]) + np.pi / 2) % np.pi - np.pi / 2; L0 = np.sqrt(len(xs) / T.area); c = np.array([xs.mean(), ys.mean()])

    def cost(p, fl, k=1):
        q = to_px(p, T.P[::k], fl); m = ND.map_coordinates(M, [q[:, 1], q[:, 0]], order=1, cval=0); b = T.b[::k]; return float((b * (1 - m)).sum() + (T.o[::k] * m).sum() + FIN_OPEN * (T.f[::k] * (1 - m)).sum()) / b.sum()
    best = (9.0, None, 1); go = lambda p, args, step, n: minimize(cost, p, args=args, method='Nelder-Mead', options=dict(maxfev=n, initial_simplex=p + np.r_[np.zeros((1, 4)), np.diag(step)]))
    def start(fl, da, dl): p = np.r_[0, 0, np.log(L0) + dl, a + da]; p[:2] = c - to_px(p, T.mid[None], fl)[0]; return p
    S = [(fl, da, 0.0) for fl in (1, -1) for da in (-0.12, 0.12)]
    if w[1] < ROUND * w[0]: S += sorted(((fl, da, dl) for fl in (1, -1) for da in np.arange(-1.5, 1.6, 0.25) for dl in (-0.12, 0.08)), key=lambda q: cost(start(*q), q[0], 9))[:5]          # a round body, or one with tall fins, points nowhere by itself: look all the way round
    for fl, da, dl in S:
        r = go(start(fl, da, dl), (fl, 3), [0.06 * L0, 0.06 * L0, 0.1, 0.1], 140)
        if r.fun < best[0]: best = (r.fun, r.x, fl)
    L = np.exp(best[1][2]); r = go(best[1], (best[2],), [0.02 * L, 0.02 * L, 0.03, 0.03], 200); return float(r.fun), r.x, best[2]


def _pieces(d, r): m = np.asarray(Image.open(f"{d}/{r['photo']}.mask.png"), np.float32) / 255; return m, *ND.label(m > 0.5)


def lay(T, d, r, side=320, most=6):
    """every fish of a photo with the outline laid on it"""
    im = Image.open(f"{d}/{r['photo']}.mask.png"); k = min(side / max(im.size), 1); M = np.asarray(im.resize((max(int(im.width * k), 1), max(int(im.height * k), 1)), Image.BOX), np.float32) / 255
    lab, n = ND.label(M > 0.5); out = []; size = ND.sum(M > 0.5, lab, range(1, n + 1)) if n else np.zeros(0)
    for i in np.argsort(-size)[:most]:
        Q = np.where(ND.binary_dilation(lab == i + 1), M, 0)
        if size[i] < 250 or (np.r_[Q[0], Q[-1], Q[:, 0], Q[:, -1]] > 0.5).sum() > side // 50: continue          # a speck, or cut by the photo's edge
        c, p, fl = fit(T, Q); p = np.r_[p[:2] / k, p[2] - np.log(k), p[3]]; ys, xs = np.nonzero(lab == i + 1); j = len(xs) // 2
        out.append(dict(r, cost=round(c, 3), p=p.tolist(), flip=fl, L=float(np.exp(p[2])), at=[float(xs[j] / k), float(ys[j] / k)]))
    return out


# ---------------------------------------------------------------- measuring
class View:
    """one fish: its two edges in living.py's frame, and the way from that frame to its photo"""
    def __init__(self, T, d, q):
        self.q = q; self.d = d; m, lab, _ = _pieces(d, q); x, y = (int(v) for v in q['at']); near = lab[max(y - 4, 0):y + 5, max(x - 4, 0):x + 5]; near = near[near > 0]; self.ok = False
        if not len(near): return
        m = np.where(ND.binary_dilation(lab == np.bincount(near).argmax(), iterations=2), m, 0); xs = np.linspace(-0.06, 1.1, 581); ys = np.linspace(-T.h, T.h, int(2 * T.h * 700))
        P = np.stack(np.meshgrid(xs, ys, indexing='ij'), -1).reshape(-1, 2); w = to_px(q['p'], P, q['flip']); v = ND.map_coordinates(m, [w[:, 1], w[:, 0]], order=1, cval=0).reshape(len(xs), -1) > 0.5
        mid = np.searchsorted(ys, np.interp(xs, T.x, (T.top + T.bot) / 2)); t, b = np.full((2, len(xs)), np.nan)
        for i, j in enumerate(mid):        # the run of fish that holds the body's middle there
            on = np.nonzero(v[i])[0]
            if not len(on): continue
            j = on[np.abs(on - j).argmin()] if not v[i, j] else j
            if abs(j - mid[i]) > 42: continue
            u, l = np.nonzero(~v[i, j:])[0], np.nonzero(~v[i, j::-1])[0]
            if len(u) and len(l): t[i], b[i] = ys[j + u[0] - 1], ys[j - l[0] + 1]
        ok = np.isfinite(t)
        if ok.mean() < 0.8: return
        i = np.nonzero(ok)[0][0]; self.o = np.array([xs[i], (t[i] + b[i]) / 2])          # the mouth's front, and the tail's root where the stalk's height runs as the outline's does
        h = np.where(ok, t - b, 0); g = np.linspace(0.8, 1, 41); H = np.interp(g, T.x, T.top - T.bot); e = []; D = np.linspace(-0.05, 0.05, 41)
        for s in D: k = np.interp(g + s, xs, h); a = k @ H / (H @ H); e.append(((k - a * H) ** 2).mean() / max(a, 1e-3) ** 2 + (0.02 * s) ** 2)
        x1 = 1 + D[int(np.argmin(e))]; self.v = np.array([x1, float(np.interp(x1, xs[ok], ((t + b) / 2)[ok]))]) - self.o

        def edge(Y): n = np.array([-self.v[1], self.v[0]]); W = np.c_[xs, Y][ok] - self.o; L2 = self.v @ self.v; return np.interp(X, W @ self.v / L2, W @ n / L2)
        for _ in range(2):          # one column of a mouth or a stalk is a poor hold: the snout's middle and the stalk's lie over a stretch each where the record's own do
            c = (edge(t) + edge(b) - T.edge('top') - T.edge('bot')) / 2; (a0, c0), (a1, c1) = ((np.mean(z), np.median(c[(X > z[0]) & (X < z[1])])) for z in (SNOUT, STALK)); k = (c1 - c0) / (a1 - a0); n = np.array([-self.v[1], self.v[0]]); self.o = self.o + (c0 - k * a0) * n; self.v = self.v + k * n
        self.top, self.bot, self.ok = edge(t), edge(b), True

    def px(self, P): P = np.asarray(P, float).reshape(-1, 2); return to_px(self.q['p'], self.o + P[:, :1] * self.v + P[:, 1:] * np.array([-self.v[1], self.v[0]]), self.q['flip'])

    def skin(self, P, channels='RGB', blur=0.0):
        """the photo at points P of the frame"""
        a = np.asarray(photo(self.d, self.q).convert(channels), np.float32) / 255; a = a.reshape(*a.shape[:2], -1); w = self.px(P); s = blur * self.q['L']
        return np.stack([ND.map_coordinates(ND.gaussian_filter(a[..., c], s) if s else a[..., c], [w[:, 1], w[:, 0]], order=1, mode='nearest') for c in range(a.shape[2])], -1)


def laid(T, d):
    """every fish of every cut-out photo with the outline laid on it; kept in DIR/laid.json, since that is most of a reading's time"""
    import hashlib
    rows = [r for r in json.load(open(d + '/rows.json')) if os.path.exists(f"{d}/{r['photo']}.mask.png")]; key = VERSION + hashlib.sha1(T.P.tobytes() + T.b.tobytes() + T.f.tobytes() + T.o.tobytes()).hexdigest()[:12]; f = d + '/laid.json'
    old = json.load(open(f)) if os.path.exists(f) else {}; old = old if old.get('key') == key else dict(key=key); new = [r for r in rows if str(r['photo']) not in old]
    if new:
        import multiprocessing as mp
        with mp.get_context('fork').Pool(3) as Q: old.update(zip([str(r['photo']) for r in new], Q.starmap(lay, [(T, d, r) for r in new])))
    if new: json.dump(old, open(f + '.tmp', 'w')); os.replace(f + '.tmp', f)
    return [q for r in rows for q in old[str(r['photo'])]]


def views(T, d):
    out = [View(T, d, q) for q in laid(T, d) if q['cost'] < COST_MAX and q['L'] > SMALL]
    return sorted((v for v in out if v.ok), key=lambda v: v.q['cost'])


def consensus(T, V):
    """the views that agree with each other, by the free edges ahead of the tail's stalk"""
    A = np.array([np.r_[v.top, v.bot] for v in V]); free = np.r_[~T.under('top'), ~T.under('bot')] & np.r_[X < 0.75, X < 0.75]; keep = np.ones(len(V), bool)
    for _ in range(6):
        e = np.median(np.abs(A - np.median(A[keep], 0))[:, free], 1); new = e < max(STRAY * np.median(e[keep]), STRAY_MIN)
        if (new == keep).all() or new.sum() < LEAST: break
        keep = new
    return [v for v, k in zip(V, keep) if k]


def taut(y):
    """a body's edge (outward positive) is one long curve and a fin, open or folded against it, only ever adds to it: the smooth curve that lies under most of what stands out; the head and the tail's root keep
    their own turns. With the photos held by snout and stalk (View), five species read by hand: 1.36 -> 1.18 % of the length off"""
    D = np.diff(np.eye(len(y)), 2, axis=0); P = D.T @ (TAUT * (np.clip((X[1:-1] - 0.2) / 0.15, 0.02, 1) * np.clip((0.95 - X[1:-1]) / 0.1, 0.02, 1))[:, None] ** 2 * D); w = np.ones(len(y))
    for _ in range(12): e = np.linalg.solve(np.diag(w) + P, w * y); w = np.where(y > e, OUT, 1.0)
    return e


def shape(T, V):
    """-> {side: the edge at X}"""
    out = {}
    for s in ('top', 'bot'):
        A = np.array([getattr(v, s) for v in V]); z = T.under(s); mid = np.median(A, 0); tpl = T.edge(s); shift = np.interp(X, X[~z], (mid - tpl)[~z]) if (~z).any() else 0 * X; low = np.quantile(A, LOW if s == 'top' else 1 - LOW, 0)
        e = np.where(z, 0.5 * (tpl + shift + low), mid); g = 1 if s == 'top' else -1; out[s] = g * taut(g * ND.gaussian_filter1d(e, 2, mode='nearest'))
    return out


def dark_disc(T, v, span=0.055):
    """the eye on one photo: the disc that is darkest against the ring round it, near the record's own; (x, y, r, how clear)"""
    ex, ey, R = T.eye; g = np.linspace(-0.13, 0.13, 53); h = g[1] - g[0]; P = np.stack(np.meshgrid(ex + g, ey + g), -1); a = v.skin(P, 'L', 0.003)[:, 0].reshape(53, 53); a = (a - np.median(a)) / (np.ptp(np.percentile(a, [10, 90])) + 0.02)
    lim = np.hypot(*np.meshgrid(g, g)) < span; best = (-9, 0, 0, 0)

    def ring(r0, r1): k = int(np.ceil(r1 / h)); y, x = np.mgrid[-k:k + 1, -k:k + 1] * h; q = np.hypot(x, y); m = ((q <= r1) & (q >= r0)).astype(np.float32); return m / max(m.sum(), 1)
    for r in R * np.linspace(0.35, 1.15, 11):
        s = np.where(lim, ND.convolve(a, ring(1.25 * r, 1.9 * r), mode='nearest') - ND.convolve(a, ring(0, r), mode='nearest'), -9); i = np.unravel_index(s.argmax(), s.shape)
        if s[i] > best[0]: best = (s[i], ex + g[i[1]], ey + g[i[0]], r)
    return (*best[1:], best[0])


def eye(T, V):
    """where most photos agree the eye is: (x, y, how many agree) or None"""
    E = np.array([dark_disc(T, v) for v in V])
    if len(E) < LEAST: return None
    E = E[E[:, 3] >= np.median(E[:, 3]) * 0.8]; c = np.median(E[:, :2], 0); near = np.hypot(*(E[:, :2] - c).T) < 0.03
    return (*np.median(E[near, :2], 0), int(near.sum())) if near.sum() >= max(4, 0.6 * len(E)) else None


def read(D, d, species=None, latin=None):
    T = Outline(D); V = views(T, d); K = consensus(T, V) if len(V) >= LEAST else V
    if len(K) < LEAST: raise ValueError(f'{len(K)} side views that agree, {LEAST} needed: gather more photos')
    S = shape(T, K); at = np.r_[0.0, 0.02, 0.05, 0.09, 0.14, 0.2, 0.27, 0.35, 0.44, 0.53, 0.62, 0.71, 0.8, 0.88, 0.94, 1.0]; front = {s: float(np.median([getattr(v, s)[0] for v in K])) for s in S}
    out = dict(species=species, latin=latin, use='measured only: no picture of these goes into the game, the repo or a page', read_by=f'species_tracer.read_living {VERSION}, {len(K)} side views that agree of {len(V)}',
               photos=[dict(id=f"iNaturalist {i}", license=l, view='side') for i, l in dict((v.q['id'], v.q['license']) for v in K).items()])
    for s in S: y = np.interp(at, X, S[s]); y[0] = 0.35 * front[s]; out[s] = [[round(float(a), 4), round(float(b), 4)] for a, b in zip(at, y)]
    spread = {s: round(100 * float(np.median(np.std([getattr(v, s) for v in K], 0)[~T.under(s)])), 2) for s in S}; out['spread_pctSL'] = spread; out['fins'] = {}
    return out, T, K, V


def sheet(T, K, LV, path, cols=5, w=560, hand=None):
    """every view that agreed, in the frame, with the shape read (yellow), the record's own (red) and the eyes: what a reader checks in one look"""
    x0, x1 = -0.06, 1.06; h1 = max(p[1] for p in LV['top']) + 0.08; h0 = min(p[1] for p in LV['bot']) - 0.08; k = w / (x1 - x0); h = int((h1 - h0) * k); S = Image.new('RGB', (w * cols, h * -(-len(K) // cols))); px = lambda P: [((x - x0) * k, (h1 - y) * k) for x, y in P]
    P = np.stack(np.meshgrid(np.linspace(x0, x1, w), np.linspace(h1, h0, h)), -1); read_ = {s: body(LV[s]) for s in ('top', 'bot')}
    for i, v in enumerate(K):
        I = Image.fromarray((v.skin(P).reshape(h, w, 3) * 255).astype(np.uint8)); G = ImageDraw.Draw(I)
        for s in read_: G.line(px(np.c_[X, T.edge(s)]), fill='red'); G.line(px(read_[s]), fill='yellow', width=2)
        for c, e in (('red', T.eye), ('cyan', dark_disc(T, v)), ('lime', hand)):
            if e: G.ellipse([*px([(e[0] - e[2], e[1] + e[2])])[0], *px([(e[0] + e[2], e[1] - e[2])])[0]], outline=c)
        G.text((4, 4), f"{v.q['photo']}  {v.q['cost']}", fill='white'); S.paste(I, (i % cols * w, i // cols * h))
    S.save(path, quality=86)


def score(T, LV, hand):
    """mean distance (% of the length) from a shape read by hand: this reading's and the record's own"""
    out = {}
    for s in ('top', 'bot'):
        if s in hand: H = np.interp(X, *body(hand[s]).T); out[s] = dict(read=round(100 * float(np.abs(np.interp(X, *body(LV[s]).T) - H).mean()), 2), record=round(100 * float(np.abs(T.edge(s) - H).mean()), 2))
    return out


def main(a):
    opt = lambda k, d=None: a[a.index(k) + 1] if k in a else d
    if a[0] == 'gather': print(len(gather(a[1], a[2], int(opt('--n', 60)))), 'photos')
    elif a[0] == 'segment': segment(a[1], Outline(json.load(open(opt('--record')))) if '--record' in a else None, int(opt('--enough', 14)))
    elif a[0] in ('read', 'score'):
        D = json.load(open(a[1])); LV, T, K, V = read(D, a[2], os.path.splitext(os.path.basename(a[1]))[0]); e = eye(T, K); print(LV['read_by'], 'spread', LV['spread_pctSL'], 'eye', np.round(e, 4).tolist() if e else None, 'record', np.round(T.eye, 4).tolist())
        hand = json.load(open(a[3])) if a[0] == 'score' else None
        if hand: print(json.dumps(score(T, LV, hand)), 'eye by hand', hand.get('eye'))
        else:
            if e: LV['eye_seen'] = dict(x=round(float(e[0]), 4), y=round(float(e[1]), 4), photos=e[2])
            json.dump(LV, open(a[3], 'w'), indent=1)
        if '--sheet' in a: h = (hand or {}).get('eye'); sheet(T, K, LV, opt('--sheet'), hand=(h['x'], h['y'], h['R']) if h else None)
    else: print(__doc__); return 2
    return 0


if __name__ == '__main__': sys.exit(main(sys.argv[1:]))
