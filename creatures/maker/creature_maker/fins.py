"""Stage 6, FINS: single-sheet cards from the record fin fields, root rows welded under the skin, and one fin atlas
(rays and segments as normal relief, membrane outline cut by alpha). Output: fin meshes + fin_base.png, fin_normal.png.
"""
import os, json
import numpy as np
from PIL import Image
from scipy.interpolate import LinearNDInterpolator, NearestNDInterpolator
from .form import fair, TAIL_TIP
from . import ao_style


EDGE_RAYS = 25      # DEFAULT: most columns on a traced median fin card (a falcate lobe needs more than 17 to keep its tip)
EDGE_ROWS, RELAX_IT = 6, 60     # DEFAULTS: rows on a traced card and relaxation passes between root and outline
SOFT_FRAY = 0.0     # DEFAULT: at most, a soft-ray fin's edge recedes this share of the ray length between ray tips. 0: a whole edge.
                    # The faint fray (0.015, ceiling study F1) read as saw teeth along the tail at the 1024 atlas (export r7 fins,
                    # two independent reads); it comes back, held by FRAY_GAP, when the atlas can draw it finer than a step
FRAY_GAP = 0.05     # DEFAULT: and no deeper than this share of the gap between the two ray tips there. Depth by ray length alone
                    # cut a V as deep at a lobe's tip, where the rays crowd, as on the open margin: prongs at the dorsal lobe's tip
                    # and saw teeth along the tail (export r7 fins, independent read)
SPINE_W = 0.09      # DEFAULT: half-width of a spine's free tip, share of the spacing between spines
RAY_RELIEF = 0.10   # DEFAULT: ray ridge relief in the fin normal map (rays read in the texture, not as a pleated card). 0.06
                    # (fins step 1) left the paired fins reading as flat boards (export r5 pixel check, item 9)
RAY_DARK = 0.2     # DEFAULT: a ray is this much darker than the membrane between rays in the fin's base colour (rays are bone, denser and
                   # more pigmented than the thin membrane). Carried in the colour, not only the normal map: on a sunlit fin face the
                   # normal-map rays wash out, and a pair of fins read as one striped and one pale flat blade (export interim r16, from below)
RAY_JOINT = 0.45    # DEFAULT: a soft ray's joints are this much darker than the ray between them
FIN_SEE = 0.4       # DEFAULT: share of the light the membrane between the rays lets through (fin atlas alpha, exported as a blended
                    # material): a fin is a thin film on bone rays, not a board. At the margin 1 x, at the root 0.75 x
TAIL_ROOT_DEPTH = 0.03   # DEFAULT (SL): the caudal fin's root row lies this far in front of the body's trailing edge (form.TAIL_TIP before its
                         # end): the rays run forward into the skin, as the real ones run onto the hypural plate under the scaled sheath of the
                         # fin's base (critique r0 fault 2: "the caudal ray roots sit at least 3 % L inside the body skin"; up to round 0 of the
                         # critic loop the root lay 0.6 of the side view's round in front of the end, 1.2 % SL on the trevally, at a flat face)
TAIL_FILLET = 1.0   # ESTIMATE from photos (living clownfish, moon wrasse, sergeant major): a tail's leading edge swings clear of the stalk's outline over this many half heights of the stalk
SHEATH = 0.12       # DEFAULT: body skin colour carries onto the base of the median fins and caudal over this share of the ray length


def resample(P, n):
    """n points spaced evenly by length along the polyline P."""
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; t = np.linspace(0, s[-1], n)
    return np.stack([np.interp(t, s, P[:, k]) for k in range(P.shape[1])], -1)

PAIR_BASE = 0.12    # DEFAULT: share of a paired fin's reach taken by its fleshy base, where it leaves the skin (record
                    # skeleton.<fin>.baseBand.w when read off a photo; the snapper's read is 0.12 pectoral, 0.10 pelvic)
PAIR_CLEAR = 0.002  # DEFAULT (SL): past its base a paired fin stands at least this far off the skin under it (a fin laid on the flank)
EDGE_FAIR_TOL, EDGE_FAIR_LEN = 0.004, 0.05   # DEFAULTS (SL): a paired fin's traced outline is faired by at most 0.4 % SL (a silhouette read off
                    # a photo mask steps from pixel to pixel: the trevally's pelvic rear edge zigzags by 0.7 % SL from knot to knot), over 5 % SL
GRID_ROWS, GRID_IT, GRID_RELAX = 12, 400, 0.7   # DEFAULTS: rows of the working grid of a paired fin, Winslow passes, share of each pass taken
EDGE_CORNER = 20.0  # DEFAULT (deg): a turn of a traced outline sharper than this is a corner the card keeps
PAIR_LIFT = 0.001   # DEFAULT (SL): over its base the fin lies on the skin, this far off it (one skin thickness: no gap to see under, no shimmer)
OPEN_GIVE = 4.0         # DEFAULT (deg): a fin the record holds open (skeleton.pectoral.open) swings out by no more than this to come clear of the flank behind it
PAIR_OUT_MAX = 85.0 # DEFAULT (deg): the furthest a paired fin swings out to clear the body
PAIR_STAND = 0.055  # DEFAULT (SL): at rest a paired fin's tip stands no further than this off its root line's plane. The record's out
                    # angle is one estimate (30 deg) on 26 of 28 records; the one read off a specimen (snapper: 12 deg on a fin 0.262 SL
                    # long) gives 0.054. At 30 deg the trevally's sickle pectoral (0.28 SL) stood 14 % SL out, twice the body's
                    # half-width: seen from below, a needle beside the belly (export r7)
PAIR_HUG_R1 = 0.02  # the rule up to round 1 (planted fault 'sticker')
PAIR_HUG = 0.03     # DEFAULT (SL), critic loop round 2 (was 0.02, linear: the tip lay 0-2 % SL off the flank, a sticker; critique r1 asks
                    # 2-6 % SL): the blade's tip stands this far off the skin, on a square-root rise from the root (fins.hug_off)
                    # (r1): at rest a fin on the flank lies along the skin under it: past its base it stands no further off that
                    # skin than this at the tip, growing with depth into the fin (an adducted fin follows the body). A flat blade at
                    # its out angle stood 6-8 % SL off the trevally's lower flank where the body narrows to the belly: seen from
                    # below, the far pectoral's edge read as a needle hanging under the belly (export r8)
PAIR_UNDER_TURN = 0.004   # DEFAULT (SL): a fin hung under the belly has turned to its out angle this far from its root line (the depth its root is sunk)
PAIR_GAP = 0.006    # DEFAULT (SL): a fin rooted on the belly line sits this far to its own side of the midline (the untraced card's rule)
ROOT_SINK = 0.004   # DEFAULT (SL): a fin's root row sits this far under the skin
EDGE_FINE = 400     # DEFAULT: points a traced outline is walked at
LEAD_STAND, LEAD_TURN = 35.0, 45.0  # DEFAULTS (deg): an outline that leaves its root at least this far off the root row is the fin's
                    # end ray there; the ray ends where the outline's heading is more than this off the line from the root
LAST_STAND, LAST_BOW = 48.0, 0.22   # DEFAULTS: a fan's last ray ends at least this many deg off the root row, and leaves its head LAST_BOW rad steeper, bending
                    # down to its tip. (35 deg and straight before 23 Dec: root and last ray read as one long straight cut, the fin as a leaf glued
                    # on. A real pectoral's lowest ray leaves its short fleshy base backwards and curves away)
TAIL_ROWS = 0, 0.18, 0.36, 0.53, 0.68, 0.8, 0.89, 0.955, 1      # DEFAULT: the rows of a tail's card, closer together toward its tips: seven even ones drew the round end of a lobe's front edge in two straight pieces (sergeant major, 27 Dec)
TIP_SHARE = 0.25    # DEFAULT: this share of a tail's rays ends where its margin turns outward, round a lobe's tip (margin_row)
LEAD_WIN = 0.025    # DEFAULT: headings are read over this share of the outline (a trace steps from pixel to pixel)
PAIR_MARGIN = 0.1   # DEFAULT: the margin between a belly fin's inner corner and its tip is at least this share of the outline
PAIR_LAST = 0.5     # DEFAULT: a paired fin's last ray takes at most this share of its rear edge
LEAD_MARGIN = 0.25  # DEFAULT: the margin between the two end rays keeps at least this share of the outline
RAY_GIVE = (0.25, 0.5, 0.75)        # DEFAULT: shares of the fold-free grid tried, least first, where straight rays would cross
RAY_FOLD_TOL = 0.02 # DEFAULT: a cell corner turned against the grid by more than this share of the mean cell is a fold
ATLAS = 2048        # DEFAULT: the fin atlas (px). At 1024 a spine at arm's length was a brown smear and the fine rays ran together (23 Dec)
ATLAS_PAD = 16      # DEFAULT (texels): a fin's first and last ray run on this far into the atlas gutter (40 texels wide)
ROOT_UNDER = 0.006  # DEFAULT (SL): a median fin's root row sits this far under the skin (its own root ring)
PAIR_BASE_ROWS, PAIR_ROWS = 3, 5    # DEFAULTS: rows across a paired fin's base (the bend off the skin needs three) and beyond it
PAIR_FAN_ROWS = 8   # DEFAULT: rows past the base of a ray fan (fan_grid): its rays bend off the body smoothly (5 rows put 20 deg in one segment: PR4)


def fair_edge(E, hold=()):
    """a traced fin outline without the trace's jitter: each point moved by at most EDGE_FAIR_TOL (fair: what changes over
    less than EDGE_FAIR_LEN along the outline is the trace's), its two ends and the points listed in hold kept. A silhouette
    read off a photo mask steps from pixel to pixel, and at a lobe's tip it ends in a hook a few pixels wide; a card that
    keeps the outline's corners draws each as a prong (export r7: the trevally's dorsal lobe and tail tips)."""
    E = np.asarray(E, float); sa = np.r_[0, np.cumsum(np.linalg.norm(np.diff(E, axis=0), axis=1))]
    if len(E) < 4 or np.any(np.diff(sa) <= 0): return E
    return np.stack([fair(sa, E[:, k], EDGE_FAIR_TOL, EDGE_FAIR_LEN, (0, len(E) - 1) + tuple(hold)) for k in (0, 1)], -1)


def between(E, corners, fairing):
    """an outline faired stretch by stretch, so that it still turns sharply at its corners (their places in E). Held in place but faired in one, a corner became a bend through the same point: a bluestripe
    snapper's anal fin was "a rounded paddle" (a blind judge, 25 Dec)."""
    ends = sorted(set(corners) | {0, len(E) - 1}); return np.vstack([fairing(E[i:j + 1])[i > 0:] for i, j in zip(ends[:-1], ends[1:])])


def spiny(spines, rays, saw=False):
    """is this fin held by spines, each standing to the margin with a web between (a perch's first back fin)? The two or three spines of an anal or a soft back fin lie bound
    in its front edge: the skin there runs whole. (Given the spiny fin's saw, a web a fifth of the ray deep was cut out beside the front edge: a slit at the lobe's tip on the clownfish, 24 Dec.)"""
    return spines >= SPINES_MANY and (saw or spines > 0.5 * rays)      # (saw: the record's word that one fin's spines stand free in front of a longer soft part, a butterflyfish's)


LOBE_BACK, LOBE_HIGH = 0.02, 0.3      # DEFAULTS: a free edge that comes back by this share of the base from a point this share of the fin's height off the skin is a round lobe leaning over its last ray, not a hook in the trace
SPINY_SPAN = 2.4     # DEFAULT: the margin over a spiny fin closes hollows narrower than this many gaps between spines
MARGIN_TOL, MARGIN_LEN = 0.012, 0.1    # DEFAULTS (SL): the rear margin of a swept lobe, the tail's: held within the first, waves shorter than the second go


def thin_fair(E, n=240):
    """the fair outline of a fin with a thread: the margin's own fairing, but never by more than a part of the fin's width there (it closed a thread 1 % of the fish wide)"""
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(E, axis=0), axis=1))]; tip = int(np.linalg.norm(E - 0.5 * (E[0] + E[-1]), axis=1).argmax()); G = np.stack([fair(s, E[:, k], MARGIN_TOL, MARGIN_LEN, (0, tip, len(E) - 1)) for k in (0, 1)], -1); P = resample(E, 400)
    st = np.linspace(0, s[-1], 400); far = np.abs(st[None] - s[:, None]) > 0.08; w = np.where(far, np.linalg.norm(E[:, None] - P[None], axis=-1), 9.0).min(1); keep = np.clip(w / (8 * MARGIN_TOL), 0.05, 1)[:, None] * (np.abs(s - s[tip]) > 1e-9)[:, None]
    return E + (G - E) * keep


def margin(E, skin, sgn, base, rays, spines=0, hold=(), corners=()):
    """the outline a fin's rays end on. A trace follows whatever the photo shows: over a spiny fin it climbs some spine tips and drops into some of the webs
    between, so the card stood in a few crooked peaks, off the body at the front (angelfish, 23 Dec); where a second fin begins it hooks. The rays' tips lie on
    one fair curve: over spines, the curve that rests on their tips (the web between them is spiny_edge's); over a soft fin the trace without waves shorter
    than a gap between rays; round a swept lobe or a tail the same along the outline, its tips (hold, and the point furthest from the base) kept, each stretch between two corners (their places in E) by itself.
    skin: x -> the body's own edge there (None: a tail)."""
    from scipy.ndimage import gaussian_filter1d, grey_closing
    if skin and thread(resample(np.asarray(E, float), EDGE_FINE), np.array([np.mean(base), float(skin(np.mean(base)))])): return thin_fair(np.asarray(E, float))
    E = np.asarray(E, float); x0, x1 = base; run = np.maximum.accumulate(E[:, 0]); gap = (x1 - x0) / max(rays - 1, 1)
    up = sgn * (E[:, 1] - skin(E[:, 0])) if skin else np.zeros(len(E)); far = int(np.argmax(E[:, 0]))      # (no skin: a tail, whose edge is followed along itself anyway)
    lobe = not spiny(spines, rays) and E[far, 0] - E[-1, 0] > LOBE_BACK * (x1 - x0) and up[far] > LOBE_HIGH * up.max()      # (read as a height over the base it lost all that stands behind its last point: the clownfish's anal fin ended in a straight cut, 24 Dec)
    if not lobe and not corners and E[-1, 0] > E[0, 0] and np.max(run - E[:, 0]) < 0.08 * (x1 - x0) and E[-1, 0] < x1 + 0.15 * (x1 - x0):
        k = np.r_[True, E[1:, 0] > run[:-1] + 1e-6]; k[-1] = True; P = E[k & (E[:, 0] <= E[-1, 0])]; x = np.linspace(P[0, 0], P[-1, 0], 600); h = sgn * (np.interp(x, P[:, 0], P[:, 1]) - skin(x)); d = x[1] - x[0]
        m = h
        if spiny(spines, rays): n = int(SPINY_SPAN * gap / d); m = grey_closing(np.pad(h, n), n)[n:-n]; m = np.maximum(m, h)
        g = gaussian_filter1d(m, 0.5 * gap / d, mode='nearest'); u = np.minimum(x - x[0], x[-1] - x) / gap; w = np.clip(u / 0.6, 0, 1); m = m * (1 - w) + g * w; i = np.linspace(0, 599, 80).round().astype(int)
        return np.c_[x[i], skin(x[i]) + sgn * m[i]]
    sa = np.r_[0, np.cumsum(np.linalg.norm(np.diff(E, axis=0), axis=1))]
    if len(E) < 6 or np.any(np.diff(sa) <= 0): return E
    c = 0.5 * (E[0] + E[-1]); keep = set(hold) | {0, len(E) - 1, int(np.argmax(np.linalg.norm(E - c, axis=1)))}
    ends = sorted(set(corners) | {0, len(E) - 1})
    return np.stack([np.concatenate([fair(sa[i:j + 1], E[i:j + 1, k], MARGIN_TOL, MARGIN_LEN, tuple(sorted({0, j - i} | {q - i for q in keep if i <= q <= j})))[i > 0:] for i, j in zip(ends[:-1], ends[1:])]) for k in (0, 1)], -1)


FRINGE = 0.014       # ESTIMATE from photos (bluefin trevally, bluestripe snapper; SL): between its two ends a back or belly fin's free edge stands at least this far off the skin


def fringe(E, skin, sgn):
    """a traced free edge that never sinks into the fish. The trace of a fin and the trace of the body are two reads, and where a long fin is low the one lies in the other: the trevally's
    soft back fin went under its own back for a tenth of the fish and came up again behind (24 Dec). Its rays are short there, but they stand. E: the edge from where it leaves the skin
    to where it comes back; skin: x -> the body's own edge."""
    E = np.asarray(E, float).copy(); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(E, axis=0), axis=1))]; y = np.asarray(skin(E[:, 0]), float); w = np.clip(np.minimum(s, s[-1] - s) / (3 * FRINGE), 0, 1); w = w * w * (3 - 2 * w)
    E[:, 1] = np.where(w > 0, y + sgn * np.maximum(sgn * (E[:, 1] - y), FRINGE * w), E[:, 1]); return E


WEB_THIN = (0.15, 0.65)      # ESTIMATE from photos (bluestripe snapper): the skin between the rays starts this thin at the root (0 as thick as a ray, 1 as thin as it gets), and is at its thinnest from this share of the ray on


def web_thins(tv):
    """how thin the skin between the rays is, tv up the ray (0 root, 1 margin)."""
    x = np.clip(tv / WEB_THIN[1], 0, 1); return WEB_THIN[0] + (1 - WEB_THIN[0]) * x * x * (3 - 2 * x)


HAIR = 0.075, 0.045, 0.032     # ESTIMATE from photos (two living clownfish and a bluestripe snapper close up, 25 Dec): half widths, x the spacing of the rays, of the bare skin between two rays, between a ray's two branches and between theirs
HAIR_SHOWS = 0.7, 0.5          # ESTIMATE from the same: how plainly the two finer ones read beside the first


def hairlines(ph, tv, px):
    """the bare skin that shows between the flat rays of a soft fin, 0..1. A soft ray is no wire: past its root it lies as a flat band and forks, and forks again, until rays fill the fin and only
    hair-thin lines of skin are left between them. Until 25 Dec each was painted as one thin dark line on a broad pale web, the living fin turned inside out, and every blind judge called the fins
    solid cards. ph: place along the fin's root (a ray at every whole number); tv: up the ray; px: texels from one ray to the next"""
    fr = ph - np.round(ph); fine = 0.8 / max(px, 1e-6); step = lambda a, b: (lambda u: u * u * (3 - 2 * u))(np.clip((tv - a) / (b - a), 0, 1))
    line = lambda x, w: np.exp(-(x / max(w, fine)) ** 2) * min(1.0, w / fine)      # (a line thinner than a texel is drawn a texel wide and as much paler)
    return np.clip(line(0.5 - np.abs(fr), HAIR[0]) + HAIR_SHOWS[0] * line(fr, HAIR[1]) * step(RAY_BRANCH - 0.04, RAY_BRANCH + 0.08) + HAIR_SHOWS[1] * line(np.abs(fr) - 0.25, HAIR[2]) * step(RAY_BRANCH2 - 0.02, RAY_BRANCH2 + 0.1), 0, 1)


def fray_depth(fin, nr, su):
    """how far (share of the ray's length) a soft fin's edge recedes between two ray tips, at the atlas column su (0..1
    across the fin): SOFT_FRAY at most, and no more than FRAY_GAP of the gap between the ray tips on the card's margin
    there, so where the rays crowd (a lobe's tip) the edge runs whole."""
    L = np.asarray(fin['lens'], float); Mb = len(L); M = np.asarray(fin['V'], float).reshape(-1, Mb, 3)[-1]
    if Mb < 2: return np.full_like(su, SOFT_FRAY)
    gap = np.linalg.norm(np.diff(M, axis=0), axis=1) * (Mb - 1) / max(nr - 1, 1)      # tip-to-tip gap of the atlas rays, per column span
    share = np.minimum(SOFT_FRAY, FRAY_GAP * gap / np.maximum(0.5 * (L[:-1] + L[1:]), 1e-9))
    return share[np.clip((su * (Mb - 1)).astype(int), 0, Mb - 2)]


def wears(fin):
    """how much of the worn margin (TAIL_FRAY) a tail or a soft fin has: as much as it gives (cage/fin_fold.py soft, read off its own rays). A trevally's stiff sickle is cut clean from tip to tip on
    every one of 9 photos; a snapper's or a wrasse's softer fan is worn. Worn alike, the trevally's lobes were saws (27 Dec)."""
    from .cage.fin_fold import soft
    L = np.asarray(fin['lens'], float); return soft(L[:, None]) if len(L) >= 6 else 1.0


def relaxed_grid(base, top, rows):
    """rows between a root row and a free outline (same column count), each inner point the mean of its neighbours."""
    t = np.linspace(0, 1, rows + 1)[:, None, None]; G = (1 - t) * base[None] + t * top[None]
    for _ in range(RELAX_IT):
        G[1:-1, 1:-1] = 0.25 * (G[:-2, 1:-1] + G[2:, 1:-1] + G[1:-1, :-2] + G[1:-1, 2:])
        G[1:-1, 0] = G[0, 0] + (G[-1, 0] - G[0, 0]) * t[1:-1, 0]; G[1:-1, -1] = G[0, -1] + (G[-1, -1] - G[0, -1]) * t[1:-1, 0]
    return G


def pair_rows(bw, n=None):
    """row heights (share of the ray, 0 root to 1 tip) of a paired fin: PAIR_BASE_ROWS rows across its base, where the
    sheet bends away from the skin, then n (PAIR_ROWS) even rows to the margin."""
    return np.r_[np.linspace(0, bw, PAIR_BASE_ROWS + 1)[:-1], np.linspace(bw, 1, (n or PAIR_ROWS) + 1)]


def winslow(G):
    """a grid made fold-free inside its border: Winslow's equations (the grid lines are level lines of two harmonic
    functions on the region), the standard cure where a patch or a relaxed grid (each point the mean of its neighbours)
    folds: behind a swept lobe, in a re-entrant corner. The border stays; G: (rows + 1, columns, 2 or 3), changed in place."""
    for _ in range(GRID_IT):
        xu, xt = 0.5 * (G[1:-1, 2:] - G[1:-1, :-2]), 0.5 * (G[2:, 1:-1] - G[:-2, 1:-1])
        g11, g22, g12 = (xu * xu).sum(-1, keepdims=True), (xt * xt).sum(-1, keepdims=True), (xu * xt).sum(-1, keepdims=True)
        xut = 0.25 * (G[2:, 2:] - G[2:, :-2] - G[:-2, 2:] + G[:-2, :-2])
        new = (g22 * (G[1:-1, 2:] + G[1:-1, :-2]) + g11 * (G[2:, 1:-1] + G[:-2, 1:-1]) - 2 * g12 * xut) / (2 * (g11 + g22) + 1e-18)
        G[1:-1, 1:-1] += GRID_RELAX * (new - G[1:-1, 1:-1])
    return G


def _arc(P, tt):
    """points at the shares tt (0..1) of the polyline P's length."""
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    return np.stack([np.interp(np.asarray(tt, float) * s[-1], s, P[:, k]) for k in range(P.shape[1])], -1)


def folded(G):
    """True where a cell of the flat grid G (rows + 1, columns, 2) is turned over or pinched: one of its four corner
    triangles turns against the grid's own sense."""
    a, b, c, d = G[:-1, :-1], G[:-1, 1:], G[1:, 1:], G[1:, :-1]
    tri = lambda p, q, r: 0.5 * ((q[..., 0] - p[..., 0]) * (r[..., 1] - p[..., 1]) - (q[..., 1] - p[..., 1]) * (r[..., 0] - p[..., 0]))
    A = np.stack([tri(a, b, c), tri(a, c, d), tri(a, b, d), tri(b, c, d)]); sg = np.sign(A[:2].sum()) or 1.0
    return (A * sg < -RAY_FOLD_TOL * np.abs(A[:2].sum(0)).mean()).any(0)


def _rows(G, t):
    """the working grid's columns cut at the row heights t (share of each column's length)."""
    return np.stack([_arc(G[:, i], t) for i in range(G.shape[1])], 1)


def quad_grid(base, L, R, T, t, fault=None):
    """a fin sheet between four sides: base (M, 2) the root row, L the first ray (polyline from base[0] to T[0]), R the last
    ray (base[-1] to T[-1]), T (M, 2) the margin between the two ray tips. Rays are straight: each column runs from its root
    to its place on the margin, bowed only as far as the two outer rays are (a Coons patch of the four sides). Where straight
    rays would cross (behind a swept lobe, in a re-entrant corner) the columns give way, as little as clears the fold, to
    the grid that cannot fold: Winslow's (the columns and rows are level lines of two harmonic functions on the fin).
    Returns (rows at the heights t (share of each column's length), share of Winslow used)."""
    M = len(base); tw = np.linspace(0, 1, GRID_ROWS + 1); Lw, Rw = _arc(np.asarray(L, float), tw), _arc(np.asarray(R, float), tw)
    u = np.linspace(0, 1, M)[None, :, None]; tt = tw[:, None, None]
    G0 = ((1 - u) * Lw[:, None] + u * Rw[:, None] + (1 - tt) * base[None] + tt * T[None]
          - ((1 - u) * (1 - tt) * base[0] + u * (1 - tt) * base[-1] + (1 - u) * tt * T[0] + u * tt * T[-1]))
    lam = 0.0; G = G0
    if fault == 'winslow' or folded(G0).any():
        G1 = winslow(G0.copy()); lam = 1.0; G = G1
        for l_ in RAY_GIVE if fault != 'winslow' else ():
            Gl = (1 - l_) * G0 + l_ * G1
            if not folded(Gl).any(): lam, G = l_, Gl; break
    return _rows(G, t), lam


def side_ray(O, along):
    """where an end ray of a fin ends on its outline. O: the outline from one root onward (dense, even); along: the root
    row's direction at that root, into the row. An outline that leaves the root standing (LEAD_STAND deg or more off the
    row) is the fin's outer ray there: the leading edge of a lobe, the outer ray of a tail, a first spine. The ray runs
    until the outline turns away from it: its heading more than LEAD_TURN deg off the line from the root to that point (a
    tip, the corner of a square-cut fin, the shoulder of a round one). Only a turn in over the fin ends it: a tail that runs
    along its stalk and then swings out of it (off_stalk) turned as far the other way, and its outer ray ended in the
    fillet, a sixth of its length (hand traced tail, 27 Dec). An outline that leaves along the row is margin (a low fin
    tapering to nothing): no end ray, returns 0."""
    n = len(O); w = max(2, int(round(LEAD_WIN * n))); d0 = O[w] - O[0]; al = np.asarray(along, float)
    ang = lambda a, b: np.degrees(np.arccos(np.clip(a @ b / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-15), -1, 1)))
    if ang(d0, al) < LEAD_STAND: return 0
    cross = lambda a, b: a[0] * b[1] - a[1] * b[0]; inward = np.sign(cross(d0, al))
    for j in range(w, n - w):
        if ang(O[j + w] - O[j], O[j] - O[0]) > LEAD_TURN and inward * cross(O[j] - O[0], O[j + w] - O[j]) > 0:
            return j + int(np.linalg.norm(O[j:j + w + 1] - O[0], axis=1).argmax())
    return n - 1


def turns(O, w):
    """the turn (deg) of the polyline O at each point, read between the chords to the points w before and w after it."""
    m = len(O); turn = np.zeros(m); a, b = O[w:m - w] - O[:m - 2 * w], O[2 * w:] - O[w:m - w]
    turn[w:m - w] = np.degrees(np.arccos(np.clip((a * b).sum(1) / (np.linalg.norm(a, axis=1) * np.linalg.norm(b, axis=1) + 1e-15), -1, 1)))
    return turn


def margin_row(O, n, turned=0.0):
    """n points along a fin's margin O (dense, even), where its rays end: evenly by length, the sample nearest each corner
    (a turn over EDGE_CORNER deg, read over LEAD_WIN of the outline) moved onto the corner, sharpest first, so the card keeps
    the tip of a lobe and the foot of a notch. turned: this share of the points goes where the margin turns and not where it is long: a round tip is a long way round for a ruler and a
    short one for the eye, and evenly by length a tail's lobes were cut off in two or three straight pieces, "snipped" (sergeant major, blind judge 35, 27 Dec)."""
    O = np.asarray(O, float); m = len(O); sm = np.r_[0, np.cumsum(np.linalg.norm(np.diff(O, axis=0), axis=1))]; w = max(2, int(round(0.4 * LEAD_WIN * m)))
    turn = turns(O, w); keep = []
    if turned > 0:      # (where it turns outward, a tip: into the foot of a fork the rays run side by side and only end sooner)
        c = np.zeros(m); a, b = O[w:m - w] - O[:m - 2 * w], O[2 * w:] - O[w:m - w]; c[w:m - w] = a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]; g = turn * (c * np.sign(np.sum(O[:-1, 0] * O[1:, 1] - O[1:, 0] * O[:-1, 1]) + O[-1, 0] * O[0, 1] - O[0, 0] * O[-1, 1]) > 0)
        if m > 2 * w: g[:w], g[m - w:] = g[w], g[m - w - 1]
        at = np.r_[0, np.cumsum(0.5 * (g[1:] + g[:-1]))]; sm_ = (1 - turned) * sm / max(sm[-1], 1e-15) + turned * at / max(at[-1], 1e-15) if at[-1] > 0 else sm
    else: sm_ = sm
    for j in np.argsort(-turn):
        if turn[j] < EDGE_CORNER: break
        if all(abs(j - k) > w for k in keep): keep.append(int(j))
    t = np.linspace(0, sm_[-1], n); taken = {0, n - 1}
    for j in keep:
        i = int(np.abs(np.linspace(0, sm_[-1], n) - sm_[j]).argmin())
        if i not in taken: t[i] = sm_[j]; taken.add(i)
    t = np.sort(t); return np.stack([np.interp(t, sm_, O[:, k]) for k in range(O.shape[1])], -1)


SPINE_FIRST = 0.35  # ESTIMATE (own read of L. kasmira side photos, Commons cand/00-12; the same in the grouper and damsel photos): the first
                    # spine of a spiny fin is a short one, about a third of the longest; each next one is longer up to the third or fourth
SPINES_MANY = 3     # DEFAULT: from this many spines on a fin is a spiny one, its edge a saw (spiny)
SPINES_GROW = 2     # ANATOMY: from this many spines on the leading edge is a margin over the tips of growing spines, not one ray (3 until 24 Dec: the damselfishes'
                    # two anal spines, the first a third of the second, were read as one ray as long as the whole front edge)


THREAD_LONG, THREAD_SLIM = 0.15, 6.0    # ESTIMATE from photos (moorish idol, threadfin butterflyfish): a fin trails a thread where the end of it is at least this long (SL) and this many times longer than wide
THREAD_RAYS = 5      # DEFAULT: fewest columns that run out into a thread
STANDS = 0.1         # ESTIMATE from photos and films of moorish idols: a fin that trails a thread always stands; it gives a tenth of the way (record skeleton.median.<fin>.fold; 1 = lies down as far as it has room)
THREAD_REAR = 0.7        # ESTIMATE from photos: a thread that leaves its fin past this share of the way along the base grows from the few soft rays that end at the fin's rear corner (threadfin butterflyfish: 1.0); one that leaves it before is a banner, the first rays drawn out (moorish idol: 0.3)
THREAD_ROWS = 26     # DEFAULT: rows on a fin that trails a thread (its first ray is as long as the fish; six rows drew it with corners)


def thread(O, root):
    """does this fin trail a thread, as a moorish idol's banner? O: the outline from the front root round to the rear one (dense); root: the middle of its base. Returns (tip, front, under): the
    places on O of the thread's tip and of its two sides where it leaves the fin, or None."""
    O = np.asarray(O, float); n = len(O); tip = int(np.linalg.norm(O - root, axis=1).argmax()); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(O, axis=0), axis=1))]; best = None
    if not 3 < tip < n - 4: return None
    D = np.linalg.norm(O[:tip, None] - O[None, tip:], axis=-1); j = D.argmin(1); w = D[np.arange(tip), j]; l = s[tip] - s[:tip]
    for i in range(tip - 1, 0, -1):
        if l[i] >= THREAD_LONG and l[i] >= THREAD_SLIM * w[i]: best = (tip, i, tip + int(j[i]))
    return best if best and best[2] < n - 3 else None


def rows_of(E): return THREAD_ROWS if thread(resample(np.asarray(E, float), EDGE_FINE), 0.5 * (np.asarray(E[0], float) + np.asarray(E[-1], float))) else EDGE_ROWS


def thread_grid(base, O, th, t, spines=0):
    """the sheet of a fin that trails a thread. As in the living fin only the first few rays (a banner is one drawn out spine with its web) run out into it, side by side, each ending where the
    thread has no more room for it; all others end on the fin's rear margin. (Spread evenly along the outline, rays from half the back tried to reach the thread and cut
    the corner under it: the banner came out as a triangle, 25 Dec.) base (M, 2); O the dense outline; th: thread(); t: row heights. Returns (grid, 0)."""
    tip, a, b = th; M = len(base); front, under = O[:tip + 1], O[tip:b + 1][::-1]; sf = np.r_[0, np.cumsum(np.linalg.norm(np.diff(front, axis=0), axis=1))]; rear = O[b:]
    wide = np.linalg.norm(O[a] - O[b]); lr = np.linalg.norm(np.diff(rear, axis=0), axis=1).sum(); k = int(np.clip(round((M - 1) * 1.6 * wide / (wide + lr)), max(THREAD_RAYS, spines if spines < M // 2 else 0), M // 2))
    p = np.linspace(0, 1, 60)[:, None]; q0, q1 = base[k], O[b]; F = _arc(np.vstack([base[:1], O[:a + 1]]), p[:, 0]); bow = F - (F[0] + p * (F[-1] - F[0])); Ck = q0 + p * (q1 - q0) + 0.6 * bow      # the last ray of the thread's root: as the front edge runs, straighter
    u = np.linspace(0, 1, 160); f2 = _arc(front[a:], u); g2 = _arc(under, u); room = np.linalg.norm(f2 - g2, axis=1); room = np.minimum.accumulate(room) / max(room[0], 1e-9)          # how much of the thread's width is left out there
    n0 = max(3, int(round(0.4 * (len(t) - 1)))); lo = np.arange(n0 + 1) / n0; hi = np.linspace(0, 1, len(t) - n0)[1:]          # all rays share their stations: n0 rows up the fin, the others out along the thread
    held = lambda v, end: np.where(v < 0.97 * end, v, end * (0.97 + 0.03 * np.arange(1, len(v) + 1) / len(v)))          # a ray that ends before a station keeps its last rows close under its tip
    cols = []
    for i in range(k + 1):
        c = i / k; low = _arc((1 - c) * F + c * Ck + (1 - p) * (base[i] - ((1 - c) * base[0] + c * base[k])), lo); end = float(np.interp(-c, -room, u)) if i else 1.0
        if i == k: cols.append(_arc(np.vstack([base[k:k + 1], Ck[1:]]), np.r_[lo * 0.97, 0.97 + 0.03 * np.arange(1, len(hi) + 1) / len(hi)])); continue
        v = held(hi, max(end, 1e-3)); x = np.clip(c / np.maximum(np.interp(v, u, room), 1e-9), 0, 1)[:, None]; at = lambda P: np.stack([np.interp(v, u, P[:, q]) for q in (0, 1)], -1); cols.append(np.vstack([low, at(f2) * (1 - x) + at(g2) * x]))          # it keeps its place among its neighbours until the thread narrows to it
    R = np.stack(cols, 1); st = np.r_[lo * 0.97, 0.97 + 0.03 * np.arange(1, len(hi) + 1) / len(hi)]; rest, _ = quad_grid(base[k:], Ck, np.vstack([base[-1:], rear[-1:]]), margin_row(rear, M - k), st)
    return np.concatenate([R, rest[:, 1:]], 1), 0.0


def rear_thread(base, O, th):
    """does this thread leave its fin at the rear corner (THREAD_REAR)?"""
    base = np.asarray(base, float); d = base[-1] - base[0]; return float(((0.5 * (O[th[1]] + O[th[2]]) - base[0]) @ d) / max(d @ d, 1e-12)) > THREAD_REAR


def corner_thread_grid(base, O, th, t, spines=0, first=None, last=None):
    """the sheet of a long low fin that trails a thread from its rear corner (threadfin butterflyfish): laid out as the same fin without the thread, and the three columns that end nearest the corner run on
    into it side by side. (Laid out as a banner its first five rays, all spines, ran the length of the back into the thread, and the webs that drop behind spines tore its rear margin, 25 Dec.)"""
    tip, a, b = th; n0 = max(3, int(round(0.4 * (len(t) - 1)))); lo = np.arange(n0 + 1) / n0; hi = np.linspace(0, 1, len(t) - n0)[1:]; cut = np.vstack([O[:a + 1], O[b:]]); at = 0.5 * (O[a] + O[b])
    G, share = edge_grid(base, cut, lo, spines=spines, first=first, last=last, plain=True); M = len(base); i = int(np.clip(np.linalg.norm(G[-1] - at, axis=1).argmin(), 3, M - 4)); far = np.stack([G[-1]] * len(hi))
    u = np.linspace(0, 1, 160); f2 = _arc(O[a:tip + 1], u); g2 = _arc(O[tip:b + 1][::-1], u); ends = {i - 2: f2, i - 1: f2, i: 0.5 * (f2 + g2), i + 1: g2, i + 2: g2}; low = G.copy()      # (the two beside them end where the thread begins: ended on their own tips, a sail of web stood between them and the thread)
    for c, E in ends.items():      # a ray bends over its outer half to where the thread begins, and its neighbours give way with it
        low[:, c] += (lo ** 2)[:, None] * (E[0] - G[-1, c]); far[:, c] = np.stack([np.interp(hi, u, E[:, q]) for q in (0, 1)], -1)
    for c, w in ((i - 3, i - 2), (i + 3, i + 2)):
        if 0 < c < M - 1: low[:-1, c] += (0.4 * ((lo ** 2)[:, None] * (low[-1, w] - G[-1, w])))[:-1] * (1 - lo[:-1, None])
    keep = np.setdiff1d(np.arange(M), (i - 1, i, i + 1)); s = np.arange(1, len(hi) + 1) / len(hi)      # the others keep their last rows close under their tips
    body = np.stack([_arc(low[:, c], lo * 0.97) if c in keep else low[:, c] for c in range(M)], 1); far[:, keep] = body[-1][None, keep] + s[:, None, None] * (low[-1] - body[-1])[None, keep]
    return np.concatenate([body, far]), share


def edge_grid(base, outline, t, both=False, fault=None, spines=0, joined=None, first=None, last=None, plain=False):
    """the sheet of a traced median fin or tail. base (M, 2): root row; outline: first root round the free edge to the last
    root; t: row heights. The outline's first stretch, if it stands on the root row, is the first ray (the first column);
    its last stretch likewise the last ray, on a tail (both: its two outer rays) or where it is the shorter of the two (the
    short last ray of a square-cut fin); the margin between is the top row, corners kept. first, last: how far along the outline
    the first and the last ray's tips lie (0 to 1) where that was measured: a round fin's front edge is a row of ray tips, each a little
    longer than the one before, and read as one ray it bunched all the tips at the fin's rear (clownfish, 24 Dec: its black
    rim drew only the rear corner of the anal and the belly fin). Returns (grid, Winslow share)."""
    M = len(base); O = resample(np.asarray(outline, float), EDGE_FINE); n = len(O)
    th = None if plain or both or fault or (joined and joined.get('front')) else thread(O, base.mean(0))
    if th and rear_thread(base, O, th): return corner_thread_grid(np.asarray(base, float), O, th, t, spines, first, last)
    if th: return thread_grid(np.asarray(base, float), O, th, t, spines)
    ja = side_ray(O, base[1] - base[0]) if first is None else int(np.clip(first, 0, 1) * (n - 1)); jb = n - 1 - side_ray(O[::-1], base[-2] - base[-1]) if last is None else int(np.clip(last, 0, 1) * (n - 1))
    seg = lambda i, j: float(np.linalg.norm(np.diff(O[i:j + 1], axis=0), axis=1).sum())
    if not both and last is None and jb < n - 1 and seg(jb, n - 1) > seg(0, ja): jb = n - 1          # the rear edge is where the rays end, not a ray
    # where two fins are one membrane (join_median) their shared ray is the one from the root to the shared point: read on up the outline it
    # stood past the dip as a small tab beside a slit (snapper, 22 Dec)
    if joined and joined.get('front'):      # (its rear edge is weighed against the whole outline then: the leading edge it was weighed against is the other fin's)
        ja = 0; jb = n - 1 if not both and seg(jb, n - 1) > 0.3 * seg(0, n - 1) else jb
    if joined and joined.get('rear'): jb = n - 1
    if spines >= SPINES_GROW and first is None and fault != 'longfirst' and ja > 2:
        # a spiny fin's leading edge runs over the tips of spines that grow one after the other. Read as the first ray it made the first
        # spine the longest, laid along the whole front edge, and the membrane behind it dipped away from its tip: a torn front edge
        away = np.abs((O - O[0]) @ np.array([-(base[-1] - base[0])[1], (base[-1] - base[0])[0]])) / (np.linalg.norm(base[-1] - base[0]) + 1e-15)
        ja = int(np.clip(np.searchsorted(np.linalg.norm(O[:ja + 1] - O[0], axis=1), SPINE_FIRST * away.max()), 2, ja))
    if jb - ja < LEAD_MARGIN * n:           # a fin drawn to a point: the margin keeps its share of the outline
        if both: ja, jb = int(n * (1 - LEAD_MARGIN) / 2), int(n * (1 + LEAD_MARGIN) / 2)
        else: jb = min(n - 1, ja + int(LEAD_MARGIN * n)) if ja + LEAD_MARGIN * n < n else n - 1; ja = min(ja, int(jb - LEAD_MARGIN * n))
    ja = max(ja, 0)
    if fault == 'allmargin': ja, jb, fault = 0, n - 1, 'winslow'      # the rule before: every ray ends somewhere on the outline, leading edges included
    return quad_grid(base, np.vstack([base[:1], O[:ja + 1]]), np.vstack([base[-1:], O[jb:][::-1]]), margin_row(O[ja:jb + 1], M, TIP_SHARE if both else 0.0), t, fault)


def ray_grid(base, outline, t, fault=None, first=None, last=None):
    """a paired fin's sheet, columns running as its rays do: the first column is the leading edge itself (the outline from
    the first root to its farthest point from that root, the tip of the first ray), the last column the last ray, the top
    row the margin between them (quad_grid). A last stretch of outline that runs along the root line (within
    EDGE_FAIR_TOL of it) is not free edge: the root row ends where the outline leaves it.
    base: (M, 2) root row; outline: (K, 2) first root round the tip to the last root; t: row heights (share of each column's
    length). first, last: how far along the outline the first and the last ray's tips lie (0 to 1), where that was measured (edge_grid).
    Returns (grid, share of the fold-free grid used)."""
    M = len(base); O = resample(np.asarray(outline, float), 400); p0 = base[0]; c = base[-1] - p0; cl = np.linalg.norm(c); c = c / cl
    D = np.abs((O - p0) @ np.array([-c[1], c[0]])); free = D > EDGE_FAIR_TOL       # the tip is free edge, not where the outline runs into the root line
    ja = int(np.clip((np.linalg.norm(O - p0, axis=1) * free).argmax() if free.any() else D.argmax(), 2, len(O) - 3)) if first is None else int(np.clip(first * (len(O) - 1), 2, len(O) - 3)); 
    # where the outline comes back to the root line; behind the root's rear end it is free edge again, however near the line it lies
    # (a belly fin laid back: its inner edge runs on along the root's own line)
    far = np.nonzero((D[ja:] > EDGE_FAIR_TOL) | ((O[ja:] - p0) @ c > cl + EDGE_FAIR_TOL))[0]
    jb = ja + int(far[-1]) if len(far) else ja
    jb = min(jb, ja + int(round((len(O) - 1 - ja) * (1 - 1 / M)))); s1 = float(np.clip((O[jb] - p0) @ c, 0.3 * cl, cl))
    sb = (base - p0) @ c; base = resample(np.vstack([base[sb < s1 - 1e-9], p0 + s1 * c]), M) if s1 < cl - 1e-9 else base
    # the last ray: where the rear edge stands on the root row it is a ray (side_ray: as far as it runs on from the root
    # without turning away), at most PAIR_LAST of the rear edge: the lower edge of a sickle fin near its root, the inner
    # edge of a fan. Without it every ray ended somewhere on the rear edge down to the root itself, the last with no
    # length: the rays crossed the fin slantwise and fanned out of the rear root corner
    jr = jb
    if fault != 'nolast' and jb - ja > 8:
        rear = O[ja:jb + 1][::-1]; n = side_ray(rear, base[-2] - base[-1]); most = int(PAIR_LAST * (jb - ja))
        if n > 0:       # ... and to its corner, where side_ray reads past one (fan_grid's rule for the first ray): a pointed belly
                        # fin's inner edge is a ray all the way, and its rays end on the short margin between that corner and the tip
            wt = max(2, int(round(0.4 * LEAD_WIN * len(O)))); tn = turns(rear, wt)[:n + 1]; tn[:2 * wt] = 0
            tn[max(len(rear) - int(PAIR_MARGIN * len(O)), 0):] = 0      # a turn at the tip is the tip's own, not a corner before it
            if tn.max() >= EDGE_CORNER: n = most = int(tn.argmax())
        jr = jb - min(n, most)
    if last is not None: jr = int(np.clip(last * (len(O) - 1), ja + 2, jb))
    T = _arc(O[ja:jr + 1], np.linspace(0, 1, M))
    return quad_grid(base, np.vstack([base[:1], O[1:ja + 1]]), np.vstack([base[-1:], O[jr:jb + 1][::-1]]), T, t, fault)


def fan_angle(edge, base_line):
    """the angle (deg) a traced fin's fan is open: from its base (first root to last root) to its leading ray (first root to
    the outline's farthest point from it)."""
    E, B = np.asarray(edge, float), np.asarray(base_line, float); c = B[-1] - B[0]; t = E[np.linalg.norm(E - B[0], axis=1).argmax()] - B[0]
    return float(np.degrees(np.arccos(np.clip(c @ t / (np.linalg.norm(c) * np.linalg.norm(t) + 1e-12), -1, 1))))


PAIR_CUP = 0.08     # DEFAULT: past its base a flank fin is a shallow scoop: its two end rays stand proud of the membrane between
                    # them by this share of the fin's width across its rays (old Fins builder FRODPELV CUP 0.08, 21 Nov). Flat,
                    # it read as a sticker laid on the flank (r16 sheets, 4 Dec). A fin hung under the belly stays flat: cupped,
                    # its base read as bent off its blade (PF7 over 21 deg on parrotfish, goby, goatfish, hawkfish at 0.05-0.08)
# Refused on port (4 Dec): F89 step 1, the leading ray lifted off the skin (FPRCLR 0.03 / FPRGROW 0.06 of the reach, or as a
# 5-8 deg twist across the rays): it stood a narrow sickle tip on its edge (PF3 79 deg), and as a twist it lifted the
# pufferfish's pectoral off the flank (PF8 2.6 % SL: the needle from below) and its base off the skin (PF4). The hug wins.


def shape_blade(V, Dp, reach, Lf, sg):
    """a flank fin's own form past its base, after it is posed (old Fins builder rule, ported 4 Dec): the cup. The two end
    rays stand proud of the membrane between them by PAIR_CUP of the width across the rays, measured by the fin's width
    so a broad fan and a narrow sickle bend by the same few degrees; points move outward along the row's normal, starting
    at the end of the fleshy base (base and root row stay where the seat put them)."""
    nr, nc = V.shape[:2]
    du = np.gradient(V, axis=1); dv = np.gradient(V, axis=0); N = np.cross(du, dv)
    N *= np.where((N[..., 2] * sg) < 0, -1.0, 1.0)[..., None]          # on the fin's own side (away from the body)
    # one normal per row, the row's mean, eased along the fin: a point normal off a swept (Winslow) grid turns from cell to
    # cell, and an offset along it tore the trevally's sickle into a ragged hem (4 Dec)
    N = N.sum(1, keepdims=True); N = np.repeat(N, nc, 1)
    for _ in range(3): N[1:-1] = 0.25 * N[:-2] + 0.5 * N[1:-1] + 0.25 * N[2:]
    N /= np.linalg.norm(N, axis=-1, keepdims=True) + 1e-12
    u = np.linspace(0, 1, nc)[None, :]                                  # 0 leading ray .. 1 last ray
    t = np.clip((Dp - Lf) / max(reach - Lf, 1e-6), 0, 1); on = t * t * (3 - 2 * t)   # 0 over the base, 1 at the tip
    w = np.linalg.norm(V[:, -1] - V[:, 0], axis=-1)[:, None]            # the fin's width across its rays, row by row
    rim = PAIR_CUP * w * (1 - 4 * u * (1 - u)) * on                     # end rays proud, the membrane between them the scoop's floor
    return V + rim[..., None] * N, float(rim.max())


PAIR_INSERT = 0.4   # DEFAULT: a paired fin's rays converge onto an insertion this share of its widest width across the rays (real
                    # pectorals and pelvics fan from a short basal arc, 25-40 % of the chord: Fable critique 4 Dec; the traced
                    # base line is where the fin meets the body in a photo, 0.5-0.65 of the width on the pectorals, about 1 on the
                    # pelvics, where a fin laid against the body reads as base). A traced base already that short stays as traced
                    # From it every ray runs to its own traced tip, giving way evenly over its whole length. Until 25 Dec the rays were back on
                    # their traced places a third of the way up: the rear one shot out sideways under the belly and came back, a shoulder
                    # behind a short stalk (the clownfish's belly fin stood on a peg)
PAIR_INSERT_MIN = 0.5


def insertion(G, t, floor=None):
    """the rays of a paired fin fan from a short insertion (rays emerge from the base, Gary 21 Nov; HP-FINBASE-1): the root
    row is drawn onto its leading PAIR_INSERT x the fin's widest width (never longer than traced), and every ray leans from
    its place there to its own traced tip, by an even share all the way up. The leading ray keeps its traced root and
    length; the membrane cut from behind the root is the corner a fin laid against the body showed as base. Returns (grid, insertion as a share of the traced root row)."""
    G = np.asarray(G, float); nr, nc = G.shape[:2]
    P = G.reshape(-1, G.shape[2])[:, :2]; tip = P[np.linalg.norm(P - P[0], axis=1).argmax()]; ax = (tip - P[0]) / (np.linalg.norm(tip - P[0]) + 1e-12)
    width = float(np.ptp(P @ np.array([-ax[1], ax[0]])))                # the fin's widest width, across its leading ray
    L0 = float(np.linalg.norm(np.diff(G[0], axis=0), axis=1).sum()); s_ins = min(1.0, max(PAIR_INSERT_MIN if floor is None else floor, PAIR_INSERT * width / max(L0, 1e-12)))
    if s_ins >= 1.0: return G, 1.0
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(G[0], axis=0), axis=1))]; s /= max(s[-1], 1e-12); u = np.linspace(0, 1, nc)
    lean = np.stack([np.interp(u * s_ins, s, G[0, :, k]) for k in range(G.shape[2])], -1) - G[0]
    W = G + lean[None] * (1 - np.asarray(t, float).reshape(-1, 1, 1))
    return W, s_ins


# ---- the paired fin as a ray fan on a bony base (critic loop round 5). A real pectoral is a fan of segmented, branching soft rays
# whose heads sit in a curved row on the girdle's radials under a fleshy base; the membrane between them is thin and pleated by the
# rays, the margin is led by the ray tips, and the fin folds by turning its rays about their own heads. Up to round 4 the sheet was a
# grid of EDGE_RAYS columns laid between the traced outline and a straight root (fins.ray_grid), its rows slid onto a shorter root
# (fins.insertion): the atlas drew the record's rays on columns that were not rays, so they ran parallel, kinked where the slide
# eased off, ended on a smooth CG outline and started on a straight cut (Fable rubric 11 Dec F-c 4/15; critique r2 N2; export r19).
# Port of the Fins thread's R1a paired rods (FRODPAIR, fins_work/frayrod wc4 parts/fins.js: "the fan's columns sit on the ray grid
# j / (2n - 2), rays at even j, membrane at odd", membrane FRODPMEM of a ray's relief, relief eased in over the base and only where
# the rays stand apart) and the R2 base-bone rule (each ray stands on a radial in a row against the cleithrum: RAYS_PLAN.md)
ROOT_BOW = 0.08     # DEFAULT: the row of ray heads on the radials bows to the rear by this share of its chord (the fleshy base's free
                    # edge is round; a straight root row read as a square cut, export r19 item 6, Fable 11 Dec). The record's cleithrum
                    # (an ESTIMATE by rule along the gill opening) bows 0.07 of its whole middle chord. 0.18 turned the grouper's base
                    # cells 24 deg off the skin (PF4 20): the depth into the fin is read from the traced root line, so a deeper bow
                    # starts the turn off the skin inside the base band
MARGIN_NOTCH = 0.12 # DEFAULT: between two ray tips the membrane's edge recedes this share of the gap between them, inside the chord
                    # from tip to tip: the margin is led by the rays. In the atlas (FRAY_GAP 0.05) the notch read as saw teeth at 1024
                    # texels; here it is geometry, a smooth vee one membrane column wide, drawn at any distance
PLEAT = 0.07        # DEFAULT: the membrane between two rays lies this share of their spacing toward the body: the rays stand as ridges and
                    # the membrane between them is a shallow valley (FRODPMEM 0.4 thickness on a two-faced fin; a single sheet pleats).
                    # Two facets of a pleat differ by 2 atan(2 x PLEAT) = 16 deg (critique r2 N2: at most 25 between rays; PF3 25)
PLEAT_OUT = 0.2     # DEFAULT: share of the rays' length at the margin over which the pleat eases out
RAY_ROOM = (0.0025, 0.005)   # DEFAULT (SL): rays closer than the first stand flat (no pleat), full pleat from the second. At the rubric's
                    # whole-fish distance (about 900 px a body length) that is 2.2 and 4.5 px: geometric relief finer than two pixels
                    # aliases into moire in a still with no AA (export r19 item 1: ray tubes on the folded pectoral). The atlas carries
                    # the rays there (mip-mapped). Port of FRODPAIR's roomK (relief only where rays stand apart, PROD_R0 1.5 - R1 3)
NOTCH_GRAZE = (0.4, 0.65)   # DEFAULT: sines of the angle between margin and ray over which the membrane's notch fades in (fan_grid)
NOTCH_RUN = 0.25    # DEFAULT: share of a membrane column's length at the margin over which its end is drawn in to the notch
TIP_GRAZE = 0.25   # DEFAULT: least weight of a stretch of margin that runs along the rays, in spacing the ray tips (fan_grid)
PAIR_LAST_RAY = 0.15  # DEFAULT: a fan's last ray is at least this share of its leading ray (checks.PF_LAST_MIN 0.1)
FIRST_RAY_W = 1.8  # DEFAULT: a ray fan's first ray is this much wider than its other rays in the atlas (stout leading ray)
PAIR_TUBES = 1      # DEFAULT: ray tubes a flank fin keeps on its own leading rays (the first ray is stout, a spine-like rod at the
                    # leading edge); the rest are the card's own ridges and the atlas's rays. Tubes on all 20 trevally pectoral rays
                    # were 0.6 px wide in the whole-fish shot and aliased (export r19)


def fan_grid(base, outline, nr, t, fault=None, floor=None, first=None, last=None):
    """a paired fin's sheet built as its rays: one column per record ray (nr) at the even columns and one membrane column between
    each two (2 nr - 1 columns, FRODPAIR's grid j / (2 nr - 2), the atlas's ray places k / (nr - 1)). base (M, 2): the traced root
    row; outline: first root round the tip to the last root (both in the fin's flat plane); t: row heights (share of each column).
      heads  the rays' heads sit evenly on a short row from the first root along the traced root line, PAIR_INSERT x the fin's widest
             width across its leading ray long (never longer than traced; floor: at least this share of the traced root, the
             stiffness rule's widening), bowed ROOT_BOW of its chord to the rear (the radials' row round the fleshy base);
      first  the leading ray is the traced leading edge, first root to the outline's farthest point from it (its tip);
      last   the last ray runs straight from the last head to where the rear edge stops standing on the root line (fins.ray_grid's
             rule, PAIR_LAST at most); the traced stretch behind it, low by the root, is the membrane a fin laid on the body showed as base;
      tips   the other ray tips lie evenly along the margin between the first ray's tip and the last's; between two tips the membrane
             column ends MARGIN_NOTCH of the gap inside the chord from tip to tip (the edge is led by the rays, not a smooth outline);
      rays   each column runs from its head to its tip, bowed as the two outer rays are (quad_grid: a Coons patch of the four sides,
             Winslow's grid where straight rays would cross).
    first, last: how far along the outline the first and the last ray's tips lie (0 to 1), where that was measured (edge_grid).
    fault 'straightroot': the heads on a straight row (the cut before); 'smoothedge': membrane columns end on the traced outline.
    Returns (grid (rows + 1, 2 nr - 1, 2), share of Winslow used, the heads' row length over the traced root's)."""
    nr = max(int(nr), 2); M = 2 * nr - 1
    O = resample(np.asarray(outline, float), 400); base = np.asarray(base, float); p0 = base[0]; c = base[-1] - p0; cl = float(np.linalg.norm(c)); c = c / cl
    nc_ = np.array([-c[1], c[0]]); D = np.abs((O - p0) @ nc_); free = D > EDGE_FAIR_TOL
    ja = int(np.clip((np.linalg.norm(O - p0, axis=1) * free).argmax() if free.any() else D.argmax(), 2, len(O) - 3))
    # the first ray ends where the outline turns away from it (side_ray: a round fan's first ray is its upper edge to the corner,
    # not the way round the margin to the farthest point; a sickle's runs to its tip)
    jl = side_ray(O, c) if first is None else 0
    if first is not None: ja = int(np.clip(first * (len(O) - 1), 2, len(O) - 3))
    if jl > 0:      # ... at its corner: the sharpest turn (over EDGE_CORNER) on the way there, where side_ray reads past it
        wt = max(2, int(round(0.4 * LEAD_WIN * len(O)))); tn = turns(O, wt)[:jl + 1]; tn[:2 * wt] = 0
        if tn.max() >= EDGE_CORNER: jl = int(tn.argmax())
        ja = int(np.clip(jl, 2, ja))
    far = np.nonzero(D[ja:] > EDGE_FAIR_TOL)[0]
    jb = ja + int(far[-1]) if len(far) else ja
    jb = min(jb, ja + int(round((len(O) - 1 - ja) * (1 - 1 / M)))); s1 = float(np.clip((O[jb] - p0) @ c, 0.3 * cl, cl))
    tip = O[ja]; ax = (tip - p0) / (np.linalg.norm(tip - p0) + 1e-12); width = float(np.ptp(O @ np.array([-ax[1], ax[0]])))
    ins = min(s1, max(PAIR_INSERT * width, (floor or 0.0) * s1))
    e_in = nc_ if (tip - p0) @ nc_ > 0 else -nc_
    u = np.linspace(0, 1, M); bow = 0.0 if fault == 'straightroot' else ROOT_BOW
    heads = p0 + (u * ins)[:, None] * c + (4 * bow * ins * u * (1 - u))[:, None] * e_in
    # the last ray ends as far down the rear edge as a ray from the last head still stands LAST_STAND off the root line: the rear
    # edge's tips are the short lower rays' (a sickle's lower edge, a fan's lower round); what lies nearer the root than that is the
    # membrane a fin laid on the body showed as base
    dv = O[ja:jb + 1] - heads[-1]; stand = np.degrees(np.arccos(np.clip((dv @ c) / (np.linalg.norm(dv, axis=1) + 1e-15), -1, 1)))
    ok = np.nonzero(stand < LAST_STAND)[0]; jr = ja + (int(ok[0]) - 1 if len(ok) else jb - ja)
    # ... and is no shorter than PAIR_LAST_RAY of the leading ray (PF5's floor is 0.1)
    lead_len = float(np.linalg.norm(np.diff(O[:ja + 1], axis=0), axis=1).sum()); far_ = np.nonzero(np.linalg.norm(dv, axis=1) >= PAIR_LAST_RAY * lead_len)[0]
    if len(far_): jr = min(jr, ja + int(far_[-1]))
    if last is not None: jr = int(last * (len(O) - 1))
    jr = int(np.clip(jr, ja + 2, jb))
    Tm = O[ja:jr + 1]; sm = np.r_[0, np.cumsum(np.linalg.norm(np.diff(Tm, axis=0), axis=1))]
    at = lambda q: np.stack([np.interp(q, sm, Tm[:, k]) for k in (0, 1)], -1)
    # tips lie evenly across the rays, not along the margin: where the margin runs along the rays (a sickle's tip, where its long
    # rays meet the edge at a graze) arc length counts by the sine of that graze (at least TIP_GRAZE), so neighbouring rays are not
    # one line staggered along itself (folded cells at the trevally's tip)
    tg = np.gradient(Tm, axis=0); tg /= np.linalg.norm(tg, axis=1, keepdims=True) + 1e-15; rd = Tm - heads.mean(0); rd /= np.linalg.norm(rd, axis=1, keepdims=True) + 1e-15
    wgt = np.maximum(np.abs(tg[:, 0] * rd[:, 1] - tg[:, 1] * rd[:, 0]), TIP_GRAZE); sw = np.r_[0, np.cumsum(0.5 * (wgt[1:] + wgt[:-1]) * np.diff(sm))]
    qk = np.interp(np.linspace(0, sw[-1], nr), sw, sm); tips = at(qk); T = np.zeros((M, 2)); T[0::2] = tips
    if fault == 'smoothedge': T[1::2] = at(0.5 * (qk[1:] + qk[:-1]))
    else:
        a_, b_ = tips[:-1], tips[1:]; g = b_ - a_; gl = np.linalg.norm(g, axis=1, keepdims=True) + 1e-15; n_ = np.c_[-g[:, 1], g[:, 0]] / gl
        T[1::2] = 0.5 * (tips[:-1] + tips[1:])     # on the chord; the notch is cut below, once the columns are laid
    # each ray from its head to its tip, straight, plus the leading ray's own bow off its chord (as drawn, not turned) by a weight
    # that falls from 1 at the leading ray to 0 at the last, scaled by the ray's length against the leading ray's: the rays of one
    # fan, alike in shape. Neighbours differ by their straight lines' spacing and a small share of one bow, so they cannot cross
    # (a Coons patch of a long curved leading edge and a short straight last ray crossed them at the trevally's sickle tip, and
    # bows turned into each ray's own chord crossed them there too)
    Lr = np.vstack([heads[:1], O[1:ja + 1]]); sl = np.r_[0, np.cumsum(np.linalg.norm(np.diff(Lr, axis=0), axis=1))]
    tw = np.linspace(0, 1, GRID_ROWS + 1); Lw = np.stack([np.interp(tw * sl[-1], sl, Lr[:, k]) for k in (0, 1)], -1)
    dev = Lw - (Lr[0] + tw[:, None] * (Lr[-1] - Lr[0])); dl0 = float(np.linalg.norm(Lr[-1] - Lr[0]))
    # the bow is a ray's smooth bend, read off the leading edge as tau (1 - tau)(a + b tau) by least squares: the trace's corners and
    # steps (a first ray read a little past its corner) would put a kink in every ray at the same height, a ring across the fan
    Bm = np.stack([tw * (1 - tw), tw * tw * (1 - tw)], -1); dev = Bm @ np.linalg.lstsq(Bm, dev, rcond=None)[0]
    Gw = np.zeros((GRID_ROWS + 1, M, 2))
    dl_ = T[-1] - heads[-1]; nb = np.array([-dl_[1], dl_[0]]); nb = nb * (1.0 if nb @ e_in > 0 else -1.0) * (LAST_BOW if fault != 'straightlast' else 0.0); nb = nb / (np.linalg.norm(dl_) + 1e-15)
    for j in range(M):
        w = (1 - u[j]) * float(np.linalg.norm(T[j] - heads[j])) / max(dl0, 1e-15)
        Gw[:, j] = heads[j] + tw[:, None] * (T[j] - heads[j]) + w * dev + (u[j] ** 2 * float(np.linalg.norm(T[j] - heads[j])) * tw * (1 - tw))[:, None] * nb
    if fault != 'smoothedge':
        # between two ray tips the membrane recedes MARGIN_NOTCH of the gap inside the chord from tip to tip, square to the chord in
        # the fin's plane; the membrane column's end is drawn in over its last NOTCH_RUN, so its cells shear with it (moved at the
        # tip alone, a vertex where the rays graze the margin, a sickle's lower edge, folded its sliver of a cell)
        a_, b_ = tips[:-1], tips[1:]; g = b_ - a_; gl = np.linalg.norm(g, axis=1, keepdims=True) + 1e-15; n_ = np.c_[-g[:, 1], g[:, 0]] / gl
        n_ *= np.where(((heads[1::2] - 0.5 * (a_ + b_)) * n_).sum(1) < 0, -1.0, 1.0)[:, None]
        # where the rays graze the margin (the sine of the angle between chord and column under NOTCH_GRAZE[1]) the notch fades out:
        # there the rays lie closer across than their tips along the edge, and a notch crossed the neighbouring rays (trevally's
        # sickle; its tips crowd there, staggered along the edge)
        hd_ = heads[1::2] - 0.5 * (a_ + b_); hd_ /= np.linalg.norm(hd_, axis=1, keepdims=True) + 1e-15; sn = np.abs((g / gl)[:, 0] * hd_[:, 1] - (g / gl)[:, 1] * hd_[:, 0])
        qg = np.clip((sn - NOTCH_GRAZE[0]) / (NOTCH_GRAZE[1] - NOTCH_GRAZE[0]), 0, 1); dep = MARGIN_NOTCH * qg * qg * (3 - 2 * qg)
        q_ = np.clip((tw - (1 - NOTCH_RUN)) / NOTCH_RUN, 0, 1); run = q_ * q_ * (3 - 2 * q_)
        Gw[:, 1::2] += run[:, None, None] * (dep[:, None] * gl * n_)[None]
    give = 0.0
    if fault == 'winslow' or folded(Gw).any():
        G1 = winslow(Gw.copy()); give = 1.0; Gb = G1
        for l_ in RAY_GIVE if fault != 'winslow' else ():
            Gl = (1 - l_) * Gw + l_ * G1
            if not folded(Gl).any(): give, Gb = l_, Gl; break
        Gw = Gb
    return _rows(Gw, t), give, ins / max(cl, 1e-12)


def pleat(V, sg, t):
    """the membrane between two rays lies PLEAT of their spacing toward the body (rays stand as ridges), eased in over the fleshy base
    (rows from the base band to twice it) and out over the last PLEAT_OUT of the rays (FRODPAIR: the margin closes the fan from one
    thickness; pleated to the edge, the notched sliver at a sickle's crowded tip turned over, PF3), only where the rays stand RAY_ROOM apart. V: (rows + 1, 2 nr - 1, 3), the even
    columns rays; sg: the fin's side. Returns (V, the deepest pleat (SL))."""
    V = V.copy(); du = np.gradient(V, axis=1); dv = np.gradient(V, axis=0); N = np.cross(du, dv)
    N *= np.where((N[..., 2] * sg) < 0, -1.0, 1.0)[..., None]; N /= np.linalg.norm(N, axis=-1, keepdims=True) + 1e-15
    sp = np.linalg.norm(V[:, 2::2] - V[:, :-2:2], axis=-1)                     # ray to ray, at each membrane column
    q = np.clip((sp - RAY_ROOM[0]) / (RAY_ROOM[1] - RAY_ROOM[0]), 0, 1); room = q * q * (3 - 2 * q)
    bw = float(t[PAIR_BASE_ROWS]) if len(t) > PAIR_BASE_ROWS else 0.0; e_ = np.clip((np.asarray(t, float) - bw) / max(bw, 1e-6), 0, 1); o_ = np.clip((1 - np.asarray(t, float)) / PLEAT_OUT, 0, 1); ease = (e_ * e_ * (3 - 2 * e_) * o_ * o_ * (3 - 2 * o_))[:, None]
    h = PLEAT * sp * room * ease; V[:, 1::2] -= h[..., None] * N[:, 1::2]
    return V, float(h.max()) if h.size else 0.0


RAY_FAIR_FROM = 1.0   # DEFAULT: ... from this many times the exit (PAIR_EXIT x the base), clear of the cells checks.PB2 reads the rest angle on
RAY_FAIR_IT = 3     # DEFAULT: passes that fair each ray of a draped fan along its length (rays are stiff: laid on the skin point by point
                    # they took up the body's turn under the belly in one segment, 12-19 deg kinks, rings across the fan: PR4)


def fair_rays(V, form, sg, t, bw, it=RAY_FAIR_IT):
    """each ray (column) of a posed ray fan faired along its length past where it leaves its fleshy base (row heights t from
    PAIR_EXIT x bw on, where checks.PB2 reads the rest angle): every pass moves each inner point's distance out from the body (z)
    half way to the middle of its two neighbours' (the margin point's on the line through the two before it), then out of the skin
    again (PAIR_LIFT off it, where it lies over the body). The side view (x, y) stays: the fan's layout and its rays' lengths."""
    V = V.copy(); r0 = int(np.clip(np.searchsorted(np.asarray(t, float), RAY_FAIR_FROM * PAIR_EXIT * bw), 1, len(V) - 2))
    X = np.clip(V[r0:, :, 0], 1e-6, form.XEND - 1e-6); Y = V[r0:, :, 1]; on = (Y > form.BOT(X) + 1e-4) & (Y < form.TOP(X) - 1e-4)
    zs = np.where(on, np.abs(form.z_on(X, np.clip(Y, form.BOT(X) + 1e-4, form.TOP(X) - 1e-4))), -1.0) + PAIR_LIFT
    Z = sg * V[..., 2]
    for _ in range(it):
        Z[r0:-1] += 0.5 * (0.5 * (Z[r0 - 1:-2] + Z[r0 + 1:]) - Z[r0:-1]); Z[-1] += 0.25 * (2 * Z[-2] - Z[-3] - Z[-1])
        Z[r0:] = np.maximum(Z[r0:], zs)
    V[..., 2] = sg * Z
    return V


def flat_fan(f, fault=None, floor=None):
    """a traced paired fin's sheet in its own plane at rest, as paired_sheet lays it before the hinge: the outline faired (its ends
    and tip kept), the fan closed about the first root to the record's rest angle (fold, f['fan']), the rays laid by fan_grid.
    Returns dict(G (rows + 1, columns, 2), R0 (the traced root row, folded), p0, c (root line), e (into the fin), k (fold), bw, give, ins)."""
    E, BL = np.asarray(f['edge'], float), np.asarray(f['base_line'], float); p0 = BL[0]; c = BL[-1] - p0; c = c / np.linalg.norm(c)
    E = fair_edge(E, (int(np.linalg.norm(E - p0, axis=1).argmax()),))
    tip = E[np.linalg.norm(E - p0, axis=1).argmax()]; e = np.array([-c[1], c[0]]); e = e if (tip - p0) @ e > 0 else -e
    k = 1.0 if fault in ('nofold', 'erect') or f.get('open') else min(1.0, f['fan'] / max(fan_angle(E, BL), 1e-6))
    def fold(P):
        v = P - p0; rho = np.linalg.norm(v, axis=1); phi = np.arctan2(v @ e, v @ c) * k
        return p0 + rho[:, None] * (np.cos(phi)[:, None] * c + np.sin(phi)[:, None] * e)
    bw = f.get('base_w', PAIR_BASE); R0 = resample(fold(BL), EDGE_RAYS)
    G, give, ins = fan_grid(R0, fold(E), f['rays'], pair_rows(bw, PAIR_FAN_ROWS), fault, floor, f.get('first'), f.get('last'))
    return dict(G=G, R0=R0, p0=p0, c=c, e=e, k=k, bw=bw, give=give, ins=ins, E=E, fold=fold)


PAIR_ROOT_ROUND = 0.25   # DEFAULT: share of a paired fin's columns at each end of its root cut round (fin atlas alpha) ...
PAIR_ROOT_FADE = 0.06    # DEFAULT: share of a paired fin's rays from the root over which its base fades in from the skin (atlas alpha)
PAIR_ROOT_DEPTH = 0.2    # DEFAULT: ... over this share of the rays' length from the root (within the rays' convergence)


PAIR_REST_OUT = (19.0, 25.0)   # DEFAULT (deg): a flank fin leaves its fleshy base at the record's out angle clamped to this (critique r1
                    # 5.1: snapper and grouper pectorals folded back 15-40 deg off the flank instead of standing out as ears; the
                    # trevally and damsel pectorals off the skin instead of lying flat as stickers). The record's out is the default
                    # estimate 30 on 26 of 28 records; the one read, snapper 12, is a specimen's fin pressed flat on the board.
                    # 18: the turn over the base and the flank's curve leave 13-14 deg at checks.PB2's exit band from a rest angle of
                    # 15 (PB2 asks 15); 25: PF4 lets the base leave the skin at 20 deg at most, a rest angle of 30 turns it 21-23
PAIR_HUG_SOFT = 0.006   # DEFAULT (SL): the blade turns from its rest angle onto the hug over a smooth minimum this wide (no crease)


PAIR_EXIT = 2.5     # DEFAULT: at rest a flank fin keeps its rest angle out to this many times its base's depth (checks.PB_EXIT reads it there)
PAIR_CUP_ROOM = 0.002   # DEFAULT (SL): at rest the cup may lift the end rays this far past the hug
PAIR_WIDE = 1.3     # DEFAULT: seen from the front a resting flank fin stays within this many times the body's widest half-width (checks.PB1
                    # allows 1.35: critique r1, the snapper's and grouper's pectorals stood out as ears at 1.4-1.9 x)


def max_half_width(form):
    """the body's widest half-width (SL), from the loft's sections."""
    x = np.linspace(0.02, form.XEND - 0.02, 200); return float(np.max(form.sec(x)[2]))


def rest_offset(Dp, reach, Lf, out, bw):
    """a resting flank fin's stand-off from the skin at depth Dp into it: over the base the rays turn from the skin to the rest
    angle out (smoothstep of the angle over the base's depth Lf) and keep it to the exit (PAIR_EXIT x bw of the reach); the
    target past it rises as the square root of the depth to PAIR_HUG at the tip, never under the exit's own stand-off; the
    two meet on a smooth minimum (PAIR_HUG_SOFT). Returns (offset like Dp, the stand-off at the exit)."""
    dd = np.linspace(0, max(reach, 1e-6), 400); a = out * (lambda u: u * u * (3 - 2 * u))(np.clip(dd / max(Lf, 1e-6), 0, 1))
    free = np.r_[0, np.cumsum(0.5 * (np.sin(a[1:]) + np.sin(a[:-1])) * np.diff(dd))]
    de = PAIR_EXIT * bw * reach; fe = float(np.interp(de, dd, free)); q = np.clip(Dp / max(reach, 1e-6), 0, 1)
    tgt = np.maximum(np.interp(np.minimum(Dp, de), dd, free), PAIR_LIFT + (PAIR_HUG - PAIR_LIFT) * np.sqrt(q))
    return np.maximum(smin(np.interp(Dp, dd, free), tgt, PAIR_HUG_SOFT), PAIR_LIFT * np.clip(Dp / max(Lf, 1e-6), 0, 1)), fe


def drape(form, Xf, Yf, off, Lseg, it=4):
    """the flat sheet's points (Xf, Yf: rows x columns, in the side plane) laid on the skin and stood off it by off along the
    skin's normal; each ray's flat steps stretched until the draped steps are as long as the sheet's (Lseg). (X, Y, |Z|)."""
    Xf, Yf = Xf.copy(), Yf.copy()
    for _ in range(it):
        S, N = form.skin_point(Xf, Yf, plates=False); P = S + N * off[..., None]
        d = np.linalg.norm(np.diff(P, axis=0), axis=-1); sc = Lseg / np.maximum(d, 1e-12)
        dx, dy = np.diff(Xf, axis=0) * sc, np.diff(Yf, axis=0) * sc
        Xf = np.r_[Xf[:1], Xf[:1] + np.cumsum(dx, axis=0)]; Yf = np.r_[Yf[:1], Yf[:1] + np.cumsum(dy, axis=0)]
    S, N = form.skin_point(Xf, Yf, plates=False); P = S + N * off[..., None]
    return P[..., 0], P[..., 1], P[..., 2]


def smin(a, b, k):
    """smooth minimum of a and b, blended over k."""
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)


def hug_off(Dp, reach, fault=None):
    """how far off the skin under it a flank fin's blade may stand at depth Dp into the fin: PAIR_LIFT at the root, rising as
    the square root of the depth to PAIR_HUG at the tip (the rays leave the base at the rest angle, the blade lies back along
    the body and its tip stands free; critique r1: tips 2-6 % SL off the skin, not stickers). Planted 'sticker': the rule
    before (r1), linear to PAIR_HUG_R1 at the tip."""
    q = np.clip(Dp / max(reach, 1e-6), 0, 1)
    if fault == 'sticker': return PAIR_LIFT + (PAIR_HUG_R1 - PAIR_LIFT) * q
    return PAIR_LIFT + (PAIR_HUG - PAIR_LIFT) * np.sqrt(q)


def paired_sheet(form, f, sg, fault=None, info=None, _floor=None):
    """a traced paired fin as a sheet, (rows + 1, columns, 3). The record's side-view outline (edge, first root round the tip
    to the last root) is the fin's own shape, flat in the photo's plane (measured: trace reach over record length is 1.01
    in the median of the 31 traced paired fins; a fin standing 30 deg out of the photo would read 0.87). Three steps, each
    keeps every length on the fin:
      1 fold: the fan closes about the first root, its base held, until the leading ray stands no further from the base
        than the record's rest angle (f['fan']: a specimen photo shows the pelvic fin erect; at rest it is laid back);
      2 hinge: the sheet turns about its root row by the record's out angle, to its own side, but no further than puts
        its tip PAIR_STAND off the root's plane. On the flank the turn is spread over the fin's fleshy base (PAIR_BASE of
        its reach), so the sheet leaves the skin along the skin and bends away: no slab standing on the flank, no open
        wedge behind the root; under the belly it turns at the root (PAIR_UNDER_TURN);
      3 seat: the root row lies on the body where the base line is drawn, ROOT_SINK under the skin; a base drawn on the
        underside sits PAIR_GAP to its own side, so the pair never meets or crosses; over its base the fin lies on the skin
        (PAIR_LIFT off it), past it at least PAIR_CLEAR off the skin under it;
      4 hug: on the flank the blade follows the body, no further off the skin under it than PAIR_HUG (at the tip).
    A fin the record holds open (f['open'], degrees off the fish's side plane: a fish that rows with its side fins and never
    folds them) is spread as traced (no step 1), hinged by that angle over its fleshy base and stands free (no hug, no drape).
    fault: a planted fault for the checks ('project' = the outline kept as the side view and pushed out by tan(out), the
    rule before; 'hard' = no base, the whole turn on the root line; 'nofold' = step 1 left out; 'nolast' = no last ray;
    'wing' = the record's out angle whatever the fin's length; 'curtain' = depth from the chord, the turn over the base
    under the belly too; 'winslow' = the fold-free grid everywhere; 'loose' = step 4 left out, a flat blade standing off a narrowing flank)."""
    E, BL = np.asarray(f['edge_open'] if fault == 'erect' and f.get('edge_open') else f['edge'], float), np.asarray(f['base_line'], float); p0 = BL[0]; c = BL[-1] - p0; c = c / np.linalg.norm(c)
    if fault != 'project':                  # the outline without the trace's jitter; its ends and its tip stay
        E = fair_edge(E, (int(np.linalg.norm(E - p0, axis=1).argmax()),))
    tip = E[np.linalg.norm(E - p0, axis=1).argmax()]; e = np.array([-c[1], c[0]]); e = e if (tip - p0) @ e > 0 else -e
    open_ = f.get('open') if fault is None else None; k = 1.0 if fault in ('nofold', 'erect') or open_ else min(1.0, f['fan'] / max(fan_angle(E, BL), 1e-6))
    def fold(P):
        v = P - p0; rho = np.linalg.norm(v, axis=1); phi = np.arctan2(v @ e, v @ c) * k
        return p0 + rho[:, None] * (np.cos(phi)[:, None] * c + np.sin(phi)[:, None] * e)
    Mb = EDGE_RAYS; base = resample(fold(BL), Mb); bw = 1e-6 if fault == 'hard' else f.get('base_w', PAIR_BASE)
    old_grid = fault in ('project', 'wide', 'nolast', 'curtain', 'cardgrid') or not f.get('rest')   # the fan is the resting flank fin's (the pectoral)   # planted: the rules before (EDGE_RAYS columns, no ray fan)
    if old_grid:
        G, give = ray_grid(base, fold(E), pair_rows(bw), fault, f.get('first'), f.get('last')) if fault != 'project' else (relaxed_grid(base, resample(E, Mb), len(pair_rows(bw)) - 1), 1.0)
        ins = 1.0; R0 = G[0].copy()             # the traced root row: depth into the fin is measured from it, also behind a short insertion
        if fault not in ('project', 'wide', 'nolast', 'curtain'): G, ins = insertion(G, pair_rows(bw), _floor)   # (the planted 'nolast' and 'curtain' are the rules before: full root)
        if info is not None:                    # the sheet in its own plane, as traced (before the fold and the hinge): what a size check compares with the trace
            info['flat'] = G[..., :2] if k >= 1.0 or fault == 'project' else insertion(ray_grid(resample(BL, Mb), E, pair_rows(bw), fault, f.get('first'), f.get('last'))[0], pair_rows(bw), _floor)[0] if fault not in ('wide', 'nolast', 'curtain') else ray_grid(resample(BL, Mb), E, pair_rows(bw), fault)[0]
    else:
        # the fin built as its rays (critic loop round 5): one column a record ray, a membrane column between, heads on a bowed row
        G, give, ins = fan_grid(base, fold(E), f['rays'], pair_rows(bw, PAIR_FAN_ROWS), fault, _floor, f.get('first'), f.get('last')); R0 = base.copy()
        if info is not None:
            info['flat'] = G[..., :2] if k >= 1.0 else fan_grid(resample(BL, Mb), E, f['rays'], pair_rows(bw, PAIR_FAN_ROWS), fault, _floor, f.get('first'), f.get('last'))[0]
    S, D = (G - p0) @ c, (G - p0) @ e; reach = float(D.max())
    # depth into the fin is measured from the root row itself, not from the chord between its ends: a root line drawn through
    # a marked base bows off the chord, and what lay between the two stayed unturned (under the belly: a curtain, export r7)
    S0, D0r = (R0 - p0) @ c, (R0 - p0) @ e
    o_ = np.argsort(S0); D0 = np.interp(S, S0[o_], D0r[o_]) if fault not in ('project', 'curtain') else np.zeros_like(D); Dp = np.maximum(D - D0, 0)
    Lf = max(bw * reach, 1e-6)
    step = lambda d: (lambda u: u * u * (3 - 2 * u))(np.clip(d / Lh, 0, 1))
    # the seat of the root row: on the skin at the base line. A base drawn on the underside (the skin there faces down more
    # than sideways, or has no width at all: the belly line) cannot be placed across the body from a side view; it sits
    # PAIR_GAP to its own side of the midline, on the skin
    bx, by = base[:, 0], base[:, 1]; cen = form.sec(bx)[0]; zs = np.abs(form.z_on(bx, by)); h_ = 1e-4
    gy = (np.abs(form.z_on(bx, by + h_)) - np.abs(form.z_on(bx, by - h_))) / (2 * h_)
    under = np.median(np.where(zs < PAIR_GAP, 9.0, np.abs(gy))) > 1.0
    # a fin on the flank turns away from the skin over its whole base (it leaves the skin along the skin); a fin hung under
    # the belly has no skin to lie on: it turns at its root, inside the belly. Turned over its base it hung straight down
    # first, a curtain with a crease along its foot (export r7: a dark box at the pelvic root)
    Lh = min(Lf, PAIR_UNDER_TURN) if under and fault != 'curtain' else Lf
    lo, hi = np.where(by < cen, form.BOT(bx), form.TOP(bx)), cen
    for _ in range(40):
        mid = 0.5 * (lo + hi); inn = np.abs(form.z_on(bx, mid)) < PAIR_GAP; lo, hi = np.where(inn, mid, lo), np.where(inn, hi, mid)
    sy = np.where(under, hi, by); sz = np.where(under, PAIR_GAP, zs)
    sb = (base - p0) @ c; o = np.argsort(sb); zb = np.interp(S, sb[o], sz[o]); dd = np.linspace(0, max(reach, 1e-6), 400)

    def place(out_):
        a = out_ * step(dd)
        run = np.r_[0, np.cumsum(0.5 * (np.cos(a[1:]) + np.cos(a[:-1])) * np.diff(dd))]; rise = np.r_[0, np.cumsum(0.5 * (np.sin(a[1:]) + np.sin(a[:-1])) * np.diff(dd))]
        if fault == 'project': run, rise = dd, np.tan(out_) * dd
        XY = p0 + S[..., None] * c + (np.minimum(D, D0) + np.interp(Dp, dd, run))[..., None] * e
        if under:                           # the whole fin moves as one piece, its root line onto the seat's two ends: no stretch
            q0, q1 = np.array([bx[0], sy[0]]), np.array([bx[-1], sy[-1]]); c2 = (q1 - q0) / np.linalg.norm(q1 - q0); e2 = np.array([-c2[1], c2[0]]) * np.sign(c[0] * e[1] - c[1] * e[0])
            XY = q0 + ((XY - p0) @ c)[..., None] * c2 + ((XY - p0) @ e)[..., None] * e2
            sag = sy - (q0[1] + (sb / max(sb[-1], 1e-9)) * (q1[1] - q0[1]))     # the belly's own curve between the two ends: the root line follows it
            XY[..., 1] += np.interp(S, sb[o], sag[o])
        X, Y = XY[..., 0], XY[..., 1]; Z = zb + np.interp(Dp, dd, rise)
        on = (X > 0) & (X < form.XEND) & (Y > form.BOT(np.clip(X, 0, form.XEND))) & (Y < form.TOP(np.clip(X, 0, form.XEND)))
        skin = np.where(on, np.abs(form.z_on(np.clip(X, 1e-6, form.XEND), Y)), 0.0)
        return X, Y, Z, skin + PAIR_LIFT + (PAIR_CLEAR - PAIR_LIFT) * step(Dp)
    # the blade is stiff: where the record's out angle would put it through the body it swings further out, a degree at a
    # time, until it is clear (a fin laid back beside a deep belly; a fin held close on a flank that still widens)
    out_ = float(open_ or f['out']); rest = bool(f.get('rest')) and not under and not open_ and fault not in ('project', 'wing', 'hard', 'sticker')
    if rest:
        # a fin on the flank leaves its fleshy base at its rest angle, PAIR_REST_OUT (the record's out clamped to it; critique r1:
        # folded 15-40 deg off the flank, not an ear and not a sticker); past the base the hug lays the blade back along the body
        out_ = float(np.clip(out_, *PAIR_REST_OUT))
    elif fault not in ('project', 'wing', 'hard') and not open_:   # at rest the tip stands no further out than PAIR_STAND: a long fin lies nearer the body
        out_ = min(out_, float(np.degrees(np.arcsin(min(1.0, PAIR_STAND / max(reach, 1e-6))))))
    turn = -1.0 if under else 1.0          # (under the belly the body is above the fin: there it clears by hanging nearer the vertical)
    out0 = out_
    most = min(PAIR_OUT_MAX, open_ + OPEN_GIVE) if open_ else PAIR_OUT_MAX      # (a fin the record holds open keeps its angle: where the flank bulges behind its root it lies on the skin)
    while fault != 'project' and 0.0 < out_ < most:
        X, Y, Z, floor = place(np.radians(out_))
        if not (form.sd_body(np.stack([X, Y, Z], -1)[Dp > Lf]) < PAIR_LIFT).any(): break
        out_ = max(out_ + turn, 0.0)
    if under and out_ <= 0.0: out_ = out0     # no angle clears it (a fin laid back along a belly that drops behind it): the rest angle stands
    X, Y, Z, floor = place(np.radians(out_))
    if fault != 'project' and not under: Z = np.maximum(Z, floor)       # over its base a fin on the flank lies on the skin
    if rest and fault != 'loose':
        # at rest on the flank (critic loop round 2) the fin is draped on the body: every point of the flat sheet is laid on the
        # bare skin under it (form.skin_point; the fleshy base, a plate of the form, fills the wedge under its base) and stood off it along the
        # skin's normal by one smooth profile of its depth into the fin (rest_offset): the rays leave the base at the rest angle,
        # keep it out to PAIR_EXIT x the base's depth, then rise more slowly to PAIR_HUG off the skin at the tip. Laid point by
        # point with clamps (r1, and this round's first tries) the blade creased where a clamp let go (PF3 30-75 deg). Every ray
        # keeps its length (each flat step is stretched until its draped step is as long). The rest angle comes down a degree
        # at a time (not under PAIR_REST_OUT[0]) until the exit stands no further off than the tip will (no blade folding back
        # on itself) and the fin stays within PAIR_WIDE x the body's widest half-width seen from the front
        hw = PAIR_WIDE * max_half_width(form); Xf, Yf, _, _ = place(0.0)
        Gf = np.concatenate([G[..., :2], np.zeros(G.shape[:2] + (1,))], -1) if G.shape[-1] == 2 else G
        Lseg = np.linalg.norm(np.diff(Gf[..., :2], axis=0), axis=-1)
        while True:
            off, exit_off = rest_offset(Dp, reach, Lf, np.radians(out_), bw)
            X, Y, Z = drape(form, Xf, Yf, off, Lseg)
            if (np.abs(Z).max() <= hw and exit_off <= PAIR_HUG) or out_ <= PAIR_REST_OUT[0]: break
            out_ = max(out_ - 1.0, PAIR_REST_OUT[0])
        floor = Z.copy(); tgt = off
    elif fault not in ('project', 'wing', 'hard', 'loose') and not under and not open_:
        # 4 hug: past its base the blade follows the flank, no further off the skin under it than PAIR_HUG at its depth;
        # off the side outline (a tip that reaches the belly) the skin is the outline's own edge
        Xc = np.clip(X, 1e-6, form.XEND - 1e-6); Yc = np.clip(Y, form.BOT(Xc) + 1e-4, form.TOP(Xc) - 1e-4)
        hug = np.abs(form.z_on(Xc, Yc)) + hug_off(Dp, reach, fault)
        Z = smin(Z, np.maximum(hug, floor), PAIR_HUG_SOFT) if rest else np.minimum(Z, np.maximum(hug, floor))
    V = np.stack([X, Y, sg * Z], -1)
    cup = 0.0
    if fault not in ('project', 'flat') and not under:
        # a flank fin: cupped past its base, and the hug still holds (nothing past the base
        # further off the skin under it than PAIR_HUG at its depth). A fin hung under the belly is left as posed
        V, cup = shape_blade(V, Dp, reach, Lf, sg)
        if rest and fault != 'loose':        # the cup lifts the end rays off the draped blade by no more than PAIR_CUP_ROOM
            Zc = sg * V[..., 2]; V[..., 2] = sg * np.clip(Zc, floor - PAIR_CUP_ROOM, floor + PAIR_CUP_ROOM)
        elif fault != 'loose' and not open_:
            Xc = np.clip(V[..., 0], 1e-6, form.XEND - 1e-6); Yc = np.clip(V[..., 1], form.BOT(Xc) + 1e-4, form.TOP(Xc) - 1e-4)
            cap = np.abs(form.z_on(Xc, Yc)) + hug_off(Dp, reach, fault)
            V[..., 2] = sg * np.minimum(sg * V[..., 2], np.maximum(cap, Z))
    pl_ = 0.0
    if not old_grid and fault not in ('kink', 'loose'): V = fair_rays(V, form, sg, pair_rows(bw, PAIR_FAN_ROWS), bw)
    if not old_grid and fault != 'nopleat': V, pl_ = pleat(V, sg, pair_rows(bw, PAIR_FAN_ROWS))
    if info is not None: info.update(pleat=round(pl_, 5), out_used=out_, fold=round(k, 3), rest_fold=f.get('rest_fold', 1.0), under=bool(under), give=give, cup=round(cup, 5), insertion=round(ins, 3))
    if under: V[0, :, 1] += ROOT_SINK * np.sign(form.sec(V[0, :, 0])[0] - V[0, :, 1])       # the root row goes under the skin: up into the belly,
    else:                                                                # or in from the flank
        V[0, :, 2] -= sg * ROOT_SINK
    if ins < 1.0 and (_floor or 0.0) < 1.0 and blade_crease(V, bw, f['rays']) > PAIR_STIFF:
        # the blade is stiff: where the narrow insertion would crease it (the corner behind the insertion held down by the hug
        # on a flank that narrows under it) the insertion widens, a tenth of the root at a time, until the blade is flat
        return paired_sheet(form, f, sg, fault, info, _floor=min(1.0, max(ins, _floor or 0.0) + 0.1))      # (from the last floor too: an insertion that does not widen when asked, a needlefish's, asked for ever)
    return V


PAIR_STIFF = 25.0   # DEFAULT (deg): no blade cell turned further off its neighbour than this (a crease; the PF3 limit, checks.PF_FLAT_MAX).
                    # Up to round 1 it was read off the blade's mean plane: at rest a flank fin now leaves its base at its rest angle
                    # and lies back along the body (a smooth bend of 20-40 deg over a third of its reach), which is no crease


def blade_crease(V, bw, rays=0):
    """the largest angle (deg) between two neighbouring cells (along a ray or across) past a paired fin's base (further
    from its root row's line than 1.25 x the base is deep). rays: a fan sheet (2 rays - 1 columns) is read on its ray columns,
    the surface its rays span; the pleat between them is the membrane's designed valley (two facets 2 atan(2 PLEAT) apart), not a crease."""
    if rays and V.shape[1] == 2 * int(rays) - 1: V = V[:, ::2]
    n = np.cross(V[1:, 1:] - V[:-1, :-1], V[1:, :-1] - V[:-1, 1:]); a = np.linalg.norm(n, axis=-1); n = n / (a[..., None] + 1e-15)
    ax = V[0, -1] - V[0, 0]; ax = ax / (np.linalg.norm(ax) + 1e-15); W = V - V[0, 0]; dist = np.linalg.norm(W - (W @ ax)[..., None] * ax, axis=-1)
    dc = np.minimum(np.minimum(dist[1:, 1:], dist[:-1, :-1]), np.minimum(dist[1:, :-1], dist[:-1, 1:]))
    blade = (dc >= 1.25 * bw * dist.max()) & (a > 1e-9); worst = 0.0
    for A, B, m in ((n[1:], n[:-1], blade[1:] & blade[:-1]), (n[:, 1:], n[:, :-1], blade[:, 1:] & blade[:, :-1])):
        if m.any(): worst = max(worst, float(np.degrees(np.arccos(np.clip((A * B).sum(-1)[m], -1, 1))).max()))
    return worst


def blade_bend(V, bw):
    """the largest angle (deg) of a cell past a paired fin's base (further from its root row's line than 1.25 x the base is
    deep) off the blade's area-weighted mean plane."""
    n = np.cross(V[1:, 1:] - V[:-1, :-1], V[1:, :-1] - V[:-1, 1:]); a = np.linalg.norm(n, axis=-1); n = n / (a[..., None] + 1e-15)
    ax = V[0, -1] - V[0, 0]; ax = ax / (np.linalg.norm(ax) + 1e-15); W = V - V[0, 0]; dist = np.linalg.norm(W - (W @ ax)[..., None] * ax, axis=-1)
    dc = np.minimum(np.minimum(dist[1:, 1:], dist[:-1, :-1]), np.minimum(dist[1:, :-1], dist[:-1, 1:]))
    blade = (dc >= 1.25 * bw * dist.max()) & (a > 1e-9)
    if not blade.any(): return 0.0
    m = (n[blade] * a[blade][:, None]).sum(0); m /= np.linalg.norm(m) + 1e-15
    return float(np.degrees(np.arccos(np.clip(n[blade] @ m, -1, 1))).max())


RAY_W = 0.11        # DEFAULT: a fin ray's half-width in the membrane's plane, share of the spacing between two rays there (a lepidotrich
                    # is about a fifth of the gap at its base). Rays are their own geometry, not ridges painted on a card (rescore 4 Dec:
                    # "opaque flat cards with ray ridges painted on", fins 43)
RAY_H = 0.09        # DEFAULT: and how far it stands proud of each face, share of the same spacing
RAY_TAPER = 0.6     # DEFAULT: a ray thins by this share from its root to its tip (the segments narrow toward the margin)
RAY_TIP = 0.008     # DEFAULT: a soft ray's tip runs on past the membrane by this share of its length: the margin is led by the rays
RAY_BRANCH = 0.34   # ESTIMATE from photos (living clownfish and bluestripe snapper, 24 Dec): a soft ray forks this share of the way along it (lepidotrichia branch dichotomously toward the margin; at 0.55 wide bare webs stood between single rays, a quilt)
RAY_FORK = 0.25     # its two branches part to this share of the spacing between rays, and each later fork to half of the last one: so the branches of neighbours come to stand evenly over the web
RAY_BRANCH_THIN = 0.7   # DEFAULT: a branch is this thick against the stem
SPINE_THICK = 1.6   # DEFAULT: a spine is this much thicker than a soft ray (solid bone, unsegmented)
RAY_BRANCH2 = 0.6   # ESTIMATE from photos (a bluestripe snapper's tail, a coral grouper's side fin): and each branch again, nearer the margin
RAY_BRANCH3 = 0.78  # ESTIMATE from photos (its belly fins, 25 Dec): ... and a third time, where a fin has few rays and the map can hold it (BRANCH_PX)
BRANCH_PX = 7.0     # DEFAULT: texels from one branch to the next that a third fork needs (the close map is half as fine as this atlas)
RAY_HEAD = 0.8      # ESTIMATE (muscle layer notes, 21 Nov: a ray's head is 1.5-2 x its shaft): the two halves flare to straddle the knob of the bone
RAY_FOOT = 0.2       # ESTIMATE from photos of side fins: the rays rise out of the fin's fleshy base over this share of their length; their heads lie in the
                    # muscle there. (Bare from the first row, flared heads and all, they ran over the scales as a comb of spikes: both judges, 23 Dec)
RAY_JOINTS = 20     # DEFAULT: joints along a soft ray (real: some 15-40), staggered from ray to ray
SPINE_NEAR = 0.6    # DEFAULT: up close a spine is slimmer than the far fish's (whose SPINE_THICK keeps it from flickering): a needle, not a cone
SPINE_POINT = 0.55  # ESTIMATE: a spine runs to its point over this share of its length
RAY_SLACK = 300     # DEFAULT: triangles of LOD0's budget (checks.LOD0_TRIS) left unspent by the rays, so the export's own seams and caps
                    # never tip it over
RAY_TOL = 1.0       # DEFAULT: a ray tube keeps the card rows it needs to stay within this many of its own heights of the membrane
                    # (rows added where it strays most, all fins at once, while LOD0's budget lasts); a tube on every card row put
                    # 10,016 ray triangles on the trevally and took LOD0 to 18,740 (P1 10,000 and EX7 failed on main, export thread
                    # 4 Dec). Forked branches are geometry only when every ray fits as a straight tube with them


def parting(tv, at):
    """how far two branches have parted, 0 where they fork (at) .. 1 at the margin: quickly at first, then they run side by side. (Parting evenly all the way they stood evenly over the web
    only at the very margin; short of it every ray was a narrow broom with a bare web beside it, a pillow each: belly fins like cushions, blind judge 25 Dec.)"""
    s = np.clip((tv - at) / max(1 - at, 1e-6), 0, 1); return s * (2 - s)


def ray_json(fd):
    """a fin's ray mesh for cage.json (key R: the card's grid stays V/F/UV/T, which the checks read as a grid)."""
    r = fd.get('rays_mesh')
    return None if r is None else dict(V=np.asarray(r['V']).tolist(), F=r['F'], UV=np.asarray(r['UV']).tolist(), T=list(r['T']))


def ray_strands(fd, nr, spines=0, forks=True, near=False, foot=False):
    tubes = fd.get('tubes')        # a ray fan keeps tubes on its leading rays only (PAIR_TUBES); the rest are its card's ridges
    """a fin's rays as strands along the card at each ray's own column (atlas column k / (nr - 1), where the fin atlas draws
    it), RAY_W x RAY_H of the local spacing, thinning by RAY_TAPER to the tip, one station a card row. With forks, a soft ray
    between the fin's two edge rays forks in two from RAY_BRANCH of its length, the branches parting to RAY_FORK of the
    spacing at the margin; a soft ray (each branch) runs on RAY_TIP past the margin. Spines are thicker, do not fork and end in a point.
    near: a rod's head flares on the bone under it (RAY_HEAD), and each branch forks again from RAY_BRANCH2.
    foot: a side fin's, whose rays come up out of its fleshy base over RAY_FOOT of their length (no flare: the head is under the skin),
    counted from fd['leave'], where each column of the card comes out of the body (0 without one)."""
    L = np.asarray(fd['lens'], float); Mb = len(L); G = np.asarray(fd['V'], float).reshape(-1, Mb, 3); nrow = len(G)
    Tg = np.asarray(fd['T'], float).reshape(nrow, Mb); nr = max(int(nr), 2); out = []
    lv = np.asarray(fd['leave'], float) if fd.get('leave') is not None else np.zeros(Mb)

    def at(uu):                                   # card point, its T and its span per unit u, at column uu (one per row)
        x = np.clip(uu, 0, 1) * (Mb - 1); i0 = np.minimum(np.floor(x).astype(int), Mb - 2); fr = (x - i0)[:, None]; r = np.arange(nrow)
        P = (1 - fr) * G[r, i0] + fr * G[r, i0 + 1]; tv = (1 - fr[:, 0]) * Tg[r, i0] + fr[:, 0] * Tg[r, i0 + 1]
        return P, tv, (G[r, i0 + 1] - G[r, i0]) * (Mb - 1)

    def strand(uu, su, scale, j0, tip, j1=None, pointed=False):
        P, tv, dU = at(uu); dT = np.gradient(P, axis=0)
        n = np.cross(dU, dT); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-15
        w = np.cross(dT, n); w /= np.linalg.norm(w, axis=1, keepdims=True) + 1e-15
        th = scale * np.linalg.norm(dU, axis=1) / (nr - 1) * (1 - RAY_TAPER * np.clip(tv, 0, 1))
        if near and foot: q = np.clip((tv - np.interp(uu, np.linspace(0, 1, Mb), lv)) / RAY_FOOT, 0, 1); th = th * np.maximum(q * q * (3 - 2 * q), 0.02)
        elif near: th = th * (SPINE_NEAR * (1 + 0.35 * np.exp(-np.clip(tv, 0, 1) / 0.12)) if pointed else 1 + RAY_HEAD * np.exp(-np.clip(tv, 0, 1) / 0.07))
        if pointed: th = th * np.clip((1 - np.clip(tv, 0, 1)) / SPINE_POINT, 0.04, 1) ** 0.6
        a, h = RAY_W * th, RAY_H * th; sl = slice(j0, j1); P, tv, n, w, a, h = P[sl], tv[sl], n[sl], w[sl], a[sl], h[sl]
        if near:      # a fork is closed: the stem runs to a point between its two branches and they swell from one beside it (a tube's open end showed its black inside)
            if j1 is not None: a, h = np.r_[a[:-1], 0.0], np.r_[h[:-1], 0.0]
            if j0 > 0: a, h = np.r_[0.0, a[1:]], np.r_[0.0, h[1:]]
        hm = max(float(h.mean()), 1e-9)
        if tip:                                   # the ray leads the margin: a short tip past the membrane
            d = P[-1] - P[-2]; d /= np.linalg.norm(d) + 1e-15
            P = np.vstack([P, P[-1] + d * RAY_TIP * float(np.linalg.norm(np.diff(at(np.full(nrow, su))[0], axis=0), axis=1).sum())])
            n, w, a, h, tv = np.vstack([n, n[-1]]), np.vstack([w, w[-1]]), np.r_[a, 0.0], np.r_[h, 0.0], np.r_[tv, tv[-1]]
        out.append(dict(P=P, tv=tv, n=n, w=w, a=a, h=h, hm=hm, su=su))

    for k in range(nr if tubes is None else min(nr, int(tubes))):
        su = k / (nr - 1); u0 = np.full(nrow, su); soft = k >= spines
        tv0 = at(u0)[1]; jb = int(np.searchsorted(tv0, RAY_BRANCH))
        if not forks or not soft or k in (0, nr - 1) or jb >= nrow - 1:
            strand(u0, su, SPINE_THICK if not soft or (tubes is not None and k == 0) else 1.0, 0, soft, pointed=not soft); continue
        strand(u0, su, 1.0, 0, False, jb + 1)                              # the stem to the fork, then two branches to the margin
        s_ = parting(tv0, tv0[jb]); j2 = int(np.searchsorted(tv0, RAY_BRANCH2)) if near else nrow; s2 = parting(tv0, tv0[min(j2, nrow - 1)])
        for sgn in (-1, 1):
            uu = su + sgn * RAY_FORK * s_ / (nr - 1)
            if j2 >= nrow - 2: strand(uu, su, RAY_BRANCH_THIN, jb, True); continue
            strand(uu, su, RAY_BRANCH_THIN, jb, False, j2 + 1)
            for s3 in (-1, 1): strand(uu + s3 * 0.5 * RAY_FORK * s2 / (nr - 1), su, RAY_BRANCH_THIN ** 2, j2, True)
    return out


def _stray(st, i, j):
    """the card row between stations i and j where the straight tube strays furthest from the membrane, and how far, in tube heights."""
    if j - i < 2: return 0.0, None
    P = st['P']; d = P[j] - P[i]; d /= np.linalg.norm(d) + 1e-15; q = P[i + 1:j] - P[i]
    e = np.linalg.norm(q - (q @ d)[:, None] * d, axis=1); m = int(np.argmax(e))
    return float(e[m]) / st['hm'], i + 1 + m


def tube_mesh(strands, sides=4, skin=False):
    """four-sided tubes through each strand's kept stations ('keep'). Returns dict(V, F, UV (0-1 in the fin's rectangle), T)
    to go with the card (same material, the same bones by T). skin: the ray as a ridge in the fin's skin, one on each face of the web: the
    same tube, but its two edges, which lie in the web, are cut, so each ridge's foot can face the way the web there does. (One corner for
    both faces has a facing between them, along the web: a thin black slit beside every ray, both judges 23 Dec.)"""
    V, F, UV, T = [], [], [], []; m = 6 if skin else sides
    for st in strands:
        ks = st['keep']; o = len(V)
        for j in ks:
            P, n, w, a, h, tv = st['P'][j], st['n'][j], st['w'][j], st['a'][j], st['h'][j], float(st['tv'][j])
            for c in ((-a * w, h * n, a * w, a * w, -h * n, -a * w) if skin else (h * n, a * w, -h * n, -a * w) if sides == 4 else [h * np.cos(q) * n + a * np.sin(q) * w for q in 2 * np.pi * np.arange(sides) / sides]):
                V.append(P + c); UV.append((st['su'], min(tv, 1.0))); T.append(tv)
        for j in range(len(ks) - 1):
            for c in ((0, 1, 3, 4) if skin else range(sides)):
                q0, q1 = o + m * j + c, o + m * j + (c + 1) % m
                F.append([q0, q1, q1 + m, q0 + m])
    return dict(V=np.array(V).reshape(-1, 3), F=F, UV=np.array(UV).reshape(-1, 2), T=T)


def ray_mesh(fd, nr, spines=0):
    """a fin's rays as tubes, every station kept that RAY_TOL needs (no budget)."""
    S = ray_strands(fd, nr, spines); fit_strands(S, None)
    return tube_mesh(S)


def fit_strands(S, budget, tol=None):
    """keep each strand's root and tip, then add the card row where a tube strays most (all strands at once) until every tube
    is within RAY_TOL of its own heights of the membrane or the next row would pass budget (8 triangles a row). Returns the
    worst stray left, in tube heights."""
    import heapq
    tol = RAY_TOL if tol is None else tol
    used = 8 * len(S); hp = []
    for s_, st in enumerate(S):
        st['keep'] = [0, len(st['P']) - 1]; e, m = _stray(st, 0, len(st['P']) - 1)
        if m is not None: heapq.heappush(hp, (-e, s_, 0, len(st['P']) - 1, m))
    while hp and -hp[0][0] > tol and (budget is None or used + 8 <= budget):
        e, s_, i, j, m = heapq.heappop(hp); st = S[s_]; st['keep'].append(m); used += 8
        for a, b in ((i, m), (m, j)):
            e2, m2 = _stray(st, a, b)
            if m2 is not None: heapq.heappush(hp, (-e2, s_, a, b, m2))
    for st in S: st['keep'].sort()
    return -hp[0][0] if hp else 0.0


RAYFIT = {}          # the last build's ray fit (forks, fins with tubes, tris, budget), for the build log


def fit_rays(fins, budget=None):
    """every fin's ray tubes inside budget triangles (None: no limit). Each fin's tubes keep the stations RAY_TOL needs
    (fit_strands); with forked branches when every fin fits with them; otherwise unforked, whole fins (a pair as one) taken
    cheapest a ray first while the budget lasts. A fin left out keeps its rays in the atlas (colour, joints, relief in the normal
    map): a tube cut short of its stations would stand off a curved fin (trevally pectoral: 56 mm, 211 tube heights, straight).
    Returns forks, the fins with tubes, the ray triangles and the budget."""
    for forks in (True, False):
        S = {nm: ray_strands(fd, fd['rays'], fd.get('spines', 0), forks) for nm, fd in fins.items()}
        for v in S.values(): fit_strands(v, None)
        cost = {nm: sum(8 * (len(st['keep']) - 1) for st in v) for nm, v in S.items()}
        if budget is None or sum(cost.values()) <= budget: take = set(S); break
    else:
        groups = {}
        for nm in S: groups.setdefault(nm[:-2] if nm[-2:] in ('_L', '_R') else nm, []).append(nm)
        take, used = set(), 0
        for g in sorted(groups.values(), key=lambda g: sum(cost[n] for n in g) / max(sum(len(S[n]) for n in g), 1)):
            c = sum(cost[n] for n in g)
            if used + c <= budget: take |= set(g); used += c
    for nm, fd in fins.items(): fd['rays_mesh'] = tube_mesh(S[nm] if nm in take else [])
    return dict(forks=forks, tubes=sorted(take), tris=sum(cost[n] for n in take), budget=budget)


MEDIAN_JOIN = 0.02   # DEFAULT (SL): two traced median fins on the same edge whose bases are nearer than this are one fin with a notch
                     # (a grouper's, snapper's or damsel's spiny and soft dorsal are joined by membrane; the trace splits them where the
                     # outline dips). Left apart, each card ended in a standing ray and the gap between read as a cut-out box (rescore 4 Dec,
                     # grouper F1). A trevally's two dorsals stand 8 % SL apart: two fins
MEDIAN_NOTCH = 0.88  # DEFAULT: the joining membrane dips to this share of the lower of the two standing end rays (0.5 cut a slit through a snapper's back fin; photos of L. kasmira, a grouper and a sergeant major show one fin with a shallow dip)
TRACED_ON = 0.012   # DEFAULT (SL): ... but where the two traced edges themselves meet, nearer than this, the trace has the dip that is there, and the shared ray ends on it. The
                    # dip put in besides cut a slit into the one long edge of a sergeant major's back fin (25 Dec)


def join_median(ms, form):
    """traced median fins whose bases nearly meet run on to a shared ray at the middle of the gap: one membrane, no gap. It ends on the traced edge where the two
    edges meet (TRACED_ON), else MEDIAN_NOTCH as high as the lower of the two end rays. Returns new fin dicts (the record is not changed)."""
    ms = [dict(m) for m in ms]
    for a, b in zip(ms, ms[1:]):
        if a.get('top') != b.get('top') or not (a.get('edge') and b.get('edge')): continue
        if not (0.0 <= b['base'][0] - a['base'][1] < MEDIAN_JOIN): continue
        Ea, Eb = np.asarray(a['edge'], float), np.asarray(b['edge'], float); sk = form.TOP if a.get('top') else form.BOT; sgn = 1 if a.get('top') else -1
        xm = 0.5 * (a['base'][1] + b['base'][0])
        ha = sgn * (Ea[-1, 1] - float(sk(np.clip(Ea[-1, 0], 0, form.XEND)))); hb = sgn * (Eb[0, 1] - float(sk(np.clip(Eb[0, 0], 0, form.XEND))))
        if Ea[-1, 0] < Ea[0, 0] or Eb[-1, 0] < Eb[0, 0] or min(ha, hb) <= 0: continue    # outlines must run front to back, ends standing
        p = np.array([xm, float(sk(xm)) + sgn * (0.5 * (ha + hb) if np.linalg.norm(Eb[0] - Ea[-1]) < TRACED_ON else MEDIAN_NOTCH * min(ha, hb))])
        a['joined'] = dict(a.get('joined') or {}, rear=True); b['joined'] = dict(b.get('joined') or {}, front=True)      # (their shared ray ends at p: edge_grid)
        a['edge'] = np.vstack([Ea, p]).tolist(); a['base'] = [a['base'][0], xm]
        b['edge'] = np.vstack([p, Eb]).tolist(); b['base'] = [xm, b['base'][1]]
    return ms


BARE_STALK = 0.015  # ESTIMATE from photos (SL): the shortest bare stalk between the last ray of a back or belly fin and the tail's root (angelfish, moorish idol: 0.015-0.03)
POLY_STEP = 0.0005  # DEFAULT (SL): well under the soft edge a band is drawn with
RIM_SWAY = 0.22     # MEASURED on living clownfish (iNaturalist 744599, 376831713, 194085211): the tail's black 0.016 to 0.031 of the length wide on one fin, the side fin's 0.014 to 0.027: a rim is this share of its width wider or narrower from one stretch to the next (0.12: one even ribbon, blind judge 30, 27 Dec)
HEART_WIDE, HEART_ROOT, HEART_RAGGED = 0.62, 0.45, 0.22      # ESTIMATE from photos (moon wrasses from above and ahead, 1 Jan): a tongue of colour along a fin's rays is broadest at this share of its length, this share of that at its beginning, and its beginning is ragged over so much of the rays
RIM_BITE = 0.15     # ESTIMATE from the same: where the black meets the clear film it runs out along single hairs of the fin by up to this share of the clear rim's width
RIM_FRAY = 0.5, 0.35      # ESTIMATE from the same: over the outer part (this share of its width) the film between the tips runs out to nothing, and over this one the tips thin away: hairs of uneven length, no cut edge round the fish
RIM_WORN = 0.2      # DEFAULT: ... and that film itself is worn back by up to this share of the rim's width, here more and there less: with no two hairs alike it ended in one cut line instead
RIM_FILM = 0.28     # MEASURED: the game cuts a fin out under an alpha of 0.25 (creature_school_mesh BLEND_CUT): the film inside the fray never thins under this (at 0.22 to 0.33 it was film and holes by turns: 'an even hatched ribbon', two blind judges, 27 Dec)
RIM_FEATHER = 0.4   # ESTIMATE from photos (three living clownfish): the black of a rim runs down single lines of the fin by up to this share of its width: its inner edge is a feather's, not a cut
RIM_ENDS = 0.55     # ESTIMATE from the same: at the fin's first and last ray a rim is this share as wide
CLEAR_RAY = 0.75    # DEFAULT: how much a fine ray hides in a web that was measured clear (record paint.fins.<fin>.ray_film; the web's own share is .film)
COMB = 0.44, 0.56   # ESTIMATE from the same (and no hair as strong as the next: at 0.3 and 0.55, all alike, they were a zip fastener round every fin, blind judge 35, 27 Dec; with the film left at 0.33 it was a dark band of green glass): in a clear rim the skin between the ray tips has this alpha and the tips themselves this one: a comb of fine hairs in clear film (tips at 0.8: from a body length off, hairs and film together stood at 0.55, which the game draws as solid white: a clownfish in open water had a white ribbon round its tail, 26 Dec)
STREAK = 7.0, 3.0   # ESTIMATE from photos: fine lines from one ray to the next, and stretches up a ray over which a line keeps its tone (streaks)


# ---- the tail's fan (27 Dec, Gary: "Tails need to be better too"; five living bluestripe snappers close up beside ours). It was painted as every other fin: rays as plain as each other from edge
# to edge, the same skin between them all over, cut off in one line: a pleated card. In life the flesh and the pigment run out along the two leading edges, where the stoutest rays lie packed; between
# them the fan opens: its rays fork into fine strands with clear skin between, the water shows through toward the margin, and the strands end one by one.
TAIL_SHUT = (0.05, 0.12), (0.55, 0.72), (1.0, 0.93)      # ESTIMATE from those photos: up the ray (0 root .. 1 margin), how far out from the fan's middle (0 .. 1 at the leading edges) the solid part begins ...
TAIL_SHUT_SOFT = 0.34       # ESTIMATE: ... and over how much of the way it thins into the open part
TAIL_FROM = 0.10, 0.42      # ESTIMATE: the open part begins over this stretch of the rays, past the foot
INK_LETS = 0.06         # ESTIMATE from photos of moorish idols against the light: the black band stays black in a back fin whose yellow and white glow; from this much light sent back (linear) a band's pigment stops none
TAIL_SEE = 0.25, 1.6        # ESTIMATE: what the solid part and the open part let through, x what the record says of the fin as a whole
TAIL_STRAND = 0.35          # ESTIMATE from the same: ... and a strand there holds this much of it back: gold strands, clear lines
TAIL_LEAST = 0.50           # DEFAULT: ... and no skin there is thinner than this: under about 0.4 the game draws it as clear glass, without the fin's own colour in it (and cuts a fin out under 0.25)
TAIL_LINES = 0.10, 0.6     # ESTIMATE from the same: in the open part the line between two strands is this wide (x the spacing of the rays), and each this much more or less
TAIL_SLASH = 0.45, 1.4      # ESTIMATE from the same: hardly two are alike: most lines are faint (this much of a full one), some open wide for a stretch and close again, like slashes. All even and equally strong, thirty rays of them were combed hair; at 0.22, 2.2 so few were left that from a metre off the tail was a flat yellow card (blind judge, 27 Dec)
TAIL_FRAY = 0.012, 0.012    # ESTIMATE from the same: the strands end up to this share of a ray short of the margin, and the deepest split between two of them is this deep. (0.024, 0.055 was read off a tail spread by hand: swimming, no fish shows a nick in its edge, and on ours they looked torn; blind judge, 27 Dec)
GLASS_LEAST, GLASS_FROM, GLASS_SHUT = 0.34, 0.08, 0.7      # ESTIMATE from living squirrelfish, hawkfish, triggerfish and glassy sweepers with the reef behind their fins (28 Dec; Gary: "Fish fins. They should be somewhat see through yes, for some species"): a back, belly or tail fin the record calls clearer than TAIL_LEAST is as clear as it says, down to the first; fully so this far under TAIL_LEAST; and its leading edge lets this share of it through, no solid wedge. Until then every such fin came out at 0.50 and half of it at 0.85, whatever its record said
GLASS_EVEN = 0.85      # ESTIMATE from the same photos: a see-through side or belly fin is one even skin with fine rays on it: this much of the unevenness a denser web has from ray to ray is gone. The game shows a web of .30
                       # as glass and one of .62 as solid, so a web that swung between .34 and .50 stood in hard stripes, clear beside yellow (squirrelfish, 28 Dec)
TAIL_HEM = (0.20, 0.20), 0.75, 0.50      # ESTIMATE from living snappers and trevallies swimming (27 Dec): past the last forks the strands lie side by side and the skin thins out to its end: how deep that hem is (share of a ray, a little more at some strands than at others) and over how much it comes on (all of it: at 0.11, 0.07 it was a strip of tape along every tail); its colour there, x the fin's own (linear); how much of the light it lets through (never thinner than TAIL_LEAST: at 0.40 the hem of every tail stood as a ribbon of clear green glass). No line runs through it
TAIL_FRINGE = dict(rays=3.4, deep=(0.095, 0.035), wide=(0.07, 0.14), side=0.03, step=0.022, hair=(0.14, 0.60), fine=0.03, calm=0.4)     # ESTIMATE, look: a fringed tail as Gill wears it in Finding Nemo (film still fish_4): long calm stretches and a few slim nicks. Its rays hold together in groups of about so many, never two alike; between two of them a nick runs in, none as much as a tenth of a ray deep (share of a ray) and as slim as this (ray spacings, at the margin); a group ends in a soft point of its own, its sides this much shorter, and one group is this much shorter than the next; loose strands from so fine to so broad (ray spacings) end this much apart, rounded, and over this share of the edge hardly at all (record paint.fins.<fin>.fringe, 0 .. 1). At 0.16 to 0.20 deep and with a point on every strand it was split feathers and a saw: injured (blind judge 36, 27 Dec)
TAIL_THIN = 0.10, 0.66, 0.16         # ESTIMATE, from the same still: over this last share of its rays a fringed tail thins out: it lets this much less than all the light be held (alpha) and is this much paler, its rays still showing in it (at 0.30 a yellow tail went to cream in open water)
TAIL_FIRM = 0.7             # ESTIMATE from the same: toward the lobes' tips, where the rays lie close, the margin is this much less worn: as deep there as in the middle, it was a saw
TAIL_CALM = (0.12, 0.60), 0.25      # ESTIMATE from the same: small scales and thick skin cover the first third of a tail, so its rays show little there (the second number: this share of their lines) and in full from here on. Lined from the stalk on, a tail is a comb
TAIL_FOLDS = 0.10           # ESTIMATE: the fan never lies flat: rays stand in soft folds, a few to each, and take the light this much more and less
TAIL_CLOSE = 0.45           # ESTIMATE from the same: its strands lie closed up here and open there: the lines between them are this much weaker where they do


def tail_open(su, tv, both=True):
    """how open a fan is, 0 the solid leading edges and the foot .. 1 the thin middle (su across the fan, tv up the rays). both: a tail has two leading edges; the soft part of a back or belly fin
    has one, in front, and is open to its rear corner."""
    x = np.abs(2 * np.asarray(su, float) - 1) if both else 1 - np.asarray(su, float); a, b = zip(*TAIL_SHUT); ease = lambda v: (lambda u: u * u * (3 - 2 * u))(np.clip(v, 0, 1))
    return ease((np.interp(tv, a, b) - x) / TAIL_SHUT_SOFT + 0.5) * ease((np.asarray(tv, float) - TAIL_FROM[0]) / (TAIL_FROM[1] - TAIL_FROM[0]))


RAY_WEDGE = ((0.0, 0.3, 0.65, 1.0), (0.05, 0.10, 0.20, 0.24)), (0.66, 0.30)      # ESTIMATE from the same photo: a broad ray's half width, share of the way from ray to ray, by how far up; where it begins to melt into the skin, and over how much
LEAD_LINES = 0.75    # DEFAULT: how far the lines between a tail's strands show through a soft band along its front edge
SPLIT_LINE = 0.35    # ESTIMATE from the same: at split 0 the dark lines between two rays are this much of what they are at 1


def tail_lines(ph, tv, px, seed, split=1.0):
    """the clear lines between the strands of an open fan, 0 .. 1 (as `hairlines`, but none stands out: past its forks a fan is strands and no longer rays), each its own width and wandering a little.
    split: how clearly a ray falls apart into its strands: 1 many fine ones (a snapper), 0 few broad flat rays (a triggerfish); record paint.fins.<fin>.split."""
    from scipy.ndimage import map_coordinates
    ph, tv = np.asarray(ph, float), np.asarray(tv, float); r = np.random.default_rng(seed); n = 4 * (int(np.max(ph)) + 2) + 4; G = r.uniform(-1, 1, (n, 5)); H = r.uniform(-1, 1, (n, 4)); q = np.random.default_rng(seed + 500); S = TAIL_SLASH[0] + (1 - TAIL_SLASH[0]) * np.clip(0.5 * q.uniform(0, 1, (n, 6)) + 0.7 * q.uniform(0, 1, (n, 1)), 0, 1) ** TAIL_SLASH[1]; fine = 0.8 / max(px, 1e-6)
    x = 4 * ph; k = np.floor(x); at = lambda A, i: map_coordinates(A, [np.clip(i, 0, n - 1), tv * (A.shape[1] - 1)], order=1); out = np.zeros_like(ph)
    for j in (0, 1):      # (the line on either side; the odd ones lie between a branch's own two halves, which part last)
        i = k + j; much = at(S, i); w = TAIL_LINES[0] * (1 + TAIL_LINES[1] * at(G, i)) * (0.55 + 0.75 * much); off = (x - i - 0.22 * at(H, i) * np.clip(tv / 0.4, 0, 1)) / 4; m4 = np.mod(i, 4); show = np.where(m4 == 2, 1.0, np.where(m4 == 0, np.clip(1.6 * split, 0, 1) * np.clip((tv - RAY_BRANCH + 0.04) / 0.12, 0, 1), split * np.clip((tv - RAY_BRANCH2 + 0.02) / 0.12, 0, 1)))      # (the two halves of a ray are the last to run together)
        out = np.maximum(out, show * much * np.exp(-(off / np.maximum(w, fine)) ** 2) * np.minimum(1.0, w / fine))
    return out * (SPLIT_LINE + (1 - SPLIT_LINE) * split) if split < 1 else out


def ray_wedges(ph, tv, seed):
    """a broad ray as a triggerfish shows it (iNaturalist 473649583, Darren Obbard, CC BY): a flat pale wedge in darker skin, narrow where it leaves the stalk, widest two thirds out, melting into the skin before the
    margin, with no line at its sides; no two alike. 0 .. 1; drawn as far as a record's split is under 1."""
    from scipy.ndimage import map_coordinates
    ph, tv = np.asarray(ph, float), np.asarray(tv, float); r = np.random.default_rng(seed + 900); n = int(np.max(ph)) + 3; A = r.uniform(0, 1, (n, 5)); k = np.clip(np.round(ph), 0, n - 1); at = lambda c: A[k.astype(int), c]
    x = np.abs(ph - k - 0.12 * (at(0) - 0.5) * tv); w = np.interp(tv, *RAY_WEDGE[0]) * (0.75 + 0.5 * at(1)); end = RAY_WEDGE[1][0] + (at(2) - 0.5) * 0.2; soft = 0.6 * w + 0.03
    ease = lambda q: np.clip(q, 0, 1) ** 2 * (3 - 2 * np.clip(q, 0, 1)); return ease((w + soft - x) / (2 * soft)) * ease((tv - 0.10 * at(0)) / (0.45 + 0.25 * at(2))) * ease((end + RAY_WEDGE[1][1] - tv) / RAY_WEDGE[1][1]) * (0.7 + 0.3 * at(3))      # (each pales on its own way up from the root: begun together at a quarter of the way they stood in the game as a row of white needles, 27 Dec)


def tail_strands(ph, tv, seed):
    """how short of the margin each strand of a tail ends and how deep the skin is split between it and the next (0 .. 1, both), and the soft folds the fan stands in (-1 .. 1). seed: that of its
    `tail_lines`, so a split runs on from its line. Living margins are uneven and not a comb: most splits hardly show, a few run deep, most of those between two rays, and whole lengths of the edge are more worn than others."""
    from scipy.ndimage import map_coordinates
    ph, tv = np.asarray(ph, float), np.asarray(tv, float); n4 = 4 * (int(np.max(ph)) + 2) + 4; r = np.random.default_rng(seed); r.uniform(-1, 1, (n4, 5)); H = r.uniform(-1, 1, (n4, 4)); r = np.random.default_rng(seed + 1000)
    x = 4 * ph; k = np.round(x); d = x - k - 0.22 * map_coordinates(H, [np.clip(k, 0, n4 - 1), tv * 3], order=1) * np.clip(tv / 0.4, 0, 1); i = np.clip(k, 0, n4 - 1).astype(int); strand = np.clip(np.where(d >= 0, i, i - 1), 0, n4 - 1)
    worn = np.interp(x, np.arange(0, n4 + 9, 9), r.uniform(0, 1, len(np.arange(0, n4 + 9, 9)))); e = r.uniform(0, 1, n4) ** 1.6; pair = np.repeat(r.uniform(0, 1, n4 // 2 + 1), 2)[:n4]
    split = r.uniform(0, 1, n4) ** 3 * np.where(np.arange(n4) % 4 == 2, 1.0, 0.45); f = r.uniform(-1, 1, (n4 // 8 + 4, 4))
    return (0.35 * e + 0.25 * pair)[strand] + 0.4 * worn, split[i] * np.clip(1 - 2 * np.abs(d), 0, 1) ** 1.5, np.clip(1.6 * map_coordinates(f, [ph / 2.3 + 0.7, 0.6 + 1.8 * tv], order=1), -1, 1)


def tail_fringe(ph, tv, n, seed):
    """how far short of the margin a fringed tail ends (share of a ray) at ray position ph (0 .. n - 1), tv up the ray: grown off the rays, group by group (TAIL_FRINGE). No break is as deep or as far
    from the next as another: evenly set they are fingers, and strands all alike a saw."""
    ph, tv = np.asarray(ph, float), np.asarray(tv, float); r = np.random.default_rng(seed + 77); T = TAIL_FRINGE; k = max(3, int(round((n - 1) / T['rays'])))
    w = r.uniform(0.45, 1.55, k); at = np.cumsum(w)[:-1] / w.sum() * (n - 1); at = np.r_[0.0, np.where(r.uniform(0, 1, k - 1) < 0.6, np.floor(at) + 0.5, np.floor(at * 2) / 2 + 0.25), n - 1.0]      # (a break runs between two rays or between the halves of one, never down a ray's middle)
    deep = np.zeros(k + 1); deep[1:-1] = r.permutation(np.geomspace(T['deep'][0], T['deep'][1], k - 1)); wide = (T['wide'][0] + (T['wide'][1] - T['wide'][0]) * r.uniform(0, 1, k + 1)) * (0.5 + 0.5 * deep / T['deep'][0]); lean = r.uniform(-1, 1, k + 1)
    g = np.clip(np.searchsorted(at, ph, 'right') - 1, 0, k - 1); u = (ph - at[g]) / (at[g + 1] - at[g]); top = r.uniform(0.1, 0.9, k)[g]; c = np.where(u < top, (top - u) / top, (u - top) / (1 - top)); out = T['side'] * r.uniform(0.2, 1.0, k)[g] * c ** 1.4 + T['step'] * (r.uniform(0, 1, k) ** 1.5)[g]
    for j in range(1, k): out = out + deep[j] * np.clip(1 - np.abs(ph - at[j] - lean[j] * (1 - tv)) / wide[j], 0, 1) ** 0.8
    b = np.r_[0.0, np.cumsum(T['hair'][0] + (T['hair'][1] - T['hair'][0]) * r.beta(1.2, 2.0, 12 * n))]; h = np.clip(np.searchsorted(b, ph, 'right') - 1, 0, len(b) - 2); w = (b[1:] - b[:-1])[h]; u = (ph - b[h]) / w; top = r.uniform(0.3, 0.7, len(b))[h]
    x = np.arange(0, n + 3, 1.6); q = r.permutation(np.linspace(0, 1, len(x))); worn = 0.2 + 0.8 * np.clip((np.interp(ph, x, q) - T['calm']) / 0.25, 0, 1); c = np.where(u < top, (top - u) / top, (u - top) / (1 - top))
    out = out + T['fine'] * worn * (0.55 * (r.uniform(0, 1, len(b)) ** 1.5)[h] + 0.6 * c ** 2.4 * np.clip(w / 0.3, 0.4, 1.2))
    return out * np.clip(np.minimum(ph, n - 1 - ph) / 0.9, 0, 1)


def _poly_sd(P, q):
    """signed distance (negative inside) of points q (N, 2) to the closed polygon P: the distance to its outline walked in POLY_STEP steps; inside by the
    outline's crossings, each edge looked up among the points at its own height (a coat's band has thousands of edges, the atlas millions of points)."""
    from scipy.spatial import cKDTree
    P = np.asarray(P, float); A, B = P, np.roll(P, -1, 0); n = np.maximum(np.ceil(np.linalg.norm(B - A, axis=1) / POLY_STEP).astype(int), 1)
    k = np.repeat(np.arange(len(P)), n); t = (np.arange(n.sum()) - np.repeat(np.cumsum(n) - n, n)) / n[k]; d = cKDTree(A[k] + t[:, None] * (B - A)[k]).query(q, workers=-1)[0]
    o = np.argsort(q[:, 1], kind='stable'); x, y = q[o, 0], q[o, 1]; inside = np.zeros(len(q), bool)
    for a, b in zip(A, B):
        r = slice(np.searchsorted(y, min(a[1], b[1]), 'left'), np.searchsorted(y, max(a[1], b[1]), 'left'))
        if r.stop > r.start: inside[r] ^= x[r] < (b[0] - a[0]) * (y[r] - a[1]) / (b[1] - a[1]) + a[0]
    out = np.empty(len(q)); out[o] = np.where(inside, -d[o], d[o]); return out


SMALL = 0.03      # DEFAULT: ... the share of its own way round a small mark's outline is evened over; marks longer than .4 SL round keep the full reach


def _smooth_ring(P, reach=0.012, step=0.002):
    """a closed outline given by a few points, without its corners: a point's own place, evened over `reach` (SL) along the outline (the clownfish's black line at the tail's root ran in six straight pieces). A small mark is evened over less, SMALL of its own way round: evened over the same length as a broad bar a fin's narrow black tooth lost nine tenths of itself (titan triggerfish, 2 Jan)."""
    from scipy.ndimage import gaussian_filter1d
    Q = np.vstack([P, P[:1]]); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))]; u = np.linspace(0, s[-1], max(int(s[-1] / step), 8), endpoint=False)
    return np.stack([gaussian_filter1d(np.interp(u, s, Q[:, k]), min(reach, SMALL * s[-1]) / step, mode='wrap') for k in (0, 1)], -1)


# The two lobes of a tail are never one another's mirror image (27 Dec, Gary: "tails are rarely perfectly mirrored"). Ours were: an outline read off many photos is their average, and what each
# fish has of its own, this one's upper lobe longer, that one's fan hanging a little, is gone from an average. Measured on 14 living tails side on (bluestripe snapper, bluefin trevally, sergeant
# major, moon wrasse; landmarks: kit w/lobes.py): the longer lobe is longer by 4 to 9 % where no lobe is turned away from the camera, the fan leans 1 to 8 degrees off the stalk's own way and more in a
# turn, the fork's foot lies 1 to 9 degrees off the middle, and the upper lobe ends in a point where the lower one is blunt.
LOBES = dict(long=1.06, lean=-4.0, fork=-2.5, blunt=0.6)      # DEFAULT for a tail whose record says nothing (skeleton.median.caudal.lobes): the upper lobe's length over the lower one's; which way the fan leans (degrees, + up); how far off its middle the fork's foot lies (degrees, + up); how blunt the lower lobe ends (0 as traced .. 1)
LOBE_FROM = 0.1, 1.0       # DEFAULT: ... all of it comes in between these shares of a lobe's length: from past the root, so the fan still leaves the stalk along its skin, and over the whole lobe, one clean sweep (from 0.25 to 0.75 each lobe had a knee half way, the moon wrasse, 27 Dec)
LOBE_BLUNT = 0.016          # DEFAULT (SL): at 1 the lower lobe's tip is rounded over this much of its outline


def uneven(E, root, how=None):
    """a tail's outline (lower lobe to upper, SL) with two lobes that differ, as those of any one living fish do. root: where the fan starts (x, y). how: see LOBES; False: as it is."""
    from scipy.ndimage import gaussian_filter1d
    if how is False: return np.asarray(E, float).copy()
    k = dict(LOBES, **(how or {})); E = np.asarray(E, float); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(E, axis=0), axis=1))]; n = max(int(s[-1] / 0.0015), 60); q = np.linspace(0, s[-1], n); P = np.stack([np.interp(q, s, E[:, j]) for j in (0, 1)], -1)
    d = P - root; r = np.linalg.norm(d, axis=1); up = d[:, 1] > 0; low = int(np.argmax(np.where(up, 0, r)))
    if k['blunt'] > 0:      # (rounded over a part of its outline: the tip draws in a little, as a blunt one does)
        w = np.exp(-((q - q[low]) / (2.5 * LOBE_BLUNT)) ** 2)[:, None] * k['blunt']; w[[0, -1]] = 0; P = P * (1 - w) + np.stack([gaussian_filter1d(P[:, j], LOBE_BLUNT / (q[1] - q[0]), mode='nearest') for j in (0, 1)], -1) * w
    d = P - root; r = np.linalg.norm(d, axis=1); a = np.arctan2(d[:, 1], d[:, 0]); hi, lo = r[up].max(), r[~up].max(); far = np.clip((r / max(hi, lo) - LOBE_FROM[0]) / (LOBE_FROM[1] - LOBE_FROM[0]), 0, 1); far = far * far * (3 - 2 * far)
    tip = np.array([np.abs(a[int(np.argmax(np.where(up, r, 0)))]), np.abs(a[int(np.argmax(np.where(up, 0, r)))])]); u = np.clip(a / np.where(up, tip[0], tip[1]), -1, 1)
    r2 = r * (1 + (np.exp(0.5 * np.log(k['long'] * lo / hi) * u) - 1) * far); a2 = a + np.radians(k['lean'] * far + k['fork'] * far * (1 - u * u) ** 2); return root + np.stack([r2 * np.cos(a2), r2 * np.sin(a2)], -1)


def off_stalk(E, form):
    """a tail's outline leaves the stalk along the stalk's own skin and swings out to what the photo shows over TAIL_FILLET stalk half heights: the small rays in front of the first long one lie in the
    skin there, each a little longer than the last. The two outlines are two reads, and a fan traced a little wider than its stalk began at a step in the silhouette (clownfish and moon wrasse:
    "a tail plugged in", both blind judges, 25 Dec). E: the outline, lower lobe to upper (SL)."""
    E = np.asarray(E, float).copy(); c = float(form.sec(form.XEND - TAIL_TIP - TAIL_ROOT_DEPTH)[0]); up = E[:, 1] > c; t = np.clip((E[:, 0] - (form.XEND - TAIL_TIP - TAIL_ROOT_DEPTH)) / (TAIL_FILLET * form.stalk(True, form.XEND - TAIL_TIP - TAIL_ROOT_DEPTH, half=True)), 0, 1)
    on = np.where(up, form.stalk(True, E[:, 0]), form.stalk(False, E[:, 0])); w = t * t * (3 - 2 * t); near = np.zeros(len(E), bool)      # (only the outer edges, from each end in to where the outline is clear of the stalk: a fork's middle lies near it too)
    for k in (range(len(E)), range(len(E) - 1, -1, -1)):
        for i in k:
            if t[i] >= 1: break
            near[i] = True
    E[near, 1] = (on + (E[:, 1] - on) * w)[near]; return E


def _run_on(rec):
    """the coat's settled bands (prepattern outlines, coat/grow_rd.js) that the record lets run on over the fins (run_on): (polygon in SL, its colour,
    its margin's colour, the margin's width). A point's height counts in the half height of the section it stands on; past the tail's root row, in the
    stalk's own there: behind it the skin closes inside the fin. (Read off the closing sections, a clownfish's tail band was drawn a fifth as high as it is, and its rear edge ended in a W, 23 Dec.)"""
    from .record import lab_to_lin, cells_rgb
    # run_on true: over the whole fin; a number: that share of a ray up, in streaks (a sergeant major's bars run on into the foot of its back fin, whose web is dusky: painted to the edge, in the back's
    # yellow besides, it was a flag, both blind judges, 25 Dec)
    out = []
    for L in rec['paint'].get('grown') or []:
        PB = L.get('prepattern') or {}
        if not (PB.get('outlines') and L.get('run_on')) or PB.get('above'): continue
        rgb = lab_to_lin(L['lab']) if L.get('lab') else cells_rgb(L['cells']); dark = cells_rgb(L['ring_cells']) if L.get('ring_cells') else rgb
        top = lab_to_lin(L['heart']['lab']) if (L.get('heart') or {}).get('down') else rgb      # (a bar that melts from one colour into another down the flank runs on over the back fin in its upper one)
        # places: the same outlines where a reader saw them, [[x, y], ...] in SL. Over a fin they are taken as they are: told in half depths of the body, a line in the lower fin near the tail's root, where the
        # body is a sixth of its depth, jumped by a fin ray's length wherever the made body was a hair thinner than the traced one (a butterflyfish, 25 Dec)
        for o, seen in zip(PB['outlines'], PB.get('places') or [None] * len(PB['outlines'])):
            def poly(form, o=np.asarray(o, float), seen=seen):
                if seen is not None: return _smooth_ring(np.asarray(seen, float))
                x = np.clip(o[:, 0], 0.002, form.XEND - TAIL_TIP - TAIL_ROOT_DEPTH); c, a = form.sec(x)[:2]; up, lo = form.TOP(x) - c, c - form.BOT(x)
                return _smooth_ring(np.c_[o[:, 0], c + o[:, 1] * np.where(o[:, 1] >= 0, up, lo)])
            out.append((poly, np.asarray(rgb, float), np.asarray(dark, float), float(PB.get('lines_edge', 0) or 0), max(0.003, 2.5 * float(L.get('fade_SL') or 0)), 9.0 if L['run_on'] is True else float(L['run_on']), np.asarray(top, float), float(L.get('dense') or 0)))      # (dense, 0 .. 1: so much of the light its pigment stops where it lies on a fin, for a white that is no glass: a clownfish's, packed with crystals)
    return out


RUN_SOFT = 0.014  # DEFAULT (SL): over this a bar that runs on into a fin's foot melts into the fin, and as far its side goes in and out by the fine lines between the rays
OWN_OFF = 0.95    # DEFAULT: a mark with this share of its outline beside the body is the fin's own
STANDS = 0.3      # DEFAULT: a fin stands in a band of the coat when it is rooted over this share of its length along the fish


def _stands_in(roots, band):
    """does a fin stand in this band of the coat? roots: where the rays of the fin (and of the one it is joined to) leave the skin. A band runs on up the rays that are rooted in it. The last rays of a clownfish's
    back fin only lean over the white band of its stalk, and that band's dark line lay scribbled over the fin's clear rim (coat of clown38, 27 Dec)."""
    r, b = np.asarray(roots, float)[:, 0], np.asarray(band, float)[:, 0]; return bool(min(r.max(), b.max()) - max(r.min(), b.min()) > STANDS * np.ptp(b))


def _off_body(form, band):
    """is this mark the fin's own: drawn wholly beside the body, on the fin alone? Then it need not be rooted anywhere (a threadfin butterflyfish's black eye spot and rim, at the free rear corner of its back fin,
    were dropped with the bands that only lean over a fin, 27 Dec)."""
    b = np.asarray(band, float); x = np.clip(b[:, 0], 0.002, form.XEND - 0.002); off = (b[:, 0] > form.XEND) | (b[:, 1] > form.TOP(x)) | (b[:, 1] < form.BOT(x)); return bool(off.mean() > OWN_OFF)


def streaks(ph, tv, seed, fine=STREAK[0], long=STREAK[1]):
    """the fine lines that run up a living fin with its rays, -1 .. 1: every half of a ray and every fold of the thin skin holds its own amount of pigment, for a stretch. ph: place along the
    fin in rays, tv: up the ray. fine: lines from a ray to the next; long: stretches up the ray."""
    from scipy.ndimage import map_coordinates
    r = np.random.default_rng(seed); out = np.zeros(np.shape(ph)); n = int(np.max(ph)) + 2
    for f, l, a in ((fine, long, 0.6), (2.3 * fine, 1.6 * long, 0.4)):
        G = r.uniform(-1, 1, (int(n * f) + 3, int(l) + 4)); x = np.clip(np.asarray(ph) * f, 0, len(G) - 2); y = np.clip(np.asarray(tv) * l + 1 + 0.6 * np.sin(1.7 * np.floor(x)), 0, G.shape[1] - 1.01); out += a * map_coordinates(G, [x, y], order=1)
    return np.clip(1.5 * out, -1, 1)


def spiny_edge(ph, notch, onto=None):
    """the free edge over the spines, share of the spine's length (ph: place along the fin, in spines from the front): the web is made fast close under each
    spine's tip at its back and sweeps down, steep and then flat, to the front of the next one, whose point stands clear of it: a saw's edge. (Until 23 Dec
    a level cut with a peg at each spine.) onto: the web (its number) behind the last spine of a fin that runs on into a soft part: it is made fast to a ray there, not to a
    spine's point, and only hangs a little (cut like the others it left a step in front of the soft part of every such fin, 25 Dec)."""
    g = ph - np.floor(ph); web = 1 - notch * (0.1 + 0.9 * (1 - (1 - g) ** 1.8)); web = web if onto is None else np.where(np.floor(ph) == onto, 1 - notch * (0.1 * (1 - g) + 0.3 * np.sin(np.pi * g)), web); near = np.abs(ph - np.round(ph)); return np.maximum(web, np.where(near < SPINE_W, 1 - notch * 1.1 * near / SPINE_W, 0))


def build_fins(form, rec, out, tris_left=None):
    F = rec['fins']; fins = {}; TOP, BOT, sec = form.TOP, form.BOT, form.sec; PAIRED = {}; GIVE = {}

    def card(base, dirs, lens, rows, name, nrays):
        """base: (M,3) points along the fin root, dirs: (M,3) unit ray directions, lens: (M,) ray lengths."""
        Mb = len(base); vs = []; uv = []
        for r in range(rows + 1):
            t = r / rows
            for i in range(Mb):
                vs.append(base[i] + dirs[i] * lens[i] * t); uv.append((i / (Mb - 1), t))
        fs = [[r * Mb + i, r * Mb + i + 1, (r + 1) * Mb + i + 1, (r + 1) * Mb + i] for r in range(rows) for i in range(Mb - 1)]
        fins[name] = dict(V=np.array(vs), F=fs, UV=np.array(uv), rays=nrays, lens=lens, T=[t for _, t in uv])

    def edge_card(base, edge_sl, rows, name, nrays, both=False, spines=0, joined=None, first=None, last=None):
        """a traced fin: the card spans its root row and its free outline (the photo's outline from where the leading edge
        leaves the body to where the rear margin meets it), laid out by edge_grid: end rays along the outline's standing end
        stretches, the other rays ending on the margin between, straight unless they would cross (rows relaxed to the mean
        of their neighbours folded over behind a swept lobe: fault 'relaxed'). both: a tail (two outer rays)."""
        Mb = len(base); flt = F.get('fault')
        if flt == 'relaxed':
            top = resample(np.asarray(edge_sl, float), Mb); G = relaxed_grid(base, np.c_[top, np.zeros(Mb)], rows)
        else:
            G2, lam = edge_grid(base[:, :2], edge_sl, np.array(TAIL_ROWS) if both else np.linspace(0, 1, rows + 1), both, flt, spines, joined, first, last); GIVE[name] = lam
            G = np.concatenate([G2, np.zeros(G2.shape[:2] + (1,))], -1); G[0] = base
        # each point's height in the texture is its own share of its ray's length, wherever the rows fall
        rows = len(G) - 1
        cl = np.r_[np.zeros((1, Mb)), np.cumsum(np.linalg.norm(np.diff(G, axis=0), axis=-1), axis=0)]
        tv = np.where(cl[-1] > 1e-9, cl / np.maximum(cl[-1], 1e-9), np.linspace(0, 1, rows + 1)[:, None]); tv[0], tv[-1] = 0.0, 1.0
        vs = G.reshape(-1, 3); uv = [(i / (Mb - 1), float(tv[r, i])) for r in range(rows + 1) for i in range(Mb)]
        fs = [[r * Mb + i, r * Mb + i + 1, (r + 1) * Mb + i + 1, (r + 1) * Mb + i] for r in range(rows) for i in range(Mb - 1)]
        lens = np.linalg.norm(G[-1] - G[0], axis=1)
        fins[name] = dict(V=vs, F=fs, UV=np.array(uv), rays=nrays, lens=lens, T=[q for _, q in uv])

    def median(m):
        x0, x1 = m['base']; x1 = min(x1, stalk) if F.get('fault') != 'no stalk' else x1; Mb = int(np.clip(len(m['h']) + 2, 9, EDGE_RAYS if m.get('edge') else 17))
        top = m['top']; sgn = 1 if top else -1; E = None
        if m.get('edge') and F.get('fault') not in ('relaxed', 'dip'):
            # the free edge is what stands off the body. A traced outline can dip under the skin (the trace of the fin and the
            # trace of the body are two reads) or run along it to the base's end (a fin laid down, a low rear part): what
            # lies under the root row is brought up to it, and an end stretch that keeps along the skin (within
            # EDGE_FAIR_TOL of it) is root, not free edge: the root row ends where the outline leaves the skin. Left in, the
            # card crossed its own root row there (FN1: slivers on six of 28 fish)
            E = np.asarray(m['edge'], float).copy(); skin = (TOP if top else BOT)(np.clip(E[:, 0], 0, form.XEND)); d = sgn * (E[:, 1] - skin)
            E[:, 1] = skin + sgn * np.maximum(d, -ROOT_UNDER); free = np.nonzero(d > EDGE_FAIR_TOL)[0]
            if len(free) and E[min(free[-1] + 1, len(E) - 1), 0] - E[max(free[0] - 1, 0), 0] > 0.3 * (x1 - x0):
                i0, i1 = max(free[0] - 1, 0), min(free[-1] + 1, len(E) - 1)
                if i0 > 0: x0 = float(np.clip(E[i0, 0], x0, x1))
                if i1 < len(E) - 1: x1 = float(np.clip(E[i1, 0], x0, x1))
                E = E[i0:i1 + 1]
            if F.get('fault') != 'sunk': E = fringe(E, lambda x: (TOP if top else BOT)(np.clip(x, 0, form.XEND)), sgn)
        elif m.get('edge'): E = np.asarray(m['edge'], float)
        if E is not None and F.get('fault') != 'relaxed':
            cut = tuple(int(np.linalg.norm(E - q, axis=1).argmin()) for q in np.asarray(m.get('corners') or (), float).reshape(-1, 2)); E = between(E, cut, fair_edge)      # (a corner somebody read is the fin's, not the trace's)
            if F.get('fault') not in ('dip', 'raw margin'): E = margin(E, lambda x: (TOP if top else BOT)(np.clip(x, 0, form.XEND)), sgn, (x0, x1), m['rays'], m.get('spines', 0), corners=cut)
        xs = np.linspace(x0, x1, Mb); edge = TOP(xs) if top else BOT(xs)
        base = np.stack([xs, edge - sgn * ROOT_UNDER, 0 * xs], -1)       # root row sits under the skin (own root ring)
        if E is not None: edge_card(base, E, rows_of(E), m['name'], m['rays'], spines=m.get('spines', 0), joined=m.get('joined'), first=m.get('first'), last=m.get('last')); return
        hs = np.interp(np.linspace(0, 1, Mb), np.linspace(0, 1, len(m['h'])), m['h'])
        lean = np.radians(np.interp(np.linspace(0, 1, Mb), [0, 1], m['lean']))   # ray lean back from the vertical (record)
        dirs = np.stack([np.sin(lean), sgn * np.cos(lean), 0 * xs], -1)
        hs = np.maximum(hs, 0.004)
        card(base, dirs, hs + ROOT_UNDER, 5, m['name'], m['rays'])
    # every bony fish has a bare stalk between its back and belly fins and its tail: the last ray stands in front of it and sweeps back over it. A trace that follows the
    # membrane down to the tail read the stalk as base (angelfish, 23 Dec: five rays rooted in the tail, their web hanging loose behind the fish)
    stalk = min(F['caudal']['x'] - 0.012, form.XEND - TAIL_TIP - TAIL_ROOT_DEPTH) - BARE_STALK
    for m in join_median(F['median'], form):
        median(m); fins[m['name']].update(spines=m.get('spines', 0), notch=m.get('notch', 0.0), foot=m.get('foot'), runs_on=bool((m.get('joined') or {}).get('rear') or m.get('saw')), saw=bool(m.get('saw')), rays_show=float(1.0 if m.get('rays_show') is None else m['rays_show']), fold=m.get('fold') if m.get('fold') is not None else STANDS if m.get('edge') and rows_of(m['edge']) > EDGE_ROWS else 1.0)
    c = F['caudal']; Mb = EDGE_RAYS if c.get('edge') else 17; cx = c['x']
    # the root row lies inside the stalk, TAIL_ROOT_DEPTH in front of the trailing edge (the peduncle closes onto the fin's plane over
    # form.tail_run: the fin's membrane fills the corners where its outline comes in); its height is the body's own there
    xr = min(cx - 0.012, form.XEND - TAIL_TIP - TAIL_ROOT_DEPTH); cc = float(sec(xr)[0]); ch = float(sec(xr)[1])
    ty = np.linspace(-1, 1, Mb); base = np.stack([np.full(Mb, xr), cc + ty * ch * 0.92, 0 * ty], -1)
    if c.get('edge'):       # traced outline runs top to bottom; ty runs up
        E = np.asarray(c['edge'], float)[::-1].copy()
        if F.get('fault') not in ('relaxed', 'dip'):      # a tail traced forward along the stalk: what lies in front of the root row is stalk, not fin
            fr = np.nonzero(E[:, 0] > base[0, 0] + EDGE_FAIR_TOL)[0]; E = E[max(fr[0] - 1, 0):fr[-1] + 2] if len(fr) else E; E[:, 0] = np.maximum(E[:, 0], base[0, 0])
        if F.get('fault') != 'relaxed':
            E = fair_edge(E); r_ = np.linalg.norm(E - [xr, cc], axis=1); up = E[:, 1] > cc
            if F.get('fault') not in ('dip', 'raw margin') and up.any() and (~up).any(): E = margin(E, None, 1, (xr, xr), c['rays'], hold=(int(np.argmax(np.where(up, r_, 0))), int(np.argmax(np.where(~up, r_, 0)))))
            E = off_stalk(uneven(E, np.array([xr, cc]), c.get('lobes')), form)
        edge_card(base, E, EDGE_ROWS, 'caudal', c['rays'], both=True, **{a: 1 - c[b] for a, b in (('first', 'last'), ('last', 'first')) if c.get(b) is not None})
    else:
        ang = np.radians(ty * c['spread'] / 2)
        ol = np.array(c['outline']); lens = c['len'] * np.interp(ty, ol[:, 0], ol[:, 1]) + 0.012; h_ = dict(LOBES, **(c.get('lobes') or {})) if c.get('lobes') is not False else dict(long=1.0, lean=0.0, fork=0.0)      # (no traced edge: its rays differ as `uneven` has it)
        ang = ang + np.radians(h_['lean'] + h_['fork'] * (1 - ty * ty) ** 2); lens = lens * np.exp(0.5 * np.log(h_['long']) * ty)
        dirs = np.stack([np.cos(ang), np.sin(ang), 0 * ty], -1); card(base, dirs, lens, 6, 'caudal', c['rays'])
    for name in ('pectoral', 'pelvic'):
        if name not in F: continue          # fins the record does not have are not made
        f = F[name]
        if f.get('edge') and f.get('base_line'):
            for sg in (1, -1):
                info = {}; V = paired_sheet(form, f, sg, f.get('fault'), info); flat = info.pop('flat').reshape(-1, 2)
                PAIRED[name] = dict(info, out_record=f['out'], fan_record=f['fan'], fan_traced=round(fan_angle(f['edge'], f['base_line']), 1))
                nr, Mb = V.shape[:2]; t = pair_rows(f.get('base_w', PAIR_BASE), PAIR_FAN_ROWS if Mb == 2 * int(f['rays']) - 1 else None); uv = [(i / (Mb - 1), float(t[r])) for r in range(nr) for i in range(Mb)]
                fs = [[r * Mb + i, r * Mb + i + 1, (r + 1) * Mb + i + 1, (r + 1) * Mb + i] for r in range(nr - 1) for i in range(Mb - 1)]
                fins[f'{name}_{"L" if sg > 0 else "R"}'] = dict(flat=flat, V=V.reshape(-1, 3), F=fs, UV=np.array(uv), rays=f['rays'], lens=np.linalg.norm(V[-1] - V[0], axis=1), T=[q for _, q in uv])
                if Mb == 2 * int(f['rays']) - 1: fins[f'{name}_{"L" if sg > 0 else "R"}'].update(tubes=PAIR_TUBES, fan=True, fan_grid=dict(cols=Mb, rows=nr, rays=int(f['rays'])))   # a ray fan (fan_grid)
            continue
        for sg in (1, -1):
            Mb = 9; tt = np.linspace(0, 1, Mb)
            prof = np.interp(tt, np.array(f['prof'])[:, 0], np.array(f['prof'])[:, 1])
            out_ = np.radians(f['out']); a = np.radians(np.interp(tt, [0, 1], f['sweep']))
            if name == 'pectoral':
                ys = f['y'] + f['span'][0] + (f['span'][1] - f['span'][0]) * tt
                zz = np.array([float(form.loft_point(np.array(f['x']), np.array(form.theta_of(f['x'], y, sg)))[2]) for y in ys])
                base = np.stack([np.full(Mb, f['x']) - 0.003 * (tt - 0.5), ys, zz - sg * 0.004], -1)
                dirs = np.stack([np.cos(a) * np.cos(out_), np.sin(a), sg * np.sin(out_) * np.ones(Mb)], -1)
            else:
                yb = max(float(BOT(f['x'])) + 0.006, f['y'])
                base = np.stack([np.full(Mb, f['x']) + 0.02 * (tt - 0.5), np.full(Mb, yb), np.full(Mb, sg * 0.006) + sg * 0.008 * tt], -1)
                dirs = np.stack([np.cos(a) * np.cos(out_), -np.sin(a) * np.cos(out_) - 0.2, sg * np.sin(out_) * np.ones(Mb)], -1)
            dirs = dirs / np.linalg.norm(dirs, axis=1, keepdims=True)
            card(base, dirs, f['len'] * prof, 4, f'{name}_{"L" if sg > 0 else "R"}', f['rays'])
    # a paired fin's faces turn away from the body: both twins were built with one face list, and the mirror (z -> -z) flips
    # a winding, so one fin of each pair faced into the body (trevally r15 from below: one pelvic ray-lit, its twin a pale flat
    # blade). Each sheet's faces are wound so its mean normal points to its own side
    for nm, fd in fins.items():
        if not (nm.endswith('_L') or nm.endswith('_R')): continue
        V_ = np.asarray(fd['V'], float); s_ = 1.0 if nm.endswith('_L') else -1.0
        n_ = sum(np.cross(V_[q[1]] - V_[q[0]], V_[q[2]] - V_[q[0]]) for q in fd['F'])
        if n_[2] * s_ < 0: fd['F'] = [q[::-1] for q in fd['F']]
    # rays as geometry, at the atlas's ray columns, inside what LOD0's budget leaves (tris_left: after the body and eyes)
    card_tris = sum(2 * len(fd['F']) for fd in fins.values())
    RAYFIT.clear(); RAYFIT.update(fit_rays(fins, None if tris_left is None else max(tris_left - card_tris - RAY_SLACK, 0)))
    # fin atlas: one rectangle per fin, shared between left/right paired fins
    keys = ['caudal'] + [m['name'] for m in F['median']] + [n for n in ('pectoral', 'pelvic') if n in F]
    RECTS = {}
    for i, k in enumerate(keys):                             # simple shelf grid, 3 columns
        cu, rv = i % 3, i // 3; nrows = (len(keys) + 2) // 3
        RECTS[k] = (0.02 + cu / 3, 0.02 + rv / nrows, (cu + 1) / 3 - 0.02, (rv + 1) / nrows - 0.02)
    ROOTS = {k.rstrip('0123456789'): np.vstack([np.asarray(fd['V'], float)[np.asarray(fd['UV'], float)[:, 1] < 1e-6][:, :2] for n, fd in fins.items() if n.rstrip('0123456789') == k.rstrip('0123456789')]) for k in fins}      # (where a fin and the one it is joined to leave the skin; read here: below, each fin's UV turns into its place in the atlas)
    FIN_STATS = {}
    FR = ATLAS; fb = np.zeros((FR, FR, 4)); fn = np.zeros((FR, FR, 3)); fn[..., 2] = 1; shade_ = np.stack([np.zeros((FR, FR)), np.ones((FR, FR)), np.zeros((FR, FR))], -1); run_ = np.zeros((FR, FR))
    LK = rec.get('_look'); LF = LK['fin'] if LK else None      # AO_STYLE candidate fin recipe (ao_style.py); None = today's fins
    yy, xx = np.mgrid[0:FR, 0:FR] + 0.5; U, Vv = xx / FR, yy / FR
    for key, (u0, v0, u1, v1) in RECTS.items():
        fname = key if key in fins else key + '_L'; nr = fins[fname]['rays']
        m = (U >= u0) & (U < u1) & (Vv >= v0) & (Vv < v1)
        su = (U - u0) / (u1 - u0); tv = (Vv - v0) / (v1 - v0)
        ph = su * (nr - 1); fr = ph - np.round(ph); d = np.abs(fr) * 2                 # d: 0 on a ray, 1 midway between rays
        ray = np.exp(-(fr / (0.12 - 0.045 * np.clip(tv, 0, 1))) ** 2)                              # rays on the columns k / (nr - 1), where ray_mesh puts them
        fan_ = bool(fins[fname].get('fan'))
        if True:
            # rays are drawn as they are built (critic loop round 5): each soft ray but the outer two forks from RAY_BRANCH of
            # its length, its branches parting to RAY_FORK of the spacing at the margin (the tubes' rule, now in the mip-mapped atlas),
            # and the first ray is stout (FIRST_RAY_W x a ray's width, unbranched)
            kk = np.round(ph); sfk = parting(tv, RAY_BRANCH); inner = (kk > 0) & (kk < nr - 1) & (kk >= fins[fname].get('spines', 0)); f2 = 0.5 * RAY_FORK * parting(tv, RAY_BRANCH2)
            third = (u1 - u0) * FR / (nr - 1) / 8 >= BRANCH_PX; f3 = 0.25 * RAY_FORK * parting(tv, RAY_BRANCH3) * third
            wd = 0.075 - 0.03 * (f2 > 0) * np.clip((tv - RAY_BRANCH2) / 0.05, 0, 1) - 0.017 * (f3 > 0) * np.clip((tv - RAY_BRANCH3) / 0.05, 0, 1)
            br = np.max([np.exp(-((fr - a_ * RAY_FORK * sfk - b_ * f2 - c_ * f3) / wd) ** 2) for a_ in (-1, 1) for b_ in (-1, 1) for c_ in ((-1, 1) if third else (0,))], axis=0)
            ray = np.where(inner & (tv > RAY_BRANCH), np.maximum(br, ray * (1 - sfk)), ray)
            ray = np.where((kk == 0) & fan_, np.exp(-(fr / (0.13 * FIRST_RAY_W)) ** 2), ray)
        if LF and not LF['rays']: ray = np.zeros_like(ray)           # abzu: a flat fin, no rays in colour, alpha or normal
        seg = 0.5 + 0.5 * np.cos(2 * np.pi * tv * 9)                  # ray segments
        # free edge (F1, ceiling study 28 Nov): a soft-ray membrane runs whole to the ray tips; over the spines it dips between
        # tips by the record notch, rising to each spine, whose own tip stands a little clear of the membrane
        sp, notch = fins[fname].get('spines', 0), fins[fname].get('notch', 0.0)
        if LF and LF['notch'] is not None: notch = LF['notch']        # abzu: no spine notches (a soft solid shape)
        # the dip runs between two spine tips: a fin with one spine (a soft dorsal's or anal's lead spine) has none. Taken as
        # 'under every spine' it cut the record notch (22 % of the ray) into the first ray, which on a falcate soft fin is
        # the lobe's leading edge up to its tip: two prongs at the trevally's dorsal tip (export r7 fins, independent read)
        spine = (np.floor(ph) < sp - 1) & (notch > 0) & spiny(sp, nr, fins[fname].get('saw', False))
        edge = np.where(spine, spiny_edge(ph, notch, sp - 2 if fins[fname].get('runs_on') else None), 1 - fray_depth(fins[fname], nr, su) * d ** 2)
        fan = None; tail_ = key == 'caudal'
        if LF and LF['rays'] and key not in ('pectoral', 'pelvic') and nr - sp >= 5:      # (a tail, and the soft part of a back or belly fin: how open the fan is here, soft: behind its last spine)
            hem_ = 0.0; fs_ = np.clip((ph - max(sp - 1, 0)) / max(nr - 1 - max(sp - 1, 0), 1), 0, 1); soft__ = np.clip(ph - (sp - 1) - 0.25, 0, 1) if sp else 1.0; fan = tail_open(fs_, tv, tail_) * soft__
            wedge_ = (rec['paint'].get('fins_wedge') or {}).get(key)
            if wedge_ is not None: fan = np.maximum(fan, (1 - wedge_) * tail_open(0 * fs_ + 0.5, tv) * soft__)      # (record: this fin has no dense front edge, or less of one)
            short, split, folds_ = np.zeros_like(tv), np.zeros_like(tv), np.zeros_like(tv); short[m], split[m], folds_[m] = tail_strands(ph[m], tv[m], 5 + nr); edge = edge - tail_open(fs_, 0 * tv + 0.98, tail_) * (1 - TAIL_FIRM * (2 * fs_ - 1) ** 2 if tail_ else 1) * soft__ * (wears(fins[fname]) if tail_ else 1) * (TAIL_FRAY[0] * short + TAIL_FRAY[1] * split)
            hem_at = float((rec['paint'].get('fins_hem') or {}).get(key, 0.0 if (rec['paint'].get('fins_rims') or {}).get(key) else 1.0))      # (a tail with a drawn border has that instead; record paint.fins.<fin>.hem says otherwise)
            if tail_ and hem_at: q_ = np.clip((tv / np.maximum(edge, 1e-6) - 1 + TAIL_HEM[0][0] * (0.75 + 0.6 * short)) / TAIL_HEM[0][1], 0, 1); hem_ = hem_at * q_ * q_ * (3 - 2 * q_) * (0.25 + 0.75 * fan)      # (the lobes' own ends stay solid)
        fringe_ = float((rec['paint'].get('fins_fringe') or {}).get(key, 0.0)) if fan is not None and tail_ else 0.0
        if fringe_: cut_ = np.zeros_like(tv); cut_[m] = tail_fringe(ph[m], tv[m], nr, 5 + nr + int((rec['paint'].get('fins_worn') or {}).get(key, 0))); edge = edge - fringe_ * cut_
        alpha = (tv < edge).astype(float)
        if key in ('pectoral', 'pelvic') and F[key].get('edge') is not None:
            # the fleshy base is round: over PAIR_ROOT_DEPTH of the rays the two root corners are cut on a quarter ellipse PAIR_ROOT_ROUND of the
            # columns wide, so the fin rises out of a rounded base and not off a square-cut strap (Fable critique 4 Dec)
            bw_ = PAIR_ROOT_DEPTH; yq = np.clip((bw_ - tv) / bw_, 0, None)
            xq = np.clip(np.maximum(PAIR_ROOT_ROUND - su, su - (1 - PAIR_ROOT_ROUND)) / PAIR_ROOT_ROUND, 0, None)
            alpha = alpha * ((xq ** 2 + yq ** 2 <= 1) | (tv >= bw_))
            # and it comes out of the skin, not off a cut: over PAIR_ROOT_FADE of the rays the base fades in from the skin under it
            # (laid on the flank, the root row's straight line read as a square cut: rescore 4 Dec)
            q_ = np.clip(tv / PAIR_ROOT_FADE, 0, 1); alpha = alpha * q_ * q_ * (3 - 2 * q_)
        hgt = ray * (1 - 0.25 * seg * tv); soft_ = np.clip((ph - (sp - 1)) / 1.5, 0, 1) if sp else np.ones_like(tv); line_ = np.zeros_like(tv); line_[m] = streaks(ph[m], tv[m], 1 + sum(map(ord, key))) * (0.35 + 0.65 * soft_[m]) * np.clip(tv[m] / 0.25, 0, 1)      # (a spiny fin's web is a plain skin)
        # flat rays (style fin.band): where a fin is pigment through and through its soft rays are broad and bright and the skin between them a dark hairline (hairlines); a fin as clear as glass and a
        # spiny one keep their rays as lines on a plain web
        film_ = (rec['paint'].get('fins_film') or {}).get(key); BAND = (LF or {}).get('band') if (film_ >= 0.6 if film_ is not None else not (rec['paint'].get('fins_see') or {}).get(key, True)) else None      # (how much of it is pigment decides, not that light comes through it too: a snapper's fins, 0.8 filled and translucent, stood as dark wires forking over a pale web, a row of Vs: blind judge, 27 Dec)
        flat = np.clip(ph - (sp - 1) - 0.25, 0, 1) if sp else np.ones_like(tv); hair_l = hairlines(ph, tv, (u1 - u0) * FR / (nr - 1)) if BAND else np.zeros_like(tv);
        split_ = float((rec['paint'].get('fins_split') or {}).get(key, 1.0)) if fan is not None and BAND else 1.0
        if fan is not None and BAND: open_l = np.zeros_like(tv); open_l[m] = tail_lines(ph[m], tv[m], (u1 - u0) * FR / (nr - 1), 5 + nr, split_); hair_l = hair_l * (1 - fan) + open_l * fan
        if tail_ and fan is not None and BAND: q_ = np.clip((tv - TAIL_CALM[0][0]) / (TAIL_CALM[0][1] - TAIL_CALM[0][0]), 0, 1); hair_l = hair_l * (TAIL_CALM[1] + (1 - TAIL_CALM[1]) * q_ * q_ * (3 - 2 * q_)) * (1 - TAIL_CLOSE * (0.5 - 0.5 * folds_)) * (1 - 0.85 * hem_)      # (and where a fold stands toward the eye its strands lie closer)
        flat = flat * bool(BAND) * np.clip((tv - 0.1) / 0.2, 0, 1); wire = ray; hgt = hgt * (1 - flat) + 0.35 * (1 - hair_l) * flat
        fin_c = np.array((rec['paint'].get('fins') or {}).get(key, rec['paint']['fin'])); body_c = np.array(rec['paint'].get('flank', rec['paint']['fin']))
        solid_ = ((rec['paint'].get('fins_film') or {}).get(key) or 0) >= ao_style.SOLID
        own_h = key in (rec['paint'].get('fins_own_hue') or ())
        if LF: fin_c = ao_style.fin_colour(fin_c, LK, solid_, own_h); body_c = fin_c if not LF['sheath'] else body_c
        tip_c = (rec['paint'].get('fins_tip') or {}).get(key); e_ = np.clip((tv - 0.15) / 0.85, 0, 1)[..., None]; e_ = e_ * e_ * (3 - 2 * e_)
        if tip_c is not None: fin_c = fin_c * (1 - e_) + (ao_style.fin_colour(np.array(tip_c), LK, solid_, own_h) if LF else np.array(tip_c)) * e_
        rd_, gd_ = (LF['ray_dark'], LF['grad']) if LF else (RAY_DARK, 0.2); show_ = fins[fname].get('rays_show', 1.0); rd_ = rd_ * show_      # (record skeleton.median.<fin>.rays_show: how much of its rays a fin with a thick plain skin shows, 1 all .. 0 none; a moorish idol's sail reads as one sheet)
        # a fin that is pigment through and through (its measured colour is the colour seen, record.py fins_see) is still a thin skin between rays: the web holds less of the
        # pigment (record paint.fins.<fin>.web), so it is paler, and it lets light through (see_dense), both more toward the free edge. Painted as deep as its rays and 91 % solid,
        # it was a card (garden judges, 23 Dec). A fin the record calls see-through was measured as the film it is
        see_ = (rec['paint'].get('fins_see') or {}).get(key, True); dense = bool(LF) and 'see_dense' in LF and not see_
        thin = (1 - ray) * web_thins(tv) if dense else np.zeros_like(tv); web_ = (rec['paint'].get('fins_web') or {}).get(key, LF['web']) if dense else 1.0
        if LF:      # half of a ray's darkness is more of the fin's own pigment (light crosses more of it: a gold goes orange, a blue deep), half is shade
            by_ = 1 - flat + flat * (BAND['through'] + (1 - BAND['through']) * hair_l) if BAND else np.ones_like(tv)      # (how much of the web's light comes through here: flat rays let some by as well)
            if BAND: ray = ray * (1 - flat) + (1 - hair_l) * flat; thin = thin * (1 - flat) + by_ * flat * web_thins(tv)
            lit = (1 - 0.5 * rd_ * ray) * (1 - flat) + (1 + (BAND['lift'] * (1 - hair_l) - BAND['line'] * hair_l) * show_) * flat if BAND else 1 - 0.5 * rd_ * ray
            thick = rd_ * ray * (1 - flat) + gd_ * tv + LF.get('streak', 0.0) * show_ * line_ * (1 - 0.5 * flat) + ((BAND['deep'] * hair_l - BAND['pale'] * (1 - hair_l)) * show_ * flat if BAND else 0.0); shade_[m] = np.stack([0.6 * thick, lit * (1 - 0.5 * gd_ * tv), np.exp(-((np.abs(fr) - 0.2 - 0.03 * np.sin(tv * 9 + kk * 2.1)) / 0.035) ** 2) * np.clip(1.1 - tv, 0, 1) * np.where(fr * np.where(kk % 2 > 0, 1, -1) > 0, 1.0, 0.45)], -1)[m]      # (the marks painted over the fin later take it too: maps.py)
            thin = np.clip(thin * (1 - 0.35 * line_), 0, 1); col = np.maximum(fin_c, 1e-4) ** (1 + 0.6 * thick - (1 - web_) * thin * (1 - flat))[..., None] * (lit * (1 - 0.5 * gd_ * tv))[..., None]
        else: col = fin_c * (1 - rd_ * ray[..., None]) * (1 - gd_ * tv[..., None])
        rims = (rec['paint'].get('fins_rims') or {}).get(key) or []; bands = _run_on(rec) if key not in ('pectoral', 'pelvic') else []
        if rims or bands:
            UV_, PV_ = np.asarray(fins[fname]['UV'], float), np.asarray(fins[fname]['V'], float); at = LinearNDInterpolator(UV_, PV_[:, :2]); at_ = NearestNDInterpolator(UV_, PV_[:, :2]); q = np.zeros(tv.shape + (2,))
            q[m] = at(su[m], tv[m]); bad = m & ~np.isfinite(q[..., 0]); q[bad] = at_(su[bad], tv[bad])
        shut = 0.0; held = np.zeros_like(tv)      # (held: pigment that closes the web, a soft leading band's, a fleshy pad's)
        ray_c = (rec['paint'].get('fins_ray') or {}).get(key); root_ = (rec['paint'].get('fins_root') or {}).get(key)
        if ray_c is not None:      # (a colour deeper than the fin's own is that of its fine lines: on flat rays they are the skin between them. Laid on the rays it left a yellow fin olive with bright scratches, the living one inside out)
            soft = np.clip(ph - (sp - 1) - 0.25, 0, 1) if sp else np.ones_like(tv); on_ = wire * (1 - soft) + hair_l * soft if BAND and np.mean(ray_c) < np.mean(np.asarray(fin_c).reshape(-1, 3)) else ray
            if split_ < 1: broad = np.zeros_like(tv); broad[m] = ray_wedges(ph[m], tv[m], 5 + nr); on_ = on_ * split_ + broad * (1 - split_)
            col = col * (1 - on_[..., None]) + np.array(ray_c) * (1 - 0.5 * rd_ * on_[..., None]) * on_[..., None]
        lead = (rec['paint'].get('fins_lead') or {}).get(key) or []
        if lead:                                    # bands along the outermost ray (the tail has two: each lobe's own), side by side from the fin's front edge inward, as wide at its tip as at its root, or narrowing until it has run out at `to` of the ray (a trevally's silver)
            UV3, V3 = np.asarray(fins[fname]['UV'], float), np.asarray(fins[fname]['V'], float); at3 = NearestNDInterpolator(UV3, V3[:, :3]); lin3 = LinearNDInterpolator(UV3, V3[:, :3])
            w3 = lin3(su[m], tv[m]); bad = ~np.isfinite(w3[:, 0]); w3[bad] = at3(su[m][bad], tv[m][bad]); col_n = np.unique(np.round(UV3[:, 0], 6)); dl = np.full(len(w3), 9.0)
            for u_ in ((col_n[0], col_n[-1]) if key == 'caudal' else (col_n[0],)):
                ray_ = V3[np.abs(UV3[:, 0] - u_) < 1e-5][:, :3]; ray_ = ray_[np.argsort(UV3[np.abs(UV3[:, 0] - u_) < 1e-5][:, 1])]
                for a__, b__ in zip(ray_[:-1], ray_[1:]):
                    e__ = b__ - a__; k__ = np.clip((w3 - a__) @ e__ / max(float(e__ @ e__), 1e-12), 0, 1); dl = np.minimum(dl, np.linalg.norm(w3 - a__ - k__[:, None] * e__, axis=1))
            # (each band sways by its own width, not by all that lies outside it: a hairline inside two broad bands went in waves down the moon wrasse's tail; what lies inside a band that ends in tongues begins
            # where those end; and they are laid from the innermost out, each right up to the edge: side by side the ground showed between two of them as a pale thread. 27 Dec)
            way_ = np.sin(tv[m] * 11 + 1) * np.sin(tv[m] * 4.3); a_ = np.zeros(len(w3)); bands_ = []
            for r_ in lead:
                b_ = a_ + r_['w'] * (1 + RIM_SWAY * way_) * (1 - np.clip(tv[m] / r_['to'], 0, 1) ** 1.5 if r_.get('to') else 1.0); e_ = b_ * (1 + 0.3 * line_[m] * (r_['soft'] > 0.004)); bands_.append((a_, e_, r_)); a_ = e_
            dark_ = LEAD_LINES * np.clip(hair_l[m], 0, 1) * np.clip(tv[m] / 0.35, 0, 1) * (fan is not None); deep_ = (rec['paint'].get('fins_ray') or {}).get(key)      # (the dark lines between the strands run on through a soft band, in the rays' own colour or a deeper shade of the band's: laid flat over them a trevally's silver was sprayed on, blind judge, 27 Dec)
            for a_, e_, r_ in bands_[::-1]:
                k_ = np.clip((e_ - dl) / r_['soft'] + 0.5, 0, 1); s_ = (dark_ * (r_['soft'] > 0.004))[:, None]; rgb_ = np.array(r_['rgb']) * (1 - s_) + (np.array(deep_) if deep_ is not None else 0.45 * np.array(r_['rgb'])) * s_; held[m] = np.maximum(held[m], k_ * (np.clip((dl - a_) / 0.002 + 0.5, 0, 1) if r_ is not lead[0] else 1.0) * (r_['soft'] > 0.004)); col[m] = col[m] * (1 - k_[:, None]) + rgb_ * k_[:, None]
        heart = (rec['paint'].get('fins_heart') or {}).get(key)
        if heart:      # a tongue of another pigment along the rays: it grows in ray by ray, is broadest past its middle, and closes in a round end before `over`'s second number (past 1 it runs out over the fin's edge)
            (r0_, r1_), (o0, o1) = heart['rays'], heart['over']; x_ = np.clip((tv - o0) / (o1 - o0), 0, 1); wide = np.sqrt(np.clip(1 - ((x_ - HEART_WIDE) / (1 - HEART_WIDE)) ** 2, 0, 1)) * (x_ > HEART_WIDE) + (1 - (1 - HEART_ROOT) * (1 - x_ / HEART_WIDE) ** 2) * (x_ <= HEART_WIDE)
            k_ = np.clip((0.5 * (r1_ - r0_) * wide * (1 + 0.25 * (line_ - 0.5)) - np.abs(su - 0.5 * (r0_ + r1_))) / heart['soft'] + 0.5, 0, 1) * np.clip((tv - o0 - HEART_RAGGED * (0.5 - 0.5 * line_ - 0.3 * ray)) / (0.5 * HEART_RAGGED) + 0.5, 0, 1); k_ = k_ * k_ * (3 - 2 * k_); held = np.maximum(held, k_)
            own_ = np.maximum(np.array(heart['rgb']), 1e-4) ** (1 + 0.9 * np.maximum(thick - gd_ * tv, 0))[..., None] * (lit ** 1.5)[..., None] if LF else np.array(heart['rgb']) * (1 - rd_ * ray)[..., None]      # (its rays and strands as the fin round it has them, without the fin's deeper tip: a yellow went olive there)
            col = col * (1 - k_[..., None]) + own_ * k_[..., None]
        if rims:                                    # rims along the free edge, measured along the rays, a little further in at some rays than at others
            e_ = q.copy(); tip_ = np.minimum(edge, 0.999); e_[m] = at_(su[m], tip_[m]); far = at(su[m], tip_[m]); ok = np.isfinite(far[:, 0]); e_[np.flatnonzero(m.ravel())[ok] // FR, np.flatnonzero(m.ravel())[ok] % FR] = far[ok]
            de = np.linalg.norm(q - e_, axis=-1); u_ = ph / max(nr - 1, 1); ends = RIM_ENDS + (1 - RIM_ENDS) * np.clip(np.minimum(u_, 1 - u_) / 0.14, 0, 1) ** 0.7; sway = ends * (1 + RIM_SWAY * np.sin(ph * 1.1 + 0.6) * np.sin(ph * 0.37 + 1))
            hair = np.zeros_like(tv); hair[m] = np.clip(streaks(ph[m], 0 * tv[m], 7 + sum(map(ord, key)), 1.6 * STREAK[0]), 0, 1); a_ = np.zeros_like(tv); see_rim = np.ones_like(tv); shut = np.zeros_like(tv)
            for i_, r_ in enumerate(rims):
                a0, a_ = a_, a_ + r_['w'] * sway; clear = r_['alpha'] < 0.6; a0 = a0 + (-RIM_BITE * rims[i_ - 1]['w'] * hair if i_ and not clear else 0.0); in_ = a_ + (0 if clear else RIM_FEATHER * r_['w'] * hair); s_ = 0.0015 if clear else 0.0015 + 0.12 * r_['w']      # (the black starts at one line and ends in hairs)
                k_ = (np.clip((de - a0) / 0.0015 + 0.5, 0, 1) if i_ else 1.0) * np.clip((in_ - de) / s_ + 0.5, 0, 1); k_ = k_ * k_ * (3 - 2 * k_)
                tips = np.maximum(wire, np.exp(-((4 * ph - np.round(4 * ph)) / 0.16) ** 2) * soft_) * (0.15 + 0.85 * hair ** 1.5) if clear else 1.0; out_ = de / (r_['w'] * sway) if clear else 1.0; through = max(r_['alpha'] / 0.35 * COMB[0], RIM_FILM) * np.clip((out_ - RIM_WORN * (1 - hair)) / RIM_FRAY[0], 0, 1) + (COMB[1] - COMB[0]) * tips * np.clip((out_ - RIM_FRAY[1] * (hair - 0.3)) / RIM_FRAY[1], 0, 1) if clear else r_['alpha']
                col = col * (1 - k_[..., None]) + np.array(r_['rgb']) * k_[..., None]; see_rim = see_rim * (1 - k_) + through * k_; shut = shut * (1 - k_) + k_
            alpha = alpha * see_rim
        if root_:      # the pad runs out along the rays in tongues, further on some than on others
            k_ = np.clip((root_['reach'] * (1 + 0.2 * line_ + 0.4 * ray) - tv) / root_['soft'] + 0.5, 0, 1); k_ = k_ * k_ * (3 - 2 * k_) * (np.clip((root_['rays'] - su) / 0.12 + 0.5, 0, 1) if root_.get('rays', 1.0) < 1 else 1.0); held = np.maximum(held, k_); fins[fname]['root'] = True      # (rays: the share of them it covers, from the foremost)
            col = col * (1 - k_[..., None]) + np.array(root_['rgb']) * (1 + 0.12 * line_[..., None]) * k_[..., None]
        # soft rays are segmented: a dark joint across the ray every 1/9 of its length past its base (the tubes carry the same
        # columns, so the joints ring the ray geometry); spines are whole bone
        jph = tv * RAY_JOINTS + ((np.round(ph) * 0.618) % 1.0)   # a fan's joints stagger ray to ray (no rings across the fin)
        jt = np.exp(-((jph - np.floor(jph) - 0.5) / 0.14) ** 2) * (tv > 0.2) * ~((np.round(ph) < sp) & (sp > 0))
        col = col * (1 - (LF['joint'] if LF else RAY_JOINT) * (ray * jt * (1 - 0.7 * flat) * (split_ if split_ < 1 else 1))[..., None])      # (joints ring a bundle of fine strands; across a broad flat ray they were a weave, as on cloth)
        # F3: scaled skin sheath over the base of median fins and caudal; a paired fin's fleshy base carries the body's skin too
        sheath = F[key].get('base_w', PAIR_BASE) if key in ('pectoral', 'pelvic') else SHEATH
        sh = np.clip(1 - tv / sheath, 0, 1)[..., None] ** 1.5; col = col * (1 - sh) + body_c * sh
        ink_ = np.zeros_like(tv)      # (how much of the light a band's own pigment stops: black all of it, white and yellow none)
        for poly, rgb, rgb_edge, w_, soft_, up_, top_, dense_ in bands:       # a band of the body's coat runs on over the fin that stands in it (a clownfish's white bands)
            soft_ = soft_ if up_ > 1 else max(soft_, RUN_SOFT); d_ = np.full(tv.shape, 1.0); O_ = np.asarray(poly(form), float); g_ = m & (q > O_.min(0) - w_ - 2 * soft_).all(-1) & (q < O_.max(0) + w_ + 2 * soft_).all(-1)
            if not g_.any() or not (key == 'caudal' or _off_body(form, O_) or _stands_in(ROOTS[key.rstrip('0123456789')], O_)): continue
            if up_ <= 1:      # (a bar that runs on into a fin's foot only lies between its rays: it goes by their lines, keeps their light and dark and melts into the fin. Laid flat with an edge it was a blue disc on a sergeant major's back fin, 27 Dec)
                rgb = top_ if key.startswith('dorsal') else rgb; lit_ = col.sum(-1); near_ = m & (tv < up_ + 0.2); rgb = rgb * np.clip(lit_ / max(float(np.median(lit_[near_])) if near_.any() else 1.0, 1e-4), 0.6, 1.6)[..., None]; rgb_edge = rgb
            d_[g_] = _poly_sd(O_, q[g_]) + (RUN_SOFT * (line_[g_] - 0.5) if up_ <= 1 else 0.0); ends = 1.0 if up_ > 1 else np.clip((up_ + 0.12 * line_ + 0.1 * ray - tv) / 0.22 + 0.5, 0, 1); k_ = (np.clip(0.5 - (d_ - w_) / soft_, 0, 1) * ends)[..., None]; col = col * (1 - k_) + rgb_edge * k_; stops = lambda c: np.clip(1.25 - (c @ np.array([0.2126, 0.7152, 0.0722])) / INK_LETS, 0, 1); ink_ = ink_ * (1 - k_[..., 0]) + k_[..., 0] * stops(rgb_edge)      # (its dark margin stops the light as well: round a clownfish's white band it was blue glass)
            k_ = (np.clip(0.5 - d_ / soft_, 0, 1) * ends)[..., None]; col = col * (1 - k_) + rgb * k_
            run_[m] = np.maximum(run_[m], k_[m][:, 0])
            ink_ = ink_ * (1 - k_[..., 0]) + k_[..., 0] * np.maximum(stops(rgb), dense_)
            if key == 'caudal' and np.mean(k_[m & (tv < 0.12)]) > 0.5: fins[fname]['banded'] = True
        # the membrane between the rays is thin: it lets FIN_SEE of the light through, more toward the margin; rays and the scaled
        # sheath over the base are opaque
        # (round 6) only where the record says the fin is see-through, or where its colour was never measured: a measured colour is
        # the colour seen (record.py fins_see)
        film = 1 - (LF['see_dense'] * thin if dense else (LF['see'] if LF else FIN_SEE * see_) * (0.75 + 0.25 * tv)) * (1 - shut)   # nemo: every membrane a thin film. A rim's own alpha is all of it: black lets nothing through; a clear one thinned by the film a second time fell under the game's cut (0.25): holes between its rays
        own_ = (rec['paint'].get('fins_film') or {}).get(key)
        held = np.maximum(held, ink_)
        if own_ is not None and LF: even_ = 1 - GLASS_EVEN * float(np.clip((TAIL_LEAST - own_) / GLASS_FROM, 0, 1)) if fan is None else 1.0; film = np.maximum(1 - (1 - own_) * by_ * web_thins(tv) * (1 - 0.25 * line_ * even_) * (1 - shut), held); film = np.maximum(film, min(own_, GLASS_LEAST)) if even_ < 1 else film; thru_ = (rec['paint'].get('fins_ray_film') or {}).get(key, CLEAR_RAY); ray = ray * (thru_ + (1 - thru_) * held) if own_ < 0.6 else ray      # (measured clear: its fine rays let some light by too)
        if fan is not None: glass = float(np.clip((TAIL_LEAST - own_) / GLASS_FROM, 0, 1)) if own_ is not None else 0.0; shut_ = TAIL_SEE[0] + (GLASS_SHUT - TAIL_SEE[0]) * glass; see = (1 - film) * (shut_ + (TAIL_SEE[1] - shut_) * fan) * np.where(shut < 1, 1, 0) * (1 - fan * TAIL_STRAND * (1 - hair_l) * flat); q_ = hem_ * np.where(shut < 1, 1, 0) * (film < 1); see = see + np.maximum(TAIL_HEM[2] - see, 0) * q_; film = np.maximum(1 - see, min(TAIL_LEAST, max(own_, GLASS_LEAST)) if glass else TAIL_LEAST); col = col * (1 - (1 - TAIL_HEM[1]) * hem_)[..., None] if np.any(hem_) else col; col = col * (1 + TAIL_FOLDS * folds_ * np.clip(tv / 0.3, 0, 1) * (1 if tail_ else soft__))[..., None]
        if fringe_:      # (never thinner than TAIL_LEAST: under it the game draws clear glass, a cyan line round the fin)
            q_ = np.clip((tv / np.maximum(edge, 1e-6) - 1) / TAIL_THIN[0] + 1, 0, 1); q_ = fringe_ * q_ * q_ * (3 - 2 * q_); film = np.minimum(film, 1 - (1 - TAIL_THIN[1]) * q_ * (1 - 0.5 * hair_l)); col = col + ((col * 1.35 + 0.06) - col) * (TAIL_THIN[2] / 0.35 * q_)[..., None]
        alpha = alpha * np.maximum(np.maximum(film, ray * (1 - flat)), sh[..., 0])
        fb[m, :3] = col[m]; fb[m, 3] = alpha[m]
        mem_ = m & np.where(flat > 0.5, ray > 0.7, ray < 0.3) & (sh[..., 0] < 0.05) & (alpha > 0.02) & (tv > 0.3) & (tv < 0.9)    # the membrane between rays (CC1)
        if mem_.sum() > 20: FIN_STATS[key] = dict(rgb=np.median(col[mem_], 0).round(5).tolist(), alpha=round(float(np.median(alpha[mem_])), 3), see=bool(see_))
        px = FR * (u1 - u0) / max(nr - 1, 1)                          # pixels per ray spacing: relief is per ray, whatever the fin size
        gu = np.gradient(hgt, axis=1) * px * RAY_RELIEF; gv = np.gradient(hgt, axis=0) * 3
        if LF: gu = gu * LF['relief'] / RAY_RELIEF; gv = gv * LF['relief'] / RAY_RELIEF
        n3 = np.stack([-gu, -gv, np.ones_like(gu)], -1); n3 /= np.linalg.norm(n3, axis=-1, keepdims=True)
        fn[m] = n3[m]
        # the first and last rays are the fin's own edges (a lobe's leading edge, the tail's outer rays): their colour runs on
        # into the gutter, so a filtered or mip-mapped sample at the edge does not mix in the empty atlas beside it
        c0, c1 = int(np.ceil(u0 * FR - 0.5)), int(np.ceil(u1 * FR - 0.5)) - 1; r0, r1 = int(np.ceil(v0 * FR - 0.5)), int(np.ceil(v1 * FR - 0.5))
        for A_ in (fb, fn):
            A_[r0:r1, max(c0 - ATLAS_PAD, 0):c0] = A_[r0:r1, c0:c0 + 1]; A_[r0:r1, c1 + 1:c1 + 1 + ATLAS_PAD] = A_[r0:r1, c1:c1 + 1]
        for nm in [k for k in fins if k == key or k.startswith(key + '_')]:
            fins[nm]['UV'] = np.stack([u0 + fins[nm]['UV'][:, 0] * (u1 - u0), v0 + fins[nm]['UV'][:, 1] * (v1 - v0)], -1)
            rm = fins[nm]['rays_mesh']; rm['UV'] = np.stack([u0 + rm['UV'][:, 0] * (u1 - u0), v0 + rm['UV'][:, 1] * (v1 - v0)], -1)
    fb_s = fb.copy(); fb_s[..., :3] = np.where(fb[..., :3] <= 0.0031308, 12.92 * fb[..., :3], 1.055 * np.clip(fb[..., :3], 0, 1) ** (1 / 2.4) - 0.055)
    Image.fromarray((np.clip(fb_s[::-1], 0, 1) * 255).astype(np.uint8), 'RGBA').save(os.path.join(out, 'fin_base.png'))
    Image.fromarray(((fn[::-1] * 0.5 + 0.5) * 255).astype(np.uint8)).save(os.path.join(out, 'fin_normal.png'))
    json.dump(FIN_STATS, open(os.path.join(out, 'fin_coat.json'), 'w'), indent=1)     # fin colour seen (checks.coat_skin_checks CC1)
    form.FIN_RUN = run_             # per atlas texel: how much of a coat band that runs on over the fin lies there (maps.join_coat: the skin's plain ground does not climb over it)
    form.FIN_SHADE = shade_         # per atlas texel: how much more pigment the light crosses (rays, the web's thickness), the shade left, and the vessels beside each ray
    form.FIN_GIVE = GIVE            # share of the fold-free grid each traced median card needed (0 = straight rays)
    form.PAIRED = PAIRED            # how each traced paired fin was placed (cage.json form_rules.paired_fins)
    return fins
