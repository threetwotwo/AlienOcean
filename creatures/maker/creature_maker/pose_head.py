"""The upper jaw's linkage (EXP-HEAD-1): the maxilla and premaxilla move as the lower jaw drops.

A bony fish's mouth is not a scissor. As the lower jaw turns down about its joint, the maxilla turns about its head (record
jaw.maxKnob) so its back end comes down over the mouth's corner, and the premaxilla (the upper jaw's margin, record jaw.premax,
carrying the upper lip) slides forward and down: the open mouth is a short tube pointing forward, not a cut back to the corner.
Ported from the Unreal-era cage rig (tools/creature_sculpt/cage/rig.js, MOUTH_LINK + UJ_BONE, jaw fundamentals v1, 10 Nov):
  - the maxilla turns by swing x gape (record jaw.linkage: swing degrees at linkage.gape), never further than keeps its back end
    on the lower lip below it (the tie: the ligament from the maxilla's end to the lower jaw; Hulsey & Wainwright 2002 measured
    0.36-1.07 of the lower jaw's turn);
  - the premaxilla rides the maxilla's turn and slides LINK_PROT_DIR degrees below the body's axis by its protrusion (record
    linkage.protrusion at linkage.gape), in proportion to the gape, up to LINK_OVER of its stroke;
  - skin shares: the upper jaw's band runs from the mouth's seam up to the maxilla's line (or the premaxilla's, whichever is
    higher) and eases off above it; the premaxilla carries its lip and the skin over it along its whole length (to UJ_END of it),
    the skin above its line stretches over the ascending process' height; behind the premaxilla the lip is the maxilla's;
  - the mouth's corner (jaw fundamentals v2, COR_ONE): the tie reads the lower lip as the jaw's weights move it (they fade toward the
    joint), the premaxilla lets go of the lip over CORNER_HOLD before the corner (the fold its end stretches as it slides), the upper
    lip's roll takes its shares no lower than the seam, and each row's corner vertex moves with the margin's corner. Each of the four
    was needed on one of the two trevally cages (stress record, tracer record) for 0 crossings up to 1.3 x the real gape.
Record units are scaled to SL as record.adapt does (1 / outline.end). Reads only the record and the cage; never form.py's plates.
"""
import math
import numpy as np

LINK_PROT = 0.06       # DEFAULT: protrusion as a share of the mouth's length at 25 deg, when the record has a premaxilla but no linkage
LINK_PROT_DIR = 30.0   # DEFAULT (deg): the premaxilla slides this far below the body's axis (rig.js)
LINK_OVER = 1.25       # DEFAULT: past the record's stroke the premaxilla goes on to this share of its travel at most (rig.js)
LINK_EASE = 1.5        # DEFAULT: with the lip membrane the maxilla's turn goes as (gape / record gape) ** this x the record's swing. The
                       # ligament from the lower jaw takes up its slack first: turned in step with the jaw (1.0) the corner led the lower
                       # lip's rear down and the upper lining crossed it from gape 5 to 20 (stress trevally, 10-20 pairs); 1.5-3 all clean
LINK_TIE = 1.0         # DEFAULT: the tie bounds the maxilla's turn at this share of the turn that keeps its end on the lower lip
UJ_END = (0.85, 1.2)   # DEFAULT: the premaxilla hands its lip over to the maxilla from 0.85 to 1.2 of its own length (rig.js)
UJ_ASC = 2.0           # DEFAULT: the snout skin over the premaxilla stretches over this share of the ascending process' height (rig.js 0.6:
                       # the protruded snout's outline kinked where the stretch began, Fable read of the Godot gape 4 Dec; 2.0 moves the
                       # snout's front with the lip, both trevally cages still clean to 1.3 x the gape)
CORNER_HOLD = 0.35     # DEFAULT: the premaxilla lets go of the lip over this share of the mouth's length before the corner (the corner's
                       # fold: rig.js UJ_SEAL put it at the bone's end, here a fixed share since the stress trevally's bone runs past the
                       # seam's end; it needs at least 0.2, the tracer trevally's bone ends 0.37 before the corner)
UJ_SOFTEN = 12         # DEFAULT: neighbour-averaging passes over the snout skin's shares (pose.SOFTEN_IT)
UJ_REAR = 0.1          # DEFAULT: behind the mouth's corner the band fades within this share of the mouth's length
UJ1_MIN = 0.5          # DEFAULT (UJ1): at the real gape the upper lip's front moves along the premaxilla's slide by at least this share of
                       # the slide (trevally: 0.90; the old scissor mouth: 0, the lip stays on the skull)


def _sstep(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / max(b - a, 1e-12), 0, 1); return t * t * (3 - 2 * t)


def _tab(P, x):
    P = np.asarray(P, float); o = np.argsort(P[:, 0]); return np.interp(x, P[o, 0], P[o, 1])


def linkage(rec_raw, C, tie_w=1.0):
    """the upper jaw's frame from the raw record (dict with 'record') and the cage: None for a mouth with no maxilla (an eel's).
    tie_w: the lower lip's jaw share at the tie point (tie_share), 1 for a lip that rides the bone whole."""
    R = rec_raw.get('record', rec_raw); J = R.get('jaw') or {}; f = 1.0 / float(R['outline']['end'])
    ML, K = J.get('maxilla'), J.get('maxKnob')
    if not ML or len(ML) < 2 or not K: return None
    seam = np.asarray(R['mouth']['seam'], float) * f; xr = float(seam[-1, 0])
    ML = np.array(sorted([[p[0] * f, p[1] * f] for p in ML])); K = np.array([K[0] * f, K[1] * f])
    PL = np.array(sorted([[p[0] * f, p[1] * f] for p in J['premax']])) if J.get('premax') and len(J['premax']) >= 2 else None
    LK = J.get('linkage') or {}
    sp = bool(LK.get('gape')) and float(LK['gape']) > 0; stroke = float(LK['gape']) if sp else 25.0
    swing = (float(LK['swing']) / stroke if sp else float(LK['swing'])) if LK.get('swing') is not None else None
    if LK.get('protrusion') is not None: prot = float(LK['protrusion']) * (f if sp else xr)
    else: prot = LINK_PROT * xr if PL is not None else 0.0
    xmE = float(ML[-1, 0]); seam_at = lambda x: float(np.interp(x, seam[:, 0], seam[:, 1]))
    asc = J.get('premaxAsc') or {}
    asc_h = float(asc['len']) * f * math.sin(math.radians(float(asc.get('angle', 60)))) if asc.get('len') else 0.0
    lips = R.get('lips') or {}
    return dict(tie_w=float(tie_w), K=K, ML=ML, PL=PL, seam=seam, xr=xr, xmE=xmE, tie=np.array([xmE, seam_at(min(xmE, xr))]), swing=swing, prot=prot,
                stroke=stroke, over=LINK_OVER if sp else 1.6, asc_h=asc_h, cov=float(lips.get('lipR', 0.0)) * f,
                joint=np.array(C['openings']['jaw_joint'], float),
                top=np.asarray(R['outline']['top'], float) * f, bot=np.asarray(R['outline']['bot'], float) * f,
                source='record jaw.maxilla, maxKnob, premax, premaxAsc, linkage (' + str(LK.get('_origin', 'no linkage: defaults')) + ')')


def _rot2(p, c, a):
    """points p (..., 2) turned by a radians about c (counter-clockwise in x toward the tail, y up: positive drops the front)."""
    d = np.asarray(p, float) - c; ca, sa = math.cos(a), math.sin(a)
    return c + np.stack([ca * d[..., 0] - sa * d[..., 1], sa * d[..., 0] + ca * d[..., 1]], -1)


def maxilla_turn(L, deg):
    """the maxilla's turn (degrees, its back end down) at a gape of deg: swing x gape, bounded by the tie. The tie holds the maxilla's
    end to the lower lip below it as the skin moves it (tie_w of the bone's drop), not as the bone does: near the corner the jaw's share
    fades toward its joint, and a turn bounded by the bone alone took the upper lip's end through the lower (tracer trevally, 28 pairs)."""
    g = math.radians(deg); t2 = L['tie'] + L.get('tie_w', 1.0) * (_rot2(L['tie'], L['joint'], g) - L['tie'])   # the lip as the rig moves it
    a0 = math.atan2(*(L['tie'] - L['K'])[::-1]); a1 = math.atan2(*(t2 - L['K'])[::-1]); ph_tie = max(0.0, a0 - a1)
    if L.get('free') and L['swing'] is not None:        # the corner goes with the bone (link_of): the record's swing at its gape, no further
        return L['swing'] * L['stroke'] * min(deg / L['stroke'], 1.0) ** LINK_EASE
    ph = min(L['swing'] * g, LINK_TIE * ph_tie) if L['swing'] is not None else ph_tie
    return math.degrees(ph)


def premax_slide(L, deg):
    """the premaxilla's slide (x, y; SL) at a gape of deg, on top of the maxilla's turn."""
    d = L['prot'] * min(L['over'], deg / L['stroke']); a = math.radians(LINK_PROT_DIR)
    return np.array([-d * math.cos(a), -d * math.sin(a)])


def _pm_reach(L, x):
    """the premaxilla's hold on the upper lip along x: 1 to UJ_END[0] of its length, 0 from UJ_END[1] of it (or the mouth's corner);
    and none at the corner itself: the lip there is the fold the maxilla's end ties to the lower jaw, so as the bone slides forward
    the fold stretches from its end to the corner (rig.js UJ_SEAL, jaw fundamentals v2) over CORNER_HOLD of the mouth's length. A
    premaxilla reaching the corner (the stress trevally's) slid the corner's lip forward over the still lower lip: 42 crossing pairs."""
    if L['PL'] is None: return np.zeros_like(np.asarray(x, float))
    xpE = float(L['PL'][-1, 0]); xr = L['xr']
    return (1 - _sstep(UJ_END[0] * xpE, max(UJ_END[1] * xpE, xr), x)) * (1 - _sstep(xr - CORNER_HOLD * xr, xr, x))


def shares(L, V):
    """skin shares (maxilla, premaxilla) per vertex of V (record frame, SL): rig.js link.share, UJ_BONE path."""
    x, y = V[:, 0], V[:, 1]; xr = L['xr']; K = L['K']
    rear = 1 - _sstep(xr, xr + UJ_REAR * xr, x)
    sm = np.interp(np.clip(x, L['seam'][0, 0], L['seam'][-1, 0]), L['seam'][:, 0], L['seam'][:, 1])
    pl = _tab(L['PL'], x) if L['PL'] is not None else sm
    top = np.maximum(_tab(L['ML'], np.minimum(x, L['xmE'])), pl)
    depth = _tab(L['top'], x) - _tab(L['bot'], x)
    soft = np.maximum(0.5 * np.maximum(0, top - sm), 0.15 * depth)
    band = rear * np.where(y <= top, 1.0, 1 - np.clip((y - top) / soft, 0, 1) ** 2 * (3 - 2 * np.clip((y - top) / soft, 0, 1)))
    ok = (rear > 0) & (x >= K[0] - 0.3 * xr) & (y >= sm)
    if L['PL'] is None: return np.where(ok, band, 0.0), np.zeros(len(V))
    xpE = float(L['PL'][-1, 0]); fx = _pm_reach(L, x)
    Hm = np.maximum(0.5 * soft, UJ_ASC * L['asc_h'] * (1 - np.clip(x / xpE, 0, 1))) + 1e-9
    over = y - pl - L['cov']; u = np.clip(over / Hm, 0, 1)
    pm = fx * np.where(over <= 0, 1.0, 1 - u * u * (3 - 2 * u))
    return np.where(ok, (1 - fx) * band, 0.0), np.where(ok, pm, 0.0)


def tie_share(C, V, L, jaw_w):
    """the lower lip's jaw share at the tie point's x: the lip margin's lower side (mouth_rows[0], with its corner vertex), interpolated."""
    O = C['openings']; row = O['mouth_rows'][0]; NT = len(row); jr = O['jr']
    lo = [v for j, v in enumerate(row) if (j if j <= NT // 2 else NT - j) >= jr]
    x = V[lo, 0]; o = np.argsort(x); return float(np.clip(np.interp(L['tie'][0], x[o], np.asarray(jaw_w)[lo][o]), 0, 1))


def link_of(C, rec, V=None, jaw_w=None):
    """the upper jaw's linkage for a cage and a record (record.adapt's output or the raw record), or None: no maxilla in the record,
    or the planted fault 'no_upper_jaw' (tests only: the old scissor mouth, to show UJ1 catches it). The rig's bones and the pose's
    shares both come through here, so the export never carries an upper jaw the stress test did not pose. With the cage's V the tie
    reads the lower lip's jaw share (jaw_w, default pose.jaw_weights); without it the tie is the bone's (tie_w 1)."""
    if C.get('rig_fault') == 'no_upper_jaw': return None
    raw = rec.get('head_raw', rec) if isinstance(rec, dict) else rec
    if not raw or 'jaw' not in raw and 'record' not in raw: return None
    L = linkage(raw, C)
    if L is None or V is None: return L
    if jaw_w is None:
        from .pose import jaw_weights
        jaw_w = jaw_weights(C, V, rec)
    L = linkage(raw, C, tie_share(C, V, L, jaw_w))
    # a cage with the rictal fold (cage/mouth.py, openings.rictal) carries the lip membrane: the corner and the lower lip's rear go with
    # the maxilla (pose.maxilla_weights), so the bone turns its full swing x gape and the tie no longer bounds it (head round 2)
    if L is not None: L['free'] = bool(C['openings'].get('rictal')) and isinstance(rec, dict) and bool(rec.get('maxilla'))
    return L


def moves(L, deg):
    """(maxilla turn in degrees about -z through K, premaxilla slide (x, y, 0) in SL) at a gape of deg: what the rig's maxilla and
    premax bones do, exactly as apply() poses them (rig.skin, the export's hinge curves)."""
    return maxilla_turn(L, deg), np.r_[premax_slide(L, deg), 0.0]


PM_TURN_FREE = 0.0   # DEFAULT: share of the maxilla's turn the premaxilla takes when the maxilla turns its whole swing (link_of 'free'). The
                     # premaxilla slides on the skull's rostral cartilage, it does not swing with the maxilla: turned with it 30 deg about the
                     # knob the upper lip's plate tipped up at the front, a pale duck bill with a notch behind it (independent read, 5 Dec).
                     # Slid alone the lip tip goes 2.0 % SL forward and 1.15 down (turned: 1.7 and 0.67); every check alike


def premax_turn(L, deg):
    """the premaxilla bone's turn (degrees, about the maxilla's axis through K) at a gape of deg, before its slide."""
    return maxilla_turn(L, deg) * (PM_TURN_FREE if L.get('free') else 1.0)


def upper_jaw_rig(C, V, rec, jaw_w=None):
    """(maxilla share, premaxilla share, linkage) for pose.gape(..., uj=), or None (no maxilla in the record). rec: record.adapt's
    output (its head_raw) or the raw record. The shares take only what the lower jaw leaves of a vertex. No corner membrane here
    (rig.js sealM): pose.jaw_weights already blends the two lips' ends at the corner (the upper lip's end takes up to half the jaw),
    and a second trade on top of it drove the upper corner through the lower (tracer trevally: 48 crossing pairs)."""
    L = link_of(C, rec, V, jaw_w)
    if L is None: return None
    # which side of the slit, as pose.jaw_weights decides it: the lips, their lining and the loops by column (closed lips touch, so
    # a lower lip vertex can lie above the seam), and a lip's lining goes with its lip (a lining vertex held by its height alone
    # took the premaxilla's slide while the lip in front of it stayed: the corner's lining crossed the lip at 10 deg). An upper-side
    # lip vertex takes the shares no lower than the seam (rig.js share(p, upSide)): the lip's roll at the corner hangs below the
    # seam's end, and held there by its height it stayed while the margin and lining in its own column went down with the maxilla
    O = C['openings']; NT = len(O['mouth_rows'][0]); jr = O['jr']; nl = O.get('mouth_lining_rows', 2)
    lips = [(v, (j if j <= NT // 2 else NT - j) > jr) for row in O['mouth_rows'][:-1] + O['cavity_rows'][:nl] for j, v in enumerate(row)]
    up = np.array(sorted(set(v for v, lo in lips if not lo)), int); Vs = V.copy(); sm = L['seam']
    Vs[up, 1] = np.maximum(V[up, 1], np.interp(np.clip(V[up, 0], sm[0, 0], sm[-1, 0]), sm[:, 0], sm[:, 1]))
    wm, wp = shares(L, Vs)
    # the lower side hands from the corner's shares (its column moves as one piece, below) to none by the jaw's own corner blend
    # (pose.corner_blend): at the corner the two lips are one. (Held at 0 from the corner's first lower-lip column on, with the lower
    # lip in columns of its own one upper-lip spacing from the corner, the upper lip's last columns dropped with the maxilla through
    # the still lower lip's: snapper 32 of 36 crossing pairs at 10 deg, stress trevally 61 at 35)
    from .pose import corner_blend
    lo_ = np.array(sorted(set(v for v, lo in lips if lo)), int); m0 = O['mouth_rows'][0]
    if len(lo_):
        keep = 1 - corner_blend(V[lo_], rec, O['jaw_joint']); ref = np.where(V[lo_, 2] >= 0, m0[jr], m0[NT - jr])
        wm[lo_] = wm[ref] * keep; wp[lo_] = wp[ref] * keep
    # the corner's column moves as one piece (rig.js COR_ONE): every row's corner vertex takes the lip margin's corner shares. By their own places the rolls past the corner faded with x while the margin did not, and the
    # column sheared (tracer trevally: two flipped faces and 8 crossing pairs at 1.3 x the gape)
    m0 = O['mouth_rows'][0]
    for jc in (jr, NT - jr):
        ref = m0[jc]; a, b = wm[ref], wp[ref]
        for row in O['mouth_rows'][:-1] + O['cavity_rows'][:nl]: wm[row[jc]], wp[row[jc]] = a, b
    # the snout skin over the bones: the shares are smooth functions of (x, y) but meet the skull's 0 along a band edge that a pose
    # this large bends (a step in the snout's outline over the premaxilla at 35 deg): averaged over the skin as pose.soften does,
    # the lips' margin and their lining held where the rule put them. The upper lip's rows over the margin are skin that unfolds as the
    # premaxilla slides: held too, the whole slide was taken by the one row of cells where the rule ends (3.6 x its length at the
    # snapper's gape), and the fold drawn on it tore into a zigzag (22 Dec). Shared over the rows it is 1.9 x
    from .pose import soften
    lipset = set(v for row in O['mouth_rows'][:-1] + O['cavity_rows'][:nl] for v in row)
    eye = set(v for f, t in zip(C['faces'], C['ftag']) if t == 'eye' for v in f)
    skin = set(row[j] for row in O['mouth_rows'][1:-1] for j in range(NT) if (j if j <= NT // 2 else NT - j) < jr - 1) - set(O['mouth_rows'][0])
    if C.get('rig_fault') == 'lip_rows_held': skin = set()                 # tests only
    held = (lipset - skin) | eye; tags = ('body', 'cap', 'mouth')
    wm = soften(C, wm, held, it=UJ_SOFTEN, tags=tags); wp = soften(C, wp, held, it=UJ_SOFTEN, tags=tags)
    for row in O['cavity_rows'][1:nl]: wm[row] = wm[O['cavity_rows'][0]]; wp[row] = wp[O['cavity_rows'][0]]
    L['jaw_take'] = None
    if L.get('free') and jaw_w is not None:
        wm, wp, L['jaw_take'], L['jaw_out'] = _membrane(C, V, rec, jaw_w, wm, wp, lipset)
    elif jaw_w is not None:              # what the jaw, the throat bar and the covers leave (they meet the upper lip at the corner's floor)
        from .pose import cover_weights, hyoid_weights
        other = jaw_w + cover_weights(C, V, rec) + (hyoid_weights(C, V, rec, jaw_w) if isinstance(rec, dict) and rec.get('hyoid') else 0.0)
        room = np.clip(1 - other, 0, 1); s = wm + wp; k = np.where(s > room, room / np.maximum(s, 1e-12), 1.0); wm, wp = wm * k, wp * k
    used = np.zeros(len(V), bool); used[[v for f in C['faces'] for v in f]] = True
    if L['jaw_take'] is not None: L['jaw_take'] = np.where(used, L['jaw_take'], 0.0); L['jaw_out'] = np.where(used, L['jaw_out'], 0.0)
    return np.where(used, wm, 0.0), np.where(used, wp, 0.0), L


RICTUS_CAVITY = 1    # DEFAULT (iterations): the band's share eased into the cavity behind the lining rows first (0-3 alike; 5-8 left
                     # the stretch range at gape 35)
RICTUS_LIPS = 12     # DEFAULT (iterations): ... then over the lips' own rows and the cavity, nothing pinned: held by its rows the corner
                     # column sheared against the first lower-lip column and the rictal fold folded past the record's gape (SR1 gape 30-40
                     # at 6-10 iterations, 50 at 12, stress trevally)


RICTUS_JAWSKIN = 3   # DEFAULT: ... the cut there goes as the jaw's share to this power (1: GP3 0.27; 3: 0.19 with SR1 gape 50, stress trevally)
UPPER_HOLD = 0.5     # DEFAULT: share of the upper lip's columns, from the corner forward, over which its end hands from the rictus to the
                     # maxilla (0.25 and 1.0 each left one lining face tipped at the real gape)


def _membrane(C, V, rec, jaw_w, wm, wp, lipset):
    """(maxilla, premaxilla, rictus) shares with the lip membrane (head round 2: pose.maxilla_weights, the rictal fold). The maxilla's
    band, the corner column whole and the lower lip's rear MX_HOLD hanging from it take the bone's turn; the premaxilla keeps its hold
    on the lip's front. Where that share and the jaw's together are more than a vertex has (the corner, the lower lip's rear), the
    overlap goes to the rictus bone: the jaw's turn with the maxilla's on top (a child of the jaw, as rig.skin and Blender pose it).
    The plain trade (the overlap out of the jaw into the maxilla) hung the lower lip's rear from the corner without the jaw's drop
    and the lining behind it crossed the upper lip's from gape 10 (stress trevally: 52 pairs)."""
    from .pose import maxilla_weights, cover_weights, hyoid_weights, soften, smooth
    T = maxilla_weights(C, V, rec); O = C['openings']; nl = O.get('mouth_lining_rows', 2)
    if T is not None:
        # the band is the skin over the bone: off the lips' rows it gives way to the lower jaw's skin (softened over the cheek it reached
        # under the jaw, and the maxilla's turn dropped the jaw's underside behind the corner 0.9 % SL: a GP3 notch, stress trevally)
        own = np.zeros(len(V), bool); own[list(lipset)] = True
        T = np.where(own, T, T * (1 - np.clip(jaw_w, 0, 1))); wm = np.maximum(T, wm + wp) - wp
    other = cover_weights(C, V, rec) + (hyoid_weights(C, V, rec, jaw_w) if isinstance(rec, dict) and rec.get('hyoid') else 0.0)
    room = np.clip(1 - other, 0, 1); s = wm + wp; k = np.where(s > room, room / np.maximum(s, 1e-12), 1.0); wm, wp = wm * k, wp * k
    tk = np.clip(wm + wp - (1 - other - jaw_w), 0, jaw_w)
    wm = soften(C, wm, lipset, it=RICTUS_CAVITY, tags=('cavity',)); wp = soften(C, wp, lipset, it=RICTUS_CAVITY, tags=('cavity',))
    tk = soften(C, tk, lipset, it=RICTUS_CAVITY, tags=('cavity',))
    wm = soften(C, wm, set(), it=RICTUS_LIPS, tags=('mouth', 'cavity')); tk = soften(C, tk, set(), it=RICTUS_LIPS, tags=('mouth', 'cavity'))
    # the lower jaw's own skin past the lips (the mouth-tagged rows behind the lip rows) stays the jaw's: softened over it, the band
    # and the rictus dropped the jaw's underside behind the chin with the maxilla's turn (GP3 0.51-0.61 % SL at RICTUS_LIPS 12-16)
    mo = np.zeros(len(V), bool); mo[[v for f, t in zip(C['faces'], C['ftag']) if t == 'mouth' for v in f]] = True; mo[list(lipset)] = False
    cut = np.where(mo, np.clip(jaw_w, 0, 1), 0.0) ** RICTUS_JAWSKIN; wm = wm * (1 - cut); tk = tk * (1 - cut)
    for row in O['cavity_rows'][1:nl]: wm[row] = wm[O['cavity_rows'][0]]; wp[row] = wp[O['cavity_rows'][0]]; tk[row] = tk[O['cavity_rows'][0]]
    # what skinning allows: the rictus no more than the jaw or the band has, and the head bones together no more than the vertex
    tk = np.clip(np.maximum(tk, jaw_w + wm + wp + other - 1), 0, np.minimum(jaw_w, wm))
    over = jaw_w + wm + wp - tk + other - 1
    if (over > 1e-9).any():
        f = np.clip(1 - over / np.maximum(wm + wp - tk, 1e-12), 0, 1); wm = tk + (wm - tk) * f; wp = wp * f
    # the upper lip's end is the maxilla's: pose.jaw_weights gives it up to half the jaw (to blend a corner the upper jaw did not
    # move), and on the rictus that share dropped the upper lip's last columns by the jaw's turn too, below the corner: a sag whose
    # lining tipped over at the real gape (stress trevally, c1-c2 j10-11). There the jaw's share goes to the maxilla alone (q = 0),
    # handing over to the rictus at the corner column (q = 1) over UPPER_HOLD of the upper lip's columns
    NT = len(O['mouth_rows'][0]); jr = O['jr']; q = np.ones(len(V))
    for row in O['mouth_rows'][:-1] + O['cavity_rows'][:nl]:
        for j, v in enumerate(row):
            jj = j if j <= NT // 2 else NT - j
            if jj < jr: q[v] = float(smooth(1 - (jr - jj) / (UPPER_HOLD * jr)))
    jo = q * tk + (1 - q) * jaw_w
    return wm - q * tk, wp, q * tk, jo


def apply(V, uj, deg):
    """the upper jaw's move at a gape of deg (linear blend skinning of its bones, as the export rig does it): displacement. With the lip
    membrane, the rictus share (L['jaw_take'], taken out of the jaw's by pose.gape) moves by the jaw's turn after the maxilla's."""
    wm, wp, L = uj; ph = -math.radians(maxilla_turn(L, deg))
    Q = V.copy(); Q[:, :2] = _rot2(V[:, :2], L['K'], ph); s = premax_slide(L, deg)
    Qp = V.copy(); Qp[:, :2] = _rot2(V[:, :2], L['K'], -math.radians(premax_turn(L, deg)))
    D = wm[:, None] * (Q - V) + wp[:, None] * (Qp + np.r_[s, 0.0] - V)
    if L.get('jaw_take') is not None:
        J = Q.copy(); J[:, :2] = _rot2(Q[:, :2], L['joint'], math.radians(deg)); D = D + L['jaw_take'][:, None] * (J - V)
    return D


def protrusion_check(C, V, rec, deg=None):
    """UJ1: at the real gape (record gape_deg) the open mouth's upper lip comes forward and down with the premaxilla: the front vertex
    of the lip margin (mouth_rows[0], upper side) moves along the slide's direction by at least UJ1_MIN of the slide. A record with no
    maxilla is listed (UJ1_note), not failed: its DEFAULTS row already says the upper lip stays with the skull."""
    from .pose import gape_pose
    raw = rec.get('head_raw', rec)                                  # what the record asks for, whatever the rig delivers (a planted fault too)
    L = linkage(raw, C) if raw.get('jaw') or raw.get('record') else None
    if L is None: return dict(UJ1_pass=True, UJ1_note='not measured: the record has no maxilla (jaw.maxilla, jaw.maxKnob)')
    g = float(rec.get('gape_deg', 30.0) if deg is None else deg); O = C['openings']; NT = len(O['mouth_rows'][0]); jr = O['jr']
    up = [v for j, v in enumerate(O['mouth_rows'][0]) if (j if j <= NT // 2 else NT - j) <= jr]
    f = up[int(np.argmin(V[up, 0]))]; a = math.radians(LINK_PROT_DIR); u = np.array([-math.cos(a), -math.sin(a), 0.0])
    want = float(np.linalg.norm(premax_slide(L, g)))
    P = gape_pose(C, V, rec, g); got = float((P[f] - V[f]) @ u); R2 = lip_skin_stretch(C, V, P)
    share = got / want if want > 1e-12 else 0.0
    return dict(UJ1_lip_slide_pctSL=round(got * 100, 3), UJ1_slide_pctSL=round(want * 100, 3), UJ1_share=round(share, 3),
                UJ1_maxilla_turn_deg=round(maxilla_turn(link_of(C, rec, V) or L, g), 2), UJ1_pass=bool(want > 1e-12 and share >= UJ1_MIN), **R2)


UJ2_MAX = 2.4          # DEFAULT: most an edge of the skin over the upper lip may lengthen at the real gape. With the lip's rows held the snapper's
                       # took 3.6, the grouper's 2.6, and what is drawn there tore into a zigzag; with the slide shared 1.9 and 2.2
UJ2_MIN_LEN = 0.002    # DEFAULT (SL): edges shorter than a cell of the dense form are not read


def lip_skin_stretch(C, V, P):
    """UJ2: the skin over the upper lip unfolds evenly as the premaxilla slides: the most any edge between the upper lip's rows, and on
    to the snout beside them, lengthens from V to the open pose P."""
    O = C['openings']; NT = len(O['mouth_rows'][0]); jr = O['jr']
    up = set(row[j] for row in O['mouth_rows'][:-1] for j in range(NT) if (j if j <= NT // 2 else NT - j) < jr - 1)
    E = set((min(a, b), max(a, b)) for f, t in zip(C['faces'], C['ftag']) if t in ('body', 'mouth', 'cap') for a, b in zip(f, f[1:] + f[:1]) if a in up or b in up)
    if not E: return dict(UJ2_pass=True)
    E = np.array(sorted(E)); L0 = np.linalg.norm(V[E[:, 0]] - V[E[:, 1]], axis=1); ok = L0 > UJ2_MIN_LEN
    q = np.linalg.norm(P[E[ok, 0]] - P[E[ok, 1]], axis=1) / L0[ok]; m = float(q.max()) if len(q) else 1.0
    return dict(UJ2_lip_skin_stretch=round(m, 2), UJ2_pass=m <= UJ2_MAX)


# ---- the gill covers' fan (EXP-HEAD-1, export parity)
# pose.flare swings each cover outward about the vertical through its hinge and, with a gill V, blends its lower part (share k, by
# the depth below the hinge) toward a turn about the line from the hinge down to the V's apex, so cover and membrane open as one fan
# closed at the throat. The export had one bone a side (the vertical turn alone): its flare missed the stress test's by 2.5 % SL at
# the real angle. Here the same split as two bones a side, up (vertical) and fan (hinge -> apex), so linear blend skinning is the
# pose. pose.flare also clamps a vertex from swinging in across the throat; that is not a skin and is dropped here: on both trevally
# cages the clamp never changed a crossing or a flip from 10 to 60 deg.

def _hinge_z(C, V):
    hx, hy = C['openings']['opercle_hinge']
    near = np.argsort(np.hypot(V[:, 0] - hx, V[:, 1] - hy) + 10 * (V[:, 2] < 0))[:3]
    return float(np.abs(V[near, 2]).mean())


def cover_fan(C, V, rec, wc=None):
    """the covers' two bones a side for a cage with a gill V: {sg: dict(H, up, fan, u)} for sg = +1 (left, +z) and -1, or None (no
    gill V: the vertical turn alone, as before). up + fan = pose.cover_weights on that side."""
    from .pose import cover_weights, flare_apex, smooth
    apex = flare_apex(C)
    if apex is None: return None
    if wc is None: wc = cover_weights(C, V, rec)
    hx, hy = C['openings']['opercle_hinge']; zh = _hinge_z(C, V); out = {}
    for sg in (1, -1):
        m = V[:, 2] * sg > 0; H = np.array([hx, hy, sg * zh]); u = H - np.array([apex[0], apex[1], sg * abs(apex[2])])
        k = smooth(-(V[:, 1] - H[1]) / (0.5 * u[1] + 1e-9))
        out[sg] = dict(H=H, up=np.where(m, wc * (1 - k), 0.0), fan=np.where(m, wc * k, 0.0), u=u / np.linalg.norm(u), len=float(np.linalg.norm(u)))
    return out


def _rodrigues(P, H, u, th):
    d = P - H; c, s = math.cos(th), math.sin(th)
    return H + d * c + np.cross(u, d) * s + np.outer(d @ u, u) * (1 - c)


def flare_fan(P, F, deg):
    """the covers flared by deg (pose.flare's turns, as skin): P the points to move (the rest cage, or a posed one in the combo)."""
    a = math.radians(deg); Q = P.copy()
    for sg, f in F.items():
        th = -a * sg                                       # pose.flare: the +z cover turns by -deg about +y (and about u)
        Q = Q + f['up'][:, None] * (_rodrigues(P, f['H'], np.array([0.0, 1.0, 0.0]), th) - P) + f['fan'][:, None] * (_rodrigues(P, f['H'], f['u'], th) - P)
    return Q
