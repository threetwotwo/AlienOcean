"""The near level's fins (23 Dec): the fish within an arm's length wore the far fish's fins, a sheet of some 25 points across with the rays painted on.
Here each fin is laid out again on its own card (fins.py), the way a fin is built: rays stand as rods with a flared head on the bone under them, taper, and
fork twice toward the margin; the web hangs between them, slack, and is drawn tight at each ray; behind each spine's tip the web drops to the next spine.

build(C, body) -> {fin: dict(V, F, UV, T, S, free)}. body: the skin's points and normals. free: T counted from where a side fin or the tail leaves the body. S: each new point as shares of the card's own points, so skin weights and vertex colours follow the card's."""
import numpy as np
from scipy.interpolate import Akima1DInterpolator
from scipy.ndimage import gaussian_filter1d
from scipy.sparse import coo_matrix, vstack
from scipy.spatial import cKDTree
from .. import fins as FINS
from ..form import grad
from . import fin_foot

GAP_COLS = 4         # DEFAULT: columns from a ray to the next (a slack web needs its middle and its quarters)
COLS_MIN = 48        # DEFAULT: and a fin of few rays (a belly fin's six) takes more: its rounded edge stood in straight pieces
COLS_MAX = 220       # DEFAULT: a fin of very many rays takes fewer
ROWS = 13            # DEFAULT: rows from root to margin
ROWS_BENT, BEND = 21, 5.0      # DEFAULT: a side fin whose outer rays are bent takes more, up to this, so that no corner between two rows turns by more than this (degrees): a trevally's sickle stood in straight pieces
SAG = 0.045          # ESTIMATE from photos of spread fins: the web hangs this share of the gap between two rays out of their plane (0.11 until 24 Dec: every gap a pillow, a quilt beside a living fin's
                     # near-flat skin with fine lines in it)
SOFT_FLAT = 0.12      # ESTIMATE from photos (a clownfish's spread side fin, a bluestripe snapper's tail, 25 Dec): between soft rays the web hangs this much of that, and a soft ray stands out this much of a
                     # spine's RAY_HIGH: such a ray is a flat band, not a rod. At 1 the light drew every gap as a deep fold and the fin's own fine lines were lost in it; at 0.4 (until 26 Dec) a clownfish's side fin still stood pleated beside the living ones, which are smooth
EASE = 0.026         # ESTIMATE: a relaxed soft fin's margin lies this share of the fin's height to and fro, about a wave and a half along the fin
EASE_TAIL = 0.055   # ESTIMATE from photos of living tails (bluestripe snappers, 27 Dec): the two lobes never lie in one plane, each curves its own way and takes the light another way: at 0.026 ours was a card
LONG = 1.6            # NUM: rays this much longer than the fin's middle one are a thread, not the fin's height
SCALLOP = 0.03       # ESTIMATE: between two soft rays the margin draws in by this share of the gap
RAY_WIDE, RAY_HIGH = 0.95, 0.3      # ESTIMATE from photos: a ray is a ridge in the fin's skin on each face of the web (fins.tube_mesh skin): its foot is this much wider than the far fish's rod and its crest
                     # lower. (0.6 until 25 Dec: lit from above every ray had a bright and a dark side, corrugated card beside four living snappers' even yellow skin with fine lines in it)
LEAVE_MAX = 0.5      # NUM: the furthest out a side fin's card is looked for inside the body
LIES_OFF = 0.0045    # ESTIMATE (body lengths, a millimetre on a hand-long fish): so far off the flank a side fin's sheet lies where it lies closest ...
LIES_FROM = 0.04, 0.35      # DEFAULT: ... from this share of a ray's length (none) to this (all of it)


TAIL_RODS = False      # a tail's soft rays are flat and drawn (fins.py: wedges, strands, slashes, and their relief): each laid on its sheet as a ridge a hair high as well, their edges came through the skin
                       # as white slivers that began in one line at the fleshy root (a triggerfish's tail, close from the side, 27 Dec). False: none; True plants the fault again


def _grid(f):
    """the card as rows x columns: points, place in the atlas, T."""
    V = np.asarray(f['V'], float); T = np.asarray(f['T'], float); md = f.get('median') or f.get('fan')
    M = int(md['cols']) if md else int(np.sum(np.abs(T - T[0]) < 1e-9))      # (a plain card's root row is all T = 0)
    R = len(V) // M; assert R * M == len(V), (R, M, len(V)); return V.reshape(R, M, 3), np.asarray(f['UV'], float).reshape(R, M, 2), T.reshape(R, M)


def _fine(A, x, axis):
    """a smooth curve through the card's points (Akima: no overshoot beside a corner of the outline)."""
    n = A.shape[axis]; return Akima1DInterpolator(np.arange(n), A, axis=axis)(np.clip(x, 0, n - 1)) if n > 2 else (np.take(A, [0], axis) * (1 - x) + np.take(A, [1], axis) * x)


def _shares(cu, ru, R, M):
    c0 = np.minimum(np.floor(cu).astype(int), M - 2); r0 = np.minimum(np.floor(ru).astype(int), R - 2); a, b = cu - c0, ru - r0; n = len(cu); i = np.arange(n)
    return coo_matrix((np.r_[(1 - a) * (1 - b), a * (1 - b), (1 - a) * b, a * b], (np.r_[i, i, i, i], np.r_[r0 * M + c0, r0 * M + c0 + 1, (r0 + 1) * M + c0, (r0 + 1) * M + c0 + 1])), shape=(n, R * M)).tocsr()


def _wide(st, show=1.0, spines=0):
    for i, s in enumerate(st): s['a'], s['h'] = s['a'] * RAY_WIDE, s['h'] * RAY_HIGH * show * (1.0 if i < spines else SOFT_FLAT)      # (the spines are the first strands: fins.ray_strands)


def off_flank(g, t, form):
    """a side fin lies on the flank, never in it. Its card is flat and the flank is round: the snapper's last eight rays ran inside the belly's side for half their length and the very last one never came
    out, so the fin ended on the line where the skin cut it and its foot of flesh stood up beside it as a spur (25 Dec)."""
    x = np.clip((t - LIES_FROM[0]) / (LIES_FROM[1] - LIES_FROM[0]), 0, 1); d = LIES_OFF * x * x * (3 - 2 * x) - form.sd_flank(g); push = 0.5 * (d + np.sqrt(d * d + (LIES_OFF / 3) ** 2)) * np.minimum(x * 4, 1)
    return g + push[..., None] * grad(form.sd_flank, g)


def one_side(n):
    """a fin's sheet has one way out of its plane. Where short rays crowd behind a trailing thread the sheet's columns run back over each other and the way out read off them flips: its margin's
    wave threw those points to the fin's other side, flakes that stood off a moorish idol's banner (26 Dec)."""
    return n * np.where(np.sum(n * n.reshape(-1, 3).sum(0), -1, keepdims=True) < 0, -1.0, 1.0)


def way_out(c, q=4):
    """the way out of a fin's sheet at each of its points, from the cross product of its two runs there (rows, columns, 3; as long as its cell is wide). Where a sickle's rays meet its lower edge at a graze the
    two runs are one line and their own cross product points anywhere, also along the fin: hung and waved along that, the margin of a trevally's side fin stood in eight steps, "torn" (blind judge 28,
    27 Dec; the same fault as fins.shape_blade's, 4 Dec). So each point goes by the cells round it, two rays and a row or so to each side, the wide ones counting most."""
    n = gaussian_filter1d(gaussian_filter1d(one_side(c), 2.0 * q, axis=1, mode='nearest'), 1.2, axis=0, mode='nearest'); return n / (np.linalg.norm(n, axis=-1, keepdims=True) + 1e-15)


def leave(g, t, body, q=4):
    """where each column of a fin's sheet comes out of the body, as T: its last crossing of the skin (points, normals), run smooth over a ray or so. A card
    starts inside the body, and how deep differs from ray to ray: a short low ray of a snapper's side fin comes out at a third of its length, a long one at a tenth."""
    SV, SN = (np.asarray(a, float) for a in body); _, i = cKDTree(SV).query(g.reshape(-1, 3), k=4); s = np.sum((g.reshape(-1, 1, 3) - SV[i]) * SN[i], -1).mean(1).reshape(t.shape); out = np.zeros(t.shape[1])
    for c in range(t.shape[1]):
        k = np.flatnonzero((s[:-1, c] < 0) & (s[1:, c] >= 0))
        if len(k): r = k[-1]; out[c] = t[r, c] + (t[r + 1, c] - t[r, c]) * s[r, c] / (s[r, c] - s[r + 1, c])
    return np.clip(gaussian_filter1d(out, 0.75 * q, mode='nearest'), 0, LEAVE_MAX)


def refine(f, name, flat=False, body=None, form=None, clear=False):
    """one fin. body: the skin it stands on (points, normals), for where a side fin or the tail comes out of it. form: with it a back or belly fin stands in a foot of
    flesh (fin_foot.py) and its web hangs from the flesh's edge. flat: the planted fault, no slack in the web. clear: the fin is see-through (clear_fins)."""
    G, UV, T = _grid(f); R, M = G.shape[:2]; nr = max(int(f['rays']), 2); sp = int((f.get('median') or {}).get('spines', 0)); q = int(np.clip((COLS_MAX - 1) // (nr - 1), 2, max(GAP_COLS, 2 * int(np.ceil(COLS_MIN / (nr - 1) / 2))))); nc = (nr - 1) * q + 1; ROWS = max(globals()['ROWS'], R if R > FINS.EDGE_ROWS + 1 else 0)      # (a fin with a trailing thread brings more rows: thirteen drew the thread in straight pieces)
    if f.get('fan') and R > 2: e_ = np.diff(G[:, [0, -1]], axis=0); e_ /= np.linalg.norm(e_, axis=-1, keepdims=True) + 1e-15; ROWS = int(np.clip(np.ceil((R - 1) * np.degrees(np.arccos(np.clip((e_[1:] * e_[:-1]).sum(-1), -1, 1))).max() / BEND) + 1, ROWS, max(ROWS_BENT, ROWS)))
    if name == 'caudal': ROWS = max(ROWS, 2 * R - 1)      # (its card's rows lie closer together toward the tips: one more between each two)
    cu = np.linspace(0, M - 1, nc); ru = np.linspace(0, R - 1, ROWS); g = _fine(_fine(G, cu, 1), ru, 0); t = np.clip(_fine(_fine(T, cu, 1), ru, 0), 0, 1); uv = np.stack([np.interp(cu, np.arange(M), UV[0, :, 0]) * np.ones((ROWS, 1)), 0 * t], -1)
    lies = form is not None and name[-2:] in ('_L', '_R') and hasattr(form, 'sd_flank')
    if f.get('fan') and M == 2 * nr - 1:      # its card's web ends in a straight notch from ray tip to ray tip (fins.MARGIN_NOTCH, one point a web): on the fine sheet a saw blade. Here the edge runs over the tips in one curve
        x_ = np.clip((t - (1 - FINS.NOTCH_RUN)) / FINS.NOTCH_RUN, 0, 1); g = g + (_fine(g[-1:, ::q], np.linspace(0, nr - 1, nc), 1) - g[-1:]) * (x_ * x_ * (3 - 2 * x_))[..., None]
    if lies: g = off_flank(g, t, form)
    v0, v1 = UV[..., 1].min(), UV[..., 1].max(); uv[..., 1] = v0 + t * (v1 - v0)
    ph = np.linspace(0, nr - 1, nc); fr = ph - np.floor(ph); hang = np.sin(np.pi * fr) ** 2; dU = np.gradient(g, axis=1); dT = np.gradient(g, axis=0); n = way_out(np.cross(dU, dT), q)
    gap = np.linalg.norm(dU, axis=-1, keepdims=True) * q; out = np.clip(t, 0, 1)[..., None]; side, sag = 1.0, SAG * (1 - (1 - SOFT_FLAT) * np.clip(ph - sp + 1, 0, 1))[None, :, None]; show = float((f.get('median') or {}).get('rays_show', 1.0)); sag = sag * show      # (a thick plain skin hangs less between its rays and buries their ridges)
    if f.get('fan') and M == 2 * nr - 1:      # (a side fin's card has its web drawn in toward the body already, fins.PLEAT: the rest of the way)
        r = int(0.7 * ROWS); mid = g[r, q // 2::q]; a, b = g[r, :-1:q], g[r, q::q]; side = float(np.sign(np.median(np.sum((mid - 0.5 * (a + b)) * n[r, q // 2::q], -1))) or 1.0); sag = SAG * SOFT_FLAT - FINS.PLEAT
    fleshy = name[-2:] in ('_L', '_R') or name == 'caudal'; lv = leave(g, t, body, q) if fleshy and body is not None else np.zeros(nc); free = np.clip(t - lv, 0, 1)[..., None]      # (free: T counted from where the fin leaves the body)
    way = np.concatenate([np.zeros((1, nc)), np.cumsum(np.linalg.norm(np.diff(g, axis=0), axis=-1), 0)]); long_ = way[-1]; way = way / np.maximum(long_, 1e-12)      # each ray's own length, and how far along it each row lies
    trails = not fleshy and long_.max() > LONG * np.median(long_)      # a fin with a trailing thread (moorish idol): its short rays reach their margin rows before the thread its tip
    base = fin_foot.stand(g, t, nr, sp, form, f['median'].get('foot'), show) if form is not None and f.get('median') else None
    if not flat:
        # the web: tight at the root (it is skin there) and slack from a quarter of the way out; the margin's soft end lies easy
        H = np.linalg.norm(g[-1] - g[0], axis=-1).max(); H = np.minimum(long_, LONG * np.median(long_))[None, :, None] if trails else H; out = way[..., None] if trails else out; free = out if trails else free      # (waved by the thread's length, the short rays behind it stood out sideways as a comb, 25 Dec)
        across = gaussian_filter1d(np.linalg.norm(np.cross(dU, dT), axis=-1) / (np.linalg.norm(dT, axis=-1) + 1e-15), 2.0 * q, axis=1, mode='nearest')[..., None] * (nc - 1)      # (how wide the fin is across its rays, by the gaps there: at a sickle's thin tip the wave of a fin as wide as it is long crossed the rays)
        soft = np.clip((ph - sp) / 2, 0, 1)[None, :, None]; put = lambda x: x * x * (3 - 2 * x)
        if fleshy:      # a side fin's web, and the tail's out of its stalk, comes out of the flesh whole: no pleat in it where the skin closes round it (it was cut along a zigzag there, a comb)
            k_ = np.r_[0.5, np.ones(q - 1), 0.5] / q; h_ = q // 2 + 1; e0, e1 = 2 * g[:, :1] - g[:, h_:0:-1], 2 * g[:, -1:] - g[:, -2:-h_ - 2:-1]; w_ = np.concatenate([e0, g, e1], 1)
            m_ = sum(k_[i] * w_[:, h_ - q // 2 + i:h_ - q // 2 + i + nc] for i in range(q + 1)); foot = FINS.RAY_FOOT; g = m_ + (g - m_) * put(np.clip((free - 0.5 * foot) / foot, 0, 1))
        else: foot = base['edge'][None, :, None] if base else 0.0
        g = g + n * side * gap * sag * hang[None, :, None] * put(np.clip((free - foot) / 0.3, 0, 1)) + n * (EASE_TAIL if name == 'caudal' else EASE) * np.minimum(H, across) * soft * out ** 2.5 * np.sin(2 * np.pi * 1.5 * ph / (nr - 1) + 0.7)[None, :, None]
        g[-1] += (g[-2] - g[-1]) / (np.linalg.norm(g[-2] - g[-1], axis=-1, keepdims=True) + 1e-15) * np.minimum(SCALLOP * gap[-1], 0.5 * np.linalg.norm(g[-2] - g[-1], axis=-1, keepdims=True)) * hang[:, None] * soft[0]
    if lies: g = off_flank(g, t, form)      # (its slack web and the soft wave of its margin, too)
    V = g.reshape(-1, 3); F = [[r * nc + i, r * nc + i + 1, (r + 1) * nc + i + 1, (r + 1) * nc + i] for r in range(ROWS - 1) for i in range(nc - 1)]
    if list(f['F'][0]) != [0, 1, M + 1, M]: F = [x[::-1] for x in F]      # (a side fin's faces look out from the body: fins.py winds them)
    S = _shares(np.tile(cu, ROWS), np.repeat(ru, nc), R, M)
    # the rays: every one a rod (fins.ray_strands on the fine sheet), kept to the stations that hold its curve
    fd = dict(V=V, T=t.ravel(), lens=np.linalg.norm(g[-1] - g[0], axis=1), leave=lv); st = FINS.ray_strands(fd, nr, sp, near=True, foot=fleshy); FINS.fit_strands(st, None, tol=0.5); _wide(st, show, sp); st = st[:sp] if clear else st; tb = FINS.tube_mesh(st, skin=True); free = free.ravel()
    if len(tb['V']) and (TAIL_RODS or name != 'caudal'):
        tu, tt = tb['UV'][:, 0], np.asarray(tb['T'], float); c = np.clip(tu, 0, 1) * (M - 1); tcol = t[:, np.clip(np.round(tu * (nc - 1)).astype(int), 0, nc - 1)]
        rr = np.array([np.interp(min(v, 1.0), tcol[:, i], ru) for i, v in enumerate(tt)]); k_ = 4; G_ = _fine(_fine(g, np.linspace(0, nc - 1, (nc - 1) * k_ + 1), 1), np.linspace(0, ROWS - 1, (ROWS - 1) * k_ + 1), 0)
        lie = cKDTree(G_.reshape(-1, 3)).query(np.asarray(tb['V'], float))[1] % G_.shape[1] / k_; S = vstack([S, _shares(np.interp(lie, np.arange(nc), cu), rr, R, M)]).tocsr()      # (a fork lies on its neighbours' web: it goes with the web it lies on, or its tips stood out of a folded fin as spikes)
        F = F + [[i + len(V) for i in x] for x in tb['F']]; uvt = np.stack([np.interp(c, np.arange(M), UV[0, :, 0]), v0 + np.minimum(tt, 1) * (v1 - v0)], -1); V = np.vstack([V, tb['V']]); uv = np.vstack([uv.reshape(-1, 2), uvt]); t = np.r_[t.ravel(), np.minimum(tt, 1)]; free = np.r_[free, np.clip(tt - np.interp(tu, np.linspace(0, 1, nc), lv), 0, 1)]
    return dict(V=V, F=F, UV=uv.reshape(-1, 2), T=t.ravel(), S=S, cols=nc, rows=ROWS, free=free, stand=base, leave=lv)


def clear_fins(record):
    """the fins a record reads as see-through: their web's film is under fins.TAIL_LEAST. A soft ray's rod is a ridge a hair high (RAY_HIGH x SOFT_FLAT) that lies in its web, a millionth of a body length
    off it: on a dense fin the two are one colour, but with a clear web beside a solid rod the picture took now one, now the other, and a squirrelfish's side fin stood full of contour lines, like a map
    (28 Dec). There the soft rays are the ones drawn on the web, with their own relief; the spines, which stand clear of it, stay."""
    fins = ((record or {}).get('paint') or {}).get('fins') or {}; return {k for k, v in fins.items() if isinstance(v, dict) and v.get('film') is not None and v['film'] < FINS.TAIL_LEAST}


def build(C, flat=False, body=None, form=None, clear=()):
    """every fin; clear: the names of the see-through ones (clear_fins), a pair's without its side."""
    return {k: refine(f, k, flat, body, form, k.removesuffix('_L').removesuffix('_R') in clear) for k, f in C['fins'].items()}


def slack(fine, k_rays):
    """how far the web hangs out of its two rays' chord at mid height, share of the gap: median over the gaps."""
    nc, nr = fine['cols'], k_rays; q = (nc - 1) // (nr - 1); P = np.asarray(fine['V'])[:nc * fine['rows']].reshape(fine['rows'], nc, 3)[int(0.7 * fine['rows'])]
    a, b = P[:-1:q], P[q::q]; m = P[q // 2::q][:len(a)]; ch = b - a; L = np.linalg.norm(ch, axis=1) + 1e-15; d = m - a; return float(np.median(np.linalg.norm(d - (np.sum(d * ch, 1) / L ** 2)[:, None] * ch, axis=1) / L))


FOOT_RUN = 0.55      # DEFAULT: over this share of a foot's own reach from the line where it leaves the skin its colour turns from the skin's into its fin's
ROOT_SKIN = (0.03, 0.20)      # ESTIMATE from photos (bluestripe snapper and bluefin trevally in the hand: the side fin's base is a scaled pad): over this share of its free length
FOOT_GOES = 0.3      # DEFAULT: ... and on a belly fin's foot of flesh, from this share of the foot's own height on, whatever its height, it is gone by the foot's upper edge
                              # a side fin, or the tail, still wears the skin it grew out of


SCALE_TONE = 14.0     # DEFAULT (levels): what a scale's own light and dark is at most, where only that is wanted of it
PURE = 2.0            # DEFAULT: between two pigments the colour is kept as strong as theirs, up to x this what their mixture has (opposite hues have none in the middle, whatever is done)
TONE_BLUR = 0.012     # DEFAULT: how far round a place its tone is taken, x the map's side: a scale and a half


# a side fin's base in life (bluefin trevally, moon wrasse, sergeant major, bluestripe snapper, iNaturalist photos, 25 Dec): a small pad of smooth flesh without scales, in the flank's ground colour,
# a dark fold all round it, and the rays start at its outer edge in one clean arc. Until then the pad wore the flank's scales, read off a flat fin and drawn on a standing one: they stood beside the
# true ones like a double exposure, and thinned away in a milky patch (both blind judges, first fault of four of the five fish).
TONE_GROUND = 0.8       # DEFAULT: past the stalk's end a tail's foot wears the commonest colour this far round, x reach
LOBE_GROUND = 0.8       # DEFAULT: the ground colour is taken this far round, x reach: past a scale's width, so that a line or a spot is not in it
LOBE_ARC = (0.6, 0.95)  # ESTIMATE from the photos: over this part of the way up the pad's skin gives way to the rays
LOBE_OWN = (0.3, 0.95)   # ESTIMATE from photos and from which of our own the judges preferred: ... and over this part of its run the pad turns from the flank's colour into its fin's. Its first half faces forward and is hardly seen from the side: with the colour in by then a wrasse's red base stood on the green flank as a triangle with a seam (blind judge, 27 Dec)
LOBE_RAYS = 0.3         # ESTIMATE from living clownfish: this much of the rays' relief is felt through the pad's skin (0.75 for some hours of 27 Dec: ribs on a raised oval, "a grille", and the plain base of the fish before it was preferred)
LOBE_SCALES = 0.22      # DEFAULT: over this part of its run from the line where it leaves the flank the pad still wears the flank's own scales, thinning out. Smooth from its very edge it was a card laid
                        # on the scales (a snapper seen from a third of its length away, 25 Dec); worn further they stood a second time beside the true ones (both blind judges, 25 Dec)
LOBE_BLOTCH = 25.0, 45.0      # ESTIMATE from photos (Lab L): ... a pad on skin this much darker than its fin keeps the skin's colour: a damsel's dark spot covers the root of its clear side fin
LOBE_RAYS_FROM = 0.5, 1.0      # ESTIMATE from the same photos: ... on a side fin's pad only over its last part, before the fin: the base is flesh that melts into the flank, the rays gather at its edge and sink into it. From its very edge on they made a strap of it, cut square; from 0.35 a grille (blind judge, 27 Dec)
RAYS_FROM = 0.12, 0.6   # ESTIMATE from photos (living ocellaris clownfish and bluefin trevallies): the fin's own rays, dark and light, show through the skin over their heads from here on, and wholly from here (of the pad's run, or of the way
                        # up another foot). Until 27 Dec one plain colour lay there: a side fin began at a smooth yellow lozenge and a tail at a bare strip with the rays all starting in one line (blind judges 29, three of three)
RAYS_AT = 2, 7          # DEFAULT: they are read off the fin's map between so many and so many steps past the foot
LOBE_AT = 6, 11         # DEFAULT: ... and past a side fin's pad so far out, with the fin's colour itself: up to there its map still wears the flank's colour that runs out on to it (maps.join_coat, SKIN_OUT_LOBE), a pale ring between
                        # a clownfish's orange pad and its orange fin. Not where the record gives the root a colour of its own (fin['rooted'], a snapper's orange pad)
LOBE_DULL = 0.8         # ESTIMATE: this much of the flank's mirror is left on it (0.4: a chalky disc on a silver flank)
FOLD = (0.25, 0.22)     # ESTIMATE: how much darker the fold round it is (of the light that comes back), and how wide, x the pad's run. A shade, no line: at 0.6 with a thin line on the flank it
                        # was a drawn ring round a disc, a porthole (trevally, 25 Dec); a living snapper shows none, a trevally a dark slit under the fin's upper edge alone
FOLD_SKIN = ((0.2, 0.007),)      # ESTIMATE (body lengths): ... and on the flank's side of it


def _on_map(faces, uvs, V, val, n):
    """a mesh laid out on its map: per texel its point and one number (NaN where nothing lies). Rows count up from the map's foot."""
    from ..maps import raster
    tri, tuv = [], []
    for f, u in zip(faces, uvs):
        u = np.asarray(u, float)
        for i in range(1, len(f) - 1): tri.append([f[0], f[i], f[i + 1]]); tuv.append(u[[0, i, i + 1]])
    val = np.repeat(np.asarray(val, float)[:, None], 3, 1); up = np.tile([0.0, 0.0, 1.0], (len(V), 1)); P = raster(tri, tuv, np.asarray(V, float), up, n)[0]; return P, raster(tri, tuv, val, up, n)[0][..., 0]


def _frame(P, at):
    """the map's own two ways in space (unit) at these texels (rows, columns)."""
    (r, c), (h, w) = at, P.shape[:2]; out = []
    for p, q in ((P[r, (c + 1) % w], P[r, (c - 1) % w]), (P[(r + 1) % h, c], P[(r - 1) % h, c])):
        d = p - q; d = np.where(np.isfinite(d), d, 0); out.append(d / np.maximum(np.linalg.norm(d, axis=-1, keepdims=True), 1e-15))
    return out


def _calm(sm, on, wide, less=4):
    """the map without its scales' light and dark: blurred over `wide` texels, only among the texels that are skin. -> read(rows, columns). Worked at a quarter of its size: so wide a blur shows no
    less, and at full size it took half of a close fish's packing (one whole map a foot, 25 Dec)."""
    from scipy.ndimage import gaussian_filter, map_coordinates
    less = max(min(less, int(wide / 3)), 1); h, w = (q // less * less for q in on.shape); small = lambda a: a[:h, :w].reshape(h // less, less, w // less, less).mean((1, 3)); o = gaussian_filter(small(on.astype(float)), wide / less)
    maps_ = [gaussian_filter(small(np.where(on, sm[..., c], 0.0)), wide / less) / np.maximum(o, 1e-6) for c in range(3)]; mid = (less - 1) / 2
    return lambda r, c: np.stack([map_coordinates(m, [(r - mid) / less, (c - mid) / less], order=1, mode='nearest') for m in maps_], -1)


def _place_in(bands, P, S):
    """how far each fin point P may wear the skin found at S, 0 .. 1: all of it where both lie in the same part of every band of the coat (inside, on its dark
    margin, outside), none where a border runs between them. bands: (closed outline, its margin's width) in side view."""
    from ..fins import _poly_sd
    keep = np.ones(len(P))
    for O, w in bands:
        at = lambda q: np.clip(_poly_sd(np.asarray(O, float), q[:, :2]) / max(w, 0.004), -0.5, 1.5); x = np.clip((np.abs(at(P) - at(S)) - 0.15) / 0.5, 0, 1); keep *= 1 - x * x * (3 - 2 * x)
    return keep


def pigments(a, b, w):
    """from one colour to another (levels, 0 .. 255) as living skin goes there: cells of the one stand between cells of the other, and what is seen between them keeps its strength. Mixed as light, a green
    and a pink made mud (a moon wrasse's tail stood in a brown plate; both blind judges, 25 Dec)."""
    from ..maps import lab_rows
    from ..coat.skin import to_rgb
    lin = lambda q: np.where(q <= 10.3, q / 255 / 12.92, ((q / 255 + 0.055) / 1.055) ** 2.4); A, B = lab_rows(lin(np.clip(a, 0, 255))), lab_rows(lin(np.clip(b, 0, 255))); C = lambda q: np.hypot(q[:, 1], q[:, 2])[:, None]
    M = A * (1 - w) + B * w; M[:, 1:] *= np.clip((C(A) * (1 - w) + C(B) * w) / np.maximum(C(M), 1.0), 1, PURE); q = np.clip(to_rgb(M), 0, 1); return np.where(q <= 0.0031308, 12.92 * q, 1.055 * q ** (1 / 2.4) - 0.055) * 255


def ground(pts, col, Q, R, n=2500):
    """the colour most of the skin has round each point of Q (within about R): the median colour, not the mean, so a thin line or a spot on it is left out and a broad bar stays a bar.
    Where lines cover a third of the skin the median lies between the two (a moon wrasse's red on green: an olive brown pad at the root of its side fin), so from there it goes on to the colour that most of them share."""
    rng = np.random.default_rng(0); near = cKDTree(Q).query(pts, distance_upper_bound=2 * R)[0] < 2 * R; P, C = pts[near], np.asarray(col, float)[near]; k = rng.permutation(len(P))[:60000]; P, C = P[k], C[k]
    at_ = Q[rng.permutation(len(Q))[:n]]; d, i = cKDTree(P).query(at_, k=min(256, len(P))); far = np.maximum(d[:, -1:], 1e-12)
    if float(np.median(far)) < R:      # (more points than are asked for lie inside R: every so-manieth of them, or it looks no further than a scale)
        step = max(int((R / float(np.median(far))) ** 2), 1); P, C = P[::step], C[::step]; d, i = cKDTree(P).query(at_, k=min(256, len(P)))
    g = np.exp(-(d / (0.6 * R)) ** 2) + 1e-9; c = C[i]; m = (c * g[..., None]).sum(1) / g.sum(1, keepdims=True)
    for _ in range(12): w = g / (np.linalg.norm(c - m[:, None], axis=2) + 4.0); m = (c * w[..., None]).sum(1) / w.sum(1, keepdims=True)
    for s_ in (90.0, 60.0, 40.0):
        for _ in range(4): w = g * np.exp(-(np.linalg.norm(c - m[:, None], axis=2) / s_) ** 2) + 1e-12; m = (c * w[..., None]).sum(1) / w.sum(1, keepdims=True)
    d, i = cKDTree(at_).query(Q, k=min(12, len(at_))); w = np.exp(-(d / (0.25 * R)) ** 2) + 1e-9; return (m[i] * w[..., None]).sum(1) / w.sum(1, keepdims=True)


_lin = lambda q: np.where(q <= 10.3, q / 255 / 12.92, ((np.maximum(q, 0) / 255 + 0.055) / 1.055) ** 2.4)
_srgb = lambda q: np.where(q <= 0.0031308, 12.92 * q, 1.055 * np.maximum(q, 1e-9) ** (1 / 2.4) - 0.055) * 255


def folds(skin, skin_map, edges, scale=1.0):
    """the skin's colour map (the picture's own rows) with the fold drawn in it round the foot of each side fin. edges: each foot's lower edge (points along it, closed); scale: the mesh's body length."""
    n = len(skin_map); SV = np.asarray(skin['V'], float); far = 3 * FOLD_SKIN[-1][1] * scale; E = []
    for e in edges: e = np.asarray(e, float); u = np.linspace(0, 1, 6, endpoint=False)[:, None, None]; E.append((e[None, :-1] * (1 - u) + e[None, 1:] * u).reshape(-1, 3))
    E = np.concatenate(E); lo, hi = E.min(0) - far, E.max(0) + far; k = [i for i, q in enumerate(skin['faces']) if (SV[list(q)].max(0) >= lo).all() and (SV[list(q)].min(0) <= hi).all()]
    P, _ = _on_map([skin['faces'][i] for i in k], [skin['uv'][i] for i in k], SV, np.zeros(len(SV)), n); at = np.isfinite(P[..., 0]); d = cKDTree(E).query(P[at], distance_upper_bound=far)[0]; out = np.array(skin_map, float)[::-1].copy()
    q = np.ones(len(d))
    for much, wide in FOLD_SKIN: q *= 1 - much * np.exp(-(np.minimum(d, 1e3) / (wide * scale)) ** 2)
    out[at] = np.concatenate([_srgb(_lin(out[at][:, :3]) * q[:, None]), out[at][:, 3:]], 1); return out[::-1]


SKY = 0.3, 0.7      # DEFAULT, ESTIMATE from the game's own water a few metres down over sand: what comes from below and level, and how much more from straight above
SUNK = 0.33         # DEFAULT: a point with less of the whole round open to it than this lies in the flesh (one lying on it has half)
SHADE_DIRS = 96     # DEFAULT: directions asked round each point
FOOT_SHADE = 0.5, 1.0     # DEFAULT: over this part of the way up a foot its light turns into that of the sheet it carries


def body_shade(V, N, hit, rho=0.4, solid=False):
    """how much of the water's light reaches each point of a fin past the fish it stands on (0 .. 1). Water light comes from all round and most of it from above, so a belly fin
    hangs in the shade of the belly and a side fin has the flank before half its sky; without it a pale belly fin shone brighter than the belly over it, a scrap of paper (four
    blind judges, 25 and 26 Dec). A fin is thin and lets light through: both its faces count, each by how squarely the light falls on it. V, N: points and the sheet's normals;
    hit(origins, directions) -> True where the body is in the way; rho: how bright the body is, which gives some of that light back; solid: flesh, not a sheet: only what it faces counts."""
    i = np.arange(SHADE_DIRS) + 0.5; y = 1 - 2 * i / SHADE_DIRS; a = i * np.pi * (1 + 5 ** 0.5); D = np.stack([np.sqrt(1 - y * y) * np.cos(a), y, np.sqrt(1 - y * y) * np.sin(a)], -1)
    L = SKY[0] + SKY[1] * np.clip(y, 0, 1); q = np.clip(N @ D.T, 0, 1) if solid else 0.15 + 0.85 * np.abs(N @ D.T); W = q * L; seen = 1.0 - np.asarray(hit(np.repeat(V, SHADE_DIRS, 0), np.tile(D, (len(V), 1))), float).reshape(len(V), SHADE_DIRS)
    s = (W * seen).sum(1) / W.sum(1); s = s / (1 - rho * (1 - s))      # (what is blocked is not black: the belly, in its own shade, gives back a share of what it gets)
    sunk = seen.mean(1) < SUNK      # (the root's own rows inside the flesh see nothing at all: they take what the fin has where it comes out, or a dark ring stood round the tail's root)
    if sunk.any() and not sunk.all(): s[sunk] = s[~sunk][cKDTree(V[~sunk]).query(V[sunk])[1]]
    return s


def shade_map(fins, orm, hit, clear=0.012, feet=None):
    """the shade the fish throws over its own fins (body_shade), laid into their occlusion map (red; the picture's own rows). A pair shares one map: the left one is asked. clear: how
    far off a point the asking starts (SL): the skin a root is sunk in is not in its way. feet: the fins' feet of flesh (fin_foot): over them the map is seen on the flesh, which is lit as the skin
    it comes out of, and turns into the sheet's own light toward its upper edge (asked of the sheet in there, the root of a tail was dark for as far as it runs under the stalk: one hard corner, snapper, 26 Dec)."""
    up = np.array(orm, float)[::-1].copy(); n = len(up)
    for k, f in fins.items():
        if k.endswith('_R'): continue
        V, F = np.asarray(f['V'], float), [list(q) for q in f['F']]; UV = np.asarray(f['UV'], float); N = np.zeros_like(V)
        for q in F: N[q] += np.cross(V[q[1]] - V[q[0]], V[q[2]] - V[q[0]])
        s = body_shade(V, N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-15), lambda o, d: hit(o + clear * d, d))
        P, v = _on_map(F, [UV[q] for q in F], V, s, n); on = np.isfinite(v) & np.isfinite(P[..., 0]); v = np.clip(v, 0, 1); foot = (feet or {}).get(k)
        if foot is not None:
            j = foot['one']; Vf, Ff, uf = np.asarray(foot['V'], float)[:j], foot['F1'], np.asarray(foot['UV'], float)[:j]; sf = body_shade(Vf, np.asarray(foot['N'], float)[:j], lambda o, d: hit(o + clear * d, d), solid=True)
            _, vf = _on_map(Ff, [uf[q] for q in Ff], Vf, sf, n); _, r = _on_map(Ff, [uf[q] for q in Ff], Vf, np.asarray(foot['rise'], float)[:j], n); w = np.clip((np.nan_to_num(r) - FOOT_SHADE[0]) / (FOOT_SHADE[1] - FOOT_SHADE[0]), 0, 1); w = w * w * (3 - 2 * w)
            v = np.where(np.isfinite(vf), np.clip(np.nan_to_num(vf), 0, 1) * (1 - w) + np.nan_to_num(v, nan=1.0) * w, v)
        up[on, 0] *= v[on]
    return up[::-1]


FOOT_END = 1 / 400           # DEFAULT: the part of a fin's map at each end of a foot that wears what lies next to it (of the map's width)


def foot_ends(col, on):
    """a foot's first and last strip of the map holds many steps of its mesh in a texel or two, and so a slice of whatever mark ends there: seen from further off that slice leaked out over the foot
    (a dark dash on a moorish idol's white nape, from the head's dark band, 25 Dec). They wear the colour of the texel next to them. col: the map's colours, on: where the foot wears skin."""
    out = col.copy(); n = max(int(round(col.shape[1] * FOOT_END)), 1); c = np.nonzero(on.any(0))[0]
    if not len(c) or c[-1] - c[0] < 4 * n: return out
    for end, into in ((c[0], 1), (c[-1], -1)):
        from_ = end + into * n
        for j in range(n): k = on[:, end + into * j] & on[:, from_]; out[k, end + into * j] = col[k, from_]
    return out


def painted_where_it_stands(sheet, P, ink, base):
    """a back or belly fin's foot shares its place on the map with the root of the fin's sheet, which runs on inside the body, further ahead than the foot over it: under a slanting stripe the foot
    showed what is painted in there, and every stripe made a zigzag at the fin's root (a threadfin butterflyfish's five, 26 Dec). So each point of the foot takes the sheet's paint from the place
    beside it, seen from the side. sheet: near_fins' own (V, F, UV, cols, rows); P: the foot's points; ink: the sheet's colours, rows up; base: what a point keeps that no part of the sheet stands beside."""
    n = sheet['cols'] * sheet['rows']; F = [q for q in sheet['F'] if max(q) < n]; uv = np.asarray(sheet['UV'], float); V = np.asarray(sheet['V'], float)[:n]
    Q, _ = _on_map(F, [uv[q] for q in F], V, np.zeros(n), len(ink)); at = np.argwhere(np.isfinite(Q[..., 0])); q = Q[tuple(at.T)][:, :2]; near = cKDTree(q).query(P[:, :2], k=4); w = 1 / (near[0] + 1e-9); w /= w.sum(1, keepdims=True)
    step = float(np.median(np.linalg.norm(np.diff(V.reshape(sheet['rows'], sheet['cols'], 3), axis=0), axis=-1))); out = (ink[at[near[1]][..., 0], at[near[1]][..., 1], :3] * w[..., None]).sum(1)
    return np.where(near[0][:, :1] < step, out, base)


RAY_MARK = 0.12, 0.3      # DEFAULT (natural log): columns of a fin that differ from those round them by more than the first are no longer rays alone, past the second they are the border of a mark


def _no_mark(r):
    """a ray's own lightness beside the fin round it, 1 where the difference is a mark's border and no ray: read across the edge of a moorish idol's black band, its yellow beside it was drawn half as light again,
    a bright chip at the root of its back fin (27 Dec)."""
    l = np.log(r); x = np.clip((np.abs(l) - RAY_MARK[0]) / (RAY_MARK[1] - RAY_MARK[0]), 0, 1).max(-1, keepdims=True); return np.exp(l * (1 - x * x * (3 - 2 * x)))


def root_skin(fin, skin, fin_maps, skin_maps, reach=0.03, bands=(), under=None):
    """the skin runs out onto a fin's root as it is, scale for scale, and thins away over ROOT_SKIN: the line where the fin's sheet cuts the skin is no line in the picture.
    (With the skin's tone alone carried over, a smooth fin began at a clean edge on a scaled flank: a leaf glued on; both blind judges, 23 Dec.)
    fin: dict(V, F, UV, free, cols, rows) of near_fins; skin: dict(V, faces, uv) of the near level's outer skin; maps: [colour, normal, orm] as float arrays in the
    pictures' own rows, the fin's colour with its alpha. reach: how far the skin is looked for (body lengths x the mesh's scale). bands: the coat's bands that run on over this
    fin (fins._run_on): the fin draws them where they are, so the skin is worn only up to a band's border (a clownfish's white stalk wiped out the middle of the dark line behind it). fin['place']: where its points
    are, for a foot whose V says where the skin it wears comes from; fin['again'] (points, 0 .. 1): where it comes from past that, and how far that has taken over; fin['pad'] 1: its record gives its root a colour of its own (a living snapper's orange pad), so it takes the scales alone; fin['tone']: the places whose tone it has instead of theirs. fin['flesh'], fin['rise']: a foot is solid this far up, and how far up each of its points is.
    fin['steep']: its free length is a height, not a way along the skin. fin['lobe']: it is a side fin's base, a smooth pad (LOBE_ARC).
    under: the fin's maps before anything was laid on them, for a second sheet laid out over the same place (a foot over its fin's root): what the first one took would shine through as a ghost. -> the fin's maps, how much of the skin each texel took."""
    n1 = fin['cols'] * fin['rows']; Fs = [q for q in fin['F'] if max(q) < n1]; nf, ns = len(fin_maps[0]), len(skin_maps[0]); V = np.asarray(fin['V'], float); uv = np.asarray(fin['UV'], float)
    Pf, fr = _on_map(Fs, [uv[q] for q in Fs], V, fin['free'], nf); want = np.isfinite(fr) & (fr < ROOT_SKIN[1])
    if not want.any(): return fin_maps, np.zeros((nf, nf))
    SV = np.asarray(skin['V'], float); lo, hi = Pf[want].min(0) - reach, Pf[want].max(0) + reach; k = [i for i, q in enumerate(skin['faces']) if (SV[list(q)].max(0) >= lo).all() and (SV[list(q)].min(0) <= hi).all()]
    Ps, _ = _on_map([skin['faces'][i] for i in k], [skin['uv'][i] for i in k], SV, np.zeros(len(SV)), ns); at = np.argwhere(np.isfinite(Ps[..., 0]))
    pts = Ps[tuple(at.T)]; tree = cKDTree(pts)
    def find(P):
        d, i = tree.query(P, k=6); q = np.exp(-((d - d[:, :1]) / (0.7 * np.median(d[:, 3] - d[:, 0]) + 1e-12)) ** 2); q /= q.sum(1, keepdims=True); return d[:, 0], i, lambda A: (A[at[i][..., 0], at[i][..., 1]] * q[..., None]).sum(1)      # (six texels, weighed: the nearest alone drew every scale's edge as a row of stitches)
    d, i, read = find(Pf[want]); more = fin.get('again')
    if more is not None:      # (past the first stretch of skin the same skin once more, from further in: its own place, d, scales and slopes, each by how far it has taken over)
        Pa, wa = _on_map(Fs, [uv[q] for q in Fs], more[0], more[1], nf); wa = np.clip(wa[want], 0, 1); d2, i2, read2 = find(Pa[want]); read1 = read; d = d * (1 - wa) + d2 * wa; read = lambda A: read1(A) * (1 - wa)[:, None] + read2(A) * wa[:, None]
    f_ = fr[want]
    x = np.clip((ROOT_SKIN[1] - f_) / (ROOT_SKIN[1] - ROOT_SKIN[0]), 0, 1); x = x * x * (3 - 2 * x); y = np.clip((reach - d) / (0.7 * reach), 0, 1); x = x * y * y * (3 - 2 * y)
    firm = x
    if fin.get('steep') and not fin.get('lobe'):      # (a belly fin's foot climbs a tenth of its rays: by its height alone it still wore two thirds of the skin at its upper edge and ended there in one line: a white stump under a sergeant major, 27 Dec. Over its upper part the skin goes, however low it is)
        up = np.clip((np.nan_to_num(_on_map(Fs, [uv[q] for q in Fs], V, np.asarray(fin['rise'], float)[:len(V)], nf)[1][want]) - FOOT_GOES) / (1 - FOOT_GOES), 0, 1); x = x * (1 - up * up * (3 - 2 * up))
    place = Pf if fin.get('place') is None else _on_map(Fs, [uv[q] for q in Fs], fin['place'], fin['free'], nf)[0]
    if len(bands): x = x * _place_in(bands, place[want], pts[i[:, 0]])
    sm = np.asarray(skin_maps[0], float)[::-1]; tint = read(sm)[:, :3]
    here = at[i[:, 0]]
    if not fin.get('lobe'): calm = _calm(sm, np.isfinite(Ps[..., 0]), TONE_BLUR * ns); plain = calm(*here.T)
    if fin.get('tone') is not None and not fin.get('lobe'):      # (its scales from one place, its tone from another: both without the scales' own light and dark, a blur over them)
        Pt = _on_map(Fs, [uv[q] for q in Fs], fin['tone'], fin['free'], nf)[0][want]; there = at[cKDTree(pts).query(Pt)[1]]; off = np.linalg.norm(pts[i[:, 0]] - Pt, axis=1)
        if more is not None: plain = plain * (1 - wa)[:, None] + calm(*at[i2[:, 0]].T) * wa[:, None]; off = off * (1 - wa) + np.linalg.norm(pts[i2[:, 0]] - Pt, axis=1) * wa
        far = np.clip(off / (0.25 * reach), 0, 1)[:, None]; own_ = tint - plain; plain = calm(*there.T); plain = plain * (1 - far) + ground(pts, sm[tuple(at.T)][:, :3], Pt, TONE_GROUND * reach) * far      # (... and the skin's plain ground, not what is painted at the stalk's very end: a spot there was drawn out along every ray, a convict surgeonfish's two black dots a comb across its tail, 27 Dec)
        tint = np.clip(plain + own_ * (1 - far) + np.clip(own_.mean(1, keepdims=True), -SCALE_TONE, SCALE_TONE) * far, 0, 255)      # (away from its own place only a scale's light and dark, no mark: read back again a bar on the stalk stood a second time on the tail, a sergeant major's, 25 Dec)
    if fin.get('lobe'): tint = plain = ground(pts, sm[tuple(at.T)][:, :3], Pf[want], LOBE_GROUND * reach)
    # pale skin lends a fin its scales, not its paleness: a yellow fin is yellow to its root (maps.pale_beside), but for a band of the coat that ends on the way (own is read past the foot: a clownfish's orange,
    # from behind the black line, stood in the white in front of it, 25 Dec). Its foot of flesh, laid over the root in the belly's white, stood there as a white kerb
    rr, cc = np.nonzero(want); top = np.zeros(nf, int); np.maximum.at(top, cc, rr); cols = np.unique(cc); s_ = max(nf // 128, 2); ink = np.asarray((under or fin_maps)[0], float)[::-1]
    past = lambda a, b: np.stack([ink[np.minimum(top[cols] + (j + 1) * s_, nf - 1), cols, :3] for j in range(a, b)]).mean(0); even = lambda q: np.stack([gaussian_filter1d(q[:, k], nf / 100, mode='nearest') for k in range(3)], -1); at_c = np.searchsorted(cols, cc)
    far_ = bool(fin.get('lobe')) and not fin.get('rooted'); own_u = even(past(*(LOBE_AT if far_ else (0, 3)))); own = own_u[at_c]; blotch = 0.0; ray_ = past(*(LOBE_AT if far_ else RAYS_AT)); ray_u = np.clip((ray_ + 4) / (even(ray_) + 4), 0.5, 1.6); ray_u = _no_mark(ray_u) if len(bands) else ray_u; ray_ = ray_u[at_c]      # (how much darker or lighter than the fin round it each of its columns is: a ray runs along a column)
    from ..maps import lab_rows, pale_beside
    lin = lambda a: np.where(a <= 10.3, a / 255 / 12.92, ((a / 255 + 0.055) / 1.055) ** 2.4); pale = pale_beside(lab_rows(lin(np.clip(plain, 0, 255))), lab_rows(lin(np.clip(own, 0, 255)))); pale = np.maximum(pale, fin.get('pad', 0.0)) * (_place_in(bands, place[top[cc], cc], place[want]) if len(bands) else 1.0); r_ = np.clip(f_ / (0.3 * ROOT_SKIN[1]), 0, 1); pale = pale * r_ * r_ * (3 - 2 * r_)
    if fin.get('steep'):      # (... and a foot's front stands up steeply out of the skin: by its height alone it was all yellow a thousandth of the body from its edge, one hard line on a trevally's silver flank, 25 Dec. So the fin's colour also comes in along the skin. Not a tail's foot: its free length runs along the skin already, and the skin it wears is read back again half way, past the same corners: a ladder of yellow bits across the root of a snapper's tail, 25 Dec)
        fv = np.asarray(fin['free'], float)[:n1]; edge = V[:n1][fv <= 1e-6]
        if len(edge):
            run = cKDTree(edge); along = run.query(Pf[want])[0] / max(float(run.query(V[:n1])[0].max()), 1e-9); lo_, hi_ = LOBE_OWN if fin.get('lobe') else (0.0, FOOT_RUN)
            if fin.get('lobe'): climb = np.nan_to_num(_on_map(Fs, [uv[q] for q in Fs], V, np.asarray(fin['rise'], float)[:len(V)], nf)[1][want])      # (from the flank 0 up to where the rays come out 1. The way to its nearest edge is longest in the pad's middle: the fin's colour stood there as a lens in a ring of the flank's, 27 Dec)
            r_ = np.clip(((climb if fin.get('lobe') else along) - lo_) / (hi_ - lo_), 0, 1)
            if fin.get('lobe'):      # (a side fin's pad comes into its fin's colour whatever the flank's is: a clownfish's stood on it in the belly's yellow, before an orange fin)
                q_ = lab_rows(lin(np.clip(np.stack([own, plain]).reshape(-1, 3), 0, 255)))[:, 0].reshape(2, -1); q_ = np.clip((q_[0] - q_[1] - LOBE_BLOTCH[0]) / (LOBE_BLOTCH[1] - LOBE_BLOTCH[0]), 0, 1); pale = np.maximum(pale, 1 - q_); blotch = float(np.median(q_))
            pale = pale * r_ * r_ * (3 - 2 * r_)
    pale = pale[:, None]
    q_ = climb if fin.get('lobe') else np.nan_to_num(_on_map(Fs, [uv[q] for q in Fs], V, np.asarray(fin['rise'], float)[:len(V)], nf)[1][want]) if fin.get('flesh') else None
    if q_ is not None: a_, b_ = LOBE_RAYS_FROM if fin.get('lobe') else RAYS_FROM; q_ = np.clip((q_ - a_) / (b_ - a_), 0, 1); own_ray = own * (1 + (ray_ - 1) * (q_ * q_ * (3 - 2 * q_))[:, None])
    else: own_ray = own
    lum = tint @ np.array([0.2126, 0.7152, 0.0722]); tint = tint * (1 - pale) + np.clip(own_ray * np.clip(lum / max(float(np.median(lum)), 1.0), 0.75, 1.15)[:, None], 0, 255) * pale
    if fin.get('lobe'):
        up = _on_map(Fs, [uv[q] for q in Fs], V, np.asarray(fin['rise'], float)[:len(V)], nf)[1][want]; x = np.clip((LOBE_ARC[1] - np.nan_to_num(up)) / (LOBE_ARC[1] - LOBE_ARC[0]), 0, 1); x = x * x * (3 - 2 * x)
        worn = np.clip(1 - along / LOBE_SCALES, 0, 1); worn = (worn * worn * (3 - 2 * worn))[:, None]; tint = tint * (1 - worn) + read(sm)[:, :3] * worn
        tint = _srgb(_lin(tint) * (1 - FOLD[0] * np.exp(-(along / FOLD[1]) ** 2))[:, None])
    W = np.zeros((nf, nf)); W[want] = x; out = [np.array(m, float)[::-1].copy() for m in fin_maps]; S = [np.asarray(m, float)[::-1] for m in skin_maps]; w = x[:, None]
    for m, u in zip(out, under or ()): m[want] = np.asarray(u, float)[::-1][want]
    base = out[0][want][:, :3]
    if fin.get('sheet') is not None:      # (... and below the sheet's own root, where no part of it stands beside the foot, from the skin under it, seen from the side too: left with the sheet's paint from its place on the map, a moorish idol's white line stood there a second time, a line's breadth ahead, with yellow and black crumbs in it, 27 Dec)
        side = pts[:, 2] * np.sign(np.median(place[want][:, 2]) or 1.0) >= -1e-9; flat_ = np.nonzero(side)[0] if side.sum() > 3 else np.arange(len(pts)); under_ = at[flat_[cKDTree(pts[flat_][:, :2]).query(place[want][:, :2])[1]]]
        base = painted_where_it_stands(fin['sheet'], place[want], ink, sm[tuple(under_.T)][:, :3] if len(bands) else base)
    if fin.get('flesh'): base = base * (1 - pale) + own_ray * pale      # (under a foot's upper edge lies the root of its fin's own map, still pale from the join it was painted for: a silver band stood between a trevally's yellow foot and its yellow fin, 25 Dec)
    out[0][want, :3] = pigments(base, tint, w); solid = W
    if fin.get('flesh'):      # (and past the foot, where the fin's own map has its rays come up little by little, what they lack there: without it a smooth band stood between the foot and the fin)
        n_ = (LOBE_AT if far_ else RAYS_AT)[1] * s_; r1 = top[cols][:, None] + np.arange(1, n_ + 1); c1 = np.repeat(cols[:, None], n_, 1); in_ = r1 < nf; k_ = (1 - np.arange(1, n_ + 1) / n_)[None, :, None]; was = ink[np.minimum(r1, nf - 1), c1, :3]; new = was * ray_u[:, None] ** k_
        if far_: k_ = k_ * k_ * (3 - 2 * k_) * (1 - blotch); new = new * (1 - k_) + (own_u * ray_u)[:, None] * k_
        out[0][r1[in_], c1[in_], :3] = np.clip(new[in_], 0, 255)
    if fin.get('flesh'):      # (a foot of flesh is solid, whatever it wears, and thins out into the web's own film: it stopped being solid at its upper edge, one straight line across the snapper's rays, 24 Dec.)
        up = _on_map(Fs, [uv[q] for q in Fs], V, np.asarray(fin['rise'], float)[:len(V)], nf)[1]; up = np.where(np.isfinite(up), np.clip((np.nan_to_num(up) - fin['flesh']) / (1 - fin['flesh']), 0, 1), 1); solid = np.maximum(W, 1 - up * up * (3 - 2 * up))
    if out[0].shape[-1] == 4:
        web = out[0][want][:, 3]; web = float(np.median(web[web > 64])) if (web > 64).any() else 255.0; out[0][..., 3] += (255 - out[0][..., 3]) * solid
        if fin.get('flesh'): out[0][want, 3] = np.maximum(out[0][want, 3], web * np.clip(2 * firm, 0, 1))      # (never thinner than its fin's web: a foot stands out past the fin's own front ray, where the map has nothing, and once it no longer wore the skin there a pinhole stood in the sergeant major's belly fins, a black dot, 27 Dec)
    shine = read(S[2])[:, :out[2].shape[-1]]; much = np.repeat(w, shine.shape[1], 1)
    if fin.get('lobe') and much.shape[1] > 2: shine[:, 2:3] *= LOBE_DULL
    if much.shape[1] > 2: much[:, 2:3] *= 1 - pale      # (where the root wears the fin's own colour it is no mirror either: under the flank's silver a trevally's yellow side fin began in a grey-green stump, both blind judges, 25 Dec)
    out[2][want] = out[2][want] * (1 - much) + shine * much
    # the scales' relief, turned from the skin's map into the fin's: the same slope in space, read along the fin map's own two ways
    (sx, sy), (fx, fy) = _frame(Ps, tuple(here.T)), _frame(Pf, np.nonzero(want)); m = read(S[1])[:, :3] / 127.5 - 1; g = m[:, :1] * sx + m[:, 1:2] * sy; lay = lambda g: np.stack([(g * fx).sum(-1), (g * fy).sum(-1)], -1); flat = lay(g)
    if more is not None:
        def slope(P_, i_, read_): (ax, ay), (bx, by) = _frame(Ps, tuple(at[i_[:, 0]].T)), _frame(P_, np.nonzero(want)); m_ = read_(S[1])[:, :3] / 127.5 - 1; g_ = m_[:, :1] * ax + m_[:, 1:2] * ay; return np.stack([(g_ * bx).sum(-1), (g_ * by).sum(-1)], -1)
        flat = slope(Pf, i, read1) * (1 - wa)[:, None] + slope(Pa, i2, read2) * wa[:, None]
    t = np.c_[flat, np.maximum(m[:, 2], 0.05)]
    if fin.get('lobe'): t = np.array([[0.0, 0.0, 1.0]]) * (1 - worn) + t * worn; w = w * (1 - LOBE_RAYS * (1 - worn))
    v = out[1][want][:, :3] / 127.5 - 1; v = v * (1 - w) + t * w; v /= np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9); out[1][want] = (v + 1) * 127.5
    if fin.get('flesh') and not fin.get('lobe') and fin.get('tone') is None: out[0][..., :3] = foot_ends(out[0][..., :3], want)
    from ..maps import dilate
    return [dilate(m_, np.isfinite(fr), 2)[::-1] for m_ in out], W[::-1]      # (two texels past the sheet's own edge take the same: the picture is read smoothly there)
