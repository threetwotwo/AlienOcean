"""Pose stress tests: open the mouth (gape) and flare the gill covers in steps, and check that the neighbouring parts (lips,
cheeks, eye socket, gill cover, throat floor, cavity) never cross or poke through each other.

Weights come from the cage's own structure, not from paint: the jaw is one field in the side view round the rictus and
the jaw joint (jaw_weights); the gill flap and the cover skin behind the opercle hinge follow the cover, and with a gill V
so does the membrane under the head. Pivots: record jaw joint and opercle hinge (or DEFAULT).
The same weights become the jaw and opercle bones in the export.
"""
import math
from collections import defaultdict
import numpy as np


def smooth(t): t = np.clip(t, 0, 1); return t * t * (3 - 2 * t)


SOFTEN_IT = 12      # DEFAULT: neighbour-averaging passes over the structural weights


def soften(C, w, pins, it=SOFTEN_IT, tags=None):
    """average each free weight with its mesh neighbours, holding the pinned ones. The structural rules (by column, by
    region, by tag) leave steps where two rules meet: a vertex at 1 beside one at 0 folds the face between them once the
    pose is large (the stylized range found these at gape 50 and flare 15). Skinning wants weights that vary smoothly."""
    nb = [[] for _ in range(len(w))]
    for f, t in zip(C['faces'], C['ftag']):
        if tags is not None and t not in tags: continue      # only across these faces (the skin: a lining is not its neighbour)
        for a, b in zip(f, f[1:] + f[:1]): nb[a].append(b); nb[b].append(a)
    free = np.array([bool(nb[v]) for v in range(len(w))]); free[list(pins)] = False; fi = np.where(free)[0]
    w = w.copy()
    for _ in range(it): w[fi] = np.array([w[nb[v]].mean() for v in fi])
    return w


HINGE = 3.0                 # DEFAULT: the corner blends over this many times the gap it must take up (gape x rictus-to-joint)
HINGE_MIN = 0.009           # DEFAULT: and never over less than three lip thicknesses (SL)
HINGE_LIPS = 0.5            # DEFAULT: nor over more than this share of the mouth's length: the front of each lip is its jaw's
CORNER_JAW = 0.9            # DEFAULT: the jaw's share at the corner itself. The lower lip lies on the dentary, a stiff bar, right back to the corner, and
                            # the corner hangs from that bar; what stretches is the upper side, the fold between maxilla and jaw. Shared half
                            # and half (22 Dec and before) the rear half of the lower lip lagged: a jaw bent like a banana (0.55 % SL, snapper)
LOWER_BLEND = 0.12          # DEFAULT: ... and the lower lip is wholly the jaw's from this share of the mouth's length in front of the corner
FAN = 45.0                  # DEFAULT: half-angle of the blend between rictus and joint (deg)
FADE_START = 30.0           # DEFAULT: the jaw's fade below the joint starts no later than this angle from the jaw line (deg)
FADE_PAST = 35.0            # DEFAULT: and ends this far past the ray its turn carries neither up nor down (deg; that ray leans forward of
                            # straight down by half the record gape). Behind that ray the jaw's share lifts the skin and the throat bar
                            # (hyoid_weights), which takes the rest of each vertex, carries it down. Faded out at a fixed 170 deg the jaw
                            # out-lifted the bar (grouper and lionfish throats rose 0.56 % SL: GP2); 70 past the ray still lifted 0.1-0.4
                            # on seven fish; ended right on the ray (no bar) the mandible ridge folded (r8mouth/parked) and the stylized
                            # gape fell short of SR1 (batfish, glassy sweeper, porcupinefish)
FLOOR_FROM = 1.5           # DEFAULT: ... starting this share of that length in front of the hypohyal
FLOOR_RUN = 0.4            # DEFAULT: the jaw lets go of that floor over this share of the way from hypohyal to joint
FLOOR_CHIN = (-0.4, 1.4)    # DEFAULT: the bar takes the floor over from the jaw between these shares of the mouth's length, evenly: skin spans from chin to throat in one straight
                            # line. Eased in over 0.3-1.2 (to 23 Dec) the change was steepest where jaw and bar drop most apart: the snapper's throat hung as a wall
                            # behind its chin, a dent of 0.59 % SL, 0.80 in a strike (GP3). Not from further ahead: at -0.6 the chin itself was no longer the jaw's
FLOOR_SOFTEN = 3           # DEFAULT: neighbour-averaging passes over it
FLOOR_WIDE = 0.8           # DEFAULT: ... within this share of the head's half width
FADE_ROOM = 2.0           # DEFAULT: the fade is at least this many times wider than the narrowest that keeps a ring of throat skin in
                            # order at the stylized gape: skin at angle psi turns by g w(psi), and a smoothstep over a width D has slope 1.5 / D
                            # at most, so D > 1.5 g. (1.15 folded the throat at 45 deg of gape on trevally once the fade ended on the ray.)


def corner_blend(V, rec, J):
    """per vertex, how far the two lips' moves are their own: 0 at the mouth's corner (the record mouth line's end), whole HINGE x the
    gap the corner must take up (gape x corner-to-joint) away from it, within HINGE_MIN and HINGE_LIPS of the mouth (jaw_weights; the
    upper jaw's shares, pose_head.upper_jaw_rig, hand across the corner by the same blend)."""
    ml = np.array(rec['mouth']['line']); ml = ml[np.argsort(ml[:, 0])]; R = ml[-1]; d = float(np.linalg.norm(np.asarray(J, float) - R))
    hinge = min(max(HINGE * np.radians(rec.get('gape_deg', 30.0)) * d, HINGE_MIN), HINGE_LIPS * float(np.linalg.norm(R - ml[0])))
    return smooth(np.linalg.norm(V[:, :2] - R, axis=1) / hinge)


LEAD_ROUND = (0.25, 1.8)      # DEFAULT, ESTIMATE: a lower lip that stands ahead is round: so much of the lead on the line where the lips meet, all of it so far under it (x the lead). All of it on the line stood out as a shelf with a sharp edge (bigeye trevally, 2 Jan 2027)


def jaw_lead(C, V, rec):
    """where each point of the cage stands ahead of the place the head's outline gives it (n x 3: what to add), for a fish whose lower jaw is longer than its upper one (record mouth.lead: by how much, a share of
    the length, at the chin's tip; a living bigeye trevally's leads by .007 to .012, 2 Jan 2027). A longer jaw is the same jaw drawn out from its joint: all of it at the tip, nothing at the joint, and nothing
    on the upper one. The outline alone cannot say it: a snout is one round nose to it, and a line drawn back over the mouth made a beak of both lips. The export lays it on the finished levels (skin, lining, gum and teeth
    alike, by the jaw's own weights), so every map and fold that was measured on the plain head stays where it was."""
    k = float((rec.get('mouth') or {}).get('lead') or 0.0); V = np.asarray(V, float)
    if not k: return np.zeros((len(V), 3))
    tip, J = float(V[np.array(C['openings']['mouth_rows'][0]), 0].min()), float(rec['jaw_joint'][0]); go = k * np.asarray(jaw_weights(C, V, rec), float) * np.clip((J - V[:, 0]) / (J - tip), 0, 1)
    L = np.asarray(rec['mouth']['line'], float); L = L[np.argsort(L[:, 0])]; fall = np.interp(V[:, 0], L[:, 0], -np.gradient(L[:, 1], L[:, 0]))
    t = np.clip((np.interp(V[:, 0], L[:, 0], L[:, 1]) - V[:, 1]) / (LEAD_ROUND[1] * k), 0, 1); go = go * (1 - (1 - LEAD_ROUND[0]) * (1 - t) ** 2); return np.c_[-go, go * np.maximum(fall, 0), 0 * go]      # (up the mouth's own line, which falls toward its corner: pushed level, the lower lip came away from the upper one and a pink slit stood open along the side)


def jaw_weights(C, V, rec, fade_end=None):
    """one field in the side view (x, y), the same for the skin and for the lining under it. The jaw turns about an axis
    across the body, so a field that does not change with z moves the skin and the lining under it together: a wall keeps
    its thickness, and a face folds only where the field itself is too steep. Its frame is the lower jaw's own line, from
    the mouth tip to the jaw joint (the mandible): along it, and square to it toward the skull. The line from rictus to
    joint was the frame before; it is as short as 0.6 % SL and points anywhere (up, on the sweetlips and the blenny), and
    the whole field turned with it. The field is built round the two points of the hinge:
      rictus   the upper lip stays (0), the lower lip goes (1), and they blend to CORNER_JAW at the corner: the upper lip over the
               length the corner has to stretch (the real rictal fold has that much spare skin), the lower lip over LOWER_BLEND. A blend by column count was too short
               on a sparse lower lip and too long on a dense one.
      between  rictus and joint the blend is a lens through both points (circle arcs), narrow at both ends. The skull side
               of it is taken across the jaw line: above the line from rictus to joint, and behind the joint above the jaw
               line carried on. A joint that does not lie behind the rictus along the jaw leaves no line between them: the
               jaw line through the rictus divides.
      joint    behind and below the joint the jaw fades out by angle about the joint, from the jaw line downward. A fade
               by x squeezed the throat skin far below the joint: how far a point moves grows with its distance from the
               joint, an angle does not. A turn about the joint carries down only what lies in front of the ray from the
               joint that leans forward of straight down by half the turn; what lies behind it rides up. The throat bar
               (hyoid_weights) takes what the jaw leaves there and carries it down, so the throat never rises (GP2).
               The fade ends FADE_PAST past that ray; fade_end (deg from the jaw line) overrides it: tests only."""
    O = C['openings']; NT = len(O['mouth_rows'][0]); jr = O['jr']; J = np.array(O['jaw_joint'], float)
    ml = np.array(rec['mouth']['line']); ml = ml[np.argsort(ml[:, 0])]; R = ml[-1]
    e = J - ml[0]; e = e / np.linalg.norm(e); n = np.array([-e[1], e[0]]) * (1 if e[0] > 0 else -1)    # e: back along the jaw; n: skull side
    P = V[:, :2]; a, b = P - R, P - J; s, h = a @ e, a @ n; sj, hj = (J - R) @ e, (J - R) @ n
    # which side: in front of the rictus the slit divides (lips, their lining and the loops by column: closed lips touch);
    # behind it the line from rictus to joint, then the jaw line on from the joint
    front = s < 0
    div = hj * np.clip(s / sj, 0, 1) if sj > 1e-9 else 0.0
    up = np.where(front, P[:, 1] >= np.interp(P[:, 0], ml[:, 0], ml[:, 1]), h >= div)
    for row in O['mouth_rows'][:-1] + O['cavity_rows'][:O.get('mouth_lining_rows', 2)]:
        for j, v in enumerate(row):
            jj = j if j <= NT // 2 else NT - j
            if jj != jr and front[v]: up[v] = jj < jr
    ra, rb = np.linalg.norm(a, axis=1), np.linalg.norm(b, axis=1)
    lens = np.pi - np.arccos(np.clip((a * b).sum(1) / (ra * rb + 1e-15), -1, 1))     # 0 on the segment rictus-joint, pi beyond its ends
    w = smooth(0.5 - np.where(up, lens, -lens) / (2 * np.radians(FAN)))
    # the blend stops short of the lip tips: the front of each lip belongs to its jaw. A joint far behind the rictus
    # (trevally: 5 % SL, as long as its mouth) asked for a blend longer than the mouth; the upper lip's tip then went 20 %
    # of the way down with the jaw and the lower lip's only 80 %: a snout that droops and a mouth that hardly opens.
    cb = corner_blend(V, rec, J); low = smooth(np.linalg.norm(a, axis=1) / (LOWER_BLEND * float(np.linalg.norm(R - ml[0])))); q = CORNER_JAW
    w = np.where(w < 0.5, 2 * q * w, q + (1 - q) * (2 * w - 1)); w = q + (w - q) * np.where(up, cb, np.maximum(cb, low))
    ang = lambda q: (lambda p_: np.where(p_ < -90, p_ + 360, p_))(np.degrees(np.arctan2(-(q @ n), -(q @ e))))   # 0 toward the mouth tip, 90 below
    psi = ang(b); g2 = np.radians(rec.get('gape_deg', 30.0)) / 2
    end = float(ang(np.array([-np.sin(g2), -np.cos(g2)]))) + FADE_PAST if fade_end is None else float(fade_end)
    start = max(min(end - FADE_ROOM * 1.5 * gape_target(rec), FADE_START), 0.0)
    w = w * smooth((end - psi) / (end - start))
    # the floor between the two halves of the jaw is not the jaw's: behind the hypohyal it hangs from the throat bar (hyoid_weights takes what
    # is left here), and the jaw keeps its sides. Held by the jaw, whose drop runs out toward its joint, it stood up in a notch between
    # chin and throat (GP3 0.7-0.8 % SL, snapper and grouper with a throat that drops)
    if rec.get('hyoid') and C.get('rig_fault') != 'jaw_floor':
        fr = hyoid_frame(rec)[1]; b_ = np.array(rec['outline']['bot']); lo = np.interp(P[:, 0], b_[:, 0], b_[:, 1]); mid_ = np.interp(P[:, 0], [R[0], J[0]] if J[0] > R[0] else [J[0], R[0] + 1e-9], [R[1], J[1]] if J[0] > R[0] else [J[1], R[1]])
        w_ = np.array(rec['outline']['hw']); hw = np.interp(P[:, 0], w_[:, 0], w_[:, 1]); run = FLOOR_RUN * max(J[0] - fr[0], 0.02)
        fl = (smooth((P[:, 0] - fr[0]) / run + FLOOR_FROM) * smooth(1.2 - np.abs(V[:, 2]) / np.maximum(FLOOR_WIDE * hw, 1e-4)) * smooth((mid_ - P[:, 1]) / np.maximum(0.8 * (mid_ - lo), 1e-4)))
        lip = [v for row in O['mouth_rows'][:4 if O.get('lip_rows') else 2] + O['cavity_rows'][:O.get('mouth_lining_rows', 2)] for v in row]; fl[lip] = 0.0      # (the lips are the jaw's)
        t_, r_ = float(ml[0][0]), float(R[0]); q_ = np.clip(((P[:, 0] - t_) / max(r_ - t_, 1e-6) - FLOOR_CHIN[0]) / (FLOOR_CHIN[1] - FLOOR_CHIN[0]), 0, 1); chin = q_      # (a joint right on the mouth's corner brings the bar forward under the chin)
        w = w * (1 - chin * soften(C, fl, lip, it=FLOOR_SOFTEN, tags=('body', 'mouth', 'cavity')))
    for row in O['cavity_rows'][1:O.get('mouth_lining_rows', 2)]: w[row] = w[O['cavity_rows'][0]]    # a lip's lining goes with its lip
    still = set(v for f, t in zip(C['faces'], C['ftag']) if t == 'gill' for v in f) | eye_held(C)      # (the whole patch round the eye held, the skin tore open along its lower edge: 5.6 times its length on a snapper whose patch reaches the mouth's corner)
    w[list(still)] = 0.0
    used = np.zeros(len(V), bool); used[[v for f in C['faces'] for v in f]] = True
    return np.where(used, w, 0.0)


def eye_held(C):
    """the vertices that stay with the eye: its roll's foot and all within it. The patch round it (rings 0 and 1, tagged 'eye' too) is skin and moves with its neighbours."""
    if C['openings'].get('eye_rings'): return set(v for rg in C['openings']['eye_rings'] for r in rg[2:] for v in r)
    return set(v for f, t in zip(C['faces'], C['ftag']) if t == 'eye' for v in f)


def cover_weights(C, V, rec):
    O = C['openings']; hx, hy = O['opercle_hinge']
    rear = np.array(rec['cover']['rear']); preop = np.array(rec['cover']['preop'])
    ylo, yhi = min(rear[:, 1].min(), preop[:, 1].min()), max(rear[:, 1].max(), hy)
    xr = lambda y: np.interp(y, rear[np.argsort(rear[:, 1]), 1], rear[np.argsort(rear[:, 1]), 0])
    xp = lambda y: np.interp(y, preop[np.argsort(preop[:, 1]), 1], preop[np.argsort(preop[:, 1]), 0])
    x, y = V[:, 0], V[:, 1]
    inside = (y > ylo) & (y < yhi) & (x < xr(y) + 1e-4) & (x > xp(y) - 0.01)
    hwt = np.array(rec['outline']['hw']); hw = np.interp(x, hwt[:, 0], hwt[:, 1])
    # the two covers swing apart: weight fades out toward the ventral and dorsal midline, where left meets right
    w = inside * smooth((x - xp(y) + 0.01) / 0.02) * smooth((np.abs(V[:, 2]) - 0.25 * hw) / np.maximum(0.35 * hw, 1e-9))      # (a point past the snout has no width: 0 / 0 gave it no weight at all but nan)
    gv = O.get('gill_v'); memb = np.zeros(len(V), bool)
    if gv:      # the branchiostegal membrane opens with the cover: the skin outside the V edge, under the opercle's lower side
        ex, ez = zip(*gv['edge'])
        memb = (x > ex[0]) & (x < ex[-1] + 1e-4) & (y < np.interp(x, *zip(*gv['under']))) & (np.abs(V[:, 2]) > np.interp(x, ex, ez))
        w = np.maximum(w, memb * 1.0)
    flaps = set(v for s in O['gill_flaps'] for v in s)
    skin = set(v for f, t in zip(C['faces'], C['ftag']) if t in ('body',) for v in f)
    w = np.where([v in skin or v in flaps for v in range(len(V))], w, 0.0)
    for v in flaps: w[v] = 1.0
    # the round over the slit (plates.round_edge) is the flap's own edge: its crest row starts as the flap does. (Read off where it
    # lies, low on the round toward the body, it pulled the softened flap under 0.5: the flap's middle no longer went with the cover)
    for p in C.get('plate_rows', []):
        if p.get('open') and p.get('crest'):
            for k_ in p['crest'][1:-1]:
                if k_ not in flaps: w[k_] = 1.0
    # the slit opens as a lens: the flap goes with the cover, the body lip under it stays with the body, and the two
    # ends, where flap and lip are one vertex, go as far as the skin round them does. (An end held at 0 beside a flap at 1
    # and cover skin at 0.7 was a step: the lining next to it swung out through the skin at the first degrees of flare.)
    rows_ = O.get('gill_rows', []); ends = set(r[0][e] for r in rows_ for e in (0, len(r[0]) // 2))
    lip = set(v for rows in rows_ for v in rows[0] + rows[-1]) - flaps - ends
    for v in lip: w[v] = 0.0
    # ... held from the roll's outer foot inward (cage/eye.py rings: 0 the patch border, 1 the flat skin, 2 the roll's foot, 3 its crest, 4
    # the rim): the patch's two outer loops are skin and soften with the cover. (Held whole, the patch border stood at 0 beside cover skin
    # at 0.26-0.38: the snapper's patch reaches 0.22 SL over the preopercle since the crown, and those faces flipped at 20 deg, GF1)
    eye = eye_held(C)
    inner = set(v for f, t in zip(C['faces'], C['ftag']) if t in ('cavity', 'mouth') for v in f)
    lining = set(v for rows in rows_ for r in rows[1:-1] for v in r)
    for v in eye | inner: w[v] = 0.0
    mid = set(np.where((np.abs(V[:, 2]) < 0.25 * hw) & ~memb)[0].tolist()) - flaps    # left and right swing apart: the midline holds
    w[list(mid)] = 0.0
    # the flap is the cover's own edge and takes the weight of the cover skin it ends (held at 1 it stood proud of a
    # cover that fades toward the throat and the nape, and tore from it in the stylized range)
    w = soften(C, w, lip | eye | inner | mid, tags=('body', 'eye', 'mouth', 'cap'))    # body lip, eye, mouth, midline stay put
    # the gap under a plate's edge (cage/plates.py) lies a gap's width behind the margin and moves with it. (A preopercle margin on
    # an eye patch's frame is held with the eye; its gap row, softened to 0.2 beside it, swung through the strip between them at
    # 20 deg of flare: glow goby, 4 faces flipped, GF1.)
    for p in C.get('plate_rows', []):
        if p.get('gap') and (p.get('gap_m') or len(p['gap']) == len(p['margin'])):
            for g, m in zip(p['gap'], p.get('gap_m') or p['margin']): w[g] = w[m]      # (round a corner turned away a gap row has three vertices to its margin's one: gap_m)
        # ... and so does the wall under a plate's edge (plates.edge: the bevel row lies EDGE_W from its margin row). With weights
        # of their own, read off where each lies, the wall's two rows turned by different angles and it flipped (snapper: 6 faces
        # at 20 deg of flare, GF1)
        if p.get('lens') and p.get('bevel') and len(p['bevel']) == len(p['margin']):
            for b_, m in zip(p['bevel'][1:-1], p['margin'][1:-1]): w[b_] = w[m]      # (its two end vertices are the margin's own: at a slit's end, the body lip)
            for k_, m in zip((p.get('crest') or [])[1:-1], p['margin'][1:-1]): w[k_] = w[m]      # ... and the crest row of the round over an opening's edge (plates.round_edge)
    # the lower jaw is the jaw's: the cover takes at most what the jaw leaves of a vertex. (The softened cover faded out
    # over the jaw skin in front of the joint, 8 % on vertices the jaw holds at 99 %: more than one whole, which the
    # export rig had to scale down, and the exported gape was no longer the stress pose's.)
    w = np.minimum(w, 1.0 - jaw_weights(C, V, rec))
    # passage rows: each lining vertex follows its own vertex of the slit, fading to the fixed hole in the cavity wall
    for rows in rows_:
        for r, row in enumerate(rows[1:-1], 1):
            for k, v in enumerate(rows[0]): w[row[k]] = w[v] * (1.0 - r / (len(rows) - 1))
    # the throat bar comes before the cover: the floor between the gill V's arms, and the membrane's front end where its rays hang
    # from the bar, go with the bar. (Held by the cover, the gill V's ventral leg stood still while the floor beside it dropped:
    # a pinched crease at the apex, or the slit's body lip crossing its own passage.) The flare's fan turns about the line from the
    # hinge to the apex, so what the bar takes there is what the flare hardly moves anyway
    if rec.get('hyoid'): w = np.minimum(w, 1.0 - jaw_weights(C, V, rec) - hyoid_weights(C, V, rec))
    return np.clip(w, 0.0, 1.0)


def _turn(P, pivot, deg):
    """points P turned by deg about the axis across the body (+z) through pivot (x, y): positive drops what lies in front of it."""
    a = math.radians(deg); c, s = math.cos(a), math.sin(a); xj, yj = pivot
    dx, dy = P[..., 0] - xj, P[..., 1] - yj
    R = np.array(P, float, copy=True); R[..., 0] = xj + c * dx - s * dy; R[..., 1] = yj + s * dx + c * dy
    return R


def gape(V, w, joint, deg, hy=None, uj=None):
    """the mouth opened by deg: the jaw turns about its joint; with hy = (weights, pivot, share) the throat (hyoid) bar turns
    with it about its own rear end by share x deg (linear blend skinning of both bones, as the export rig does it); with
    uj = pose_head.upper_jaw_rig(...) the maxilla turns and the premaxilla slides forward and down (EXP-HEAD-1)."""
    keep = 1.0 if uj is None else uj[2]['keep']; w = w * keep       # what the upper jaw and the lip membrane leave (pose_head)
    P = V + w[:, None] * (_turn(V, joint, deg) - V)
    if hy is not None:
        wh, pv, k = hy; P = P + (wh * keep)[:, None] * (_turn(V, pv, k * deg) - V)
    if uj is not None:
        from .pose_head import apply as _uj_apply
        P = P + _uj_apply(V, uj, deg)
    return P


# ---- the throat (hyoid) bone
# A fish opens its mouth with two bars, not one: the lower jaw turns down about the quadrate, and the hyoid bar, the floor of the
# mouth from the hypohyal (behind the chin, tied between the jaw's rami) back to the interhyal (inside the cover), turns down about
# its rear end. With the jaw alone the throat under and behind the jaw joint hung still or rode UP as the jaw dropped (a turn about
# the joint lifts what lies behind it): a dropped chin with a notch behind it, the open-mouth "balloon" (export r7-r10, trevally:
# the throat behind the joint rose 0.5-0.8 % SL at the real gape). The hyoid carries that floor down instead.
HYOID_UP = 1.0      # DEFAULT: the bar's weight fades in below the jaw's divide carried on to the bar's pivot over this share of the
                    # bar's front-to-joint distance (0 on the divide: the cheek and the skull side never go with the floor)
HYOID_SKIN = 0.85   # DEFAULT: ... and over no more than this share of the way down to the throat's underside
HYOID_GIRDLE = 0.35  # DEFAULT, own guess, judged against open-mouth photos (hyoid_frame)
HYOID_BACK = 0.8   # DEFAULT: and runs out toward its pivot over this share of the bar's length (0 at the pivot: the turn itself
                    # carries the floor less and less toward the pivot, drop = angle x distance; a fade centred on the pivot carried the
                    # floor behind it up into the gill passages, crossings)
HYOID_FRONT = 0.35  # DEFAULT: the bar's weight runs out over this share of its length in front of the hypohyal (whole at it)


def hyoid_frame(rec):
    """(pivot, front) of the throat's floor. It does not end at the bar's own rear joint: behind it the floor goes on into the isthmus, and the
    girdle the bar is pulled by swings back with it, so the floor bends down as one bag from chin to belly. Bent about the bar's rear joint
    alone the bag stopped short in a step in front of it. The pivot lies HYOID_GIRDLE of the bar's length behind that joint."""
    H = rec.get('hyoid') or {}; p, f = np.array(H['pivot'], float), np.array(H['front'], float); return p + HYOID_GIRDLE * (p - f), f


def hyoid_share(C, rec):
    """the bar's turn per degree of gape: the hypohyal is tied between the jaw's rami (intermandibular and hyoid ligaments), so at
    the real gape the bar's front drops exactly as far as the jaw carries that point. Measured from the record's own bones, so a
    long-jawed fish with a short hyoid turns its bar further than a short-jawed one with a long bar."""
    pv, fr = hyoid_frame(rec); J = np.array(C['openings']['jaw_joint'], float); g = rec.get('gape_deg', 30.0)
    want = _turn(fr, J, g)[1]
    lo, hi = 0.0, 3.0
    for _ in range(50):
        m = 0.5 * (lo + hi)
        if _turn(fr, pv, m * g)[1] > want: lo = m
        else: hi = m
    return 0.5 * (lo + hi)


def hyoid_weights(C, V, rec, jaw_w=None):
    """one field in the side view (x, y), the same for skin and lining (as the jaw's, so the floor and the mouth lining over it move
    together): 0 on the jaw's divide carried on to the bar's pivot, 1 from HYOID_UP below it and over HYOID_BACK toward
    the pivot and toward its front (the chin in front of the hypohyal is the jaw's); it takes what the jaw leaves of a vertex, and
    the gill covers take what both leave (cover_weights; rows sum to 1)."""
    pv, fr = hyoid_frame(rec); J = np.array(C['openings']['jaw_joint'], float)
    wj = jaw_weights(C, V, rec) if jaw_w is None else jaw_w
    ml = np.array(rec['mouth']['line']); tip = ml[np.argmin(ml[:, 0])]
    # the skull side is above the jaw's divide (the mouth line to the rictus, rictus to joint, as jaw_weights divides), carried on
    # from the joint to the bar's pivot: the upper lip and the snout stay with the skull even where they hang below the bar's line
    R = ml[-1]; kx, ky = np.array([tip[0], R[0], J[0], pv[0]]), np.array([tip[1], R[1], J[1], pv[1]]); o = np.argsort(kx)
    P = V[:, :2]; below = np.interp(P[:, 0], kx[o], ky[o]) - P[:, 1]
    up = max(HYOID_UP * float(np.linalg.norm(J - fr)), 1e-4)
    bar = pv - fr; bl = np.linalg.norm(bar); along = (pv - P) @ (bar / bl)            # distance in front of the pivot along the bar
    # whole at the hypohyal and run out in front of it over HYOID_FRONT (ahead of it the chin is the jaw's; under the rami the
    # bar takes what the jaw leaves). Faded to 0 at the hypohyal itself, the bar and the jaw both let go of the throat behind
    # it (weights summing to 0.73 there): the open throat's outline had a notch where the floor met the jaw (export r11, GP3)
    # and whole on the throat's underside, however shallow the head is there: that skin hangs from the bar (a low bar left it 0.3-0.45 of the
    # turn on snapper and grouper: a throat that did not answer the mouth, Gary 22 Dec)
    b_ = np.array(rec['outline']['bot']); room = np.interp(P[:, 0], kx[o], ky[o]) - np.interp(P[:, 0], b_[:, 0], b_[:, 1]); up = np.clip(HYOID_SKIN * room, 0.004, up)
    w = smooth(below / up) * smooth(along / (HYOID_BACK * bl)) * smooth((bl * (1 + HYOID_FRONT) - along) / (HYOID_FRONT * bl))
    still = eye_held(C)       # the lips: the jaw holds the lower lip whole, the bar takes only what it leaves
    w[list(still)] = 0.0
    used = np.zeros(len(V), bool); used[[v for f in C['faces'] for v in f]] = True
    return np.where(used, np.clip(np.minimum(w, 1.0 - wj), 0.0, 1.0), 0.0)


def hyoid_rig(C, V, rec, jaw_w=None, cover_w=None):
    """(weights, pivot, share) for gape(..., hy=); None for a record with no hyoid frame. (cover_w: unused, the cover yields to the bar)"""
    if not rec.get('hyoid'): return None
    return hyoid_weights(C, V, rec, jaw_w), tuple(hyoid_frame(rec)[0]), hyoid_share(C, rec)


def gape_pose(C, V, rec, deg, jaw_w=None):
    """the full open-mouth pose (jaw + throat bar), as the stress tests, the sheets and the export use it."""
    wj = jaw_weights(C, V, rec) if jaw_w is None else jaw_w
    from .pose_head import upper_jaw_rig
    return gape(V, wj, C['openings']['jaw_joint'], deg, hyoid_rig(C, V, rec, wj), upper_jaw_rig(C, V, rec, wj))


def flare(V, w, hinge, deg, zh, apex=None):
    """each cover swings outward about a vertical axis through the opercle hinge (x, z on the skin at the hinge). With a
    gill V the part below the hinge swings about the line from the hinge down to the V's apex on the isthmus, so the cover
    and its membrane open as one fan that stays closed at the throat."""
    a = math.radians(deg); P = V.copy()
    for sg in (1, -1):
        m = V[:, 2] * sg > 0; H = np.array([hinge[0], hinge[1], sg * zh]); d = V[m] - H; c, s = math.cos(a), -math.sin(a) * sg
        rot = lambda u: H + d * c + np.cross(u, d) * s + np.outer(d @ u, u) * (1 - c)
        P[m] = rot(np.array([0.0, 1.0, 0.0]))
        if apex is not None:
            u = H - np.array([apex[0], apex[1], sg * abs(apex[2])]); k = smooth(-d[:, 1] / (0.5 * u[1] + 1e-9))[:, None]
            P[m] = (1 - k) * P[m] + k * rot(u / np.linalg.norm(u))
            P[m, 2] = sg * np.maximum(sg * P[m, 2], sg * V[m, 2])      # a cover swings out, never in across the throat
    return V + w[:, None] * (P - V)


def flare_apex(C):
    return (C['openings'].get('gill_v') or {}).get('apex')


# ---- triangle-triangle intersection (vectorised edge-through-triangle test on grid-hashed candidates)
# ---- the maxilla's swing over the mouth corner
# As the mouth opens the maxilla turns about the knob at its head and its rear end swings down and forward over the lower jaw
# (25-40 deg on a trevally; record jaw.linkage.swing). The cage carries ONE skin from the upper lip over the corner to the lower
# jaw, so a rig that turns the maxilla's band whole and leaves the lower lip still drives the band's rear end through the lower
# lip (export thread, exp_head1: crossings from 10 deg, 74 pairs at 15). On the fish the two are joined by the lip membrane and
# the rictal fold: the lower lip's rear part hangs from the corner and goes with it. Three rules of the weights carry that:
#   the corner column of the lips (the lip loop, a lip's rows, their lining) is one piece and goes with the band;
#   the lower lip's rear MX_HOLD of its length follows the corner, easing from 0 at that point to the corner's own share;
#   the band's turn runs out behind the corner over MX_REAR mouth lengths (a short fade folded the cheek on the corner).
# The weights are softened over the skin with the lip rows pinned, as the jaw's are.
MX_TURN = 25.0      # DEFAULT of the test (deg): the low end of the swing the export thread measured on its head rig
MX_HOLD = 0.8       # DEFAULT: share of the lower lip's length, from the corner forward, that follows the corner
MX_REAR = 1.0       # DEFAULT: the band's turn runs out over this many mouth lengths behind the corner
MX_TOP = 0.5        # DEFAULT: above the maxilla's line the band fades over this share of the line's height over the mouth line ...
MX_TOP_MIN = 0.15   # DEFAULT: ... and over no less than this share of the head's depth there (both as export PR #277 shares them)
MX_FRONT = 0.3      # DEFAULT: the band starts this share of the mouth's length in front of the knob
MX_LO_ROOM = 2.0    # DEFAULT: under the mouth line the share falls over this many times the narrowest fade that keeps the skin in order (see maxilla_weights)


def maxilla_weights(C, V, rec, hold=MX_HOLD, rear_len=MX_REAR, soft=SOFTEN_IT):
    """the share of the maxilla's turn each vertex takes; None for a record with no maxilla knob and line.
    hold=0, soft=0: the hard band (the upper lip whole, the lower lip still): the planted fault of MX1."""
    mx = rec.get('maxilla')
    if not mx: return None
    O = C['openings']; NT = len(O['mouth_rows'][0]); jr = O['jr']; nl = O.get('mouth_lining_rows', 2)
    K = np.array(mx['knob'], float); ML = np.array(mx['line'], float); ml = np.array(rec['mouth']['line']); ml = ml[np.argsort(ml[:, 0])]
    xr = float(ml[-1, 0]); mlen = float(ml[-1, 0] - ml[0, 0]); x, y = V[:, 0], V[:, 1]
    sm = np.interp(np.clip(x, ml[0, 0], xr), ml[:, 0], ml[:, 1]); top = np.interp(np.minimum(x, ML[-1, 0]), ML[:, 0], ML[:, 1])
    to, bo = np.array(rec['outline']['top']), np.array(rec['outline']['bot']); depth = np.interp(x, to[:, 0], to[:, 1]) - np.interp(x, bo[:, 0], bo[:, 1])
    fade = np.maximum(MX_TOP * np.maximum(0, top - sm), MX_TOP_MIN * depth)
    rear = 1 - smooth((x - xr) / (rear_len * mlen)); band = rear * (1 - smooth((y - top) / fade))
    w = np.where((rear > 0) & (x >= K[0] - MX_FRONT * mlen) & (y >= sm), band, 0.0)
    # under the mouth line the skin hands down from the lip membrane's share (MX_HOLD, by x along the lower lip, the corner's whole
    # behind it) to none over MX_LO_ROOM x the drop the turn gives the corner (a smoothstep over D has slope 1.5 / D, so D > 1.5 x the
    # drop keeps the skin in order). Cut at the mouth line and softened by hops alone, the fall was a few rows wherever the loops
    # crowd, and they crowd round the corner: there the lower lip, held near 1, came down past the loop behind it at 0.74 (trevally,
    # with the lower lip in columns of its own one upper-lip spacing from the corner: 8 flipped faces, 0.4 % SL loops under a 2 % SL drop)
    drop = 2 * math.sin(math.radians(MX_TURN) / 2) * float(np.hypot(xr - K[0], ml[-1, 1] - K[1])); D = MX_LO_ROOM * 1.5 * drop
    # the membrane's share by x is the lower lip's own (MX_HOLD of its length from the corner, below), so the skin under the lip never
    # takes more than the lip over it
    O = C['openings']; NT = len(O['mouth_rows'][0]); jr = O['jr']; m0 = O['mouth_rows'][0]
    lcols = list(range(NT // 2, jr - 1, -1)); Lp = V[[m0[j] for j in lcols]]
    arc = np.r_[0, np.cumsum(np.linalg.norm(np.diff(Lp, axis=0), axis=1))]; s_l = arc / max(arc[-1], 1e-12)
    sh_l = smooth((s_l - (1 - hold)) / hold) if hold > 0 else (s_l >= 1).astype(float); o_ = np.argsort(Lp[:, 0])
    sh_x = np.interp(x, Lp[o_, 0], np.maximum.accumulate(sh_l[o_]), left=0.0, right=1.0)
    lo_w = rear * sh_x * (1 - smooth((sm - y) / D))
    w = np.where((rear > 0) & (x >= K[0] - MX_FRONT * mlen) & (y < sm), lo_w, w)
    # the lips: the lip loop, the rows of a lip with rows (crest, fold, rise) or the first loop behind a plain one, and their lining
    rows = O['mouth_rows'][:min(4 if O.get('lip_rows') else 2, len(O['mouth_rows']) - 1)] + O['cavity_rows'][:nl]; m0 = O['mouth_rows'][0]
    still = sorted(set(v for f, t in zip(C['faces'], C['ftag']) if t in ('eye', 'gill') for v in f)); w[still] = 0.0      # the eye and the cover stay
    for row in rows:
        for j, v in enumerate(row): w[v] = 0.0 if (j if j <= NT // 2 else NT - j) > jr else band[v]      # the upper lip goes whole (to its tip), the lower lip stays
    for jc, cols in ((jr, range(NT // 2, jr - 1, -1)), (NT - jr, range(NT // 2, NT - jr + 1))):
        cols = list(cols)
        if hold > 0:                      # the lip membrane: the lower lip's rear part follows the corner
            arc = np.r_[0, np.cumsum(np.linalg.norm(np.diff(V[[m0[j] for j in cols]], axis=0), axis=1))]; s = arc / max(arc[-1], 1e-12)
            for i, j in enumerate(cols):
                sh = float(smooth((s[i] - (1 - hold)) / hold)) * w[m0[jc]]
                for row in rows: w[row[j]] = sh
        for row in rows: w[row[jc]] = w[m0[jc]]             # the corner is one piece
    if soft:
        # (over the cavity too: the oval T behind the lining took the band as it lies, cut at the mouth line's height, and with the
        # corner column straight on along the mouth line its corner point fell under the cut: 0 beside the corner's 1 and the
        # upper oval's 0.9, the lining sheared over itself, 34 crossing pairs at MX_TURN on the MX1 test's mouth)
        # held: the lip margin and the row behind it, their lining, and the upper lip's rows. A lower lip's rows past those (crest, fold,
        # rise: cage/mouth.lip_rows) are skin that hands from the margin's share to the cheek's: held at the margin's share the rise row
        # stood at 0.84 over the first loop's 0.53 where the lower lip's loops swing round the corner column (run straight on along
        # the mouth line), and that face flipped (MX1 test's mouth). Freed on the plain loop behind a plain lip too, the damsel's lower
        # lip crossed the skin (3 pairs)
        lo_side = lambda j: (j if j <= NT // 2 else NT - j) > jr
        pin = set(v for k, row in enumerate(rows) for j, v in enumerate(row) if k < 2 or k >= len(rows) - nl or not lo_side(j))
        w = soften(C, w, pin | set(still), it=soft, tags=('body', 'cap', 'mouth', 'cavity'))
    for row in O['cavity_rows'][1:nl]: w[row] = w[O['cavity_rows'][0]]
    used = np.zeros(len(V), bool); used[[v for f in C['faces'] for v in f]] = True
    return np.where(used, w, 0.0)


def maxilla_swing(C, V, rec, deg=MX_TURN, gape_deg=None, weights=None, jaw_w=None):
    """the mouth opened to the record's gape and the maxilla turned deg about its record knob (linear blend, as the export rig).
    Counted over the open mouth alone (what the gape itself crosses or flips is GP1's): new crossing triangle pairs by kind
    (skin with skin, lining with skin, lining with lining) and flipped skin faces. MX1 passes with no skin crossing and no flip.
    The rig is the one the export wears (pose_head.upper_jaw_rig: the corner slides along the lower jaw as the bone swings), at its own turn; `weights` asks
    for the plain blend of before 22 Dec (the planted fault, and records that rig cannot read). Until 23 Dec MX1 went on judging that blend, which no fish
    in the game wore any more: it failed the trevally's and the angelfish's sound mouths and would have passed a broken one."""
    from .mesh import SKIN_TAGS
    from .pose_head import upper_jaw_rig, maxilla_turn
    if weights is None:
        wj_ = jaw_weights(C, V, rec) if jaw_w is None else jaw_w; uj = upper_jaw_rig(C, V, rec, wj_)
        if uj is not None:
            g = rec.get('gape_deg', 30.0) if gape_deg is None else gape_deg; S = stress(C, V, rec, gape_steps=[g], flare_steps=(), jaw_w=wj_)['gape'][g]
            return dict(applicable=True, deg=round(float(maxilla_turn(uj[2], g)), 1), gape_deg=g, new_crossings=dict(skin_skin=S['new_crossings'], lining_skin=0, lining_lining=0),
                        flipped=S['flipped'], moved_verts=int((uj[0] + uj[1] > 0.01).sum()), MX1_pass=S['new_crossings'] == 0 and S['flipped'] == 0)
    wm = maxilla_weights(C, V, rec) if weights is None else weights
    if wm is None: return dict(applicable=False, MX1_pass=True)
    g = rec.get('gape_deg', 30.0) if gape_deg is None else gape_deg
    wj = jaw_weights(C, V, rec) if jaw_w is None else jaw_w        # the jaw and the throat bar alone: the upper jaw's own rig (pose_head) is GP1's
    Pg = gape(V, wj, C['openings']['jaw_joint'], g, hyoid_rig(C, V, rec, wj)) if g else V.copy()
    P = Pg + wm[:, None] * (_turn(V, rec['maxilla']['knob'], -deg) - V)         # the rear end swings down: a turn the other way to the jaw's
    T = triangles(C['faces']); tag = [t for f, t in zip(C['faces'], C['ftag']) for _ in range(1 if len(f) == 3 else 2)]
    pairs = lambda Q: set(map(tuple, self_intersections(Q, T)[1]))
    new = pairs(P) - pairs(V) - (pairs(Pg) if g else set())
    kind = lambda k: 'skin' if tag[k] in SKIN_TAGS else 'lining'
    cnt = dict(skin_skin=0, lining_skin=0, lining_lining=0)
    for a, b in new: cnt[{2: 'skin_skin', 1: 'lining_skin', 0: 'lining_lining'}[(kind(a) == 'skin') + (kind(b) == 'skin')]] += 1
    def normals(Q):
        n = np.cross(Q[T[:, 1]] - Q[T[:, 0]], Q[T[:, 2]] - Q[T[:, 0]]); return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-15)
    hair = set(v for ch in C.get('commissures', []) for v in ch)
    sk = np.array([kind(k) == 'skin' and not (set(t) & hair) for k, t in enumerate(T.tolist())]); N0 = normals(V)
    flipped = int((((normals(P) * N0).sum(1) < 0) & ((normals(Pg) * N0).sum(1) >= 0) & sk).sum())
    return dict(applicable=True, deg=deg, gape_deg=g, new_crossings=cnt, flipped=flipped, moved_verts=int((wm > 0.01).sum()),
                MX1_pass=cnt['skin_skin'] == 0 and flipped == 0, P=P)


def triangles(faces):
    T = []
    for f in faces:
        T.append(f[:3])
        if len(f) == 4: T.append([f[0], f[2], f[3]])
    return np.array(T, int)


def _seg_tri(P0, P1, A, B, C):
    e1, e2 = B - A, C - A; d = P1 - P0
    h = np.cross(d, e2); a = (e1 * h).sum(1); ok = np.abs(a) > 1e-14
    f = np.where(ok, 1 / np.where(ok, a, 1), 0); s = P0 - A
    u = f * (s * h).sum(1); q = np.cross(s, e1); v = f * (d * q).sum(1); t = f * (e2 * q).sum(1)
    eps = 1e-9
    return ok & (u > eps) & (v > eps) & (u + v < 1 - eps) & (t > eps) & (t < 1 - eps)


def self_intersections(V, T):
    tv = V[T]; lo, hi = tv.min(1), tv.max(1)
    cell = float(np.median(np.linalg.norm(tv[:, 1] - tv[:, 0], axis=1))) * 2 + 1e-9
    grid = defaultdict(list)
    for k in range(len(T)):
        a = np.floor(lo[k] / cell).astype(int); b = np.floor(hi[k] / cell).astype(int)
        for i in range(a[0], b[0] + 1):
            for j in range(a[1], b[1] + 1):
                for l in range(a[2], b[2] + 1): grid[(i, j, l)].append(k)
    pairs = set()
    for ks in grid.values():
        if len(ks) < 2: continue
        ks = np.array(ks)
        I, J = np.triu_indices(len(ks), 1); pairs.update(zip(ks[I].tolist(), ks[J].tolist()))
    if not pairs: return 0, []
    pr = np.array(sorted(pairs)); a, b = pr[:, 0], pr[:, 1]
    share = (T[a][:, :, None] == T[b][:, None, :]).any((1, 2))
    ov = np.all(lo[a] <= hi[b], 1) & np.all(lo[b] <= hi[a], 1)
    a, b = a[~share & ov], b[~share & ov]
    hit = np.zeros(len(a), bool)
    for X, Y in ((a, b), (b, a)):
        for e in ((0, 1), (1, 2), (2, 0)):
            hit |= _seg_tri(V[T[X, e[0]]], V[T[X, e[1]]], V[T[Y, 0]], V[T[Y, 1]], V[T[Y, 2]])
    return int(hit.sum()), list(zip(a[hit].tolist(), b[hit].tolist()))


OPEN_MIN = 0.95     # DEFAULT: share of the gape angle by which the two lip tips must part (GP1)
RISE_MAX = 0.0005   # DEFAULT: most any skin vertex may rise at the real gape (SL, GP2): a tenth of the eye rim's drift limit; the jaw's turn
                    # carries everything in front of the joint down and the throat bar carries the floor down, so a rise is skin
                    # behind the joint (or behind the bar's pivot) riding up with an angle


NOTCH_MAX = 0.003   # DEFAULT: most the open throat's underside outline may stand up over its neighbours NOTCH_RUN in front and behind
                    # (SL, GP3) beyond what the rest outline does there: the jaw and the bar letting go of the floor between them
                    # (weights summing to 0.3-0.7) left a hump with a notch behind it (export r11; trevally 0.61 % SL; with the bar
                    # whole at its front 0.25)
NOTCH_RUN = 0.024   # DEFAULT: that span (SL)
NOTCH_BIN = 0.008   # DEFAULT: the outline is the lowest skin in bins this wide (SL), each reaching one bin either side


def outline_bump(Q, x0, x1):
    """(xs, rise) of the underside outline of points Q (seen from the side, lowest y per bin) over the mean of the outline
    NOTCH_RUN in front of and behind it, between x0 and x1 (nan where a bin is empty or too near an end)."""
    xs = np.arange(x0, x1 + 1e-9, NOTCH_BIN); lo = np.full(len(xs), np.nan)
    for i, u in enumerate(xs):
        m = np.abs(Q[:, 0] - u) < NOTCH_BIN
        if m.any(): lo[i] = Q[m, 1].min()
    k = int(round(NOTCH_RUN / NOTCH_BIN)); b = np.full(len(xs), np.nan)
    if len(lo) > 2 * k: b[k:-k] = lo[k:-k] - (lo[:-2 * k] + lo[2 * k:]) / 2
    return xs, b


def turned_over(V, P, T, N0, N1):
    """faces that turned over against the skin round them. Until 29 Dec 2026 any face more than 90 degrees from where it lay at rest counted: the lip beside the corner of a wide open mouth
    stands upright on a jaw that has itself dropped 30 degrees, and turns that far whole, with all its neighbours. So the turn of its surroundings (the best rotation of the faces two rings
    about it, Kabsch) is taken off first: what still points the other way is folded over."""
    bad = (N1 * N0).sum(1) < 0; at = np.where(bad)[0]
    if not len(at): return bad
    of = [[] for _ in range(len(V))]
    for i, t in enumerate(T):
        for v in t: of[v].append(i)
    for i in at:
        vs = set(T[i].tolist())
        for _ in range(2): vs = set(int(v) for a in vs for f in of[a] for v in T[f])
        q = sorted(vs); A = V[q] - V[q].mean(0); B = P[q] - P[q].mean(0); U, _, W = np.linalg.svd(A.T @ B); D = np.diag([1, 1, np.sign(np.linalg.det(W.T @ U.T))]); bad[i] = (W.T @ D @ U.T @ N0[i]) @ N1[i] < 0
    return bad


def stress(C, V, rec, gape_steps=None, flare_steps=(0, 10, 20), jaw_w=None, hyoid=True):
    """gape steps run to the record's real gape (jaw.linkage.gape, DEFAULT 30) in 10 deg steps. Returns per step: crossing triangle pairs (new versus rest), flipped faces, eye rim drift; and the pass flags."""
    if gape_steps is None: g = rec.get('gape_deg', 30.0); gape_steps = sorted(set(list(range(0, int(g), 10)) + [g]))
    T = triangles(C['faces']); n0, p0 = self_intersections(V, T); rest = set(map(tuple, p0))
    def new_pairs(P): return len(set(map(tuple, self_intersections(P, T)[1])) - rest)     # a pair fixed elsewhere hides nothing
    def normals(P):
        n = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-15)
    hair = set(v for ch in C.get('commissures', []) for v in ch)
    free = np.array([not (set(t) & hair) for t in T.tolist()])
    # the lip membrane folds: as the corner slides forward along the lower jaw the skin at it doubles over behind the maxilla's end, as in the
    # fish. Faces that turn over there (the corner's columns, two to each side) are counted apart ('folded'); anywhere else a flip is a fault
    O = C['openings']; NT = len(O['mouth_rows'][0]); fold = set(row[j] for row in O['mouth_rows'][:-1] for j in range(len(row)) if len(row) == NT and abs((j if j <= NT // 2 else NT - j) - O['jr']) <= 2)
    folds = np.array([set(t) <= fold for t in T.tolist()])
    def flips(P): b = turned_over(V, P, T, N0, normals(P)) & free; return int((b & ~folds).sum()), int((b & folds).sum())
    N0 = normals(V); rims = [v for r in C['rolls'][2 + len(C.get('junctions', [])):-1] for v in r]
    out = dict(rest_crossings=n0, GP0_pass=n0 == 0, gape={}, flare={})
    wj = jaw_weights(C, V, rec) if jaw_w is None else jaw_w; wc = cover_weights(C, V, rec)
    hx, hy = C['openings']['opercle_hinge']; near = np.argsort(np.hypot(V[:, 0] - hx, V[:, 1] - hy) + 10 * (V[:, 2] < 0))[:3]
    zh = float(np.abs(V[near, 2]).mean())                          # skin z at the hinge
    hyo = hyoid_rig(C, V, rec, wj, wc) if hyoid else None          # hyoid=False: the jaw alone (planted GP2 fault)
    from .pose_head import upper_jaw_rig, cover_fan, flare_fan
    uj = upper_jaw_rig(C, V, rec, wj)                              # the upper jaw's linkage (EXP-HEAD-1)
    fan = cover_fan(C, V, rec, wc)                                 # the covers' fan as the export skins it (EXP-HEAD-1)
    for deg in gape_steps:
        P = gape(V, wj, C['openings']['jaw_joint'], deg, hyo, uj)
        fl, fo = flips(P); out['gape'][deg] = dict(new_crossings=new_pairs(P), flipped=fl, folded=fo,
                                eye_rim_drift_pctSL=round(float(np.abs(P[rims] - V[rims]).max()) * 100, 3) if rims else 0.0)
    for deg in flare_steps:
        P = flare_fan(V, fan, deg) if fan else flare(V, wc, C['openings']['opercle_hinge'], deg, zh, flare_apex(C))
        out['flare'][deg] = dict(new_crossings=new_pairs(P), flipped=int((((normals(P) * N0).sum(1) < 0) & free).sum()))
    # the mouth must really open: the lower lip's tip goes with the jaw and the upper lip's tip stays. A jaw weight that
    # smears the gape over the whole snout passes every crossing test and opens nothing (trevally after the rictus fix:
    # the tips at 0.8 and 0.2, a drooping snout in the engine)
    lips = C['openings']['mouth_rows'][0]; out['opening_share'] = round(float(wj[lips[len(lips) // 2]] - wj[lips[0]]), 3)
    # the throat hangs from the jaw and the bar: at the real gape no skin vertex rides up (a jaw weighted round under the joint
    # lifted the throat 0.40 % SL over its rest, a notch behind a ballooned chin, export r7-r10)
    sk = np.array(sorted(set(v for f, t in zip(C['faces'], C['ftag']) if t in ('body', 'mouth', 'eye', 'cap') for v in f) - set(v for r in C['openings']['mouth_rows'][:2] for v in r)))      # (the lips' own rows slide forward along their own slope; the skin behind them is what may not rise)
    Pg = gape(V, wj, C['openings']['jaw_joint'], rec.get('gape_deg', 30.0), hyo, uj); rise = float((Pg[sk, 1] - V[sk, 1]).max())
    out['throat_rise_pctSL'] = round(rise * 100, 3); out['GP2_pass'] = rise <= RISE_MAX
    # ... and the open throat's outline, seen from the side, has no hump or notch the rest outline lacks there (GP3)
    xr = (hyoid_frame(rec)[0] if rec.get('hyoid') else C['openings']['jaw_joint'])[0]
    ed = np.array(sorted(set((min(a, b), max(a, b)) for f, t in zip(C['faces'], C['ftag']) if t in ('body', 'mouth') for a, b in zip(f, f[1:] + f[:1]))))      # (read along the skin's edges, not at its corners alone: those lie further
    along = lambda Q: np.vstack([Q[ed[:, 0]] * (1 - u) + Q[ed[:, 1]] * u for u in np.linspace(0, 1, 49)])                                                          # apart than a bin on a clownfish's throat, and the sloping outline read as steps of 0.5 %; at 7 points an edge the reading still scattered by 0.03 % with where the rings lay, at 49 it stands)
    xb, br = outline_bump(along(V), 0.0, xr); nb, j = 0.0, 0
    from .head_clip import reach
    more = reach(C, rec)['throat'] / max(rec.get('gape_deg', 30.0), 1.0) if hyo else 0.0      # (as the mouth opens by itself, and in a strike: the bar's own drop on top)
    bx = np.linspace(0.0, xr, 400); low_ = np.c_[bx, np.interp(bx, *np.array(rec['outline']['bot'], float).T[:2]), 0 * bx]
    for up_ in ((0.0, more) if more else (0.0,)):
        Q_ = gape(V, wj, C['openings']['jaw_joint'], rec.get('gape_deg', 30.0), (hyo[0], hyo[1], hyo[2] + up_) if up_ else hyo, uj)
        # (what the two bars themselves do is no fault: the chin swings down steeper than the bar behind it, and where they meet the outline has an angle)
        ib = np.nan_to_num(outline_bump(np.vstack([_turn(low_, C['openings']['jaw_joint'], rec.get('gape_deg', 30.0))] + ([_turn(low_, hyo[1], (hyo[2] + up_) * rec.get('gape_deg', 30.0))] if hyo else [low_])), 0.0, xr)[1], nan=0.0); ib = np.maximum(np.maximum(ib, np.r_[ib[1:], 0]), np.r_[0, ib[:-1]])
        ex = np.nan_to_num(outline_bump(along(Q_), 0.0, xr)[1] - np.maximum(np.nan_to_num(br, nan=0.0), 0.0) - np.maximum(ib, 0.0), nan=0.0)
        if ex.max() > nb: nb, j = float(ex.max()), int(ex.argmax())
    out['GP3_notch_pctSL'] = round(nb * 100, 3); out['GP3_at_x'] = round(float(xb[j]), 3); out['GP3_pass'] = nb <= NOTCH_MAX
    out['GP1_pass'] = out['opening_share'] >= OPEN_MIN and all(s['new_crossings'] <= 0 and s['flipped'] == 0 and s['eye_rim_drift_pctSL'] < 0.05 for s in out['gape'].values())
    out['GF1_pass'] = all(s['new_crossings'] <= 0 and s['flipped'] == 0 for s in out['flare'].values())
    out['jaw_weighted_verts'] = int((wj > 0.01).sum()); out['cover_weighted_verts'] = int((wc > 0.01).sum())
    return out


# ---- stylized range (SR1): big poses for art direction and animation, each swept until the first crossing or fold.
# GP1/GF1 above test the real fish. SR1 asks how far past that the cage holds, so an animator or a stylized art direction
# knows the safe range per species, and a rule change that shrinks it shows up on the board. Each target is what this
# species can really do, times a stylized HEADROOM, so no fish is asked for a pose its body could never make (Gary 17:24Z:
# no S-wave for a puffer, no gape past 45 for a small-mouthed reef fish):
#   gape   the record gape (jaw.linkage.gape), capped at 65 deg
#   bend, wave, arch   the muscle strain limit: the inside of a bend shortens by curvature x half-width (half-depth for
#          the arch), and fish muscle shortens at most STRAIN; a C-bend of heading H over the body length Lb has curvature
#          H / Lb, an S-wave of peak heading H has 2 pi H / Lb
#   flare  record jaw.linkage.cover, unsaid FLARE_REAL (flare_of)
#   combo  gape, flare and wave together at 1 / HEADROOM of their targets: the real fish feeding while it swims
# A target under DROP is no test at all and is skipped. A step fails on a new crossing pair, a new fold, or a crush (a
# skin triangle squeezed under CRUSH of its rest area: it pinches on screen). Ladders stop at twice the target.
HEADROOM, STRAIN, FLARE_REAL, GAPE_MAX, DROP, CRUSH = 1.3, 0.3, 23.0, 65.0, 10.0, 0.1      # DEFAULTS of the test
STEP = dict(gape=5, flare=5, bend=15, wave=5, arch=5, combo=10)
CAP = dict(bend=180, wave=60, arch=60)      # past these no fish body goes, however slender (a C-start tops out near 180)
UNIT = dict(gape='deg', flare='deg', bend='deg tail heading', wave='deg peak heading', arch='deg tail heading',
            combo='% of every target at once')


def body_frame(C, rec):
    """the bending part of the body (behind the gill cover, as a fish rig's spine), its length and widest half-width and
    half-depth there, and the axis height at its root."""
    x0 = float(max(p[0] for p in rec['cover']['rear'])); xend = float(C['xend'])
    O = rec['outline']; hw, top, bot = (np.array(O[k]) for k in ('hw', 'top', 'bot')); xs = np.linspace(x0, xend, 50)
    w = float(np.interp(xs, hw[:, 0], hw[:, 1]).max())
    d = float((np.interp(xs, top[:, 0], top[:, 1]) - np.interp(xs, bot[:, 0], bot[:, 1])).max() / 2)
    yc = float(0.5 * (np.interp(x0, top[:, 0], top[:, 1]) + np.interp(x0, bot[:, 0], bot[:, 1])))
    return x0, xend, w, d, yc


def targets(C, rec):
    """per pose: the stylized target, or None where the species could never make the pose (skipped)."""
    x0, xend, w, d, _ = body_frame(C, rec); Lb = xend - x0; deg = np.degrees
    T = dict(gape=min(GAPE_MAX, HEADROOM * rec.get('gape_deg', 30.0)), flare=HEADROOM * flare_of(rec),
             bend=HEADROOM * deg(STRAIN * Lb / w), wave=HEADROOM * deg(STRAIN * Lb / (2 * np.pi * w)),
             arch=HEADROOM * deg(STRAIN * Lb / d))
    T = {k: min(v, CAP.get(k, 1e9)) for k, v in T.items()}
    T = {k: (float(max(STEP[k], round(v / STEP[k]) * STEP[k])) if v >= DROP else None) for k, v in T.items()}   # on the ladder
    T['combo'] = 80.0                         # about 1 / HEADROOM: every pose at its real size, all at once
    return T


def flare_of(rec):
    """how far (deg) this species' gill covers swing out: a boxfish's lie under its shell, only the slit in it opens a crack"""
    return float(rec.get('flare_deg', FLARE_REAL))


def gape_target(rec): return min(GAPE_MAX, HEADROOM * rec.get('gape_deg', 30.0))


def body_pose(V, x0, xend, phi, plane, yc=0.0):
    """bend the body behind x0 along a centreline whose heading is phi(u) (u = 0 at x0, 1 at the tail end), in the side
    plane ('z': swimming C-bend and S-wave) or the vertical plane ('y': arch about the axis height yc). Cross-sections stay
    square to the centreline, so the inside of a bend compresses as on an animated body. The head in front of x0 is rigid,
    as on a fish rig whose spine starts behind the skull."""
    L = xend - x0; u = np.linspace(0, 1, 801); a = phi(u); am = 0.5 * (a[1:] + a[:-1]); du = np.diff(u) * L
    cx = x0 + np.r_[0, np.cumsum(np.cos(am) * du)]; cs = np.r_[0, np.cumsum(np.sin(am) * du)]
    k = 2 if plane == 'z' else 1; c0 = 0.0 if plane == 'z' else yc
    P = V.copy(); m = V[:, 0] > x0
    uu = (V[m, 0] - x0) / L; past = np.maximum(uu - 1, 0) * L              # beyond the tail end: straight on
    ang = np.interp(uu, u, a); X = np.interp(uu, u, cx) + past * np.cos(a[-1]); S = np.interp(uu, u, cs) + past * np.sin(a[-1])
    off = V[m, k] - c0
    P[m, 0] = X - off * np.sin(ang); P[m, k] = c0 + S + off * np.cos(ang)
    return P


def tri_pairs(T):
    """pairs of triangles sharing an edge."""
    E = defaultdict(list)
    for k, t in enumerate(T.tolist()):
        for i in range(3): E[frozenset((t[i], t[(i + 1) % 3]))].append(k)
    return np.array([p[:2] for p in E.values() if len(p) >= 2], int)


def posers(C, V, rec, jaw_w=None):
    """pose(name, amplitude) for gape, flare, bend, wave, arch and combo (percent of every target at once), and the targets.
    Used by the sweep and by the turnaround sheets, so both show the same poses."""
    wj = jaw_weights(C, V, rec) if jaw_w is None else jaw_w; wc = cover_weights(C, V, rec)
    O = C['openings']; hx, hy = O['opercle_hinge']
    near = np.argsort(np.hypot(V[:, 0] - hx, V[:, 1] - hy) + 10 * (V[:, 2] < 0))[:3]; zh = float(np.abs(V[near, 2]).mean())
    x0, xend, _, _, yc = body_frame(C, rec); TG = targets(C, rec); hyo = hyoid_rig(C, V, rec, wj, wc)
    from .pose_head import upper_jaw_rig, cover_fan, flare_fan
    uj = upper_jaw_rig(C, V, rec, wj); fan = cover_fan(C, V, rec, wc)
    def pose(name, a):
        r = np.radians(a)
        if name == 'gape': return gape(V, wj, O['jaw_joint'], a, hyo, uj)
        if name == 'flare': return flare_fan(V, fan, a) if fan else flare(V, wc, O['opercle_hinge'], a, zh, flare_apex(C))
        if name == 'bend': return body_pose(V, x0, xend, lambda u: r * u, 'z')
        if name == 'wave': return body_pose(V, x0, xend, lambda u: r * np.sin(2 * np.pi * u), 'z')
        if name == 'arch': return body_pose(V, x0, xend, lambda u: r * u, 'y', yc)
        f = a / 100.0                                                # combo: every pose at once, a fraction of its target
        P = gape(V, wj, O['jaw_joint'], f * (TG['gape'] or 0), hyo, uj); P = flare_fan(P, fan, f * (TG['flare'] or 0)) if fan else flare(P, wc, O['opercle_hinge'], f * (TG['flare'] or 0), zh, flare_apex(C))
        rw = np.radians(f * (TG['wave'] or 0))
        return body_pose(P, x0, xend, lambda u: rw * np.sin(2 * np.pi * u), 'z')
    return pose, TG


def range_sweep(C, V, rec, jaw_w=None, only=None):
    """per pose: the largest clean amplitude (no new crossing pair, no new fold), the first failing step and what failed,
    and the worst skin squash (smallest triangle area ratio) inside the clean range. A new fold is two neighbouring
    triangles turning past 90 deg that were within 60 deg at rest; it is rotation-free, so a whole bent tail is not a fault."""
    T = triangles(C['faces']); _, p0 = self_intersections(V, T); rest = set(map(tuple, p0))
    hair = set(v for ch in C.get('commissures', []) for v in ch)
    tfree = np.array([not (set(t) & hair) for t in T.tolist()]); PR = tri_pairs(T); PR = PR[tfree[PR[:, 0]] & tfree[PR[:, 1]]]
    def nrm(P):
        n = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); a = np.linalg.norm(n, axis=1); return n / (a[:, None] + 1e-15), a
    N0, A0 = nrm(V); ok0 = (N0[PR[:, 0]] * N0[PR[:, 1]]).sum(1) > 0.5; big = A0 > np.median(A0) * 0.05
    pose, TG = posers(C, V, rec, jaw_w)
    out = {}
    for name in (only or STEP):
        tg = TG[name]
        if tg is None: out[name] = dict(skipped=f'target under {DROP:g} deg: not a pose this body makes', unit=UNIT[name]); continue
        st = STEP[name]; mx = int(np.ceil(min(2 * tg, GAPE_MAX if name == 'gape' else 1e9) / st) * st)
        clean = 0; fail = None; squash = 1.0
        for a in range(st, mx + 1, st):
            P = pose(name, a); _, pp = self_intersections(P, T); new = len(set(map(tuple, pp)) - rest)
            N, A = nrm(P); folds = int((ok0 & ((N[PR[:, 0]] * N[PR[:, 1]]).sum(1) < 0)).sum())
            sq = float((A[big] / A0[big]).min())
            if new or folds or sq < CRUSH: fail = dict(at=a, new_crossings=new, new_folds=folds, squash=round(sq, 3)); break
            clean = a; squash = min(squash, sq)
        out[name] = dict(safe=clean, max=mx, target=tg, unit=UNIT[name], first_fail=fail, worst_squash=round(squash, 3))
    return out
