"""The living fish's shape over the museum specimen's.

  python -m species_tracer.living LIVING.json RECORD.json OUT.json

Every record's outline, eye and fins were read off ONE photo of one dead fish (write.py): a bluestripe snapper with its back sunk flat, a trevally with its tail lobes dried
short. Living adults of one species agree with each other far better than with that specimen (24 Dec 2026: seven snappers from the reef lie within 2 % SL of each other along
the head and belly and stand 2 to 5 % SL over the specimen's back). LIVING.json (tracer/living/<species>.json) holds the shape read off several of them, in one frame:

  x along the body from the front of the mouth (0) to the middle of the tail's root (1), y up from that line, both in shares of the standard length
  top, bot       [[x, y], ...]      the body's own edge WITHOUT fins (a folded back fin lies on it, about 1 % SL): a smooth curve runs through these few points
                                    (an edge or an eye that is not named was right on the specimen and stays)
  eye            {x, y, R, fwd, pupil, rim, rim_low, bulge, groove}   the visible eye; fwd (degrees, optional) = how far it faces toward the snout: head-on its ring is sin(fwd) as wide as it is tall;
                                    rim, rim_low (optional) = how high the soft ring of skin stands round it (x its radius), and the share of that under it
                                    reach, under (optional) = an eye on a turret: where the skin that rises to it begins (x its radius from its middle), and how steep that is under it (share of over it)
                                    bulge, groove (optional) = how far the ball may stand out past the skin and sink under it (x its radius): an eye that faces forward (fwd) needs
                                    both, its front edge sunk, its hind edge out; without them the maker turned a clownfish's eyes back from 36 degrees to 18
                                    pupil (optional) = its radius, share of the visible eye's
  nostrils       {A, P}             [x, y] of the front and the rear nostril (P where the species has two), as seen from the side; not named: they keep their share of the way to the eye
  width          [[x, more], ...]   the half-width against the record's, as the share ADDED (0 = as it was, .2 = a fifth wider), where living fish seen from above or in front are wider or narrower
  above          [[x, half width], ...]   the body seen from above, or its width head-on, without the eyes and the side fins: goes over the record's half-widths whole
  round          [[x, n], ...]      how square the upper half of the section is there: 2 an ellipse, less a roof, more a broad flat brow; past its last point the record's own; round_low the lower half (full cheeks, a flat throat)
  fins           {fin: {edge, corners, root}}   d1, d2, an: [[x, height over the body's edge], ...] from the front of the foot round the ray tips to its rear end;
                 (xy true: true places [[x, y], ...] instead of heights, for a fin that trails past the body)
                                    caudal: [[x, y], ...] upper root round the tips to the lower; pectoral, pelvic: [[x, y], ...] first ray's root round the tips to the last
                                    ray's, with root [[x, y], ...] = its base line. corners = indices where the edge turns sharply (a lobe's tip); smooth between them.
                                    first = the point of the edge where the first ray ends, where its front edge is a row of ray tips and not one long ray (a round fin); last = where
                                    the last one ends (an open fan, a round tail)
                                    open (pectoral) = degrees the spread side fin is held off the fish's side plane, for a fish that rows with them and never folds them back (boxfish)
  mouth          {corner: [x, y], front, lip_up, lip_low: [tip, corner]}   where the closed lips' line ends, from the side (x) and head-on (y, and the half-width it gives): the line runs flat across the front and turns
                                    down to it; its front is this frame's origin; the upper jaw's bones, the lips' edge and the lower jaw go with it, none of the way at the jaw's joint.
                                    front: how far over (-: under) the frame's origin the line starts, where the outline was laid by the snout's tip and not by the lips: a living snapper's and a
                                    trevally's upper jaw stands blunt over the line, and with the line at the very tip both had a duck's bill (26 Dec)
                                    lip_up, lip_low: how tall the upper and the lower lip stand off the line, at the tip and at the corner (not given: the record's own);
                                    tall: how tall a lip may be, x the mouth's length over the skin (a pout: a thick ring round a short slit, about 1); not given: a share of its length from the side
                                    loops: at least this many loops of the cage's skin between the lips and the head's first ring (a pout's tube needs about 8)
                                    roll: how far the upper and the lower lip roll out over the skin behind them (creature_maker.form LIP_FOLD x this is the fold's depth): a living lip that only shows as a line has little
                                    joint: [x, y] of the jaw's joint, where the mouth is longer than the specimen's: the whole jaw, its muscles and the mouth's floor grow to it (move_joint)
                                    fall: the power by which the line falls to its corner (FALL); maxilla_show, plate: how much of the upper jaw bone's edge shows, and whether it ends in a blade over the corner; soft, plate_edge, chin: how far the lips swell in the middle and sink to the corner, how deep the
                                    fold round that bone is, how much of the lower jaw's bone shows (each as the maker's record has it)
  teeth          {crown, n, len, wid}   the biting row of both jaws where the species' own teeth are known (cage/teeth.py: crown 'incisor' or none): laid over the record's rows
  cover          {rear, apex, step} the gill cover's free edge, [[x, y], ...] from its top down to its lower corner, where the specimen's was read wrong or stands behind the side fin; step = how far it
                                    stands over the skin behind it (share of the length; a smooth cheeked fish's hardly at all); apex = x where the two gill openings end under the throat: far
                                    forward where the covers' skins are free (snapper), near their lower corner where they have grown to the throat (wrasses: a black slit ran along under the cheek)
  horns          {name: {line, r, blend}}   horns and spines (creature_maker.horns): line = its middle, [[x, y, z], ...] from inside the body at its foot to its tip (z: off the midline; its twin on the
                                    right is made), r = half thickness at even places along it, blend = how wide its foot runs out into the skin
  hand           {path: value}      THE PLACE FOR HAND FINISHING: numbers of the record set by whoever finishes this fish, dotted path from the record's top ("skeleton.gills.step", "style.pure",
                                    "outline.hw.3.1"), laid over everything else, last, at every rebuild. hand_from says why. A path the record does not hold yet is made; a list's place must exist
  bands          {mark, outlines}   the white bands of a coat, traced on the living fish: mark = its place in paint.marks, outlines = one {front, rear} per band, [[x, y], ...] from the back
                                    to the belly (null: right on the specimen, stays)
  swim           {like}             the species of swim/swings.json (44 fishes filmed from above, Di Santo and others 2021) that swims as this one does: the same genus where it was
                                    filmed; its swing goes into body.motion.sway (creature_maker motion/swim.js), in place of the swing by formula
A fin that is not named keeps its traced height over the body's edge. Everything else in the head, and the side fins' girdle, rides on the new outline (creature_maker.reseat).
The photos are for measuring only (most are CC BY-NC): numbers go in, no picture does; `photos` names each one."""
import copy, json, sys, os
import numpy as np
from creature_maker import reseat as RS
from creature_maker.shape import axis, carry_marks, curve, edge_of, r2, ride
from .write import LIP_U

VERSION = '0.3.0'
EDGE_N = 60          # points a fin's edge is written with (write.py's number)
BODY_N = 90          # points along each body edge, closer together at the snout
FAN = ('pectoral', 'pelvic')
FALL = 1.25          # DEFAULT: how the mouth's line falls from its front to its corner, seen from the side: this power of the way (1 = straight). Three living clownfish and three snappers run nearly
                     # straight (iNaturalist 744599, 376831713, 194085211; 147415269, 4598859, 1551463); head-on it is still flat in the middle, a round snout's front runs across before it runs back.
                     # (At 2, up to 25 Dec, it ran level and then plunged at the corner: a sulk, three blind judges)
SNOUT = 0.03         # in front of this share of the length a half-width's gain is read here


def smooth(P, n, corners=()):
    """one clean curve through P, broken only at the corners"""
    from scipy.interpolate import CubicSpline
    P = np.asarray(P, float); cut = [0, *corners, len(P) - 1]; L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; out = []
    for a, b in zip(cut[:-1], cut[1:]):
        q = P[a:b + 1]; m = max(3, int(round(n * (L[b] - L[a]) / L[-1]))); t = np.r_[0, np.cumsum(np.sqrt(np.linalg.norm(np.diff(q, axis=0), axis=1)))]; s = np.linspace(0, t[-1], m)
        q = np.stack([CubicSpline(t, q[:, k], bc_type='natural')(s) for k in (0, 1)], -1) if len(q) > 2 else q[0] + np.linspace(0, 1, m)[:, None] * (q[1] - q[0]); out.append(q if not out else q[1:])
    return np.concatenate(out)


def body(P, n=BODY_N):
    """a body edge through its few points: even steps in the root of x, so the snout's round is kept"""
    from scipy.interpolate import CubicSpline
    P = np.asarray(P, float); s = np.linspace(0, np.sqrt(P[-1, 0]), n); s = np.r_[0, s[s ** 2 > LIP_U]]; y = CubicSpline(np.sqrt(P[:, 0]), P[:, 1], bc_type='natural'); q = y(s); q[0] = y(np.sqrt(LIP_U))
    # (an edge starts at the lips' own height, write.py's rule: the maker makes a snout as round from above as it is tall at its front, and one that starts in a point becomes a beak)
    return np.c_[s ** 2, q]


def band(o, top, bot, n=12, past=1.3):
    """a band's two edges in the coat's own frame: (share of the length, height off the body's middle in half depths), smooth, and run on past the back and the belly"""
    def side(P):
        P = smooth(P, n); t, b = top(P[:, 0]), bot(P[:, 0]); q = np.c_[P[:, 0], (2 * P[:, 1] - t - b) / (t - b)]; end = lambda a, c: [c[0] + (c[0] - a[0]) * np.clip((past - abs(c[1])) / max(abs(c[1] - a[1]), 0.05), 0, 1), past * np.sign(c[1])]
        return np.r_[[end(q[1], q[0])], q, [end(q[-2], q[-1])]]
    return [[round(float(v), 4) for v in p] for p in np.r_[side(o['front']), side(o['rear'])[::-1]]]


def move_mouth(R, R0, corner, up, lip_up=None, fall=FALL, front=0.0):
    """the mouth's corner where living fish have it (in: shares of the length; up: apply's own frame). The lips and jaws are drawn from the mouth line, as far off it as the specimen (R0) has them:
    carried by their share of the head's height instead (reseat) they came out in waves where a living snout is a fraction as tall as the dead one's (sergeant major, 24 Dec: a notched lip and a
    curled bar over it). An upper line the specimen has UNDER its own mouth line is a misread one: it is drawn over the living lip (lip_up, or the record's).
    The line's front is the frame's own origin (top of this file), or `front` over it. Carried by the new outline instead (reseat), a sergeant major's slid 0.018 of the length down to the living snout's
    very underside: a square upper lip over a pointed lower one (24 Dec)."""
    m = R['mouth']; m0 = np.array([p[:2] for p in R0['mouth']['seam']], float); x0, y0 = m['seam'][-1][:2]; tip = m['seam'][0]; x1, y1 = up([corner])[0]; ty = up([[0, front]])[0][1]; dt = ty - tip[1]; J = float(R['skeleton']['jawJoint'][0]); SL = float(R['outline']['end'])
    long_ = J <= x0; far = 1.3 * x0 if long_ else J      # a long mouth ends behind its joint (sweeper, flashlight fish): the way back to rest is measured from its own corner, and the bones that hang on the joint stay on it
    if not tip[0] < x1 < (1.02 * x0 if long_ else 0.9 * J): raise ValueError(f'mouth.corner {corner}: the lips would end at {x1}, not between the tip and the jaw joint at {J}')
    w = lambda x: float(np.clip(x / x0, 0, 1) if x <= x0 else np.clip((far - x) / (far - x0), 0, 1)); S0 = lambda x: np.interp(x, m0[:, 0], m0[:, 1]); S1 = lambda x: ty + (y1 - ty) * np.clip((x - tip[0]) / (x1 - tip[0]), 0, 1.5) ** fall
    th = [v * SL for v in lip_up] if lip_up else R['lips']['thick']['up']; U = lambda x: float(np.interp(x, [tip[0], x1], th)); move = lambda x: x + (x1 - x0) * w(x)
    def go(p): return [r2(move(p[0])), round(float(p[1] + dt * (1 - np.clip(p[0] / x0, 0, 1)) + (y1 - y0) * w(p[0]) ** 2), 3)] + list(p[2:])
    def line(P, P0, over, hung=False):
        """over: how far up the lip an upper line runs (None: a line of the lower jaw)"""
        bad = over is not None and any(p[1] < S0(p[0]) for p in P0 if p[0] <= m0[-1, 0]); out = []
        for p, q in zip(P, P0):
            x = p[0] if hung else move(p[0]); k = 1.0 if p[0] <= x0 else w(p[0]) ** 2; d = over * U(x) if bad else q[1] - S0(q[0]); out.append([r2(x), round(float(k * (S1(x) + d) + (1 - k) * p[1]), 3)] + list(p[2:]))
        return out
    t = np.linspace(0, 1, len(m['seam'])); m['seam'] = [[r2(tip[0] + (x1 - tip[0]) * a), round(float(ty + (y1 - ty) * a ** fall), 3)] for a in t]; m['rictus'] = m['seam'][-1][0]
    if m.get('corner'): m['corner'] = go(m['corner'])
    for part, was, keys in ((R['jaw'], R0['jaw'], dict(maxilla=0.75, premax=0.5, dentary=None, articular=None, mandibleLow=None, innerTop=None)), (R.get('lips') or {}, R0.get('lips') or {}, dict(upEdge=1.0))):
        for k, over in keys.items():
            if part.get(k): part[k] = line(part[k], was[k], over, long_ and k in ('articular', 'mandibleLow', 'innerTop'))


def move_joint(Rs, joint, up, fade=0.72):
    """the jaw's joint where living fish have it (in: shares of the length; up: apply's own frame), for each record of Rs (the one being laid and the specimen it is measured against). A mouth that ends
    behind the specimen's joint cannot be had by moving its lips alone (bigeye trevally, 2 Jan: its parts came from the bluefin's, whose mouth ends ahead of the eye and its own under the eye's middle):
    the whole jaw grows to it. Every bone, muscle, lip and the mouth's own floor go with the joint, by their share of the way from the snout's tip; behind the joint the way runs out, `fade` of the
    length from there to twice its place. What lies further out on a wider head goes out with it."""
    x1, y1 = up([joint])[0]
    for R in Rs:
        x0, y0 = [float(v) for v in R['skeleton']['jawJoint'][:2]]; far = x0 + fade * x0; h = np.array([p[:2] for p in R['outline']['hw']], float); wide = lambda x: float(np.interp(x, h[:, 0], h[:, 1]))
        if not abs(x1 - x0) < 0.6 * (far - x0): raise ValueError(f'mouth.joint {joint}: {x1} along, the specimen has {x0}: this carries a joint by less than {0.6 * (far - x0):.1f}')
        w = lambda x: float(np.clip(x / x0, 0, 1) if x <= x0 else np.clip((far - x) / (far - x0), 0, 1))
        def go(p, size=False):
            x = float(p[0]); k = w(x); n = x + (x1 - x0) * k
            if size: return [r2(n)] + list(p[1:])                                      # (place along, size)
            return [r2(n), round(float(p[1]) + (y1 - y0) * k ** 2, 3)] + [round(float(v) * wide(n) / max(wide(x), 1e-6), 3) for v in p[2:]]
        def all_(o, size=False):
            if isinstance(o, dict): return {k: v if k.startswith('_') or k in ('symphysis', 'premaxAsc', 'linkage', 'teeth') else all_(v, k in ('dentDepth', 'mandibleWidth', 'premaxDepth', 'maxDepth')) for k, v in o.items()}
            if isinstance(o, list) and o and all(isinstance(v, (int, float)) for v in o): return go(o, size) if len(o) in (2, 3) else o
            return [all_(v, size) for v in o] if isinstance(o, list) else o
        for q in ('premaxDepth', 'maxDepth'): (R['jaw'].get(q) and R['jaw'].update({'_' + q: R['jaw'].pop(q)}))      # sizes by their share of the bone, not by a place along the fish
        R['jaw'] = all_(R['jaw']); [R['jaw'].update({q: R['jaw'].pop('_' + q)}) for q in ('premaxDepth', 'maxDepth') if '_' + q in R['jaw']]
        m = R['mouth']; m['seam'] = [go(p) for p in m['seam']]; m['rictus'] = m['seam'][-1][0]
        if m.get('corner'): m['corner'] = go(m['corner'])
        if (R.get('lips') or {}).get('upEdge'): R['lips']['upEdge'] = [go(p) for p in R['lips']['upEdge']]
        g = R['skeleton'].get('gills') or {}
        for k in ('hyoid', 'urohyal', 'hypohyal', 'interopercle'):
            if g.get(k): g[k] = all_(g[k])
        for k in ('floor', 'crease'):
            if (R.get('cavity') or {}).get(k): R['cavity'][k] = all_(R['cavity'][k])
        for k in ('ring', 'end'):
            if (R.get('cavity') or {}).get(k): R['cavity'][k] = go([R['cavity'][k], 0.0])[0]
        if (R.get('muscles') or {}).get('jaw'): R['muscles']['jaw'] = all_(R['muscles']['jaw'])
        z = R['skeleton']['jawJoint']; R['skeleton']['jawJoint'] = go(z)


def marks_with_eye(R, x0, h0, x1, h1, front=0.02, rear=0.26):
    """the marks of a face that were laid round its eye go with it when it moves: from (x0, h0) to (x1, h1), x in shares of the length, h in the marks' own height (-1 belly edge, 1 back edge). All of the
    way at the eye, none at the snout's tip, at the gill opening (rear) or at the body's own edges. A moon wrasse's bands all run to its eye: an eye moved alone left them pointing at bare cheek."""
    along = lambda s: np.interp(s, [0.0, front, x0, x0 + 0.03, rear], [0.0, 0.6, 1.0, 1.0, 0.0])
    def go(p):
        s, h = float(p[0]), float(p[1])
        if not 0 < s < rear: return p
        k = along(s); up = np.interp(h, [-1, h0, 1], [-1, h1, 1]) - h if -1 < h < 1 else 0.0; side = np.interp(s, [0.0, x0, rear], [0.0, x1, rear]) - s
        return [round(s + float(side) * max(0.0, 1 - abs(h - h0)), 4), round(h + float(k * up), 4)] + list(p[2:])
    for m in R['paint'].get('marks', []):
        q = m.get('prepattern') or {}
        if q.get('outlines'): q['outlines'] = [[go(p) for p in o] for o in q['outlines']]


def by_hand(R, H):
    """the finisher's own numbers over the record: {dotted path: value}"""
    for path, v in H.items():
        *way, last = path.split('.'); q = R
        for k in way: q = q[int(k)] if isinstance(q, list) else q.setdefault(k, {})
        if isinstance(q, list): q[int(last)] = copy.deepcopy(v)
        else: q[last] = copy.deepcopy(v)


SWINGS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'swim', 'swings.json')
WAVE = 0.93      # body lengths: the middle of the wavelengths of the 27 subcarangiform fishes of the same films (Di Santo and others 2021)


def swim(D, like):
    """body.motion.sway: how far a living fish's midline swings to either side at 21 stations, measured on films, its recoil in it"""
    S = json.load(open(SWINGS)); q = S['species'][like]; y = q['swing']; n = len(y) - 1
    D['body']['motion'].update(sway=[[round(i / n, 3), round(v / 2, 5)] for i, v in enumerate(y)], lam=WAVE,
                               sway_src=f"measured: {like.replace('_', ' ')}, the mean of {q['clips']} films from above. {S['source']}")


def apply(D, LV):
    """-> a new record with the living shape of LV"""
    R0 = D['record']; D = copy.deepcopy(D); R = D['record']; O = R['outline']; SL = float(O['end']); sk = R['skeleton']; M = sk['median']; ax = axis(R)
    up = lambda P: [[r2(x * SL), round(float(ax(x * SL) + y * SL), 3)] for x, y in np.asarray(P, float)]
    O['_living_axis'] = [round(float(ax(0)), 3), round(float(ax(SL)), 3)]          # where y = 0 of the living file lies, at the snout and at the tail's root (read_coat.dress lays the marks by it)
    old = {k: copy.deepcopy(O[k]) for k in ('top', 'bot')}; was = dict(old, hw=copy.deepcopy(O['hw'])); skin0 = {k: edge_of(O[k]) for k in old}; e0 = dict(sk['eye']); src = f"MEASURED on living fish, {len(LV['photos'])} photos (species_tracer.living {VERSION}, creatures/tracer/living/{LV['species']}.json)"
    tail = {k: [p for p in O[k] if p[0] > SL + 0.01] for k in old}      # what the record carries behind the tail's root (its stub) stays, shifted to meet the new edge
    for k in [k for k in ('top', 'bot') if k in LV]:
        P = up(body(LV[k])); d = P[-1][1] - float(skin0[k](SL)); O[k] = P + [[u, round(y + d, 3)] for u, y in tail[k]]
    E, e = sk['eye'], LV.get('eye'); slide = None
    if e: new = dict(u=r2(e['x'] * SL), R=round(e['R'] * SL, 3)); new['orbitR'] = round(new['R'] * float(E.get('orbitR', E['R'] / 0.8)) / float(E['R']), 3); slide = RS.round_eye(R, new)
    if e and e.get('fwd') is not None: E['aim'] = dict(E.get('aim') or {}, fwd=float(e['fwd']))
    for k in ('rim', 'rim_low'):
        if e and e.get(k) is not None: E[k] = float(e[k])
    for k in ('bulge', 'groove', 'reach', 'under'):
        if e and e.get(k) is not None: R.setdefault('eye', {})[k] = float(e[k]); R['eye'][f'_origin_{k}'] = LV.get('eye_from', src)
    if e and e.get('pupil'): E['pupil'] = float(e['pupil']); E['_origin_pupil'] = src
    RS.reseat(R, old['top'], old['bot'], slide=slide); O['_origin_living'] = src + ': ' + ', '.join(k for k in ('top', 'bot') if k in LV) + '; outline before in _before_living'; O['_before_living'] = was
    if LV.get('width'): g = curve(LV['width']); RS.widen(R, lambda u: g(u / SL)); O['_origin_hw_living'] = LV.get('width_from', src)
    if LV.get('above'):
        P = smooth(LV['above'], BODY_N); w = lambda s: np.interp(s, P[:, 0], P[:, 1]); h0 = np.array([p[:2] for p in O['hw']], float); lo = SNOUT; tail_ = [p for p in O['hw'] if p[0] > SL + 0.01]      # the lips and jaws lie on it and go with it (before SNOUT both widths run out to nothing: the gain there)
        RS.widen(R, lambda u: float(w(max(u / SL, lo)) / max(np.interp(max(u / SL, lo) * SL, h0[:, 0], h0[:, 1]) / SL, 1e-6))); O['hw'] = [[r2(a * SL), round(float(b) * SL, 3)] for a, b in P] + tail_; O['_origin_hw_living'] = LV.get('above_from', src)
    for k, q in (('nUp', 'round'), ('nLo', 'round_low')):
        if LV.get(q): O[k] = [[r2(a * SL), n] for a, n in LV[q]] + [p for p in O[k] if p[0] > LV[q][-1][0] * SL + 0.01]; O[f'_origin_{k}_living'] = LV.get('above_from', src)
    if e:
        ye = E['y']; E.update(new, y=up([[e['x'], e['y']]])[0][1], _origin_living=src); du, dy = E['u'] - e0['u'], E['y'] - e0['y']
        for g_, v in ((R.get('muscles') or {}).get('eye') or {}).items():
            if isinstance(v, list) and len(v) == 3: R['muscles']['eye'][g_] = [r2(v[0] + du), r2(v[1] + dy), v[2]]
        for k in ('nostrilA', 'nostrilP'):
            if isinstance(R.get(k), dict) and 'u' in R[k]: R[k]['y'] = r2(R[k]['y'] + np.clip(R[k]['u'] / E['u'], 0, 1) * (E['y'] - ye))
    for k, p in (LV.get('nostrils') or {}).items():
        q = R['nostril' + k]; q['u'], q['y'] = up([p])[0]; q['_origin_living'] = LV.get('nostrils_from', src)
    if LV.get('organ') and R.get('light_organ'): R['light_organ'].update(outline=[[r2(a), r2(b)] for a, b in up(LV['organ'])], _origin_living=LV.get('organ_from', src))     # a glowing pocket goes with the eye it lies under
    if (LV.get('mouth') or {}).get('joint'): R0 = copy.deepcopy(R0); move_joint((R, R0), LV['mouth']['joint'], up); R['skeleton']['_origin_jawJoint_living'] = LV.get('mouth_from', src)
    if (LV.get('mouth') or {}).get('corner'): move_mouth(R, R0, LV['mouth']['corner'], up, LV['mouth'].get('lip_up'), LV['mouth'].get('fall', FALL), LV['mouth'].get('front', 0.0)); R['mouth'].update(_origin_living=LV.get('mouth_from', src), _off_axis=round(float(LV['mouth'].get('front', 0.0)) * SL, 3))
    for k in ('maxilla_show', 'plate', 'lead', 'soft', 'plate_edge', 'chin'):
        if (LV.get('mouth') or {}).get(k) is not None: R['mouth'][k] = float(LV['mouth'][k])
    if (LV.get('mouth') or {}).get('roll'):
        for k, v in zip(('upRoll', 'lowRoll'), LV['mouth']['roll']): R['lips'][k] = dict(R['lips'].get(k) or {}, out=round(v * SL, 3))
    if LV.get('swim'): swim(D, LV['swim']['like'])
    if LV.get('teeth'):
        for J in ((R.get('teeth') or {}).get('jaws') or {}).values():
            for q in J.get('rows') or []: q.update(LV['teeth'])
        R['teeth']['_origin_living'] = LV.get('teeth_from', src)
    if (LV.get('mouth') or {}).get('lip_up'): R['lips']['thick']['up'] = [round(v * SL, 3) for v in LV['mouth']['lip_up']]; R['lips']['_origin_living'] = LV.get('mouth_from', src)
    if (LV.get('mouth') or {}).get('loops'): R['mouth']['loops'] = LV['mouth']['loops']
    if (LV.get('mouth') or {}).get('tall') is not None: R['lips']['tall'] = LV['mouth']['tall']
    if (LV.get('mouth') or {}).get('lip_low'): R['lips']['thick']['lo'] = [round(v * SL, 3) for v in LV['mouth']['lip_low']]
    skin = {k: edge_of(O[k]) for k in old}
    ride(R, old, skip=tuple(LV['fins']))      # a fin nobody measured alive keeps its height over the body's edge and goes with the skin it stands on
    for k, f in LV['fins'].items():
        P = smooth(f['edge'], EDGE_N, f.get('corners', ()))
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
        for q in ('first', 'last'):
            if f.get(q): (M[k] if k in M else sk[k])[q] = round(float(L[np.linalg.norm(P - np.asarray(f[q], float), axis=1).argmin()] / L[-1]), 3)
        if k in ('d1', 'd2', 'd', 'an'):
            s, sg = ('bot', -1) if k == 'an' else ('top', 1); M[k]['edge'] = [[r2(a), r2(b)] for a, b in up(P)] if f.get('xy') else [[r2(x * SL), r2(skin[s](x * SL) + sg * h * SL)] for x, h in P]; M[k]['u'] = [r2(f['edge'][0][0] * SL), r2(f['edge'][-1][0] * SL)]; M[k]['_origin_edge'] = src
            M[k]['corners'] = [int(np.linalg.norm(P - np.asarray(f['edge'][i], float), axis=1).argmin()) for i in f.get('corners', ())]      # (places in the edge)
        elif k == 'caudal':
            M[k]['edge'] = [[r2(a), r2(b)] for a, b in up(P)]; M[k]['_origin_edge'] = src
            if 'lobes' in f: M[k]['lobes'] = f['lobes']; M[k]['_origin_lobes'] = f.get('lobes_from', src)      # an outline read off many fish is their mean and mirrored: how one fish's two lobes differ (maker fins.uneven)
        else:
            p = sk[k]; p['edge'] = [[r2(a), r2(b)] for a, b in up(P)]; B = up(f['root']); p['base_line'] = [[r2(a), r2(b)] for a, b in B]; m = B[len(B) // 2]; p['base'] = dict(u=m[0], y=m[1])
            p['length'] = round(float(np.linalg.norm(P - np.mean([f['root'][0], f['root'][-1]], 0), axis=1).max()), 4); p['_origin_edge'] = src
            if k == 'pectoral' and f.get('open') is not None: p['open'] = float(f['open']); p['_origin_open'] = f.get('open_from', src)
    a, b = M.get('d1'), M.get('d2')
    if a and b and 'd1' not in LV['fins'] and 'd2' in LV['fins'] and min(p[0] for p in b['edge']) <= sum(a['u']) / 2 and a['u'][1] <= b['u'][1]: M.pop('d1'); b['spines'] = int(a.get('spines', 0)); b['_origin_spines'] = 'the traced sheet holds the spines too (a moorish idol): the drafted first fin would stand in it a second time'
    carry_marks(R, R0)
    if LV.get('bands'):
        m = R['paint']['marks'][LV['bands']['mark']]; y = lambda f: (lambda x: (f(np.asarray(x) * SL) - ax(np.asarray(x) * SL)) / SL); O_ = m['prepattern']['outlines']
        for i, o in enumerate(LV['bands']['outlines']):
            if o: O_[i] = band(o, y(skin['top']), y(skin['bot']))
        m['_origin_living'] = src
    if LV.get('cover'):
        G = sk['gills']; C = LV['cover']
        if C.get('rear'): P = up(C['rear']); G['opercle']['margin'] = P; G['subopercle'] = []; R['gill'].update(u=max(q[0] for q in P), y0=P[-1][1], y1=P[0][1]); G['_origin_living'] = LV.get('cover_from', src)
        if C.get('apex') is not None and G.get('interopercle'):     # the bone under the cheek ends there: its points drawn together towards its rear end
            I = G['interopercle']; a, b = min(q[0] for q in I), max(q[0] for q in I); t = min(C['apex'] * SL, b); G['interopercle'] = [[r2(t + (q[0] - a) * (b - t) / (b - a))] + q[1:] for q in I]; G['_origin_apex'] = LV.get('cover_from', src)
        if C.get('step') is not None: G['step'] = round(C['step'] * SL, 4)
    if LV.get('horns'):
        lift = lambda p: up([p[:2]])[0] + [r2(p[2] * SL)]
        sk['horns'] = {k: dict(line=[lift(p) for p in h['line']], r=[round(v * SL, 3) for v in h['r']], **({'blend': round(h['blend'] * SL, 3)} if h.get('blend') is not None else {}), _origin_living=LV.get('horns_from', src)) for k, h in LV['horns'].items()}
    if LV.get('hand'): by_hand(R, LV['hand']); R['_hand'] = dict(laid=LV['hand'], why=LV.get('hand_from', ''))
    D.setdefault('_trace', {})['living'] = dict(version=VERSION, photos=[p['id'] for p in LV['photos']], parts=['outline.' + k for k in ('top', 'bot') if k in LV] + ['skeleton.eye'] * bool(e) + ['fins.' + k for k in LV['fins']] + [k for k in ('above', 'round', 'round_low', 'bands') if LV.get(k)]); return D


if __name__ == '__main__':
    lv, src, out = sys.argv[1:4]; D = apply(json.load(open(src)), json.load(open(lv))); json.dump(D, open(out, 'w'), indent=1); print(out)
