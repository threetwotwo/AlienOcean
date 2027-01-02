"""Stage 1, RECORD: read a NATIVE Species record (alien-ocean/sculptor-record/1) and return the form inputs in SL units.
One code path for every species; every value names the record field it came from (provenance), and a missing required field fails
loudly, and every optional field that falls back to a default is listed as a DEFAULT provenance row (lesson 48: never swallow a missing input into a silent default).
"""
import copy, json, math
import numpy as np

class MissingField(KeyError): pass

DEFAULTS = []   # every fallback used is listed as a DEFAULT provenance row (critique 0.2.0 cond. 2): nothing is silently filled
JOINT_FRONT = 0.9  # DEFAULT (mouth lengths from the tip): a joint nearer the tip than this is in front of the mouth's corner (level with it, or over it, the jaw still works: pose.jaw_weights)
JOINT_PAST = 0.2   # DEFAULT (mouth lengths): how far behind the mouth's corner, on along the mouth line, the jaw's joint goes when the record has it in front of the corner (the other 29 of 32 records: 0.02 to 2.2 behind it, half of them under 0.25)

def get(d, path, default=None, need=True, where=''):
    cur = d
    for k in path.split('.'):
        if isinstance(cur, dict) and k in cur: cur = cur[k]
        else:
            if need and default is None: raise MissingField(path)
            if default is not None: DEFAULTS.append(dict(input=(where + '.' if where else '') + path, source='DEFAULT', value=default if not isinstance(default, np.ndarray) else default.tolist()))
            return default
    return cur
MOUTH_LINING = '#cdb4ae'  # DEFAULT: the mouth's lining where a record has no paint.mouth: pale, faintly pink mucosa. The one reading we have (Lutjanus analis,
                     # snapper record paint.mouth #a99fa5) is a near-neutral pale pinkish grey at 0.8 of the chin's lightness; the default is a little lighter and warmer
GILL_FILAMENT = '#c4352f'  # DEFAULT: gill filaments (blood in the lamellae), where a record has no paint.gill
TOOTH = '#c9bfa3'          # DEFAULT: tooth ivory where a record has teeth and no paint.teeth (the records' own family estimate)
LIP_H = 0.12         # DEFAULT: lip height off the mouth line as a share of the mouth's length, when the record has neither lips.thick nor lips.lipR
LIP_TAPER = 0.7      # DEFAULT: a lip's height at the mouth corner as a share of its height at the tip (old cage LIPS_TAPER), when the record gives one height
LIP_OUT = 0.18       # DEFAULT: how far a lip rolls out (form: the depth of the fold behind it / LIP_FOLD), as a share of its height, when the record has no lips.upRoll / lowRoll
COVER_STEP_HW = 0.1  # DEFAULT: the gill cover's step, when the record gives none, is at most this share of the head's half-width at the cover's rear edge (0.6 % SL
                     # is a tenth of a 6 % SL half-width; on a needlefish's 2.9 % it was a fifth, and the cage's rows on the cover's edge stood 6 % outside
                     # the traced top and front outlines: SIL2 front 0.912 -> 0.898)
LL_FRAC = 0.27       # DEFAULT: lateral line height as a share of depth when the record has none
SPINE_NOTCH = 0.22   # DEFAULT: membrane dip between spine tips, share of the spine length (seabream/snapper-like; deep-notched fins say so in the record)

def eye_iris(R, E):
    """iris colour: record paint.eye.iris (hex, read from photos) where present, else skeleton.eye.iris, else the DEFAULT gold."""
    h = get(R, 'paint.eye.iris', None, need=False)
    if isinstance(h, str) and h.startswith('#'): return hex_rgb(h)
    return get(E, 'iris', [0.92, 0.62, 0.18], need=False, where='skeleton.eye')

def eye_pupil(E):
    """the pupil's radius as a share of the visible eye's: record skeleton.eye.pupil, a number or a block {value: ...} (as the
    photo reads write it, with range, n and _origin beside it); None where the record states none (the globe's pupil_ED is used)."""
    v = get(E, 'pupil', None, need=False); v = v.get('value') if isinstance(v, dict) else v
    return None if v is None else float(v)

def eye_look(R, iris):
    """the iris designer's look (eye_look/iris_designer.js: pat, fib, gran, fleck, rim, ruff, inner, cap, silver, silverC, iris2, ...):
    record paint.eye.look over the record's measured colours (paint.eye.iris, paint.eye.iris_ring), as the old eye builder read it."""
    lk = get(R, 'paint.eye.look', None, need=False)
    if not isinstance(lk, dict):
        lk = {}; DEFAULTS.append(dict(input='paint.eye.look', source='DEFAULT', value="the iris designer's own defaults (eye_look/iris_designer.js DEF) on the record's iris colour"))
    lk = {k: v for k, v in lk.items() if not k.startswith('_')}
    lk.setdefault('iris', '#%02x%02x%02x' % tuple(int(round(255 * min(max(c, 0.0), 1.0))) for c in iris))
    ring = get(R, 'paint.eye.iris_ring', None, need=False)
    if isinstance(ring, str) and ring.startswith('#'): lk.setdefault('iris2', ring)
    if lk.get('stylise') is None:
        lk['stylise'] = EYE_STYLISE; DEFAULTS.append(dict(input='paint.eye.look.stylise', source='DEFAULT', value=EYE_STYLISE))
    return lk

def eye_paint_source(R):
    """whose eye the record's eye paint is: 'record' (its own), or why it is no measurement of this fish. An unmeasured paint is
    FLAGGED (a provenance row, eye_look.json 'paint', check row EY4_paint) and used as the record carries it: the maker invents none."""
    pe = get(R, 'paint.eye', None, need=False)
    if not isinstance(pe, dict) or not isinstance(pe.get('iris'), str): return 'UNMEASURED: the record has no paint.eye.iris read from photos (skeleton.eye.iris or the DEFAULT colour is used)'
    ab = pe.get('_about') if isinstance(pe.get('_about'), dict) else {}
    if not ab.get('photos') and all(pe.get(k) == v for k, v in EYE_PAINT_TEMPLATE.items()):
        return "UNMEASURED: paint.eye is the record generators' template (one other fish's photo medians) and names no photos of this fish (paint.eye._about.photos)"
    return 'record'

PAIR_ON_BODY = 0.0    # DEFAULT (SL): a resting pectoral's ray tips stay this far inside the body's side outline (laid on the flank, not hanging under the belly)
PAIR_TALL_FIT = 0.93   # DEFAULT: the drawn fin is fitted to this share of PAIR_TALL (the seat moves its root a little: checks.PB4 reads the built fin)
PAIR_TALL = 0.6     # DEFAULT: at rest a pectoral is no taller in the side view than this share of the body's depth at its root
                    # (critique r1 5.1: the snapper's untraced pectoral stood its specimen's erect fan, as tall as the body)


def synth_pectoral(p, top, bot, n=24):
    """a pectoral fin's side-view outline at rest (edge: first root, the ray tips first ray to last, last root) and base_line
    (top root to bottom root) from the record's base, span, length, sweep and prof (adapted, SL): one ray per sample from
    its root on the base at its sweep angle (first ray sweep[0] above the body axis, last sweep[1]) and length (length x prof).
    The record's sweep is the specimen's erect fan; at rest the rays turn back toward the body axis, each about its own root
    (rays are hinged on the girdle's radials, not about one point), every ray's angle scaled (one factor above the axis, one
    below), until the fin is
    no taller than PAIR_TALL x the body's depth at the root and no ray tip lies off the body's side outline (top, bot: the
    record's outline as functions of x). edge_open keeps the erect fan (planted fault 'erect')."""
    t = np.linspace(0, 1, n); P = np.asarray(p['prof'], float)
    y0, y1 = p['y'] + p['span'][0], p['y'] + p['span'][1]
    root = np.stack([np.full(n, p['x']), y0 + (y1 - y0) * t], -1)
    a = np.radians(p['sweep'][0] + (p['sweep'][1] - p['sweep'][0]) * t); L = p['len'] * np.interp(t, P[:, 0], P[:, 1])
    def outline(ku, kl):                # rays above the axis turned by ku, rays below it by kl (continuous through the axis)
        k = np.where(a > 0, ku, kl); return np.r_[root[:1], root + L[:, None] * np.stack([np.cos(k * a), np.sin(k * a)], -1), root[-1:]]
    lim = PAIR_TALL_FIT * PAIR_TALL * float(top(p['x']) - bot(p['x']))
    # ... and laid on the flank it stays on it: no ray tip under the belly line or over the back (PAIR_ON_BODY in from the outline).
    # The fan closes by one factor until it is low enough; the rays below the axis fold on until they clear the belly (a fin rooted low keeps its upper fan)
    inside = lambda E, side: bool(np.all(E[:, 1] >= bot(E[:, 0]) + PAIR_ON_BODY)) if side < 0 else bool(np.all(E[:, 1] <= top(E[:, 0]) - PAIR_ON_BODY))
    def fit(test):
        if test(1.0): return 1.0
        lo, hi = 0.0, 1.0
        for _ in range(30):
            mid = 0.5 * (lo + hi); lo, hi = (mid, hi) if test(mid) else (lo, mid)
        return lo
    ku = fit(lambda k: inside(outline(k, k), 1) and np.ptp(outline(k, k)[:, 1]) <= lim)
    kl = min(ku, fit(lambda k: inside(outline(ku, k), -1)))
    lo = (ku, kl)
    ka = lambda i: lo[0] if a[i] > 0 else lo[1]
    return dict(edge=outline(*lo).tolist(), edge_open=outline(1.0, 1.0).tolist(), base_line=[root[0].tolist(), root[n // 2].tolist(), root[-1].tolist()],
                synth=True, rest_fold=[round(float(lo[0]), 3), round(float(lo[1]), 3)], sweep_rest=[round(float(np.degrees(ka(0) * a[0])), 1), round(float(np.degrees(ka(-1) * a[-1])), 1)])


def dget(d, key, default, where):
    """dict.get that records the default it fell back to."""
    if isinstance(d, dict) and key in d: return d[key]       # a record may hold a bare number where a block is expected (0 = none)
    DEFAULTS.append(dict(input=f'{where}.{key}', source='DEFAULT', value=default)); return default

EYE_BULGE, EYE_GROOVE = 0.12, 0.1     # DEFAULTS: the old builder's periorbital bulge and groove, the values every Species record carries in record.eye
EYE_AXIAL, EYE_LENS_ED, EYE_PUPIL_ED = 0.704, 0.405, 0.484   # DEFAULTS: medians of Species' 31 scan fills (plans/species_system/gapfill/eye_r2.zip)
EYE_STYLISE = 0.0      # DEFAULT: the iris designer's colour gain (look.stylise: "colour gain by need, 0 for eyes already as strong as the hero yellow",
                       # Slice look 12 Nov) where a record states no need: the iris keeps the colour the record carries. Up to 0.7.0 round 1 a
                       # record without it got the full gain: every khaki iris a saturated lemon (ceiling read 4 Dec)
EYE_PUPIL = '#05080c'  # DEFAULT: the pupil's colour where a record has no paint.eye.pupil (the measured ones: #02101e .. #12141a)
EYE_PAINT_TEMPLATE = dict(iris='#b0a65f', pupil='#0a121a', pupil_r=0.7)   # the eye paint Species' record generators write into every record (records/
                       # make_stress.py, make_grouper.py): ONE fish's photo medians (plans/blueprints/macro_refs/eye_colours.json holds four
                       # measured fish), so on any other fish it is a stand-in, as GAZE_UNMEASURED is for the aim
EYE_BALL = '#2b2a26'   # DEFAULT: the eyeball past the iris's edge (the old eye builder's BALL_HEX), where a record has no paint.eye.ball
EYE_SILVER = 0.42      # DEFAULT: mirror share of the iris (the argentea), the old iris shine designer's reflect (cage/parts/eye_shine.js, handover/eyes.md)
GAZE_UNMEASURED = [0.15, 0.1, 0.98]    # the stand-in gaze Species writes where none was measured (gapfill README "Eye aim, round 1": fieldmap _unmeasured)

def hex_rgb(h):
    h = h.lstrip('#'); return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]

def srgb_to_lin(c): c = np.asarray(c, float); return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)

REGION_SOFT = 0.02    # DEFAULT (SL): a head region's colour fades in over this width at its edge


def region_side(lab, G0):
    """Which side of the countershade line a measured region colour belongs to: +1 the belly's, -1 the back's, 0 neither (or a fish
    with one ground colour). A region is measured as the median over a bone (gill cover, preopercle ...) in side photos, and a bone
    that straddles the countershade line is two-tone (snapper: "blue-striped yellow-olive above, silvery-white cheek; median given",
    fins_lab.json); its median is the colour of the side that fills more of it. Laid over the whole bone it pasted a pale panel
    across the yellow back (snapper gill cover, head thread 5 Dec). k = (dE to back - dE to belly) / (sum), CIE76 in Lab: a colour
    far from both (angelfish's black opercle spot) gets k ~ 0 and covers the whole bone."""
    try:
        b, w, r = (np.asarray(x, float) for x in (G0['back']['lab'], G0['belly']['lab'], lab))
    except (KeyError, TypeError):
        return 0.0
    dB, dW = float(np.linalg.norm(r - b)), float(np.linalg.norm(r - w))
    return 0.0 if dB + dW < 1e-6 else (dB - dW) / (dB + dW)


def lab_to_lin(lab):
    """CIE Lab (D65) to linear sRGB, clipped to 0..1."""
    L, a, b = (float(v) for v in lab[:3]); fy = (L + 16) / 116; fx = fy + a / 500; fz = fy - b / 200
    inv = lambda f: f ** 3 if f > 6 / 29 else 3 * (6 / 29) ** 2 * (f - 4 / 29)
    X, Y, Z = 0.95047 * inv(fx), inv(fy), 1.08883 * inv(fz)
    M = np.array([[3.2406, -1.5372, -0.4986], [-0.9689, 1.8758, 0.0415], [0.0557, -0.2040, 1.0570]])
    return np.clip(M @ np.array([X, Y, Z]), 0, 1).tolist()

def lstar_to_Y(L): return ((L + 16) / 116) ** 3 if L > 8 else L / 903.3

# Cell optics, ported from the Paint thread's parts/paint.js v26 (round 11, its composite "dermis -> melanin -> leucophores ->
# iridophores -> filters", linear light). Each pigment's colour is the old module's (OPT); the record's cells are densities 0..1.
CELL_OPT = dict(dermis='#d8c8bc', mel='#20160f', xan='#ffe412', ery='#ff4a26', leu='#f4f2ec')
REFLECTOR_METAL = 0.85  # DEFAULT: metalness of the silvery flank: a guanine mirror is a broadband specular reflector (koi plates 14-54 % reflectance, Gur 2014)
REFLECT_ROUGH = 0.18    # DEFAULT: roughness of that mirror (each plate is flat; the per-scale tilt, Gur 2014 koi ~4 deg, is parked: see maps.py)
IC_DEFAULT = '#c4ccd0'   # DEFAULT: iridophore hue where a cells block names none: guanine plates reflect broadband, a neutral silver


def cells_rgb(c, L=None):
    """linear RGB of a chromatophore population {M melanin, X xanthophore, E erythrophore, I iridophore (hue ic), Lc leucophore},
    composited as paint.js v26 does, scaled to the record's measured L* when given (the measurement is the truth; the cells set
    the hue)."""
    O = {k: srgb_to_lin(hex_rgb(v)) for k, v in CELL_OPT.items()}; ic = srgb_to_lin(hex_rgb(c.get('ic') or IC_DEFAULT))
    M, X, E, I, Lc = (float(c.get(k, 0) or 0) for k in ('M', 'X', 'E', 'I', 'Lc'))
    rgb = O['dermis'] + (O['mel'] - O['dermis']) * M
    rgb = rgb + (O['leu'] - rgb) * Lc * (1 - 0.6 * M)
    rgb = rgb * (1 - 0.55 * I) + I * ic * (1 - 0.35 * M)
    rgb = rgb * (1 + (O['xan'] - 1) * X) * (1 + (O['ery'] - 1) * E)
    if L is not None:
        Y = 0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]; rgb = rgb * lstar_to_Y(L) / max(Y, 1e-6)
    return np.clip(rgb, 0, 1).tolist()

def caudal_outline(rnd):
    """caudal ray-length profile (tip -1..1 -> length share) from record caudal.round when no outline is given:
    round < 0 forks (centre 1 + 0.8 round: trevally -0.9 -> 0.28, its drawn outline), round > 0 rounds (lobes shorter)."""
    ty = np.linspace(-1, 1, 9)
    f = 1 + 0.8 * rnd * (1 - np.abs(ty)) ** 0.8 if rnd < 0 else 1 - 0.6 * rnd * ty ** 2
    return [[float(a), float(b)] for a, b in zip(ty, f)]


FAIR_BEND = 8.0       # DEFAULT: the trunk's outline turns no faster than this (1 / SL; a turn of radius 12 % SL). A trevally's own back peaks at 3
FAIR_MOVE = 0.008     # DEFAULT: ... and never moves further than this (SL) from the trace: a deep-bodied fish's own quick turns are its shape
FAIR_X = (0.12, 0.16) # DEFAULT: the snout's and the tail stalk's share of the length left as traced: they do turn fast


def fair_outline(pts, bend=FAIR_BEND):
    """a traced back or belly line without the corners the trace put in it. A tracer follows the edge of the fish in the photo, and where a fin
    starts the edge jumps from skin to spine and back: 17 of the 20 traces turn there within 1 % of the length (the snapper's shoulder, a hump with a
    crease down its flank at arm's length). Only there: round every spot that turns faster than `bend` the line relaxes until it does not."""
    from scipy.interpolate import PchipInterpolator
    from scipy.ndimage import gaussian_filter1d, maximum_filter1d
    P = np.asarray(pts, float); h = 0.005; x0, x1 = P[0, 0] + FAIR_X[0], P[-1, 0] - FAIR_X[1]
    if x1 - x0 < 0.2: return pts
    f = PchipInterpolator(*P[np.r_[True, np.diff(P[:, 0]) > 1e-9]].T); x = np.arange(x0, x1, h); y = y0 = f(x); hold = np.clip(np.minimum(x - x0, x1 - h - x) / 0.03, 0, 1)
    for _ in range(400):
        k = np.zeros(len(y)); k[2:-2] = np.abs(y[4:] - 2 * y[2:-2] + y[:-4]) / (2 * h) ** 2 * (hold[2:-2] > 0.99)
        if k.max() <= bend: break
        w = gaussian_filter1d(maximum_filter1d((k > bend) * 1.0, 13), 4) * hold; y = y0 + np.clip(y + w * (gaussian_filter1d(y, 2.0, mode='nearest') - y) - y0, -FAIR_MOVE, FAIR_MOVE)
    m = np.abs(y - y0) > 1e-6
    if not m.any(): return pts
    i, j = np.where(m)[0][[0, -1]]; a, b = x[i], x[j]
    return [list(map(float, p)) for p in P if p[0] < a - 1e-6] + [[float(u), float(v)] for u, v in zip(x[i:j + 1:2], y[i:j + 1:2])] + [list(map(float, p)) for p in P if p[0] > x[i:j + 1:2][-1] + 1e-6]


JAW_DROP = (4.0, 0.02)    # DEFAULT: a lower profile that falls this steeply, by this share of the length, within 3 % of the snout: the photo's mouth stood open
JAW_GAP = 0.45            # ESTIMATE: the gap's share of that fall (the rest is the jaw's own tip; 0.43 on the sergeant major's photo)
JAW_JOINT = 0.14          # DEFAULT: where the lower jaw turns, share of the length


def close_jaw(bot):
    """the lower profile of a fish photographed with its mouth open (4 of the 24 traces: damsel, angelfish, batfish, goby), closed. The tracer
    went in along the upper lip and down the gap to the lower jaw, so the closed fish got a jaw hanging a gap too low and a square chin, and its small
    mouth crumpled. The jaw turns up about its joint by the gap, and its tip is round. -> (profile, the gap: 0 = nothing done)"""
    P = np.asarray(bot, float); x = np.linspace(0, JAW_JOINT + 0.03, 341); y = np.interp(x, *P.T); s = np.diff(y) / np.diff(x); f = np.where((s < -JAW_DROP[0]) & (x[1:] < 0.03))[0]
    if not len(f) or y[f[0]] - y[f[-1] + 1] < JAW_DROP[1]: return bot, 0.0
    g = JAW_GAP * float(y[f[0]] - y[f[-1] + 1]); u = np.clip(1 - x / JAW_JOINT, 0, 1); y = y + g * u
    j = int(np.searchsorted(x, x[f[-1] + 1] + 0.015)); k = float(np.clip((y[j + 10] - y[j - 5]) / (x[j + 10] - x[j - 5]) * x[j] / y[j], 0.4, 0.75)); y[1:j] = y[j] * (x[1:j] / x[j]) ** k; y[0] = max(P[0, 1], float(np.interp(0.005, *P.T)), 0.6 * y[3])
    q = np.unique(np.r_[0, np.geomspace(0.0015, x[j], 9), np.arange(x[j] + 0.01, JAW_JOINT, 0.01)])
    return [[float(a), float(np.interp(a, x, y))] for a in q] + [list(map(float, r)) for r in P if r[0] > JAW_JOINT], g


COVER_SHORT = 0.012  # DEFAULT (SL): a drafted gill cover may stop this far in front of the measured head length
SNOUT_FULL = 1.12    # ESTIMATE (own read of snapper, sea bream and jack photos from above and of the CC0 snapper scan's plan): the lips' width over the snout behind them


def full_snout(hw, xe):
    """half-widths the trace could not see (no top view), from the lips to the eye: the bone in front of the orbit (lachrymal) carries the cheek's skin straight
    from the lips to the eye, so the head's plan is a wedge. The estimate drew in between them: a duck's bill in front of a brow (snapper, 23 Dec)."""
    T = np.asarray(hw, float); f = 0.375 * xe; at = lambda x: np.interp(x, T[:, 0], T[:, 1]); x = np.unique(np.r_[T[:, 0], np.linspace(0.5 * f, xe, 14)]); y = at(x)
    a, b = SNOUT_FULL * at(f), at(0.95 * xe); m = (x > f) & (x < 0.95 * xe); y[m] = np.maximum(y[m], a + (b - a) * (x[m] - f) / (0.95 * xe - f)); r = (x > 0.75 * f) & (x <= f); y[r] *= 1 + (SNOUT_FULL - 1) * (x[r] - 0.75 * f) / (0.25 * f)      # (the lips themselves stay as they were)
    return np.c_[x, y].tolist()


def adapt(path, style=None):
    from .shape import load
    D = load(path); R = D['record']; prov = []; DEFAULTS.clear()
    SL = float(get(R, 'outline.end')); f = 1.0 / SL
    def P(name, src): prov.append(dict(input=name, source=src))
    O = R['outline']
    # real size: record.size.SL_mm (measured standard length of an adult); record.SL is the outline length in record
    # units on older records, so it is only the fallback, listed as a DEFAULT row when used
    sl_mm = get(R, 'size.SL_mm', None, need=False); sized = sl_mm is not None
    if sl_mm is None: sl_mm = get(R, 'SL', SL, need=False); DEFAULTS.append(dict(input='size.SL_mm', source='DEFAULT', value=f'record.SL ({sl_mm}), outline units, not mm'))
    out = dict(species=D.get('species'), label=get(R, 'name', '', need=False), SL_mm=float(sl_mm), sized=sized)      # (unsized: good for a look at its form; build.build refuses it)
    sc = lambda tab: [[a * f, b * f] for a, b in tab]
    out['outline'] = dict(top=fair_outline(sc(O['top'])), bot=close_jaw(fair_outline(sc(O['bot'])))[0], hw=sc(O['hw']),
                          nUp=[[a * f, b] for a, b in O['nUp']], nLo=[[a * f, b] for a, b in O['nLo']])
    if O.get('sections'):     # traced cross-sections: x in record units, w as [s, half-width share] (form.Form._sections)
        out['outline']['sections'] = [dict(x=q['u'] * f, w=q['w']) for q in O['sections']]
        P('body cross-section', 'record.outline.sections (traced: u, w = [s -1 ventral .. +1 dorsal, half-width 0..1])')
    else: DEFAULTS.append(dict(input='outline.sections', source='DEFAULT', value='two half superellipses from nUp/nLo, widest at mid-height'))
    P('body loft', 'record.outline top/bot/hw/nUp/nLo (/ outline.end)')
    E = R['skeleton']['eye']
    out['eye'] = dict(x=E['u'] * f, y=E['y'] * f, d=2 * E['R'] * f, orbit=dget(E, 'orbitR', E['R'] / 0.8, 'skeleton.eye') * f,
                      iris=eye_iris(R, E), pupil=eye_pupil(E))     # a pupil stated as a share of the visible eye wins over pupil_ED (cage.eye.optics)
    seen = str((O.get('_origin_hw') or {}).get('label', '') if isinstance(O.get('_origin_hw'), dict) else O.get('_origin_hw') or '').startswith('MEASURED')      # (a later top view outranks the tracer's own note)
    if not seen and any('outline.hw' in str(e) for e in (D.get('_trace') or {}).get('estimate') or []): out['outline']['hw'] = full_snout(out['outline']['hw'], out['eye']['x'])
    P('eye opening', "record.skeleton.eye.u/y/R (R = visible eye, 0.8 orbitR); the soft tissue roll on the orbit's margin from orbitR")
    if out['eye']['pupil'] is not None: P('pupil size', 'record.skeleton.eye.pupil (pupil radius / visible eye radius, read on photos)')
    # the swelling round the eye (form.Form._orbit): record.eye.bulge = how far it stands the eye's edge proud of the skin,
    # record.eye.groove = how far the eye's edge may lie under the skin (the furrow between swelling and globe); both read as
    # shares of the eye radius. (record.eye.over, the brow's height, belonged to PR #109's skull roof and is not read.)
    PO = R.get('eye') if isinstance(R.get('eye'), dict) else {}
    for k_, v_ in (('bulge', EYE_BULGE), ('groove', EYE_GROOVE)): out['eye'][k_] = float(dget(PO, k_, v_, 'eye'))
    P('swelling round the eye', 'record.eye.bulge, record.eye.groove (x eye radius)')
    # an eye on a turret (boxfish, seahorse, goby): record.eye.reach = where that swelling has run out all round (x eye radius from the eye's middle; not given: SWELL_REACH to SWELL_MAX),
    # record.eye.under = how steep it is under the eye, a share of over it (not given: UNDER_EYE)
    for k_ in ('reach', 'under'):
        if get(PO, k_, None, need=False) is not None: out['eye'][k_] = float(PO[k_]); P("the eye's turret", 'record.eye.reach, record.eye.under')
    # the soft skin that lies in over the ball (cage/near.py orbit_skin): record.eye.soft = how much of it, 1 = as on the living fish it was read off, 0 = none
    if get(PO, 'soft', None, need=False) is not None: out['eye']['soft'] = float(PO['soft']); P('soft skin round the eye', 'record.eye.soft')
    # a brow over it (cage/near.py BROW): record.eye.brow {over, high, turn} = how far its edge lies down over the ball, how thick it stands on it (both eye radii), how its edge rises toward the snout (degrees); none where the record has none
    if get(PO, 'brow', None, need=False) is not None:
        bad = set(k_ for k_ in PO['brow'] if not k_.startswith('_')) - {'over', 'high', 'turn'}
        if bad: raise ValueError(f'record.eye.brow: unknown words {sorted(bad)}, known are over, high, turn')
        out['eye']['brow'] = {k_: float(v_) for k_, v_ in PO['brow'].items() if not k_.startswith('_')}; P('the brow over the eye', 'record.eye.brow')
    # the clear ball over the eye (cage/eye.py dome_mesh): record.eye.dome = how far it stands over the rim (eye radii); not given: the style's (ao_style eye.dome). A cowfish's stands out like a drop of glass
    if get(PO, 'dome', None, need=False) is not None:
        if not 0.15 <= float(PO['dome']) <= 0.9: raise ValueError(f"record.eye.dome {PO['dome']}: a clear ball stands .15 to .9 eye radii over its rim")
        out['eye']['dome'] = float(PO['dome']); P('the clear ball over the eye', 'record.eye.dome')
    # the soft ring of skin on the orbit's margin (form.orbit_roll): record.skeleton.eye.rim = how high it stands (x eye radius), rim_low = the share of that under the eye
    for k_ in ('rim', 'rim_low'):
        if get(E, k_, None, need=False) is not None: out['eye'][k_] = float(E[k_]); P('ring of skin round the eye', 'record.skeleton.eye.rim, rim_low')
    # the eye's aim, degrees: skeleton.eye.aim {up, fwd} when a record carries a measured one. Else the elevation of
    # skeleton.eye.gaze where a record states its own (the stand-in GAZE_UNMEASURED on most records is no measurement, and
    # the sign of its x is not settled between the old builder and the scans, so only the elevation is read). Else the
    # form's rule: the skin ring's facing less the scans' offset (form.AIM_BELOW_SKIN).
    aim = get(E, 'aim', None, need=False); gz = get(E, 'gaze', None, need=False)
    if isinstance(aim, dict) and (aim.get('up') is not None or aim.get('fwd') is not None):
        out['eye']['aim'] = dict(up=aim.get('up'), fwd=aim.get('fwd')); out['eye']['aim_source'] = 'record skeleton.eye.aim'
        P('eye aim', 'record.skeleton.eye.aim (up, fwd; degrees)')
    elif gz is not None and [round(float(v), 3) for v in gz] != GAZE_UNMEASURED:
        g = np.array(gz, float); out['eye']['aim'] = dict(up=float(np.degrees(np.arcsin(g[1] / np.linalg.norm(g)))), fwd=None)
        out['eye']['aim_source'] = 'elevation from record skeleton.eye.gaze; forward angle from the skin ring (DEFAULT)'
        P('eye aim (elevation)', 'record.skeleton.eye.gaze (a stated gaze, not the unmeasured stand-in)')
    else: DEFAULTS.append(dict(input='skeleton.eye.aim', source='DEFAULT', value='skin ring facing - 7.5 deg, kept in the scan range (form.AIM_BELOW_SKIN, AIM_UP, AIM_FWD)'))
    # the globe (cage.eye.optics): axial = axial length / diameter (the front is the flattened side), lens_ED and pupil_ED =
    # lens and pupil diameter / globe diameter. Species measured them on the scans (gapfill eye_r2: axial 0.61-0.78); a
    # record without them gets the pooled medians of those 31 fills
    for k_, v_ in (('axial', EYE_AXIAL), ('lens_ED', EYE_LENS_ED), ('pupil_ED', EYE_PUPIL_ED)): out['eye'][k_] = float(dget(E, k_, v_, 'skeleton.eye'))
    out['eye']['silver'] = float(get(R, 'paint.eye.silver', EYE_SILVER, need=False, where=''))
    out['eye']['look'] = eye_look(R, out['eye']['iris']); out['eye']['ball'] = hex_rgb(get(R, 'paint.eye.ball', EYE_BALL, need=False, where=''))
    out['eye']['pupil_rgb'] = hex_rgb(get(R, 'paint.eye.pupil', EYE_PUPIL, need=False, where=''))
    out['eye']['paint_source'] = eye_paint_source(R)
    if out['eye']['paint_source'] != 'record': DEFAULTS.append(dict(input='paint.eye', source='UNMEASURED', value=out['eye']['paint_source']))
    P('iris and pupil look', 'record.paint.eye.look (iris designer fields) over paint.eye.iris, iris_ring, ball')
    P('globe, lens, pupil', 'record.skeleton.eye.axial, lens_ED, pupil_ED (x globe diameter = 2 orbitR)'); P('iris shine', 'record.paint.eye.silver (mirror share of the iris)')
    # the skin ring's own target (checks EA1) may be stated by a record that has a same-genus scan
    su = get(E, 'skin_up', None, need=False)
    if su is not None: out['eye']['skin_up'] = float(su); P('skin facing round the eye (EA1 target)', 'record.skeleton.eye.skin_up (degrees)')
    else: DEFAULTS.append(dict(input='skeleton.eye.skin_up', source='DEFAULT', value='scan line from eye height (checks.EA1_LINE)'))
    seam = np.array(get(R, 'mouth.seam')) * f
    out['mouth'] = dict(line=seam.tolist(), maxilla_h=float(get(R, 'mouth.maxilla_h', 0.18 * (seam[-1, 0] - seam[0, 0]) + 0.012, need=False)),
                        grown=float(get(R, 'mouth.grown', 0.0, need=False)), plate_edge=float(get(R, 'mouth.plate_edge', 1.0, need=False)), chin=float(get(R, 'mouth.chin', 1.0, need=False)), maxilla_show=float(get(R, 'mouth.maxilla_show', 1.0, need=False)), plate=float(get(R, 'mouth.plate', 0.0, need=False)), plate_end=get(R, 'mouth.plate_end', None, need=False), lower_lip=get(R, 'mouth.lower_lip', None, need=False), soft=float(get(R, 'mouth.soft', 0.0, need=False)), dark=float(get(R, 'mouth.dark', 0.0, need=False)), pout=float(get(R, 'mouth.pout', 0.0, need=False)), lead=float(get(R, 'mouth.lead', 0.0, need=False)))      # how much of the maxilla's edge shows through the skin (1 = a snapper's bare bone; a clownfish's lies under thick skin)
    P('mouth cleft + maxilla', 'record.mouth.seam')
    # mouth.loops: how many loops of skin the cage lays between the lips and the head's first whole ring, at least (without it as many as the head has rings in front of that one). A mouth at the end of a
    # pout has few rings before it and a whole tube to cover
    if get(R, 'mouth.loops', None, need=False): out['mouth']['loops'] = int(R['mouth']['loops']); P('loops round the mouth', 'record.mouth.loops')
    # the inside of the mouth: its tissue colours (blender/interior.py) and the jaws' own teeth (cage/teeth.py)
    out['mouth_paint'] = {k_: srgb_to_lin(hex_rgb(get(R, f'paint.{k_}', v_, need=False))).tolist()
                          for k_, v_ in (('mouth', MOUTH_LINING), ('gill', GILL_FILAMENT), ('teeth', TOOTH))}
    P('mouth lining, gill filaments, tooth ivory', 'record.paint.mouth, paint.gill, paint.teeth (hex)')
    out['dentition'] = dict(f=f, **{k_: R.get(k_) for k_ in ('teeth', 'mouth', 'lips', 'jaw')}); P('teeth', 'record.teeth.jaws (rows and canines of each jaw)')
    # lips (old cage MOUTH_LIPS, "lips by form"): a band of skin along the mouth line is the two lips. Its height off the mouth line,
    # [at the tip, at the corner], is record lips.thick.up / lo; how far the lip's crest stands out of the skin is lips.upRoll.out / lowRoll.out
    LP = R.get('lips') or {}; TH = LP.get('thick') or {}; mlen = float(np.linalg.norm(seam[-1] - seam[0]))
    def lip_h(k):
        a = TH.get(k)
        if isinstance(a, (list, tuple)) and len(a) == 2: return [float(a[0]) * f, float(a[1]) * f]
        v = 2.5 * float(LP['lipR']) * f if LP.get('lipR') else LIP_H * mlen
        DEFAULTS.append(dict(input=f'lips.thick.{k}', source='DEFAULT', value='2.5 x lips.lipR' if LP.get('lipR') else f'{LIP_H} x mouth length')); return [v, LIP_TAPER * v]
    def lip_out(k, h):
        v = (LP.get(k) or {}).get('out')
        if v is not None: return float(v) * f
        DEFAULTS.append(dict(input=f'lips.{k}.out', source='DEFAULT', value=f'{LIP_OUT} x lip height')); return LIP_OUT * h[0]
    up, lo = lip_h('up'), lip_h('lo')
    out['lips'] = dict(up=up, lo=lo, out_up=lip_out('upRoll', up), out_lo=lip_out('lowRoll', lo))
    # lips.tall: how tall a lip may be, as a share of the closed mouth's length over the skin (one side, tip to corner). A small mouth at the end of a pout has lips taller than it is long, a thick ring round
    # a short slit (boxfish, cowfish, head-on); without the word no lip is taller than form.LIP_H_CAP of the mouth's length seen from the side
    if LP.get('tall') is not None: out['lips']['tall'] = float(LP['tall']); P('lips taller than the mouth is long', 'record.lips.tall')
    # the rictal fold behind the mouth corner: its radius (record mouth.rictalFold.r), where the two lips' ends run together
    rf = (get(R, 'mouth.rictalFold', None, need=False) or {}).get('r')
    if rf: out['lips']['rictal_r'] = float(rf) * f; P('rictal fold', 'record.mouth.rictalFold.r')
    else: DEFAULTS.append(dict(input='mouth.rictalFold.r', source='DEFAULT', value='0.35 x the lower lip height at the corner (form.RICTAL_R)'))
    P('lips', 'record.lips.thick up/lo (height off the mouth line, tip and corner), lips.upRoll.out / lowRoll.out (crest)')
    # nostrils: record nostrilA / nostrilP {u, y, r, depth, rim} in the side view (the anterior and posterior opening of each side)
    out['nostrils'] = [dict(x=float(n_['u']) * f, y=float(n_['y']) * f, r=float(n_['r']) * f, depth=float(n_.get('depth', n_['r'])) * f, rim=float(n_.get('rim', 0.0)) * f)
                       for n_ in (R.get('nostrilA'), R.get('nostrilP')) if isinstance(n_, dict) and n_.get('r')]
    if out['nostrils']: P('nostrils', 'record.nostrilA / nostrilP u, y, r, depth, rim')
    G = R['skeleton']['gills']
    margin = [[a * f, b * f] for a, b in G['opercle']['margin']]
    if margin[0][1] < margin[-1][1]: margin = margin[::-1]      # (top first, whichever way it was traced)
    sub = [[p[0] * f, p[1] * f] for p in dget(G, 'subopercle', [], 'skeleton.gills')]
    # the head ends at the cover's rear edge (that is what head length, gill.u, is measured to): a drafted cover that stops short of it left the slit in the
    # middle of the head (angelfish 3 % SL, 23 Dec). Its rear part is carried back to it, its front, on the preopercle, stays
    short = float(get(R, 'gill.u')) * f - max(p[0] for p in margin)
    if short > COVER_SHORT:
        x0_, x1_ = max(p[0] * f for p in G['preopercle']), max(p[0] for p in margin); go = lambda p: [p[0] + short * min(max((p[0] - x0_) / max(x1_ - x0_, 1e-6), 0.0), 1.0), p[1]]; margin, sub = [go(p) for p in margin], [go(p) for p in sub]
        P('opercle rear edge', f'carried back {100 * short:.1f} % SL to record.gill.u (the measured head length)')
    if sub and math.dist(sub[0], margin[-1]) < math.dist(sub[-1], margin[-1]): sub = sub[::-1]   # either order: walk away from the margin
    sub = sub[::-1]
    # cover free edge, side part: opercle margin, then the subopercle down to the cover's lower corner, where it turns to run
    # more forward than down. The forward part is the ventral margin (it scrambled a y-sorted rear edge; and on a deep belly
    # the subopercle's lowest point is its front end, not the corner)
    k = next((m for m in range(1, len(sub) - 1) if sub[m + 1][0] - sub[m][0] < -abs(sub[m + 1][1] - sub[m][1])), len(sub) - 1)
    # in the order it was traced, never sorted by height: a sweeper's edge runs all but level under its cheek and climbs a little to its front end, and sorted it jumped to and fro (a sliver of the gill's lining
    # stood in sight at its throat, 29 Dec)
    rear = margin + [p for p in sub[:k + 1] if p[1] < margin[-1][1]]
    preop = [[p[0] * f, p[1] * f] for p in G['preopercle']]
    # the cover's step when the record gives none: 0.6 % SL, and no more than COVER_STEP_HW of the head's half-width at the cover's
    # rear edge (a bone plate is thin against the head it lies on)
    hw_c = float(np.interp(np.mean([p[0] for p in rear]), *zip(*out['outline']['hw'])))
    out['cover'] = dict(rear=rear, preop=preop, step=float(get(R, 'skeleton.gills.step', min(0.006, COVER_STEP_HW * hw_c) / f, need=False)) * f)
    nt = G.get('preopercle_notch')      # a snapper's preopercle has a notch in its rear edge that takes the knob of the bone behind it
    sh = get(R, 'skeleton.gills.show', None, need=False)
    if sh is not None: out['cover']['show'] = [float(v) for v in sh]; P('gill cover and preopercle edges', 'record.skeleton.gills.show: how plainly each stands under the skin, 1 = a snapper\'s')
    if nt: out['cover']['preop_notch'] = dict(at=[nt['at'][0] * f, nt['at'][1] * f], depth=nt['depth'] * f, width=nt['width'] * f); P('preopercle notch', 'record.skeleton.gills.preopercle_notch')
    # the slit's ring is taken from the whole free edge, ventral margin too: from the side part alone it fell one ring
    # further back on deep bodies, where the flap crossed the body skin
    out['cover']['edge_all'] = margin + [p for p in sub if p[1] < margin[-1][1]]
    P('opercle plate', 'record.skeleton.gills.opercle.margin + subopercle (to the lower corner)'); P('preopercle plate', 'record.skeleton.gills.preopercle')
    # under the head the free edge runs on forward (subopercle, interopercle, branchiostegal membrane) and ends on the
    # isthmus at the interopercle's front end: the apex of the gill V
    io = [p[0] * f for p in dget(G, 'interopercle', [], 'skeleton.gills')]
    out['cover']['apex_x'] = min(io) if io else None
    if io: P('gill V: apex', 'record.skeleton.gills.interopercle (front end)')
    # branchiostegal fan {n, th0, dth}: ray k ends at angle th0 + k dth round the section (degrees, 0 = flank, -90 = ventral
    # midline; the section scaled to its half-width). The first ray is the membrane's inner end: 90 + th0 is the isthmus
    # half-angle. The last ray is where the membrane starts under the cover. (t0, dt, u1, du lie inside the head: not used.)
    BS = dget(G, 'branchiostegals', {}, 'skeleton.gills')
    th0, dth, nbs = (float(dget(BS, k_, v_, 'skeleton.gills.branchiostegals')) for k_, v_ in (('th0', -70), ('dth', 9), ('n', 6)))
    out['cover']['isthmus_deg'] = float(np.clip(90 + th0, 5, 45)); out['cover']['membrane_top_deg'] = float(min(-th0 - (nbs - 1) * dth, 80))
    P('gill V: isthmus and membrane angles', 'record.skeleton.gills.branchiostegals th0, dth, n')
    # lower jaw from below: the ramus runs between the dentary line (outer) and the mandible's lower edge (inner), [x, y, z]
    J = R.get('jaw') or {}; dn, lo = J.get('dentary'), J.get('mandibleLow')
    out['jaw'] = dict(dentary=[[v * f for v in p] for p in dn] if dn else None, low=[[v * f for v in p] for p in lo] if lo else None)
    if not dn: DEFAULTS.append(dict(input='jaw.dentary', source='DEFAULT', value='mouth tip to jaw joint, on the skin'))
    if not lo: DEFAULTS.append(dict(input='jaw.mandibleLow', source='DEFAULT', value='half the dentary width, meeting at the chin'))
    if not io: DEFAULTS.append(dict(input='skeleton.gills.interopercle (apex of the gill V)', source='DEFAULT', value='jaw joint x'))
    if dn: P('lower-jaw V (rami)', 'record.jaw.dentary + jaw.mandibleLow')
    # the upper jaw's linkage (pose_head.py, EXP-HEAD-1): the record's own lines in record units, read there
    out['head_raw'] = dict(outline=dict(end=SL, top=O['top'], bot=O['bot']), mouth=dict(seam=get(R, 'mouth.seam'), open=(R.get('mouth') or {}).get('open')), jaw=J, lips=R.get('lips') or {})
    if J.get('maxilla') and J.get('maxKnob'): P('upper jaw linkage (maxilla, premaxilla)', 'record.jaw.maxilla, maxKnob, premax, premaxAsc, linkage')
    else: DEFAULTS.append(dict(input='jaw.maxilla, jaw.maxKnob', source='DEFAULT', value='no upper jaw linkage: the upper lip stays with the skull'))
    out['gill_u'] = float(get(R, 'gill.u')) * f
    hs_ = get(R, 'skeleton.horns', None, need=False)      # horns and spines (horns.py: line [[u, y, z], ...], r, blend, in record units)
    if hs_:
        out['horns'] = {k_: dict(line=[[v * f for v in p] for p in h_['line']], r=[v * f for v in h_['r']], blend=h_['blend'] * f if h_.get('blend') is not None else None) for k_, h_ in hs_.items()}
        P('horns and spines', 'record.skeleton.horns: ' + ', '.join(hs_))
    # jaw joint (quadrate-articular) and opercle hinge: the pivots for the gape and gill-flare poses
    xr, yr = seam[-1]; ml_ = seam[-1, 0] - seam[0, 0]
    jj = get(R, 'skeleton.jawJoint', None, need=False)
    if jj is not None:
        # the jaw hangs behind the mouth's corner, on every fish: a joint in front of it is a skeleton's from before the mouth was measured (flashlight fish,
        # glassy sweeper: the joint at 0.45 and 0.72 of the way from the tip to the corner read off a photo; the jaw turned about a point between its own lips and drove the lower lip's inside out through the chin)
        J_ = np.array([jj[0] * f, jj[1] * f]); tip_, cor_ = np.array(seam[0][:2], float), np.array(seam[-1][:2], float); L_ = float(np.linalg.norm(cor_ - tip_)); u_ = (cor_ - tip_) / L_
        if (J_ - tip_) @ u_ >= JOINT_FRONT * L_: out['jaw_joint'] = J_.tolist(); P('jaw joint', 'record.skeleton.jawJoint')
        else:
            out['jaw_joint'] = (tip_ + (1 + JOINT_PAST) * L_ * u_).tolist(); out['joint_set'] = True
            DEFAULTS.append(dict(input='skeleton.jawJoint', source='DEFAULT', value=f'the record has it in front of the mouth\'s corner: set {JOINT_PAST} mouth lengths behind it, along the mouth line'))
    else:
        out['jaw_joint'] = [float(xr + 0.3 * ml_), float(yr - 0.15 * ml_)]
        DEFAULTS.append(dict(input='skeleton.jawJoint', source='DEFAULT', value='behind and below the rictus (0.3, -0.15 mouth lengths)'))
    # throat (hyoid) bar: the ceratohyal-epihyal from the hypohyal (front, behind the chin, between the jaw's rami) back to its
    # rear end, where the interhyal hangs it from the suspensorium inside the cover. It is the floor of the mouth: when the jaw
    # drops, the bar turns down about its rear end and carries the throat with it (rig.py bone 'hyoid', pose.hyoid_weights)
    hy = get(G, 'hyoid', None, need=False); hh = get(G, 'hypohyal', None, need=False)
    if hy:
        hy_ = [[p[0] * f, p[1] * f] for p in hy]; rear_ = max(hy_, key=lambda p: p[0])
        front_ = [hh[0] * f, hh[1] * f] if hh else min(hy_, key=lambda p: p[0])
        out['hyoid'] = dict(pivot=rear_, front=front_)
        P('throat (hyoid) bone', 'record.skeleton.gills.hyoid (rear end: the interhyal pivot) + hypohyal (front)')
    else:
        lo_ = min(preop, key=lambda p: p[1]); jj_ = out['jaw_joint']
        out['hyoid'] = dict(pivot=[float(lo_[0]), float(lo_[1])], front=[float(jj_[0] - 0.6 * (jj_[0] - seam[0, 0])), float(jj_[1])])
        DEFAULTS.append(dict(input='skeleton.gills.hyoid', source='DEFAULT', value='pivot at the preopercle lower corner, front 0.6 of the way from jaw joint to mouth tip'))
    sd = get(R, 'jaw.linkage.hyoid', None, need=False)
    if sd is not None:      # the bar's peak turn in a suction strike (head_clip.reach); the gape alone uses the jaw tie
        out['hyoid']['suction_deg'] = float(sd); P('hyoid suction turn', 'record.jaw.linkage.hyoid')
    sk = get(R, 'jaw.linkage.skull', None, need=False)
    if sk is not None: out['skull_deg'] = float(sk); P('head lift in a strike', 'record.jaw.linkage.skull')      # head_clip.reach
    cv = get(R, 'jaw.linkage.cover', None, need=False)
    if cv is not None: out['flare_deg'] = float(cv); P('gill cover swing', 'record.jaw.linkage.cover')      # pose.flare_of
    hg = get(G, 'opercle.hinge', None, need=False)
    if hg is not None: out['opercle_hinge'] = [hg[0] * f, hg[1] * f]; P('opercle hinge', 'record.skeleton.gills.opercle.hinge')
    else:
        top_ = max(preop, key=lambda p: p[1]); out['opercle_hinge'] = [float(top_[0]), float(top_[1])]
        DEFAULTS.append(dict(input='skeleton.gills.opercle.hinge', source='DEFAULT', value='top of the preopercle margin'))
    # the maxilla: the knob its head turns about and its line (side view), for the corner's swing test (pose.maxilla_swing)
    mk, mx = J.get('maxKnob'), J.get('maxilla')
    if mk and mx:
        out['maxilla'] = dict(knob=[mk[0] * f, mk[1] * f], line=sorted([p[0] * f, p[1] * f] for p in mx))
        P('maxilla knob and line (swing over the mouth corner)', 'record.jaw.maxKnob + jaw.maxilla')
    gp = get(R, 'jaw.linkage.gape', None, need=False)
    if gp is not None: out['gape_deg'] = float(gp); P('real gape (deg)', 'record.jaw.linkage.gape')
    else:
        out['gape_deg'] = 30.0; DEFAULTS.append(dict(input='jaw.linkage.gape', source='DEFAULT', value=30))
    # a small mouth at the end of a tube whose upper jaw does not slide (boxfish, cowfish) opens as a round hole (mouth_system.Round): narrow = how much narrower the open mouth is than the shut one, lift = how far
    # the upper lip goes up, as a share of the opening, roll = how deep the edge of the open lips rolls in, as a share of half the mouth's width
    rd = {k: float(v) for k, v in (get(R, 'jaw.linkage.round', None, need=False) or {}).items() if not k.startswith('_')}
    if rd:
        if set(rd) - {'roll'} != {'narrow', 'lift'} or not (0 <= rd['narrow'] <= .7 and 0 <= rd['lift'] <= 1 and 0 <= rd.get('roll', 0) <= 1): raise ValueError(f'jaw.linkage.round says narrow (0 .. .7), lift (0 .. 1) and, if its lips roll in, roll (0 .. 1), not {rd}')
        out['mouth']['round'] = rd; P('a mouth that opens round', 'record.jaw.linkage.round')
    M = R['skeleton']['median']; fins = {}
    # a traced fin carries its free edge (ray tips, first ray to last, record units): the card's rays end on it, so the
    # fin's side silhouette is the photo's, not one guessed from heights and a lean (SIL1, Gary 27 Nov)
    fin_edge = lambda m: sc(m['edge']) if isinstance(m, dict) and m.get('edge') else None
    def fin_elements(m):
        # h lists every element of the fin, front to back, spines first (record h counts the spines: d1 h == spines), so the
        # ray count is len(h) and the first `spines` of them are spines. The membrane dips between spine tips by `notch`, a
        # share of the spine length (record skeleton.median.<fin>.notch when traced; SPINE_NOTCH otherwise)
        sp = int(dget(m, 'spines', 0, 'skeleton.median.<fin>'))
        return dict(rays=len(m['h']), spines=sp, notch=float(dget(m, 'notch', SPINE_NOTCH, 'skeleton.median.<fin>')) if sp else 0.0, foot=(m.get('baseBand') or {}).get('w'), fold=m.get('fold'), rays_show=m.get('rays_show'), saw=m.get('saw'), first=m.get('first'), last=m.get('last'), corners=[fin_edge(m)[i] for i in m.get('corners') or ()] if m.get('edge') else None)      # (corners: the points of its edge where it turns sharply, as read on living ones (species_tracer/living.py); foot: the share of its rays the body's flesh and scaled skin run out on them, record baseBand.w; cage/fin_foot.py FOOT_HIGH where it was not read)
    med = []
    for key, top in (('d1', True), ('d2', True), ('an', False)):
        if key in M:
            m = M[key]; med.append(dict(name={'d1': 'dorsal1', 'd2': 'dorsal2', 'an': 'anal'}[key], base=[m['u'][0] * f, m['u'][1] * f],
                                        h=[v * f for v in m['h']], lean=dget(m, 'lean', [35, 55], 'skeleton.median.<fin>'), top=top,
                                        edge=fin_edge(m), **fin_elements(m)))
            P(f'fin {key}', f'record.skeleton.median.{key} ' + ('(u, edge traced: ray tips on the free edge, spines)' if 'edge' in m else '(u, h, lean, spines)'))
    if 'd' in M:  # single dorsal fin records
        m = M['d']; med.append(dict(name='dorsal', base=[m['u'][0] * f, m['u'][1] * f], h=[v * f for v in m['h']], lean=dget(m, 'lean', [35, 55], 'skeleton.median.<fin>'), top=True, edge=fin_edge(m), **fin_elements(m)))
    fins['median'] = med
    C = M['caudal']
    fins['caudal'] = dict(x=dget(dget(C, 'proc', {}, 'skeleton.median.caudal'), 'uUp', SL, 'skeleton.median.caudal.proc') * f, len=C['len'] * f, spread=C['spread'], outline=C['outline'] if 'outline' in C else caudal_outline(C['round']), rays=dget(C, 'n', 17, 'skeleton.median.caudal'), edge=fin_edge(C), first=C.get('first'), last=C.get('last'), lobes=C.get('lobes'))
    P('caudal fin', 'record.skeleton.median.caudal ' + ('(proc.uUp, edge traced: ray tips upper lobe to lower lobe)' if C.get('edge') else '(proc.uUp, len, spread deg, outline; else outline from caudal.round)'))
    PE = R['skeleton']['pectoral']
    fins['pectoral'] = dict(x=PE['base']['u'] * f, y=PE['base']['y'] * f, len=PE['length'], span=[s * f for s in dget(PE, 'span', [3, -3], 'skeleton.pectoral')],
                            sweep=dget(PE, 'sweep', [20, -30], 'skeleton.pectoral'), out=dget(PE, 'out', 30, 'skeleton.pectoral'), prof=dget(PE, 'prof', [[0, 1], [1, 0.4]], 'skeleton.pectoral'), rays=dget(PE, 'rays', 14, 'skeleton.pectoral'),
                            edge=fin_edge(PE), first=PE.get('first'), last=PE.get('last'), base_line=sc(PE['base_line']) if PE.get('edge') and PE.get('base_line') else None)
    fins['pectoral']['fan'] = 90.0 + fins['pectoral']['sweep'][0]    # rest angle from its base (drawn down the flank) to its first ray (sweep: deg above the body axis)
    fins['pectoral']['rest'] = True      # posed at rest on the flank by the fleshy-base rule (fins.paired_sheet; critic loop round 2: the pectorals only)
    if not fins['pectoral']['edge']:
        # an untraced pectoral is built by the same sheet builder as a traced one (critic loop round 2: the old guessed card
        # stood its specimen's erect fan out from the flank at the record's out angle, ears in the front view): its outline
        # is drawn from the record's own fields, one ray per record ray from its root on the base (base + span, top root
        # first) at its sweep angle (first ray sweep[0] above the body axis, last sweep[1]) and length (length x prof)
        ot = np.asarray(out['outline']['top'], float); ob = np.asarray(out['outline']['bot'], float); px = fins['pectoral']['x']
        fins['pectoral'].update(synth_pectoral(fins['pectoral'], lambda x: np.interp(x, ot[:, 0], ot[:, 1]), lambda x: np.interp(x, ob[:, 0], ob[:, 1])))
        fins['pectoral']['fan'] = 90.0 + fins['pectoral']['sweep_rest'][0]      # the rest pose is the drawn one: the fold leaves it as drawn
    if PE.get('open'):      # held open and never folded back (a fish that rows with its side fins): degrees off the fish's side plane (fins.paired_sheet); its outline is the spread fan's
        fins['pectoral']['open'] = float(PE['open'])
        if fins['pectoral'].get('edge_open'): fins['pectoral']['edge'] = fins['pectoral']['edge_open']
        P('side fins held open', 'record.skeleton.pectoral.open (deg)')
    P('pectoral fin', 'record.skeleton.pectoral ' + ('(edge + base_line traced: side-view outline root to root; out)' if not fins['pectoral'].get('synth') else '(base, length (SL), span, sweep, out, prof: outline drawn from them, record.synth_pectoral)'))
    if 'pelvic' in R['skeleton']:            # puffers, porcupinefish, filefish have no pelvic fins (anatomy, not a gap)
        PV = R['skeleton']['pelvic']
        fins['pelvic'] = dict(x=PV['base']['u'] * f, y=PV['base']['y'] * f, len=PV['length'], sweep=dget(PV, 'sweep', [40, -10], 'skeleton.pelvic'), out=dget(PV, 'out', 30, 'skeleton.pelvic'),
                              prof=dget(PV, 'prof', [[0, 1], [1, 0.6]], 'skeleton.pelvic'), rays=dget(PV, 'rays', 6, 'skeleton.pelvic') + dget(PV, 'spines', 0, 'skeleton.pelvic'),
                              edge=fin_edge(PV), first=PV.get('first'), last=PV.get('last'), base_line=sc(PV['base_line']) if PV.get('edge') and PV.get('base_line') else None)
        fins['pelvic']['fan'] = float(fins['pelvic']['sweep'][0])   # rest angle from its base (drawn along the belly) to its first ray (sweep: deg below the body axis)
        P('pelvic fin', 'record.skeleton.pelvic ' + ('(edge + base_line traced: side-view outline root to root; out)' if fins['pelvic']['edge'] else '(base, length (SL), sweep, out, prof)'))
    else: P('pelvic fin', 'absent in record.skeleton (no pelvic fins)')
    for key, PF in (('pectoral', PE), ('pelvic', R['skeleton'].get('pelvic'))):
        if key in fins and isinstance(PF.get('baseBand'), dict) and PF['baseBand'].get('w'): fins[key]['base_w'] = float(PF['baseBand']['w'])
    out['fins'] = fins
    S = R.get('scales', {})
    # pored scales: older records hold them at scales.lateral_line, grown ones at scales.grow.lateral_line, as a [lo, hi]
    # list or a {value: ...} block (the list form was missed: trevally fell back to the rows ESTIMATE, scales 25 % small)
    pv = lambda v: v.get('value') if isinstance(v, dict) else v
    ll = pv(get(S, 'lateral_line.pored_scales', None, need=False)) or pv(get(S, 'grow.lateral_line.pored_scales', None, need=False))
    # the scales from the cover to the tail, where they were counted: a lateral line that stops half way (damselfish) or counts every second scale (groupers) has fewer pores than
    # the fish has scales, and read as the whole row it drew them up to twice too large (clownfish, peacock grouper)
    ll = pv(get(S, 'grow.lateral_series.value', None, need=False)) or ll
    rows = float(np.mean(ll)) if ll else float(dget(S, 'rows', 60, 'scales'))
    naked = 'naked' in str(get(S, 'grow.type_body.value', '', need=False))
    if naked: rows = 0.0                     # naked skin (blennies): no scale relief
    elif rows <= 0:                          # record: 0 = "none or too small to count" on a scaled body -> minute scales
        rows = 150.0; DEFAULTS.append(dict(input='scales.rows', source='DEFAULT', value=150, note='scaled body with rows 0: minute scales'))
    if not (get(S, 'll_frac', None, need=False) or get(S, 'grow.lateral_line.ll_frac', None, need=False)):
        DEFAULTS.append(dict(input='scales.grow.lateral_line.ll_frac', source='DEFAULT', value=LL_FRAC))
    out['scales'] = dict(lateral_line=rows, ll_frac=float(get(S, 'll_frac', None, need=False) or get(S, 'grow.lateral_line.ll_frac', None, need=False) or LL_FRAC),
                         type=get(S, 'grow.type_body.value', get(S, 'type', 'ctenoid', need=False), need=False),
                         touch=get(S, 'grow.touch.value', None, need=False), show=float(get(S, 'show', None, need=False) or 1.0))      # show: how plainly this species' scales read at arm's length (1 = as a snapper's)
    if get(S, 'grow.lateral_line.path_SL', None, need=False): out['scales']['ll_path'] = [[float(v) for v in q] for q in S['grow']['lateral_line']['path_SL']]      # the line's own course (maps.line_off)
    # where the head is scaled: 1, only its upper half 0.5, or bare 0 (record scales.grow.regions; a wrasse's whole head is bare skin, and until 25 Dec every head was drawn scaled)
    kind = lambda v: 0.0 if str(v).lower().startswith('naked') else 0.5 if 'upper' in str(v).lower() else 1.0
    if get(S, 'net', None, need=False) is not None: out['scales']['net'] = float(S['net'])          # (how plainly the pigment draws them; unset: as plainly as they stand up)
    if get(S, 'grain', None, need=False) is not None: out['scales']['grain'] = float(S['grain'])          # (a fish without scales: how long the scale would be whose fine grain its skin has, maps.scale_step)
    # raised grains all over a skin without scales (a cowfish's; record scales.granules): size (SL, one grain to the next), high (x a scale's height), pale (how much more light their tops give back)
    gr_ = {k: float(v) for k, v in (get(S, 'granules', None, need=False) or {}).items() if not k.startswith('_')}; bad = set(gr_) - {'size', 'high', 'pale'}
    if bad or (gr_ and 'size' not in gr_): raise ValueError(f'scales.granules says size, high and pale, not {sorted(bad) or "no size"}')
    if gr_: out['scales']['granules'] = gr_
    if get(S, 'nape', None, need=False) is not None: out['scales']['nape'] = float(S['nape'])          # (maps.scaled_from)
    out['scales']['head'] = {k: kind(get(S, 'grow.regions.' + k, 'scaled', need=False)) for k in ('cheek', 'opercle', 'nape')}
    # ... and how those scales are laid (record scales.head: show, front, size, rim; maps.py): what the record leaves out the maker decides
    hd_ = {k: v for k, v in (get(S, 'head', None, need=False) or {}).items() if not k.startswith('_')}; bad = set(hd_) - set(HEAD_SCALES)
    if bad: raise ValueError(f'unknown scales.head key(s) {sorted(bad)}; known: {HEAD_SCALES}')
    out['scales']['head'].update({k: [float(q) for q in v] if isinstance(v, (list, tuple)) else float(v) for k, v in hd_.items()})
    sc_ = get(R, 'skeleton.scutes', None, need=False)      # a jack's row of plates (maps.scutes): from u to u, count of them, h = half the largest one's height (outline units)
    if sc_: out['scales']['scutes'] = dict(s=[float(u) * f for u in sc_['u']], n=int(sc_['count']), high_SL=2 * float(sc_['h']) * f)
    P('scale height (UV)', 'record.scales lateral_series (else lateral_line pored_scales, else scales.rows)')
    G0 = R['paint']['ground']; sh = dget(G0, 'shade', {}, 'paint.ground')
    back = cells_rgb(G0['back'], dget(sh, 'back_L', None, 'paint.ground.shade')); belly = cells_rgb(G0['belly'], dget(sh, 'belly_L', None, 'paint.ground.shade'))
    # a measured colour (paint.ground.<zone>.lab, CIE Lab of white-balanced strobe photos) wins over the cells' hue: the cell mix
    # only guesses chroma (trevally back X 0.9 composites to b* 55, the photos' brassy back is b* ~10)
    for z in ('back', 'belly'):
        lab = G0[z].get('lab') if isinstance(G0[z], dict) else None
        if lab: c = lab_to_lin(lab); (back if z == 'back' else belly)[:] = c

    flank = (np.array(back) * 0.45 + np.array(belly) * 0.55).tolist()
    fin_ic = get(R, 'paint.fins.all.cells.ic', None, need=False)
    fin = srgb_to_lin(hex_rgb(fin_ic)).tolist() if fin_ic else back
    # each fin's own colour (record paint.fins.<fin>.lab, a measured white-balanced photo colour, CIE Lab), else fins.all, else the back.
    # One colour for every fin left a trevally's dark pectoral as pale as its back (value board 29 Nov)
    FI = get(R, 'paint.fins', {}, need=False) or {}
    def _fin_rgb(k):
        f = FI.get(k) if isinstance(FI.get(k), dict) else None
        # (only a measured lab: the fin cells blocks in the records are one generic stand-in copied to every board fish, Paint handover 2b)
        return np.asarray(lab_to_lin(f['lab']), float).tolist() if f and f.get('lab') else None
    fins_rgb = {}; fins_see = {}; fins_margin = {}; fins_tip = {}; fins_web = {}; fins_lead = {}; fins_film = {}; fins_ray_film = {}; fins_split = {}; fins_fringe = {}; fins_worn = {}; fins_hem = {}; fins_ray = {}; fins_root = {}; fins_foot = {}; fins_own_hue = []; fins_wedge = {}; fins_heart = {}
    for mk, rk in (('caudal', ('caudal',)), ('dorsal1', ('dorsal1', 'dorsal')), ('dorsal2', ('dorsal2', 'dorsal')), ('anal', ('anal',)),
                   ('pectoral', ('pectoral',)), ('pelvic', ('pelvic',))):
        c_ = next((v for v in (_fin_rgb(k) for k in rk) if v is not None), None)
        if c_ is not None: fins_rgb[mk] = c_
        # a measured fin colour is the colour SEEN in the photos (the fin over whatever lay behind it): the fin lets light through only where
        # the record says so (paint.fins.<fin>.translucent, read over open water / black). Round 6: every fin was a 40 % see-through film
        # (fins.FIN_SEE), so the bluefin's measured blue fins went near-white/lavender over the light water (export r19 item 5)
        if c_ is not None:
            f_ = next((FI[k] for k in rk if isinstance(FI.get(k), dict) and FI[k].get('lab')), {})
            fins_see[mk] = bool(f_.get('translucent', False))
        # how much of the fin's pigment stands in the thin skin between the rays, share of what a ray holds (read ray against web in a photo; the fin's own, or paint.fins.all's)
        web = next((FI[k]['web'] for k in rk + ('all',) if isinstance(FI.get(k), dict) and FI[k].get('web') is not None), None)
        if web is not None: fins_web[mk] = float(web)
        tip = next((FI[k]['tip_lab'] for k in rk if isinstance(FI.get(k), dict) and FI[k].get('tip_lab')), None)      # the colour the fin turns to toward its free edge
        if tip: fins_tip[mk] = np.asarray(lab_to_lin(tip), float).tolist()
        # rims along the free edge, from the edge inward: [{w: SL, lab, alpha}] (a clownfish fin: a clear rim, then a black band; fins.py)
        rim = next((FI[k]['rims'] for k in rk if isinstance(FI.get(k), dict) and FI[k].get('rims')), None)
        if rim: fins_margin[mk] = [dict(w=float(r_['w']), rgb=np.asarray(lab_to_lin(r_['lab']), float).tolist(), alpha=float(r_.get('alpha', 1.0))) for r_ in rim]
        # bands along the fin's outermost ray, from its front edge inward: [{w: SL, lab}] (a moon wrasse's tail: each lobe red inside a blue edge, the yellow between them; fins.py)
        led = next((FI[k]['lead'] for k in rk if isinstance(FI.get(k), dict) and FI[k].get('lead')), None)
        if led: fins_lead[mk] = [dict(w=float(r_['w']), rgb=np.asarray(lab_to_lin(r_['lab']), float).tolist(), soft=float(r_.get('soft', 0.002)), **({'to': float(r_['to'])} if r_.get('to') else {})) for r_ in led]      # (soft: SL over which the band ends; to: how far up the ray it has run out)
        # film: how much of what lies behind it the web hides at its thinnest, 0 clear .. 1 solid; ray_film: the same for the fine rays of a clear web (a bluestripe snapper's side fin wears
        # its yellow on the first five rays; the others are as clear as the web, and only their shadow on the flank tells of them); ray: the rays' own colour where it is not the web's; root: {lab, reach, soft} the pigment of
        # the fleshy pad a side fin's rays come out of, over the first `reach` of their length (a bluestripe snapper's side fin: an orange pad, yellow rays, clear web)
        one = lambda key: next((FI[k][key] for k in rk if isinstance(FI.get(k), dict) and FI[k].get(key) is not None), None)
        # own_hue: this fin is a pigment of its own beside the flank's, read off one photo with both in it (a style takes nearly alike hues for one pigment seen through more or less water)
        if one('own_hue'): fins_own_hue.append(mk)
        if one('film') is not None: fins_film[mk] = float(one('film'))
        if one('ray_film') is not None: fins_ray_film[mk] = float(one('ray_film'))
        if one('wedge') is not None: fins_wedge[mk] = float(one('wedge'))      # (1 .. 0: how much of the dense front edge of a tail, a back or a belly fin this one has, unset all of it: a boxfish's are clear from edge to edge)
        if one('hem') is not None: fins_hem[mk] = float(one('hem'))      # (how plain the thin dark hem of a tail is, 0 none .. 1, default; none where a border or a mark draws its margin: fins.TAIL_HEM)
        if one('fringe') is not None: fins_fringe[mk] = float(one('fringe')); fins_worn[mk] = int(one('worn') or 0)      # (0 .. 1: a tail's worn edge of loose ray tips, fins.tail_fringe; worn: which one of all the ways it can wear, a whole number: no two fish wear alike)
        if one('split') is not None: fins_split[mk] = float(one('split'))      # (0 few broad rays .. 1 many fine strands: fins.tail_lines)
        if one('ray'): fins_ray[mk] = np.asarray(lab_to_lin(one('ray')), float).tolist()
        # heart: {lab, rays: [from, to] share of the rays from the foremost, over: [from, to] share of their length, soft}: a tongue of another pigment along the rays (the red heart of a moon wrasse's blue side fin, the yellow in the hollow of its tail)
        if one('heart'): r_ = one('heart'); fins_heart[mk] = dict(rgb=np.asarray(lab_to_lin(r_['lab']), float).tolist(), rays=[float(q) for q in r_['rays']], over=[float(q) for q in r_['over']], soft=float(r_.get('soft', 0.06)))
        if one('root'): r_ = one('root'); fins_root[mk] = dict(rgb=np.asarray(lab_to_lin(r_['lab']), float).tolist(), reach=float(r_['reach']), soft=float(r_.get('soft', 0.1)), rays=float(r_.get('rays', 1.0)))
        if one('foot'):      # (a side fin's fleshy foot, cage/near_fins.pair_skin: over: the part of the way up it over which the root's own colour comes in; bands: lines across it, along the rays' heads, at and w shares of the way up, past 1 on the rays)
            r_ = one('foot'); fins_foot[mk] = dict({'over': [float(q) for q in r_['over']]} if r_.get('over') else {}, bands=[dict(rgb=np.asarray(lab_to_lin(b['lab']), float).tolist(), at=float(b['at']), w=float(b['w']), much=float(b.get('much', 1.0))) for b in r_.get('bands') or []])
    # silvery skin (record skin.type): the flank under the countershade line is a guanine mirror, the iridophore plates in each
    # scale (the reflector, Gur et al. 2014: koi plates tilt about 4 deg from scale to scale). Its colour is the belly's measured
    # one (a strobe photo of a mirror: belly L* 90 on the trevally), its metalness REFLECTOR_METAL; above the line the
    # melanophores over the plates take the mirror's place. Other skin types: plain pigment (metalness from the cells' I).
    silvery = 'silver' in str(get(R, 'skin.type', '', need=False)).lower()
    Ib, Iy = float(G0['back'].get('I', 0) or 0), float(G0['belly'].get('I', 0) or 0)
    metal = dict(back=0.15 + 0.5 * Ib, belly=REFLECTOR_METAL if silvery else 0.15 + 0.5 * Iy)
    if silvery:      # the mirror's colour is its plates' (ic) at the belly's measured lightness: the filter cells in a belly block tint a
        # matt coat, and laid over a metal they made a gold mirror (trevally belly X 0.65) where the strobe photo's belly is silver-white
        # Its lightness is shade.mirror_L: the belly read where the mirror reflects the photo's own flash (strobe/flash photos), i.e.
        # the mirror's reflectance. belly_L is the median over photos in any light, and a mirror's lightness in a photo is what it
        # reflects (open water in ambient shots), not a property of the skin: as the mirror's colour it dimmed the trevally's belly
        # from 90 to 71 and its render to L* 58, below its own flank (value board 29 Nov). No mirror_L = belly_L, as before.
        mL = sh.get('mirror_L') if isinstance(sh, dict) and sh.get('mirror_L') else dget(sh, 'belly_L', None, 'paint.ground.shade')
        belly = cells_rgb(dict(I=1.0, ic=G0['belly'].get('ic')), mL)
        if get(R, 'paint.as_seen', None, need=False): belly = np.asarray(lab_to_lin(G0['belly']['lab']), float)      # (the mirror as the picture is to show it: ao_style.seen_paints)
        if isinstance(sh, dict) and sh.get('mirror_L'): P('coat mirror lightness', 'record.paint.ground.shade.mirror_L (flash-lit belly, reflectance)')
    # the gain from the photos' frame (belly_L, the median over photos in any light) to the mirror's (mirror_L): measured regions on the mirror
    # (paint.ground.regions, read in the same photos as belly_L) take it too (maps.py), or they sit darker than the belly they border
    mirror_gain = 1.0
    if silvery and isinstance(sh, dict) and sh.get('mirror_L') and sh.get('belly_L'):
        mirror_gain = lstar_to_Y(float(sh['mirror_L'])) / max(lstar_to_Y(float(sh['belly_L'])), 1e-6)
    # a record that says the fish has no countershading (paint.ground.countershade false: one ground colour, grouper) is its back
    # colour all over, with no line read in
    if G0.get('countershade') is False: belly = list(back); G0 = dict(G0, line=-9.0, soft=0.01)
    out['paint'] = dict(back=back, flank=flank, belly=belly, fin=fin, fins=fins_rgb, fins_see=fins_see, fins_web=fins_web, fins_rims=fins_margin, fins_lead=fins_lead, fins_film=fins_film, fins_ray_film=fins_ray_film, fins_split=fins_split, fins_fringe=fins_fringe, fins_worn=fins_worn, fins_hem=fins_hem, fins_ray=fins_ray, fins_root=fins_root, fins_foot=fins_foot, fins_tip=fins_tip, fins_own_hue=fins_own_hue, metal=metal, rough=0.32, silvery=silvery,
                        rough_mirror=REFLECT_ROUGH, mirror_gain=float(mirror_gain),
                        line=float(dget(G0, 'line', -0.3, 'paint.ground')), soft=float(dget(G0, 'soft', 0.35, 'paint.ground')), net=float(G0.get('net', 0.0)), shine=G0.get('shine'), mirror=float(np.clip(G0.get('mirror', 1.0), 0, 1)), face=float(np.clip(G0.get('face', 1.0), 0, 1)), snout=float(np.clip(G0.get('snout', 1.0), 0, 1)), snout_x=G0.get('snout_x'), to_mouth=float(np.clip(G0.get('to_mouth', 0.0), 0, 1)),
                        fin_alpha=float(get(R, 'paint.fins.all.alpha', 0.85, need=False)))
    if fins_wedge: out['paint']['fins_wedge'] = fins_wedge
    if fins_heart: out['paint']['fins_heart'] = fins_heart
    if G0.get('living'): out['paint']['living'] = G0['living']      # (pale skin of cells, each a tone of its own: coat/pigment.ground)
    if get(R, 'paint.as_seen', None, need=False): out['paint']['as_seen'] = True      # (its colours are what the game's picture is to show, not paints: ao_style.own_colours, garden_light)
    # a scale of two tones (record paint.ground.scales {lab, reach [back, belly], soft, share}): coat/skin.py pale_edge
    if G0.get('scales'): q = G0['scales']; out['paint']['scales'] = dict(rgb=np.asarray(lab_to_lin(q['lab']), float).tolist(), reach=[float(v) for v in q['reach']], soft=float(q.get('soft', 0.12)), share=[float(v) for v in (q['share'] if isinstance(q.get('share'), (list, tuple)) else [q.get('share', 1.0)] * 2)])      # (share: one, or [back, belly]: a snapper's yellow flank is a net of olive edges, its white belly hardly)
    # how wet its skin looks close by (record paint.ground.wet, 1 = a snapper's thick clear film): a surgeonfish's or an idol's minute rough scales break the film, so light lies on it wide and soft like on velvet
    if G0.get('wet') is not None: out['ao_wet'] = float(np.clip(G0['wet'], 0, 1))
    # head regions (record paint.ground.regions {name: {lab, soft}}): measured ground colours by anatomy, part of the ground and not
    # marks (Gary 29 Nov, values first: a trevally's head reads dark and coppery against its silver flank). 'head' = in front of the
    # gill opening; other names = the bone plates under the skin (gill cover, preopercle, maxilla ...). soft = edge width (SL)
    # above (only 'head'): how much of its colour the crown and the snout carry over the countershade line, 0 none .. 1 all of it; silver_below [h, soft]: under this section height
    # (-1 belly edge .. 1 back) the colour runs out into the belly's own, over soft: a jack's brassy cheek fades to a silver throat
    RG = G0.get('regions') or {}
    out['paint']['regions'] = {k: dict(rgb=np.asarray(lab_to_lin(v['lab']), float).tolist(), soft=float(v.get('soft', REGION_SOFT)),
                                       side=region_side(v['lab'], G0), above=float(np.clip(v.get('above', 0.0), 0, 1)), silver_below=[float(q) for q in v['silver_below']] if v.get('silver_below') else None)
                               for k, v in RG.items() if isinstance(v, dict) and v.get('lab')}
    if out['paint']['regions']: P('coat head regions', 'record.paint.ground.regions (measured Lab by anatomy): ' + ', '.join(out['paint']['regions']))
    # blue iridophores over the back (record paint.ground.irid: "brassy suffused with blue"): ic = their measured hue (Lab of the
    # blue back pixels), share = the share of back pixels that read blue, lower_hs = the section height where they stop. Absent
    # in the record = no blue layer (nothing assumed).
    IR = G0.get('irid') or None
    if IR and IR.get('ic'):
        out['paint']['irid'] = dict(ic=srgb_to_lin(hex_rgb(IR['ic'])).tolist(), share=float(IR.get('share', 0) or 0),
                                    lower_hs=float(IR.get('lower_hs', out['paint']['line'])))
    # grown coat marks (Paint round 11, ported: coat/grown.py): the record's paint.marks of kind "grown" grow on the skin; placed kinds
    # (bar, stripe, spot, zone, mottle...) are not drawn (GROWN ONLY, gate GP1) and are listed so the record can be moved to grown layers
    from .coat import grown as _grown
    PM = get(R, 'paint.marks', [], need=False) or []
    out['paint']['grown'] = _grown.grown_layers(PM)
    placed = sorted({str(m.get('kind')) for m in PM if isinstance(m, dict) and m.get('kind') != 'grown'})
    if placed: DEFAULTS.append(dict(input='paint.marks', source='SKIPPED', value='placed mark kinds not drawn (grown only): ' + ', '.join(placed)))
    if out['paint']['grown']: P('coat marks (grown)', 'record.paint.marks kind grown: Paint r11 grow_rd.js (Gray-Scott on the skin), coat/grown.py')
    P('coat ground', 'record.paint.ground back/belly cells (paint.js v26 cell optics) + shade L*, countershade line + soft; skin.type silvery = '
      'mirror flank; back.lab / belly.lab (measured) win over the cells; irid = blue iridophore layer')
    if isinstance(R.get('light_organ'), dict):       # (light_organ.py) a flashlight fish's lamp under the eye
        LO = R['light_organ']; out['light_organ'] = dict(outline=(np.asarray(LO['outline'], float) * f).tolist(), proud=float(LO.get('proud', 0.4)) * f, lab=list(LO.get('lab') or [90, 0, 10]), glow=str(LO.get('glow', '#5fe0ff')))
        P('light organ', 'record.light_organ: ' + str(LO.get('_origin', ''))[:120])
    out['bones'] = int(min(get(D, 'body.motion.bones', 8, need=False), 10)) if get(D, 'body.motion.bones', None, need=False) else 8
    style = {**{k_: v for k_, v in (R.get('style') or {}).items() if k_[0] != '_' and k_ != 'shape'}, **(style or {})}      # (style.shape bent the record itself: shape.py) record.style: the art direction a species always carries (the snapper's friendlier mouth, smile); the call's own knobs win
    if R.get('sculpt'): out['sculpt'] = copy.deepcopy(R['sculpt']); P('sculpt', f"record.sculpt: {len(out['sculpt'])} strokes of the finisher's hand on the close fish (cage/sculpt.py)")
    if style: stylize(out, style, P)
    _u = {}
    for d in DEFAULTS: _u.setdefault(d['input'], d)
    out['provenance'] = prov + list(_u.values())
    out['defaults_used'] = list(_u)
    # input checks (lesson 18, 44): fail loudly
    chk = []
    if fins['pectoral']['x'] <= out['gill_u']: chk.append('pectoral base in front of gill.u')
    if not (0.02 < out['eye']['d'] < 0.25): chk.append('eye size out of range')
    out['input_faults'] = chk
    return out


HEAD_SCALES = ('show', 'front', 'size', 'rim')      # record scales.head: how plainly they stand, how many eye diameters before the eye's middle they begin, how long they are (scales of the flank), the bare ring round the eye (eye radii, none to full)
STYLE_KNOBS = ('eye', 'mouth', 'girth', 'smile', 'hue_deg', 'cream', 'vessels', 'flush', 'flesh', 'pure', 'grain', 'own', 'lean', 'clouds', 'face')


SMILE_CURL = 0.08     # DEFAULT: at a whole smile the corner stands this share of the mouth's length above the straightened line


def stylize(out, style, P):
    """art-direction deviations from the record, as plain multipliers (1 = the record): eye = eye and orbit diameter,
    mouth = mouth line, maxilla and jaw joint scaled about the mouth tip (a longer gape), girth = half-width of the whole
    body, smile = 0 .. 1, a mouth that falls less from tip to corner (a fish that looks glum by its anatomy, seen as a face). They act on the adapted record, so every later stage and check sees one consistent fish."""
    bad = set(style) - set(STYLE_KNOBS)
    if bad: raise ValueError(f'unknown style knob(s) {sorted(bad)}; known: {STYLE_KNOBS}')
    k = float(style.get('eye', 1.0)); out['eye']['d'] *= k; out['eye']['orbit'] *= k
    k = float(style.get('mouth', 1.0))
    ml = np.array(out['mouth']['line']); tip = ml[np.argmin(ml[:, 0])]
    out['mouth']['line'] = (tip + k * (ml - tip)).tolist(); out['mouth']['maxilla_h'] *= k
    for key in ('up', 'lo'): out['lips'][key] = [v * k for v in out['lips'][key]]
    for key in ('out_up', 'out_lo') + (('rictal_r',) if 'rictal_r' in out['lips'] else ()): out['lips'][key] *= k
    out['jaw_joint'] = (tip + k * (np.array(out['jaw_joint']) - tip)).tolist()
    if out.get('maxilla'): out['maxilla'] = dict(knob=(tip + k * (np.array(out['maxilla']['knob']) - tip)).tolist(), line=(tip + k * (np.array(out['maxilla']['line']) - tip)).tolist())
    for key in ('dentary', 'low'):                        # the rami follow the mouth
        if out['jaw'][key]: out['jaw'][key] = [list(tip + k * (np.array(p[:2]) - tip)) + [p[2]] for p in out['jaw'][key]]
    if out['cover']['apex_x'] is not None: out['cover']['apex_x'] = max(out['cover']['apex_x'], out['jaw_joint'][0])
    k = float(style.get('smile', 0.0))                    # 0 = the record; the mouth line's fall from tip to corner made this share less, the corner itself a little more
    if k:
        ml = np.array(out['mouth']['line']); tip, R = ml[0], ml[-1]; J = np.array(out['jaw_joint'])
        ease = lambda t: (lambda u: u * u * (3 - 2 * u))(np.clip(t, 0, 1))
        def up(p):      # how much higher a point of the jaws sits: the line's own lift at its x, behind the corner run out by the joint
            x = float(p[0]); d = k * (tip[1] - np.interp(x, ml[:, 0], ml[:, 1])) + SMILE_CURL * k * (R[0] - tip[0]) * ease((x - tip[0]) / (R[0] - tip[0]) * 2 - 1)
            return [x, float(p[1] + d * (1 - ease((x - R[0]) / max(J[0] - R[0], 0.02))))] + list(p[2:])
        out['mouth']['line'] = [up(p) for p in ml.tolist()]
        if out.get('maxilla'):
            # the maxilla is one bone, free of the joint: it turns about its knob until it is as much higher over the corner as the corner is, and keeps its shape. (Lifted point by
            # point it broke: downward at the corner like a knee, snapper 23 Dec; then, with its rear end lifted whole, upward in front of it: a frown over a clownfish's smile)
            K0 = np.array(out['maxilla']['knob'], float); M = np.array(out['maxilla']['line'], float); K1 = np.array(up(K0.tolist())); at = np.array([R[0], np.interp(R[0], M[:, 0], M[:, 1])]) - K0[:2]
            lift = up(R.tolist())[1] - R[1] - (K1[1] - K0[1]); q = np.arctan2(at[1] + lift, at[0]) - np.arctan2(at[1], at[0]); c, s_ = np.cos(q), np.sin(q)
            turn = lambda p: (K1[:2] + np.array([[c, -s_], [s_, c]]) @ (np.asarray(p[:2], float) - K0[:2])).tolist() + list(p[2:])
            out['maxilla'] = dict(knob=K1.tolist(), line=[turn(p) for p in M.tolist()])
        for key in ('dentary', 'low'):
            if out['jaw'][key]: out['jaw'][key] = [up(p) for p in out['jaw'][key]]
    if out.get('joint_set'):      # a joint set off the mouth line (adapt) goes with the line's own style
        ml = np.array(out['mouth']['line']); out['jaw_joint'] = (ml[0] + (1 + JOINT_PAST) * (ml[-1] - ml[0])).tolist()
    k = float(style.get('girth', 1.0)); out['outline']['hw'] = [[a, b * k] for a, b in out['outline']['hw']]
    for key in ('dentary', 'low'):
        if out['jaw'][key]: out['jaw'][key] = [[p[0], p[1], p[2] * k] for p in out['jaw'][key]]
    out['style'] = {k_: float(v) for k_, v in style.items()}
    P('style deviation', 'command line --style ' + ','.join(f'{k_}={v}' for k_, v in sorted(style.items())))


def parse_style(s):
    """'eye=1.4,mouth=1.2' -> {'eye': 1.4, 'mouth': 1.2}"""
    return {a.strip(): float(b) for a, b in (kv.split('=') for kv in s.split(',') if kv.strip())} if s else {}

if __name__ == '__main__':
    import sys; a = adapt(sys.argv[1]); print(json.dumps({k: (v if k in ('eye', 'cover', 'paint', 'input_faults', 'bones') else '...') for k, v in a.items()}, indent=1)[:3000])
