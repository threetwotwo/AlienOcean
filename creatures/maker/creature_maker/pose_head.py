"""The upper jaw's linkage (EXP-HEAD-1): the maxilla and premaxilla move as the lower jaw drops.

A bony fish's mouth is not a scissor. As the lower jaw turns down about its joint, the maxilla turns about its head (record
jaw.maxKnob) so its back end comes down over the mouth's corner, and the premaxilla (the upper jaw's margin, record jaw.premax,
carrying the upper lip) slides forward and down: the open mouth is a short tube pointing forward, not a cut back to the corner.
Ported from the Unreal-era cage rig (tools/creature_sculpt/cage/rig.js, MOUTH_LINK + UJ_BONE, jaw fundamentals v1, 10 Nov):
  - the maxilla turns as far as keeps the mouth's corner, which hangs from its back end, on the lower lip as the jaw carries it
    (corner_slide): the corner slides forward along the jaw until the open mouth is as deep as a living one (OPEN_DEPTH), the bone turning (MX_MOST at most) and gliding after it. Held instead to
    the one point of the lip it lies over at rest (to 22 Dec) it could turn 2 deg of a snapper's 32: the lower jaw opened alone, a duck's bill;
  - the premaxilla rides the maxilla's turn and slides LINK_PROT_DIR degrees below the body's axis by its protrusion (record
    linkage.protrusion at linkage.gape), in proportion to the gape, up to LINK_OVER of its stroke;
  - skin shares: the upper jaw's band runs from the mouth's seam up to the maxilla's line (or the premaxilla's, whichever is
    higher) and eases off above it; the premaxilla carries its lip and the skin over it along its whole length (to UJ_END of it),
    the skin above its line stretches over the ascending process' height; behind the premaxilla the lip is the maxilla's;
  - the lip membrane (bone 'rictus') carries the corner: the lower lip's rear part draws together along the jaw behind the maxilla's end,
    and the cheek's skin follows from behind (upper_jaw_rig).
Record units are scaled to SL as record.adapt does (1 / outline.end). Reads only the record and the cage; never form.py's plates.
"""
import math
import numpy as np

LINK_PROT = 0.06       # DEFAULT: protrusion as a share of the mouth's length at 25 deg, when the record has a premaxilla but no linkage
LINK_PROT_DIR = 35.0   # (deg): the premaxilla slides this far below the body's axis (MEASURED on an open-mouthed Lutjanus analis, record mouth._origin_open: about 35; rig.js had 30)
LINK_OVER = 1.25       # DEFAULT: past the record's stroke the premaxilla goes on to this share of its travel at most (rig.js)
UJ_END = (0.85, 1.2)   # DEFAULT: the premaxilla hands its lip over to the maxilla from 0.85 to 1.2 of its own length (rig.js)
UJ_ASC = 2.0           # DEFAULT: the snout skin over the premaxilla stretches over this share of the ascending process' height (rig.js 0.6:
                       # the protruded snout's outline kinked where the stretch began, Fable read of the Godot gape 4 Dec; 2.0 moves the
                       # snout's front with the lip, both trevally cages still clean to 1.3 x the gape)
CORNER_HOLD = 0.9      # DEFAULT: the premaxilla lets go of the lip over this share of the mouth's length before the corner (the corner's
                       # fold: rig.js UJ_SEAL put it at the bone's end, here a fixed share since the stress trevally's bone runs past the
                       # seam's end; it needs at least 0.2, the tracer trevally's bone ends 0.37 before the corner). At 0.35 the sweetlips' upper lip slid
                       # forward whole just in front of the corner, over a lower lip that draws together slowly: 86 crossing pairs, at 0.6 none (23 Dec);
                       # 0.9 since the slide is as long as measured (mouth.open.protrude)
LINING_OWN = 0.65      # DEFAULT: the lining inside the lower lip draws together by this share of its own place along the mouth at its inmost row (to 28 Dec wholly; a Moorish idol's then came out through the lip in front of it), by the lip's column in
                       # front of it at the margin. It lies further back than its lip, so by the lip's share alone its columns overtook each other as
                       # the mouth opened (grouper at 40 deg: 44 crossing pairs, 58 faces turned over; by its own place 0 and 14)
UJ_SOFTEN = 12         # DEFAULT: neighbour-averaging passes over the snout skin's shares (pose.SOFTEN_IT)
UJ_REAR = 0.1          # DEFAULT: behind the mouth's corner the band fades within this share of the mouth's length
MX_MOST = 40.0         # DEFAULT, ESTIMATE (deg): the maxilla never turns further; what the corner still needs is its glide (records: a swing of 25 to 30, trevally 25 to 40; at 65 a sergeant major's snout tipped over with it)
SLIDE_MOST = 0.6       # DEFAULT: the corner slides forward over no more than this share of the lower lip (a long mouth further and its cheek is drawn out half again as long; _lower_run keeps the lip in order well past it)
OPEN_DEPTH = 0.58      # at the record's gape the corner lies this many heights of the opening behind the line from lip to lip. MEASURED on an open-mouthed Lutjanus analis (record mouth.open:
                       # len 0.42 of front 0.72). Flat as a cut pipe draws hardest: a corner half a height back costs a third of the pull (Skorczewski et al. 2012)
OPEN_REAR = 0.3        # ... and its rear edge stands this high there, in heights of the opening. DEFAULT, by eye beside living mouths. MEASURED on the same photo 0.42 (rear 0.30 of front 0.72)
UP_EVEN = 0.7          # DEFAULT: the upper lip goes over from the premaxilla to the maxilla as evenly as a lower lip that slides this share of itself (_lower_run)
FOLD_LOW = 0.8         # DEFAULT: beside the corner the lower lip rises into that edge over this share of the mouth's length (at 0.15 it turned up within one row of points: a square cut, and a flat lip where a clownfish's is a bowl)
ROUND = 1.0            # DEFAULT: how much of that rise follows a circle (_round_end)
PREMAX_TURN = 0.75     # DEFAULT, ESTIMATE: the premaxilla tips by this share of the maxilla's turn (at 1 the forehead dents; at 0.4 the upper lip lies flat under a pointed nose, and a clownfish's mouth is a box)
SLIDE_EASE = 0.8       # DEFAULT, ESTIMATE: the corner slides a little slower at first than at last (1 = evenly, above 1 quicker at first: at 2 the lips crossed)
TURN_TABLE = 90        # deg of gape tabled
RUN = 0.93             # DEFAULT: the lower lip in front of this share of its length, from the corner, is wholly the jaw's (_lower_run)
UP_RUN = 0.2           # DEFAULT: the upper lip hands to the corner over this share of the mouth's length
FOLD_RUN = 0.35        # DEFAULT: beside the corner each lip eases into the fold the two share over this share of the mouth's length (all at once, the lips' outer rows, which
                       # lie behind the corner, swung on past it with the maxilla and cut through the lower lip at the full gape)
REAR_RUN = 1.0         # DEFAULT: behind the corner the skin's pull runs out over this many mouth lengths
WALL_FAR = 3.0     # DEFAULT (mouth lengths): the mouth's wall further than this behind the corner stays with the skull
WALL_ROWS = 3          # DEFAULT: over this many rings
SPLIT = 70.0           # DEFAULT (deg): behind the corner the jaw's side of the membrane hands to the maxilla's over this angle either side of the mouth line
LOW_RUN = 1.0          # DEFAULT: under the lower lip it runs out over this share of the way to the head's underside
UP_ROOM = 1.0          # DEFAULT: above the corner it runs out over this share of the way to the eye
SHEATH = 0.7          # DEFAULT, ESTIMATE: the skin of the upper jaw unfolds from the lip's top up to this share of the way from the mouth line to the eye's opening (or to the
                       # snout's profile, whichever is lower); what lies above is stretched over the preorbital bone and stays with the skull. In snappers and
                       # most perch-like fish the maxilla slips under that bone as the mouth shuts (record jaw.maxBlade, class 'sheathed'). Until 23 Dec the band ran on to the maxilla's own upper line and
                       # faded above it: a snapper's stripe under its eye was dragged down with the bone and kinked
SNOUT_RUN = 0.75        # DEFAULT: ... and at the snout it gives over at least this share of the mouth's length (short, it stood up in a step behind the lip)
SHEATH_EYE = 0.9       # DEFAULT: in front of the eye's lower front (this share of its radius forward) the edge runs on level to the snout
SHEATH_MIN = 0.2       # DEFAULT: the free strip is never narrower than this share of the mouth's length
BALANCE = 0.3        # DEFAULT: ... from here on behind the corner (share of the mouth's length)
TENSION = 0.15         # DEFAULT: how much the sheet is a drum skin (even stretch, a crease at its edges) beside a bent plate (no crease, half again the stretch in its middle)
UJ1_MIN = 0.5          # DEFAULT (UJ1): at the real gape the upper lip's front moves along the premaxilla's slide by at least this share of
                       # the slide (trevally: 0.90; the old scissor mouth: 0, the lip stays on the skull)


def _sstep(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / max(b - a, 1e-12), 0, 1); return t * t * (3 - 2 * t)


def _tab(P, x):
    P = np.asarray(P, float); o = np.argsort(P[:, 0]); return np.interp(x, P[o, 0], P[o, 1])


def linkage(rec_raw, C):
    """the upper jaw's frame from the raw record (dict with 'record') and the cage: None for a mouth with no maxilla (an eel's)."""""
    R = rec_raw.get('record', rec_raw); J = R.get('jaw') or {}; f = 1.0 / float(R['outline']['end'])
    ML, K = J.get('maxilla'), J.get('maxKnob')
    if not ML or len(ML) < 2 or not K: return None
    seam = np.asarray(R['mouth']['seam'], float) * f; xr = float(seam[-1, 0])
    ML = np.array(sorted([[p[0] * f, p[1] * f] for p in ML])); K = np.array([K[0] * f, K[1] * f])
    PL = np.array(sorted([[p[0] * f, p[1] * f] for p in J['premax']])) if J.get('premax') and len(J['premax']) >= 2 else None
    LK = J.get('linkage') or {}
    sp = bool(LK.get('gape')) and float(LK['gape']) > 0; stroke = float(LK['gape']) if sp else 25.0
    op = (R.get('mouth') or {}).get('open') or {}
    if op.get('protrude') and PL is not None: prot = float(op['protrude']) * float(np.linalg.norm(seam[-1] - seam[0]))      # MEASURED on a photo of the open mouth, a share of the mouth's length
    elif LK.get('protrusion') is not None: prot = float(LK['protrusion']) * (f if sp else xr)
    else: prot = LINK_PROT * xr if PL is not None else 0.0
    xmE = float(ML[-1, 0]); seam_at = lambda x: float(np.interp(x, seam[:, 0], seam[:, 1]))
    asc = J.get('premaxAsc') or {}
    asc_h = float(asc['len']) * f * math.sin(math.radians(float(asc.get('angle', 60)))) if asc.get('len') else 0.0
    lips = R.get('lips') or {}
    return dict(K=K, ML=ML, PL=PL, seam=seam, xr=xr, xmE=xmE, prot=prot,
                stroke=stroke, over=LINK_OVER if sp else 1.6, asc_h=asc_h, cov=float(lips.get('lipR', 0.0)) * f,
                joint=np.array(C['openings']['jaw_joint'], float),
                top=np.asarray(R['outline']['top'], float) * f, bot=np.asarray(R['outline']['bot'], float) * f,
                source='record jaw.maxilla, maxKnob, premax, premaxAsc, linkage (' + str(LK.get('_origin', 'no linkage: defaults')) + ')')


def _rot2(p, c, a):
    """points p (..., 2) turned by a radians about c (counter-clockwise in x toward the tail, y up: positive drops the front)."""
    d = np.asarray(p, float) - c; ca, sa = math.cos(a), math.sin(a)
    return c + np.stack([ca * d[..., 0] - sa * d[..., 1], sa * d[..., 0] + ca * d[..., 1]], -1)


def _lip_at(L, s, deg):
    """the point of the lower lip a share s of its length in front of the corner, as the jaw has carried it at a gape of deg."""
    P = _rot2(L['seam'], L['joint'], math.radians(deg))[::-1]; d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    return np.array([np.interp(s * d[-1], d, P[:, 0]), np.interp(s * d[-1], d, P[:, 1])])


def mouth_depth(L, s, deg):
    """how far the mouth's corner lies behind the line from lip to lip, in heights of the opening, with the corner a share s along the lower lip (side view)."""
    a = math.radians(LINK_PROT_DIR); q = L['prot'] * min(L['over'], deg / L['stroke']); up = L['seam'][0] - q * np.array([math.cos(a), math.sin(a)]); lo = _lip_at(L, 1.0, deg)
    ax = lo - up; H = float(np.linalg.norm(ax)); b = np.array([-ax[1], ax[0]]) / max(H, 1e-12); b = b if b[0] > 0 else -b; return float((_lip_at(L, s, deg) - up) @ b) / max(H, 1e-12)


def _rear(L, deg):
    """the rear edge of the open mouth at a gape of deg, from its foot on the lower lip to its head at the maxilla's end (x, y; OPEN_REAR)."""
    q = min(max(deg / L['stroke'], 0.0), 1.0); a = math.radians(LINK_PROT_DIR); pr = L['prot'] * min(L['over'], deg / L['stroke'])
    return OPEN_REAR * q * (L['seam'][0] - pr * np.array([math.cos(a), math.sin(a)]) - _lip_at(L, 1.0, deg))


def corner_slide(L, deg):
    """how far along the lower lip (share of it) the mouth's corner has slid at a gape of deg. The lip's skin draws it forward, and the jaw bone follows: at the record's gape it stands
    where the open mouth is as deep as a living one (OPEN_DEPTH), a little slower at first.
    To 28 Dec 2026 the bone led: the corner could lie only where the circle the bone's end goes round its knob meets the lip, and where that circle leaves the lip at once (trevally: a
    turn of 6 degrees at the full gape) or runs too flat (sergeant major) the open mouth was a wedge, cut back to the cheek."""
    if 's_open' not in L:
        lo, hi = 0.0, SLIDE_MOST; ok = lambda m: mouth_depth(L, m, L['stroke']) > OPEN_DEPTH and _lip_at(L, m, L['stroke'])[1] + 0.5 * _rear(L, L['stroke'])[1] <= L['seam'][-1, 1]      # (nor does an opening mouth lift its corner: a surgeonfish's lips point down, its lower lip still climbs forward at the full gape, and its chin was drawn up with the corner)
        if not ok(hi):
            for _ in range(40): m = 0.5 * (lo + hi); lo, hi = (m, hi) if ok(m) else (lo, m)
        L['s_open'] = hi
    return L['s_open'] * (1 - (1 - min(max(deg / L['stroke'], 0.0), 1.0)) ** SLIDE_EASE)


def corner_at(L, deg): return _lip_at(L, corner_slide(L, deg), deg)


def bone_end_at(L, deg):
    """where the maxilla carries its side of the mouth's corner: over the point of the lower lip that carries the other (corner_at), as high as the rear edge of the open mouth stands. Between the two
    the lip's skin hangs upright, and the corner is its middle: seen from the side the opening is a D. Both on one point of the lip made it a V."""
    return corner_at(L, deg) + _rear(L, deg)


def maxilla_turn(L, deg):
    """the maxilla's turn (degrees, its back end down and forward) at a gape of deg: it points at the mouth's corner, which the lip's skin draws forward (corner_slide),
    tabled a degree at a time (every reader, the export and the game read the same table)."""
    T = L.get('turns')
    if T is None:
        c = L['seam'][-1] - L['K']; at = [bone_end_at(L, g) - L['K'] for g in range(TURN_TABLE + 1)]
        T = L['turns'] = np.maximum.accumulate([min(max(-math.degrees(math.atan2(c[0] * p[1] - c[1] * p[0], c @ p)), 0.0), MX_MOST) for p in at])      # (it never turns back as the jaw goes on)
    return float(np.interp(deg, np.arange(TURN_TABLE + 1), T))


def maxilla_slide(L, deg):
    """the maxilla's move (x, y; SL) at a gape of deg, on top of its turn: what brings its end to the mouth's corner. Its head is no fixed pin: it glides forward on the snout with the premaxilla it
    is tied to. Held to a pin the corner hung half from a bone that ended elsewhere, and lay under the crest of the lower lip (29 Dec)."""
    return bone_end_at(L, deg) - _rot2(L['seam'][-1], L['K'], -math.radians(maxilla_turn(L, deg)))


def corner_move(L, deg):
    """the lip membrane's bone at a gape of deg: it turns with the lower jaw (by deg, the other way from the maxilla) and moves (x, y; SL)
    so that the mouth's corner is where the lip's skin has drawn it (corner_at). So the lower lip's rear part draws together ALONG the jaw. Its turn is
    taken about the knob here, the axis the three bones of the upper jaw share."""
    return corner_at(L, deg) - _rot2(L['seam'][-1], L['K'], math.radians(deg))


def premax_slide(L, deg):
    """the premaxilla's move (x, y; SL) at a gape of deg, on top of its turn with the maxilla: its slide, and what keeps its front end
    where it is while it turns (it swings down from the snout's tip, not round the maxilla's knob: that tipped the lip's front up)."""
    d = L['prot'] * min(L['over'], deg / L['stroke']); a = math.radians(LINK_PROT_DIR); t = L['PL'][0] if L['PL'] is not None else L['K']
    return np.array([-d * math.cos(a), -d * math.sin(a)]) + t - _rot2(t, L['K'], -math.radians(premax_turn(L, deg)))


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


def link_of(C, rec, V=None, jaw_w=None):
    """the upper jaw's linkage for a cage and a record (record.adapt's output or the raw record), or None: no maxilla in the record,
    or the planted fault 'no_upper_jaw' (tests only: the old scissor mouth, to show UJ1 catches it). The rig's bones and the pose's
    shares both come through here, so the export never carries an upper jaw the stress test did not pose."""
    if C.get('rig_fault') == 'no_upper_jaw': return None
    raw = rec.get('head_raw', rec) if isinstance(rec, dict) else rec
    if not raw or 'jaw' not in raw and 'record' not in raw: return None
    L = linkage(raw, C)
    if L is None or raw is rec or not isinstance(rec, dict) or not rec.get('maxilla'): return L
    # the mouth as it was built (a style may have moved it: record.stylize), not as the record has it
    sm = np.array(sorted(map(list, rec['mouth']['line'])))[:, :2]; old = L['seam']; mx = rec['maxilla']
    if L['PL'] is not None: L['PL'] = L['PL'] + np.c_[0 * L['PL'][:, 0], np.interp(L['PL'][:, 0], sm[:, 0], sm[:, 1]) - np.interp(L['PL'][:, 0], old[:, 0], old[:, 1])]
    ML = np.array(sorted(map(list, mx['line'])))[:, :2]; L.update(seam=sm, xr=float(sm[-1, 0]), K=np.array(mx['knob'][:2], float), ML=ML, xmE=float(ML[-1, 0])); return L


def moves(L, deg):
    """(maxilla turn in degrees about -z through K, premaxilla slide (x, y, 0) in SL) at a gape of deg."""
    return maxilla_turn(L, deg), np.r_[premax_slide(L, deg), 0.0]


def uj_move(L, name, deg):
    """(turn in degrees about -z through K, move (x, y, 0) in SL) of one bone of the upper jaw at a gape of deg, exactly as apply() poses it."""
    if name == 'maxilla': return maxilla_turn(L, deg), np.r_[maxilla_slide(L, deg), 0.0]
    return (-float(deg), np.r_[corner_move(L, deg), 0.0]) if name == 'rictus' else (premax_turn(L, deg), np.r_[premax_slide(L, deg), 0.0])


def premax_turn(L, deg):
    """the premaxilla bone's turn (degrees, about the maxilla's axis through K) at a gape of deg, before its slide: a share of the maxilla's (PREMAX_TURN). In life it slides down the snout on its
    rising arm and tips less, while the maxilla behind it swings. Turned as far as the maxilla (to 29 Dec; harmless while that turned 21 degrees) it tipped the snout's skin over with it: a dent in the forehead."""
    return PREMAX_TURN * maxilla_turn(L, deg)


def _round_end(q):
    """1 at the mouth's corner, 0 from q = 1 on: the profile of a quarter circle, so that the two lips meet in a round end. By an eased step they ran along together at first and met in a pinch."""
    q = min(max(float(q), 0.0), 1.0); return (1 - ROUND) * (1 - q * q * (3 - 2 * q)) + ROUND * (1 - math.sqrt(1 - (1 - q) ** 2))


def _lower_run(u, d):
    """the corner's share along the lower lip, u = 0 at the corner .. 1 at its tip: 1 at the corner, 0 in front of RUN. Its slope, times the
    share d of the lip the corner slides over, stays under 1, so the lip's rear part draws together behind the maxilla's end and never
    passes itself; the front of the lip, with its teeth, stays the jaw's."""
    r = min(max(RUN, 1.12 * d * 1.12), 0.97); e = 0.12 * r; t = np.clip(np.asarray(u, float), 0, r)          # straight, with its two ends rounded over e
    y = np.where(t < e, t * t / (2 * e), np.where(t > r - e, (r - e) - (r - t) ** 2 / (2 * e), t - e / 2)); return 1 - y / (r - e)


def elastic(C, V, w, pins, tags):
    """w held at `pins`, and over the faces of `tags` between them as a thin elastic sheet lies: the smoothest field there is (little bending, even stretch; solved on
    the mesh, edges by length). A rule by region with a few passes of averaging left a crease wherever two rules met; a sheet has none."""
    import scipy.sparse as sp
    from scipy.sparse.linalg import splu
    E = np.array(sorted(set((min(a, b), max(a, b)) for f, t in zip(C['faces'], C['ftag']) if t in tags for a, b in zip(f, f[1:] + f[:1]))))
    on = np.unique(E); at = -np.ones(len(V), int); at[on] = np.arange(len(on)); i, j = at[E[:, 0]], at[E[:, 1]]; n = len(on)
    k = 1 / np.maximum(np.linalg.norm(V[E[:, 0]] - V[E[:, 1]], axis=1), 1e-4); A = sp.coo_matrix((np.r_[k, k], (np.r_[i, j], np.r_[j, i])), (n, n)).tocsr()
    d = np.asarray(A.sum(1)).ravel(); L = (sp.diags(d) - A).tocsr(); Q = (L @ sp.diags(1 / d) @ L + TENSION * L).tocsr()      # bending, and the pull of a stretched sheet
    held = np.zeros(n, bool); held[[at[v] for v in pins if at[v] >= 0]] = True; fr = np.where(~held)[0]; hd = np.where(held)[0]; out = w.copy(); lu = splu(Q[fr][:, fr].tocsc())
    out[on[fr]] = np.clip(lu.solve(-(Q[fr][:, hd] @ w[on[hd]])), 0, 1); return out


def sheath_line(L, rec, x, lip=None):
    """y of the preorbital's lower edge at x: above it the skin is the skull's (SHEATH). lip: (x, y) of the lip's top, from the snout back."""
    sm = L['seam']; c = sm[-1]; ml = float(c[0] - sm[0, 0]); y0 = np.interp(x, *np.asarray(sm if lip is None else lip).T); lim = _tab(L['top'], x); eye = rec.get('eye') if isinstance(rec, dict) else None
    if eye:      # the eye's opening from below, and in front of it the line on from its lower front
        r = float(eye.get('orbit', 0.0)); q = np.clip((x - eye['x']) / max(r, 1e-6), -SHEATH_EYE, 1); lim = np.minimum(lim, eye['y'] - r * np.sqrt(1 - q * q))
    up_ = max(UJ_ASC * L['asc_h'], SNOUT_RUN * L['xr']); front = 1 - _sstep(0.0, 1.0, (x - sm[0, 0]) / up_)      # over the premaxilla's rising arm the snout's skin goes with it, up to the arm's top
    return y0 + np.maximum(np.maximum(SHEATH * (lim - y0), SHEATH_MIN * ml), front * up_)


def upper_jaw_rig(C, V, rec, jaw_w=None):
    """(maxilla share, premaxilla share, linkage) for pose.gape(..., uj=), or None (no maxilla in the record); L['corner'] is the lip
    membrane's share, L['keep'] what jaw, throat bar and body keep of theirs. rec: record.adapt's
    output (its head_raw) or the raw record. The upper lip is the two bones' whole; the lower lip is the jaw's and hands to the membrane
    toward the corner (_lower_run); behind and round the corner the cheek's skin follows it and runs out to rest."""
    L = link_of(C, rec, V)
    if L is None: return None
    from .pose import soften, cover_weights, eye_held
    O = C['openings']; NT = len(O['mouth_rows'][0]); jr = O['jr']; nl = O.get('mouth_lining_rows', 2); x, y = V[:, 0], V[:, 1]; sm = L['seam']
    c = sm[-1]; tip = sm[0]; ml = float(c[0] - tip[0]); cs = _sstep; rows = O['mouth_rows'][:-1] + O['cavity_rows'][:nl]
    col = lambda j: j if j <= NT // 2 else NT - j; lips = O['mouth_rows'][:min(4 if O.get('lip_rows') else 2, len(O['mouth_rows']) - 1)] + O['cavity_rows'][:nl]      # the lips' own rows and their lining
    lipset = set(v for row in lips for v in row); lower = np.zeros(len(V), bool); upper = lower.copy()
    seam = np.where(x <= c[0], np.interp(x, sm[:, 0], sm[:, 1]), c[1] + (x - c[0]) * (L['joint'][1] - c[1]) / max(L['joint'][0] - c[0], 0.25 * ml))
    front = x < c[0]; lower[front & (y < seam)] = True; upper[front & (y >= seam)] = True
    for row in rows:
        for j, v in enumerate(row):
            if front[v] or v in lipset: lower[v], upper[v] = col(j) > jr, col(j) < jr
    # the upper lip's shares, no lower than the seam (the roll hangs under it)
    Vs = V.copy(); up = np.array([v for v in lipset if upper[v]], int); Vs[up, 1] = np.maximum(y[up], np.interp(x[up], sm[:, 0], sm[:, 1])); wm, wp = shares(L, Vs)
    # the corner's own field
    g = float(rec.get('gape_deg', 30.0)) if isinstance(rec, dict) else 30.0; 
    L['slide_share'] = d = corner_slide(L, g); u = np.clip((c[0] - x) / ml, 0, 1)
    along = np.where(lower, _lower_run(u, d), np.where(upper, 1 - cs(0, UP_RUN, u), 1 - cs(0, REAR_RUN * ml, x - c[0])))
    bot = _tab(L['bot'], x); ht = np.maximum(LOW_RUN * (seam - bot), 0.15 * ml); eye = rec.get('eye') if isinstance(rec, dict) else None
    hu = max(UP_ROOM * float(c[1] * -1 + (eye['y'] - eye.get('r', 0.0) if eye else 0.0)), 0.25 * ml)
    T = along * np.where(y < seam, 1 - cs(0, 1, (seam - y) / ht), 1 - cs(0, 1, (y - seam) / hu))
    # which bone carries it: the lower lip and the skin under the corner go with the jaw's side of the membrane, the upper with the maxilla,
    # and straight behind the corner each by the other's turn (one lifts, one drops: together they leave the cheek a plain pull forward, and nothing rides up)
    hinge = (c - tip) / np.linalg.norm(c - tip); r_ = V[:, :2] - c; a_ = np.degrees(np.arctan2(r_ @ np.array([-hinge[1], hinge[0]]), r_ @ hinge))
    mid = max(maxilla_turn(L, g), 1.0); mid = np.log(mid / (g + mid)) / np.log(0.5)
    # (and never more of the jaw's side than leaves the skin where it lies, turn and glide together: the membrane turning with the jaw lifts what is behind the joint)
    ym, yr = ((_rot2(V[:, :2], L['K'], -math.radians(t)) + m[:2] - V[:, :2])[:, 1] for t, m in (uj_move(L, 'maxilla', g), uj_move(L, 'rictus', g)))
    level = np.where(yr <= 0, 1.0, np.clip(-ym, 0, None) / np.maximum(np.clip(-ym, 0, None) + np.maximum(yr, 0), 1e-9))
    F = np.where(upper, 0.0, np.where(lower, 1.0, np.minimum((1 - cs(-SPLIT, SPLIT, a_)) ** mid, level)))
    m0 = O['mouth_rows'][0]
    deep = {id(r): LINING_OWN * i / max(nl - 1, 1) for i, r in enumerate(O['cavity_rows'][:nl])}      # the lining's rows, by how far in they lie
    for row in lips:
        for j, v in enumerate(row):
            q = m0[j]; h = 0.5 * _round_end(u[q] / FOLD_RUN); F[v] = 0.5 if col(j) == jr else 1 - 0.5 * _round_end(u[q] / FOLD_LOW) if col(j) > jr else h      # (either lip eases into the fold it shares with the other)
            T[v] = 1.0 if col(j) == jr else _lower_run(u[q] + deep.get(id(row), 0.0) * (u[v] - u[q]), d) if col(j) > jr else 1 - cs(0, UP_RUN, u[q])      # (upper: the maxilla's, by F)
            if col(j) == jr: wm[v] = wp[v] = 0.0
            elif col(j) > jr: wm[v] = wp[v] = 0.0
            else: wm[v] = float(_lower_run(u[q] + deep.get(id(row), 0.0) * (u[v] - u[q]), UP_EVEN)) if L['PL'] is not None else 1.0; wp[v] = 1 - wm[v]      # (evenly, as the lower lip: by an eased step its middle was squeezed half again as hard and buckled)
    still = set(v for f, t in zip(C['faces'], C['ftag']) if t in ('eye', 'gill') for v in f); wc = np.clip(cover_weights(C, V, rec), 0, 1) if isinstance(rec, dict) else 0.0
    for w in (T, wm, wp): w[list(still)] = 0.0; w *= 1 - wc
    held = lipset | still; tags = ('body', 'cap', 'mouth', 'cavity')
    wr = T * F; wm = wm * (1 - T) + T * (1 - F); wp = wp * (1 - T); wr, wm, wp = (soften(C, w, held, it=UJ_SOFTEN, tags=tags) for w in (wr, wm, wp))
    if C.get('rig_fault') != 'dragged_cheek':
        # the skin between lip and bone is a sheet: it is held along the lips, on the preorbital, at the eye, at the preopercle and along the head's underside, and hangs free between
        skin = np.zeros(len(V), bool); skin[[v for f, t in zip(C['faces'], C['ftag']) if t in ('body', 'cap', 'mouth', 'eye') for v in f]] = True; skin[[v for r in O['cavity_rows'] for v in r]] = False      # ('mouth' faces: the lips and the snout round them, out to the head's rings)
        firm = set(v for f, t in zip(C['faces'], C['ftag']) if t == 'gill' for v in f) | eye_held(C)      # (the eye's roll and all within it; the patch round it is skin: held whole, it stood still a hand's breadth from the maxilla's end)
        rear_x = c[0] + REAR_RUN * ml; crest = np.array(sorted([V[v, 0], V[v, 1]] for j, v in enumerate(lips[2 if O.get('lip_rows') else 0]) if col(j) < jr - 2)); lipset = set(v for row in lips[:3 if O.get('lip_rows') else 2] + O['cavity_rows'][:nl] for v in row)      # (the bevel behind the fold is skin: the fold is what unrolls first)
        bone = skin & ((y > sheath_line(L, rec, x, crest)) | (x > rear_x) | (y < seam - ht)); bone[list(lipset)] = False
        for w in (wr, wm, wp): w[bone] = 0.0
        pins = np.where(bone | ~skin)[0].tolist() + list(lipset | firm); inner = [np.where(skin, 0, w) for w in (wr, wm, wp)]
        wr, wm, wp = (np.where(skin, elastic(C, V, w, pins, ('body', 'cap', 'mouth', 'eye')), i) for w, i in zip((wr, wm, wp), inner))
        # behind the corner the sheet says how much goes with the mouth, the split says with which bone (F, above: straight behind the corner each by the other's
        # turn, a plain pull forward). Solved apart the two lost that balance on the way out, and a trevally's cheek rode up 0.11 % SL as its mouth opened (GP2)
        b_ = np.where(skin, cs(0, BALANCE * ml, x - c[0]), 0.0); t_ = wr + wm; wr, wm = (1 - b_) * wr + b_ * t_ * F, (1 - b_) * wm + b_ * t_ * (1 - F)
    # the mouth's wall behind the lips' lining is braincase and pharynx, not lip: it lets go of these bones ring by ring, and with its distance from the lips
    # (a filefish's second ring lies 12 mouth lengths behind them: the maxilla's turn swung the throat's roof through its floor, 104 crossing faces)
    used = np.zeros(len(V), bool); used[[v for f in C['faces'] for v in f]] = True
    for i, row in enumerate(O['cavity_rows'][nl:], 1):
        for w in (wr, wm, wp): w[row] *= (1 - _sstep(0, WALL_ROWS + 1, i)) * (1 - _sstep(0, WALL_FAR * ml, x[row] - c[0]))
    # the covers' share is theirs (the flare's own pose): the mouth's bones take what they leave, and jaw, throat bar and body keep L['keep'] of theirs
    room = 1 - wc; tot = wr + wm + wp; f = np.where(tot > room, room / np.maximum(tot, 1e-12), 1.0); wr, wm, wp = wr * f, wm * f, wp * f
    L['keep'] = np.clip((room - (wr + wm + wp) * used) / np.maximum(room, 1e-12), 0, 1)
    L['corner'] = np.where(used, wr, 0.0); return np.where(used, wm, 0.0), np.where(used, wp, 0.0), L


def apply(V, uj, deg):
    """the upper jaw's move at a gape of deg (linear blend skinning of its bones, as the export rig does it): displacement."""
    wm, wp, L = uj; Q, U = V.copy(), V.copy(); Q[:, :2] = _rot2(V[:, :2], L['K'], -math.radians(maxilla_turn(L, deg))); U[:, :2] = _rot2(V[:, :2], L['K'], -math.radians(premax_turn(L, deg))); R = V.copy(); R[:, :2] = _rot2(V[:, :2], L['K'], math.radians(deg))
    return wm[:, None] * (Q - V) + wp[:, None] * (U - V) + wm[:, None] * np.r_[maxilla_slide(L, deg), 0.0] + wp[:, None] * np.r_[premax_slide(L, deg), 0.0] + L['corner'][:, None] * (R + np.r_[corner_move(L, deg), 0.0] - V)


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


UJ2_MAX = 3.3          # DEFAULT: most an edge of the skin over the upper lip may lengthen at the real gape. With the lip's rows held the snapper's
                       # took 3.6, the grouper's 2.6, and what is drawn there tore into a zigzag; with the slide shared 1.9 and 2.2 (limit 2.4 to 23 Dec). Since then the skin above the preorbital's
                       # edge stays with the skull (SHEATH), as it does on a fish, so the strip under it unfolds alone, over a slide as long as measured: 2.7 all along it on
                       # the snapper, 3.1 at most, no tear seen; the old dragged cheek takes 9.7 with that slide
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
