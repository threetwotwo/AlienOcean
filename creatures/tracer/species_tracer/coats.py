"""Read a species' coat off its own photo, for the maker's coat (creature_maker/coat/grown.py).

  python -m species_tracer.coats SPEC.json RECORD.json PHOTO TRACE.json OUT.json [--sheet sheet.jpg]

SPEC (one small file a species, tracer/coats/<species>.json) names what is on the skin, never how it runs:
  layers   in the order the skin carries them (first = deepest), each
             name, as "outlines" (bands, bars, lines, saddles, masks: every shape with a course of its own) or "spots" (many alike);
             seeds [[x %, y %], ...] = places on the photo that show this colour;  lab = the living colour where the photo is of a dead or
             badly lit fish (with origin);  min_SL = smallest piece kept (share of SL);  within [[x %, y %], ...] = only inside this polygon;
             local {axis [L, a, b], SL, over, along_SL} = thin lines read by how they stand out from their surroundings, not by their own colour;
             rows {SL, s, h, ...} = fine lines that stand on the scale rows (rows()): spacing, reach and breadth measured, the lines grown along the rows,
             where no photo shows the whole flank sharp (read piece by piece they came out as drips);
             course [[s, h], ...] = its outline read by eye, in shares of the length and half depths, where only a view from the front or above shows it (the strip down a forehead), with origin;
             step [share, a scale's length SL] = its sides are toothed by the scales: the outline keeps its course only (trend()), the maker cuts the teeth from the scales it builds (record marks[].step);
             smooth_SL;  fade_SL = runs out softly over that far (a tint, not a band);  over_SL = how far it runs on past the back or the belly, over a raised fin;  hide = as below, for this layer alone (a yellow back runs on under its dark bars);  edge {w, cells} = a dark or pale margin;  fins true = runs on over the unpaired fins
  ground   seeds of the skin between the marks (one list, or several: every colour that is no layer)
  photo    {id, px, snout, cbase, top, bot} = the frame and the body's edge of a photo that is not the record's own (a living fish beside a museum
             specimen): heights are read against that fish's own back and belly, so the marks sit as they do on it. TRACE is then "-"
  hide     [{poly, flow deg}] = things that lie over the skin on the photo (the side fin, a flash glare): the coat is carried on under them along flow;
             {poly, from [x %, y %]} = fine marks go on under it too: the skin is taken from beside it, that step away
  parts    [{photo, ground, layers, hide}, ...] = one coat off several photos, each part with its own (PHOTO is then a comma list, in the same order)

Each colour's place is where the photo is nearer to it than to any other colour of the spec (Lab); its border is that field's zero line, so it
is the photo's own edge and not a drawn one. Borders go to the record's frame (s = share of SL, h = height in half depths, past 1 on the fins)
and out as `paint.marks` of kind "grown": outlines as settled courses (prepattern.outlines, lines_hold 1), spots as measured biology only
(spacing, size, cover, zone), which the maker then grows. Read-back: `coverage` compares the areas on the photo and in the marks.

Prior work: Species' photo readers (plans/species_system/proposals/spots_bars/tools), one script a fish; clownfish outlines traced by hand 22 Dec.
"""
import argparse, copy, json, os
import numpy as np
from PIL import Image, ImageDraw
from .trace import Frame

UP = 2                    # DEFAULT: the photo is read at this many samples a pixel, so a line three pixels wide keeps an even edge
SMOOTH_SL = 0.0025        # DEFAULT: blur before reading, x SL: skin texture and jpeg blocks go, a line 0.01 SL wide stays
TOL_SL = 0.0008           # DEFAULT: a border's points are thinned to this
MIN_SL = 0.012            # DEFAULT: smaller pieces (their area's square root) are noise
OVER_SL = 0.05            # DEFAULT: how far marks run on past the outline
FIELD_SL, FIELD_ITERS = 0.06, 200      # DEFAULT: wavelength and steps of the grown field that sways a settled border (it lays down no marks of its own there: grown to its end it cost minutes a layer)
CELLS = dict(M=0.3, X=0.3, E=0.1, Lc=0.3)      # (stand-in cells: every read layer carries its measured lab, which the maker paints with)


def _lab(rgb):
    from skimage.color import rgb2lab
    return rgb2lab(rgb)


def _poly_mask(poly, shape):
    im = Image.new('L', (shape[1], shape[0]), 0); ImageDraw.Draw(im).polygon([tuple(map(float, p)) for p in poly], fill=255)
    return np.asarray(im) > 0


class Skin:
    """the photo at UP samples a pixel, its fish, and the way from a sample to the record's (s, h)."""
    def __init__(self, photo, T, R, smooth=SMOOTH_SL):
        from scipy.ndimage import gaussian_filter
        im = Image.open(photo).convert('RGB'); W, H = T['px']; self.fr = Frame(T, float(R['SL'])); self.SL = float(R['SL']); self.W, self.H = W, H
        a = np.asarray(im.resize((W * UP, H * UP), Image.LANCZOS)).astype(np.float32) / 255; self.raw = a; self.px_SL = self.fr.Lpx * UP
        self.lab = _lab(gaussian_filter(a, (smooth * self.px_SL,) * 2 + (0,))); self.shape = a.shape[:2]
        O = R['outline']; self.top, self.bot = np.array(O['top'], float), np.array(O['bot'], float)
        # the fish: the record's traced body and the trace's fins (the side fins lie over the skin: `hide`)
        self.mask = _poly_mask(self.fr.to_px(np.r_[self.top, self.bot[::-1]]) * UP, self.shape)
        for k in ('d1', 'd2', 'an', 'caudal'):
            F = T.get('fins', T).get(k)
            if isinstance(F, dict) and F.get('edge'): self.mask |= _poly_mask(self.up(np.r_[np.array(F['edge'], float)[:, :2], np.array(F['base'], float)[::-1, :2]] if F.get('base') else F['edge']), self.shape)

    def up(self, pct): return np.asarray(pct, float)[:, :2] * [self.W * UP / 100, self.H * UP / 100]

    def sh(self, rc):
        """(row, col) samples -> (s, h)"""
        q = np.c_[(rc[:, 1] + 0.5) / UP * 100 / self.W, (rc[:, 0] + 0.5) / UP * 100 / self.H]; X = self.fr.to_rec(q); u = X[:, 0]
        t, b = np.interp(u, *self.top.T), np.interp(u, *self.bot.T); return np.c_[u / self.SL, (X[:, 1] - (t + b) / 2) / np.maximum((t - b) / 2, 1e-6)]

    def seen(self, seeds, r=2):
        """median Lab round each seed"""
        out = []
        for x, y in self.up(seeds):
            i, j = int(y), int(x); out.append(np.median(self.lab[max(i - r, 0):i + r + 1, max(j - r, 0):j + r + 1].reshape(-1, 3), 0))
        return np.array(out)

    def past_the_edge(self):
        """past the fish's outline the colours go on as they are at it: a bar that reaches the back's edge runs over it, not up to a rim of ground"""
        from scipy.ndimage import distance_transform_edt, binary_erosion
        core = binary_erosion(self.mask, iterations=max(1, int(0.006 * self.px_SL))); d, ix = distance_transform_edt(~core, return_indices=True)
        self.lab = self.lab[ix[0], ix[1]]; self.past = d / self.px_SL

    def carry(self, poly, flow):
        """the skin under something that lies over it: each sample gets the colours at the two ends of the course through it"""
        m = _poly_mask(self.up(poly), self.shape); idx = np.argwhere(m)
        if isinstance(flow, (list, tuple)):      # fine marks (a line a scale row) go on under it too: they are taken from the skin beside it, one step [x %, y %] away
            q = np.clip(idx + np.round(self.up([flow])[0][::-1]).astype(int), 0, np.array(self.shape) - 1); self.lab[m] = self.lab[q[:, 0], q[:, 1]]; return
        d = np.array([-np.sin(np.radians(flow)), np.cos(np.radians(flow))]); n = len(idx)
        ends, dist = [], []
        for sg in (1, -1):
            P = idx.astype(float).copy(); on = np.ones(n, bool); k = np.zeros(n)
            while on.any():
                P[on] += sg * d; k[on] += 1; q = np.clip(np.round(P).astype(int), 0, np.array(self.shape) - 1); on &= m[q[:, 0], q[:, 1]] & (k < 4000)
            P += sg * 4 * d; q = np.clip(np.round(P).astype(int), 0, np.array(self.shape) - 1); ok = self.mask[q[:, 0], q[:, 1]]
            ends.append(self.lab[q[:, 0], q[:, 1]]); dist.append(np.where(ok, k, 1e9))
        w = dist[1] / (dist[0] + dist[1]); self.lab[m] = ends[0] * w[:, None] + ends[1] * (1 - w[:, None])


def _simplify(P, tol):
    from skimage.measure import approximate_polygon
    return approximate_polygon(P, tol)


def trend(outline, scale_SL, deep=0.2):
    """an outline [[s, h], ...] without the teeth that single scales cut into it, so only its course is left: smoothed along itself over one scale's length (SL), its first and last point where they were
    in h. A photo's bar carries the teeth of THAT fish's scales; laid on a fish whose scales stand elsewhere they read as melting wax (sergeant major, blind judge, 26 Dec). deep: about what h 1 is in SL."""
    P = np.asarray(outline, float); Q = np.vstack([P, P[:1]]) * (1, deep); at = np.r_[0, np.cumsum(np.hypot(*np.diff(Q, axis=0).T))]; n = max(24, int(np.ceil(at[-1] / (0.2 * scale_SL))))
    t = np.arange(n) * at[-1] / n; E = np.c_[np.interp(t, at, Q[:, 0]), np.interp(t, at, Q[:, 1])]; d = np.abs(t[:, None] - t); d = np.minimum(d, at[-1] - d); w = np.exp(-0.5 * (d / scale_SL) ** 2); F = w @ E / w.sum(1, keepdims=True)
    lo, hi = E[:, 1].min(), E[:, 1].max(); F[:, 1] = lo + (F[:, 1] - F[:, 1].min()) * (hi - lo) / max(np.ptp(F[:, 1]), 1e-9); return np.round(F / (1, deep), 4).tolist()


def own_frame(spec, R):
    """-> (T, R) for a photo with a frame of its own: the trace it stands in for, and the record with that fish's own back and belly."""
    p = spec['photo']; T = dict(px=p['px'], snout=p['snout'], cbase=p['cbase'], facing=p.get('facing', 'left'), fins={}); fr = Frame(T, float(R['SL']))
    edge = lambda P: sorted(fr.to_rec(P).round(4).tolist()); return T, dict(R, outline=dict(R['outline'], top=edge(p['top']), bot=edge(p['bot'])))


def _mark(L, lab, O, origin):
    """a layer's outlines [[s, h], ...] as the settled mark the maker lays"""
    if L.get('step'): O = [trend(o, L['step'][1]) for o in O]
    h = np.concatenate([np.asarray(o, float)[:, 1] for o in O]); low, high = round(float(h.min()), 2), round(float(h.max()), 2)      # (its zone holds the whole outline: at a snout's tip the body is a few hairs deep, so heights there run far past 1; cut at 1.3 the scales showed through a titan triggerfish's lower lip, 2 Jan)
    w = [max(0.01, float(np.ptp(np.array(o)[:, 0]))) for o in O]; mid = [float(np.mean(np.array(o)[:, 0])) for o in O]; o_ = np.argsort(mid); E = L.get('edge') or {}
    m = {'kind': 'grown', 'express': 'soft', 'name': L['name'], 'soft': L.get('soft', 0.12), 'lab': [round(float(v), 1) for v in lab], 'cells': L.get('cells', CELLS), 'areas': False, 'growth': dict(span=1), '_origin': origin,
         'class': 'bars', 'spacing_SL': FIELD_SL, 'zone': dict(s=[-0.05, 1.2], region='body', h_bottom=min(-1.3, low - 0.1), h_top=max(1.3, high + 0.1), soft_h=0.05), 'run_on': bool(L.get('fins', True)),
         'prepattern': dict(bars_s=[round(mid[i], 3) for i in o_], bars_w=[round(w[i], 3) for i in o_], strength=[1] * len(O), outlines=[O[i] for i in o_], lines_hold=1, field_iters=FIELD_ITERS, lines_edge=float(E.get('w', 0)))}
    if E: m.update(ring_cover=0.1, ring_cells=E['cells'])
    if L.get('fade_SL'): m['fade_SL'] = L['fade_SL']
    if L.get('airbrush'): m['airbrush'] = True
    if L.get('living'): m['living'] = L['living']      # (how its pigment lies: the maker's coat/pigment.py)
    if L.get('heart'): m['heart'] = L['heart']      # (a second colour inside it: the maker's coat/grown.hearted)
    if L.get('dense') is not None: m['dense'] = float(L['dense'])      # (how much light it stops where it lies on a fin: the maker's fins._run_on)
    if L.get('step'): m['step'] = L['step'][0]
    for k in ('shine', 'own_hue'):      # (on a silver fish: how much of the mirror still shows through it; its colour as it was read)
        if L.get(k) is not None: m[k] = L[k]
    return m


def rows(Q):
    """fine upright lines on the scale rows -> outlines [[s, h], ...]. SL = from one line to the next (two a scale row: scales stand in brick order), s and h = [from, to],
    w = a line's breadth as a share of SL. Each line is a few blades, one after another down the row, pointed at both ends; the scales of the next line stand between
    those of the first, so its gaps lie half a blade lower, and it is thinner (`second`). Toward the head the lines are finer (`fine_to`), toward the tail root the blades are
    short dashes (`dash_from`); at both ends of h they run out unevenly, as the pigment does. even (0 .. 1): how strictly the blades keep the scales' brick order.
    half [[s, half depth], ...]: the blades keep their true length where the body tapers (blade_h and gap_h then hold at its deepest).
    bead [pitch_h, swell, lean_SL]: the pigment lies on each scale's own free edge, so a line is a string of them: once a scale row (pitch_h) it swells by this share and bends this far to the rear."""
    v = 1 - Q.get('even', 0.0); r = np.random.RandomState(Q.get('seed', 7)); (s0, s1), (h0, h1) = Q['s'], Q['h']; n = int(round((s1 - s0) / Q['SL'])) + 1; O = []; bead = Q.get('bead')
    t = np.linspace(0, 1, 7 if not bead else 8 * max(1, int(round(Q.get('blade_h', 0.6) / bead[0]))) + 1)
    for i, s in enumerate(np.linspace(s0, s1, n)):
        k = i % 2; fine = np.clip((s - s0) / max(Q.get('fine_to', s0) - s0, 1e-6), 0, 1); short = np.clip((s - Q.get('dash_from', s1)) / max(s1 - Q.get('dash_from', s1), 1e-6), 0, 1)
        w = Q['w'] * Q['SL'] * (Q.get('second', 0.7) if k else 1.0) * (0.6 + 0.4 * fine); f = max(d[1] for d in Q['half']) / np.interp(s, *np.array(Q['half']).T) if Q.get('half') else 1.0; ln = Q.get('blade_h', 0.6) * (1 - 0.6 * short) * f; gap = Q.get('gap_h', 0.08) * (1 + short) * f
        top = h1 - (0.12 + 0.1 * k) * r.rand() - 0.25 * (1 - fine); y = h0 + 0.15 * v * r.rand() + 0.2 * (1 - fine) - 0.5 * (ln + (0 if v == 1 else gap)) * k
        while y < top - 0.3 * ln:
            a, b = max(y, h0), min(y + ln * (1 + v * (0.3 * r.rand() - 0.15)), top); y = b + gap
            if b - a < 0.35 * ln * min(1, 2 / f): continue
            h = a + (b - a) * t; c = s + Q.get('bow_SL', 0.0) * (1 - h ** 2) + 0.05 * Q['SL'] * (2 * r.rand() - 1); q = 0.5 * w * np.sin(np.pi * np.clip(t, 0.04, 0.96)) ** 0.6
            if bead: on = np.cos(2 * np.pi * (h / (bead[0] * f) + 0.5 * k)); q = q * (1 + bead[1] * on); c = c + 0.5 * bead[2] * on      # (the next line's scales stand half a row lower)
            O.append(np.round(np.r_[np.c_[c - q, h], np.c_[c + q, h][::-1]], 4).tolist())
    return O


def read(spec, photo, T, R):
    """-> (marks, fields, skin, report): paint.marks entries, each layer's area on the photo (bool), the photo's Skin."""
    if spec.get('photo'): T, R = own_frame(spec, R)
    from skimage.measure import find_contours, label, regionprops
    from scipy.ndimage import gaussian_filter
    S = Skin(photo, T, R, spec.get('smooth_SL', SMOOTH_SL))
    for h in spec.get('hide', []): S.carry(h['poly'], h.get('from', h.get('flow', 0.0)))
    S.past_the_edge()
    G = spec['ground']; G = G if isinstance(G[0][0], (list, tuple)) else [G]
    pal, who = [], []
    for k, seeds in enumerate(G):
        for c in S.seen(seeds): pal.append(c); who.append(-1 - k)
    for k, L in enumerate(spec['layers']):
        for c in S.seen(L['seeds']) if L.get('seeds') else (): pal.append(c); who.append(k)
    pal, who = np.array(pal), np.array(who); wL = np.array([spec.get('light', 0.6), 1.0, 1.0])      # (lightness counts less: the flash shades one colour from back to belly)
    D = np.stack([np.linalg.norm((S.lab - c) * wL, axis=2) for c in pal]).astype(np.float32); marks, fields, rep = [], [], {}
    for k, L in enumerate(spec['layers']):      # a layer's colour is a rival only where the layer may lie: the tail root's red took the redder half of the face bands with it, and gave it to nobody
        if L.get('within'):
            far = (1e3 * ~_poly_mask(S.up(L['within']), S.shape)).astype(np.float32)
            for i in np.flatnonzero(who == k): D[i] += far
    for k, L in enumerate(spec['layers']):
        if L.get('course'):      # read by eye in a view from the front or from above: the photo from the side has only its edge
            fields.append(np.zeros(S.shape, bool)); marks.append(_mark(L, L['lab'], [L['course']], f"MEASURED, by eye: {L['origin']}")); rep[L['name']] = dict(pieces=1, by_eye=True); continue
        if L.get('rows'): O = rows(L['rows']); fields.append(np.zeros(S.shape, bool)); marks.append(_mark(L, L['lab'], O, f"MEASURED spacing, breadth and reach, the lines grown on the scale rows: {L['origin']}")); rep[L['name']] = dict(pieces=len(O), rows=True); continue
        if L.get('local'):      # thin lines close together: a colour stands out from what lies round it, however the flash or a wash of colour shades the flank
            V = S.lab.astype(np.float32); ax = np.array(L['local']['axis'], np.float32); f = (V - gaussian_filter(V, (L['local'].get('SL', 0.012) * S.px_SL,) * 2 + (0,))) @ (ax / np.linalg.norm(ax))
            if L['local'].get('along_SL'): f = gaussian_filter(f, (L['local']['along_SL'] * S.px_SL, 0))      # (upright lines: a dash a scale joins the next above and below it)
            f = f - L['local'].get('over', 2.0)
        elif L.get('hide'):     # what lies over this layer alone (a dark bar across a yellow back): the layer goes on under it, without a pale seam along the bar's edge
            U = copy.copy(S); U.lab = S.lab.copy()
            for h in L['hide']: U.carry(h['poly'], h.get('flow', 0.0))
            E_ = [np.linalg.norm((U.lab - c) * wL, axis=2) for c in pal]; f = (np.min([e for e, w in zip(E_, who) if w != k], 0) - np.min([e for e, w in zip(E_, who) if w == k], 0)).astype(np.float32)
        else: f = D[who != k].min(0) - D[who == k].min(0)
        f[S.past >= L.get('over_SL', OVER_SL)] = -20
        # colours laid later lie over this one: a border under them is not its own
        if L.get('within'): f[~_poly_mask(S.up(L['within']), S.shape)] = -20
        f = gaussian_filter(f, L.get('smooth_SL', 0.0015) * S.px_SL); on = f > 0; mn = (L.get('min_SL', MIN_SL) * S.px_SL) ** 2; lab_ = label(on)
        P = [p for p in regionprops(lab_, intensity_image=S.mask) if p.area >= mn and p.intensity_mean > 0.25]      # (what lies mostly past the outline is no mark)
        if not P: rep[L['name']] = 'NOT FOUND'; fields.append(on & False); continue
        keep = np.isin(lab_, [p.label for p in P]); fields.append(keep & S.mask); col = L.get('lab') or np.median(_lab(S.raw[None, keep & S.mask])[0], 0).tolist()
        m = dict(kind='grown', express='soft', name=L['name'], soft=L.get('soft', 0.12), lab=[round(float(v), 1) for v in col], cells=L.get('cells', CELLS), areas=False, growth=dict(span=1),
                 _origin=f"MEASURED: read off {(spec.get('photo') or {}).get('id') or os.path.basename(photo)} by species_tracer.coats" + (f"; colour {L['origin']}" if L.get('origin') else ''))
        if L.get('as', 'outlines') == 'spots':
            A = np.array([p.area for p in P], float); d = np.sqrt(4 * A / np.pi) / S.px_SL; zone = _poly_mask(S.up(L['within']), S.shape) & S.mask if L.get('within') else S.mask
            q = S.sh(np.argwhere(keep)[:: max(1, int(keep.sum()) // 4000)]); lo, hi = np.percentile(q, 2, 0), np.percentile(q, 98, 0); dens = len(P) / (zone.sum() / S.px_SL ** 2)
            m.update({'class': 'spots', 'spacing_SL': round(float(1.07 / np.sqrt(dens)), 4), 'size_SL': round(float(np.median(d)), 4), 'cover': round(float(keep.sum() / zone.sum()), 3), 'seed': 7,
                      'zone': dict(s=[round(float(lo[0]), 3), round(float(hi[0]), 3)], region='whole', h_bottom=round(float(lo[1]), 2), h_top=round(float(min(hi[1], 1.2)), 2), soft_h=0.1), 'fins': bool(L.get('fins', False))})
            rep[L['name']] = dict(spots=len(P), size_SL=m['size_SL'], spacing_SL=m['spacing_SL'], cover=m['cover'], lab=m['lab'])
        else:
            O = []
            for c in find_contours(np.pad(np.where(keep, np.maximum(f, 1e-3), np.minimum(f, -1e-3)), 1, constant_values=-1.0), 0.0):
                c = c - 1; x, y = c[:, 1], c[:, 0]; area = 0.5 * float((x[:-1] * y[1:] - x[1:] * y[:-1]).sum())
                if abs(area) < mn: continue
                if area * _SIGN < 0: continue                                    # (a hole: another colour lies there, over this one)
                O.append(np.round(S.sh(_simplify(c, TOL_SL * S.px_SL)[:-1]), 4).tolist())
            m = _mark(L, m['lab'], O, m['_origin'])
            rep[L['name']] = dict(pieces=len(O), points=sum(map(len, O)), cover=round(float((keep & S.mask).sum() / S.mask.sum()), 3), lab=m['lab'])
        marks.append(m)
    return marks, fields, S, rep


_SIGN = None


def _sign():
    """which way find_contours walks a full disc: outer borders walk so, holes the other way"""
    from skimage.measure import find_contours
    global _SIGN
    if _SIGN is None:
        y, x = np.mgrid[0:9, 0:9]; c = find_contours(3.0 - np.hypot(x - 4, y - 4), 0.0)[0]; _SIGN = 1 if float((c[:-1, 1] * c[1:, 0] - c[1:, 1] * c[:-1, 0]).sum()) > 0 else -1


def write(R, spec, marks):
    """the read marks into record R's paint (in place): they replace every earlier mark; ground, fins and regions the spec names go with them."""
    PA = R['paint']; PA['marks'] = marks
    for k in ('ground', 'fins', 'regions', 'eye'):
        for q, v in (spec.get('set', {}).get(k) or {}).items(): PA.setdefault(k, {})[q] = v if not isinstance(v, dict) else {**(PA.get(k, {}).get(q) or {}), **v}
    return R


def sheet(S, marks, out, width=1500):
    """what was read, over the photo: the photo, and the marks drawn flat in their own colours on the fish"""
    from skimage.color import lab2rgb
    a = Image.fromarray((S.raw * 255).astype(np.uint8)); b = np.full(S.raw.shape, 0.5, np.float32); b[S.mask] = 0.75; b = Image.fromarray((b * 255).astype(np.uint8)); dr = ImageDraw.Draw(b)
    def px(o):
        o = np.array(o); u = o[:, 0] * S.SL; t, bo = np.interp(u, *S.top.T), np.interp(u, *S.bot.T); return S.fr.to_px(np.c_[u, (t + bo) / 2 + o[:, 1] * (t - bo) / 2]) * UP
    for m in marks:
        c = tuple(int(v * 255) for v in lab2rgb(np.array(m['lab'], float)[None, None])[0, 0])
        for o in m.get('prepattern', {}).get('outlines', []): dr.polygon([tuple(p) for p in px(o)], fill=c)
    k = width / 2 / a.width; sz = (width // 2, int(a.height * k)); W = Image.new('RGB', (width, sz[1])); W.paste(a.resize(sz), (0, 0)); W.paste(b.resize(sz), (width // 2, 0)); W.save(out, quality=88)


def main(argv=None):
    ap = argparse.ArgumentParser(prog='species_tracer.coats')
    for k in ('spec', 'record', 'photo', 'trace', 'out'): ap.add_argument(k)
    ap.add_argument('--sheet'); a = ap.parse_args(argv); spec = json.load(open(a.spec)); D = json.load(open(a.record)); R = D.get('record', D)
    marks, rep = [], {}
    for part, photo in zip(spec.get('parts') or [spec], a.photo.split(',')):      # (each part with its own photo: the face off the one that shows the face, the flank off another)
        m_, _, S, r_ = read(part, photo, None if part.get('photo') else json.load(open(a.trace)), R); marks += m_; rep.update(r_)
        if a.sheet: sheet(S, m_, a.sheet if part is spec else a.sheet.replace('.jpg', f'_{len(rep)}.jpg'))
    write(R, spec, marks); json.dump(D, open(a.out, 'w'), indent=1); print(json.dumps(rep))


_sign()
if __name__ == '__main__': main()
