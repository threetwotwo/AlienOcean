"""The interior material slot (bpy): every cage face tagged 'cavity' (mouth cavity, throat, pharynx dome) or 'gill' (gill passages)
goes on its own material, named 'interior' (engine contract), with its own textures, so the engine can shade the inside of the mouth
apart from the skin (wet, no scales, no coat).

Its maps come from the cage itself, not from paint:
  AO          Cycles ambient occlusion of the body mesh on itself: the throat and the passages darken with depth because the
              mouth's own walls hide the sky from them
  base colour tissue by tag: mouth lining (buccal mucosa) on the cavity, grading along each gill passage from the lining at the
              slit to gill-filament red where it opens into the cavity (the gill arches sit there)
  ORM         R = AO, G = roughness of wet mucosa, B = 0
  The base colour carries the AO too (structure rule in setup): the inside of the head is lit only through the mouth, whatever the
  engine's shadows resolve
  Tissue colours come from the record (paint.mouth, paint.gill, paint.teeth; record.py names the defaults), carried in cage.json mouth_paint.
  A strip of tooth ivory runs up the map's left border, outside the island (TOOTH_PX): the teeth (cage/teeth.py) use this slot too
"""
import os
import numpy as np
import bpy
from creature_maker.cage.near_mouth import tongue_seen

TOOTH_PX = 5                    # the ivory strip's width, texels (the island's border is 2 % of the map: 10 texels at 512)
NEAR_TOOTH = (0.078, 0.40, 0.10)     # DEFAULT: the near level's own tooth patch: its width (share of a half of the near map), the v of a tooth's foot, and how much v a tooth is high. A picture's dots are averaged over as much of
                                # the map as a dot covers, the same both ways: drawn up all 490 texels of a strip 5 wide, a tooth 15 dots high took in 30 texels each way, and was gum pink with a pale tip (snapper, 28 Dec)
GUM_IN = 0.35                   # DEFAULT: at the gum a tooth's colour is this much of the lining's, all ivory from a fifth of its height up (a third: its foot was lost in the gum and what was left stood there as a needle)
TOOTH_ROOT = 0.80               # DEFAULT: ... and of the tip's light it has this much
ROUGH_WET = 0.35                # DEFAULT: wet mucosa, rougher than the eye, smoother than skin
GILL_FOOT = (0.065, 0.11)      # DEFAULT (SL from the gill slit's low end): the fold is skin up to here, gill from there
INNER = ('cavity', 'gill')
# Structure rule: skin turns in round a rim. The underside of a gill cover's margin, the body lip tucked under it and the
# roll of a lip are skin (pigmented epidermis); the lining's own tissue starts further in. A lining coloured mucosa pink
# and shaded with the passage's occlusion right from the rim showed through every opening that is a lens at rest: a pink
# line along the closed mouth and along the belly's silhouette under the gill cover, a black sliver under the cover
# (export r6). So within RIM_SKIN of a rim (along the lining) the lining carries its rim's skin colour and no occlusion
# of its own, and by RIM_FADE it has gone over to its tissue.
AO_SAMPLES = 128                # DEFAULT: rays per texel of the linings' occlusion bake
AO_SMOOTH = 1.5                 # DEFAULT (texels): the occlusion map is smoothed over this radius inside the island
SLIT_RINGS = (1.0, 1.0, 1.0, 0.5)  # DEFAULT: the mouth's first rings (lips inward) seen through the closed lips' gap take their ring's
                                # mean occlusion with these weights (see setup)
RIM_SKIN = 0.006                # DEFAULT (SL): the slit's first passage row lies 0.47-0.52 % SL in from the flap edge and the lip (cage/gill.py):
                                # what can be seen through the closed lens. A lip's roll is one lip thickness (0.3 % SL)
MOUTH_SKIN = (0.30, 0.55)        # DEFAULT: the lip's skin runs on in to here, in rings of the mouth's lining (the near level lays its gutter at 0.5 and its gum at 1: cage/near_mouth.py), and is the mouth's own tissue from there
MOUTH_ROSE = (1.50, 0.63, 0.90) # DEFAULT, measured in the garden's light (28 Dec): what the tissue's colour is painted as, to look like it: in there the light is the water's, 0.42 : 0.53 : 0.34 (a pale rose painted as such was a grey-green gum, a redder one brown)
TOOTH_WARM = (1.16, 0.90, 1.05)  # DEFAULT: ... and the teeth, for the same light. (Blue at 1.30 was set for the records' old yellow ivory; the style has since given every fish a near white one, and with it teeth came out lilac; at .80 they were olive, 2 Jan)
MOUTH_LIGHT = 0.60              # DEFAULT: the light that comes in by an open mouth: at a depth of this x the mouth's half width half of it is left, a tenth at three times that (the opening's share of what a point in there sees)
TONGUE_PALE = (0.55, 0.66)     # DEFAULT, ESTIMATE from photos of living mouths: the tongue is so far from the floor's red toward its own pale tone, which is that red to this power
TONGUE_LIGHT = (0.55, 0.50, 0.45)      # DEFAULT: ... stands so much more in the light than the floor it lies on, and takes this much of it from the furrow beside it; and it rises out of the depth's dark: so much of the way (as a power) back to the light at the lips. By the first alone it was lost in a deep mouth (snapper, bluefin trevally) and stood well in the clownfish's shallow one
MOUTH_HIGH = 1.2                # DEFAULT: ... and a jaw opens at most this x its own length high
MOUTH_DARK = 0.035              # DEFAULT: ... and the least, in the throat: near black (living mouths beside ours, 28 Dec)
AO_FLOOR = 0.05                 # DEFAULT: the least open sky the linings are given (an 8-bit texel darker than what comes of it has no hue left to keep, EX10)
RIM_FADE = 0.014                # DEFAULT (SL): tissue colour from here in (the second passage row)


def rim_blend(C, V, out):
    """per vertex: (share of its own tissue 0..1, the skin colour (linear RGB) of the rim it is nearest to along the lining).
    Rim vertices are the ones shared by a skin face and an interior face; distance runs along the interior's edges."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import dijkstra
    from PIL import Image
    nv = len(V); inner = [t in INNER for t in C['ftag']]
    vin = set(v for f, i in zip(C['faces'], inner) if i for v in f); vsk = set(v for f, i in zip(C['faces'], inner) if not i for v in f)
    rim = sorted(vin & vsk); w = np.ones(nv); col = np.zeros((nv, 3))
    if not rim: return w, col, rim
    img = np.asarray(Image.open(os.path.join(out, 'body_base.png')).convert('RGB'), float) / 255
    img = np.where(img <= 0.04045, img / 12.92, ((img + 0.055) / 1.055) ** 2.4); H, W = img.shape[:2]
    acc = np.zeros((nv, 3)); cnt = np.zeros(nv); rs = set(rim)
    for f, uv, i in zip(C['faces'], C['uv'], inner):
        if i: continue
        for v, (u_, v_) in zip(f, uv):
            if v in rs: acc[v] += img[int(np.clip((1 - v_) * H, 0, H - 1)), int(np.clip(u_ * W, 0, W - 1))]; cnt[v] += 1
    E = set()
    for f, i in zip(C['faces'], inner):
        if i: E |= {tuple(sorted((f[k], f[(k + 1) % len(f)]))) for k in range(len(f))}
    E = np.array(sorted(E)); L = np.linalg.norm(V[E[:, 0]] - V[E[:, 1]], axis=1)
    G = coo_matrix((np.r_[L, L], (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(nv, nv)).tocsr()
    dist, _, src = dijkstra(G, indices=rim, min_only=True, return_predecessors=True)
    ok = np.isfinite(dist); u = np.clip((dist[ok] - RIM_SKIN) / (RIM_FADE - RIM_SKIN), 0, 1)
    w[ok] = u * u * (3 - 2 * u); col[ok] = (acc / np.maximum(cnt, 1)[:, None])[src[ok]]
    return w, col, rim


def mouth_light(C, V):
    """per vertex of the mouth's lining: the share of the light outside that reaches it through the open mouth; 0 off the lining. The mouth is a tube: what a point in it sees of the outside is the opening, and that
    falls with the square of its depth. (Baked at the record's gape everything behind the second ring lay at the bake's floor: one flat grey-brown from the gum to the gullet, a paper bag, 28 Dec.) How big the opening is: its width by how high it opens, and a jaw opens as high as it is
    long (MOUTH_HIGH), so a wide, short mouth lets in less than its width promises: told by the width alone the clownfish's throat stood in full light to its back wall (29 Dec). One value a ring."""
    q = np.zeros(len(V)); rows = C['openings'].get('cavity_rows', [])
    if not rows: return q
    P = [np.asarray(V, float)[np.asarray(r, int)] for r in rows]; c = np.array([p.mean(0) for p in P]); W, H = float(np.ptp(P[0][:, 2])), max(MOUTH_HIGH * float(np.ptp(P[0][:, 0])), float(np.ptp(P[0][:, 1]))); a = MOUTH_LIGHT * 0.5 * float(np.sqrt(W * min(W, H))); deep = 0.0
    for k, r in enumerate(rows):
        if k: deep += float(np.linalg.norm(c[k] - c[k - 1]))
        q[np.asarray(r, int)] = np.maximum(q[np.asarray(r, int)], max(1 / (1 + (deep / a) ** 2), MOUTH_DARK))
    return q


def near_tooth(h):
    """where a point h (0 the gum .. 1 the tip) of a near tooth lies on the near lining's map (across: in the patch's middle, and left of 0.0185, where the game's shader tells a tooth from the lining on either map)"""
    return 0.218 * NEAR_TOOTH[0], NEAR_TOOTH[1] + NEAR_TOOTH[2] * min(max(float(h), 0.0), 1.0)


def own_from(C):
    """how far along the lining's map (u) the mouth is its own tissue: its first rings carry the lip's skin (MOUTH_SKIN); None: a cage that has no such rings"""
    rows = ((C or {}).get('openings') or {}).get('cavity_rows') or []
    if len(rows) < 2: return None
    a, b = (set(r) for r in rows[:2]); u = ([], [])
    for f, t, q in zip(C['faces'], C['ftag'], C['uv']):
        if t == 'cavity':
            for v, p in zip(f, q):
                if v in a: u[0].append(p[0])
                elif v in b: u[1].append(p[0])
    if not u[0] or not u[1]: return None
    lo, hi = island_box(C); return float(0.02 + 0.96 * (np.mean(u[0]) + MOUTH_SKIN[1] * (np.mean(u[1]) - np.mean(u[0])) - lo[0]) / (hi[0] - lo[0]))


def near_lining(base, orm, NR, mouth, C=None):
    """the lining's maps (as their files hold them) for the near level -> (colour, occlusion/roughness, the near mesh's texture places). The plain level gives the mouth, lip to gullet, 60 texels of a map it shares with the gill
    passages: 3 between the gum and the tongue's tip, so whatever is painted there has a front like a torn brush (snapper wide open, 28 Dec). Here the map is twice as wide: the plain one on the left, moved aside for the teeth's patch at the very edge, and on the right the
    mouth's strip alone, drawn out over the whole half. On it lies the tongue (cage/near_mouth.py tongue: the near level alone has it as a form), by where the points of this level's own lining lie to it: paler than the floor
    (mouth: the record's colour of it), more in the light, shade in the furrow beside it."""
    from creature_maker.maps import raster, dilate
    base, orm = np.asarray(base, float)[..., :3], np.asarray(orm, float)[..., :3]; n, w = base.shape[:2]; mine = [k for k, t in enumerate(NR['tags']) if t == 'cavity']; m = int(round(NEAR_TOOTH[0] * w)); half = [[((m / w + u * (1 - m / w)) / 2, v) for u, v in f] for f in NR['uv']]
    x = np.clip((np.arange(w - m) + 0.5) / (w - m) * w - 0.5, 0, w - 1); i = np.minimum(np.floor(x).astype(int), w - 2); t = (x - i)[None, :, None]; aside = lambda A: A[:, i] * (1 - t) + A[:, i + 1] * t
    h = np.clip((1 - (np.arange(n) + 0.5) / n - NEAR_TOOTH[1]) / NEAR_TOOTH[2], 0, 1); y = np.clip(((1 - h) * n - 0.5).round().astype(int), 0, n - 1)      # (the plain map's strip, foot to tip, set into the patch)
    left = lambda A: np.concatenate([np.repeat(A[y, TOOTH_PX // 2][:, None], m, 1), aside(A)], 1); plain, plain_o = left(base), left(orm)
    if not mine: return np.concatenate([plain, base], 1).round().astype(np.uint8), np.concatenate([plain_o, orm], 1).round().astype(np.uint8), half
    U = np.concatenate([np.asarray(NR['uv'][k], float)[:, 0] for k in mine]); u0, u1 = float(U.min()) - 0.5 / w, float(U.max()) + 0.5 / w; own = {k: np.c_[(np.asarray(NR['uv'][k], float)[:, 0] - u0) / (u1 - u0), np.asarray(NR['uv'][k], float)[:, 1]] for k in mine}
    x = (u0 + (np.arange(w) + 0.5) / w * (u1 - u0)) * w - 0.5; i = np.clip(np.floor(x).astype(int), 0, w - 2); t = np.clip(x - i, 0, 1)[None, :, None]; wide = lambda A: A[:, i] * (1 - t) + A[:, i + 1] * t
    c, o = (wide(base) / 255.0) ** 2.2, wide(orm); q = NR['tongue']; tri, tuv = [], []
    first = own_from(C)
    if first is not None:      # (this level's lip has gone over into the mouth's tissue where the lining takes over, cage/near_mouth.py lip_in: skin once more behind it was a hard pale thread round the corner of a wide open mouth, snapper 29 Dec)
        k = int(np.clip(np.ceil((first - u0) / (u1 - u0) * w), 0, w // 8)); c[:, :k] = np.clip(np.asarray(mouth, float) * MOUTH_ROSE, 0, 1)
    for k in mine:
        f = NR['faces'][k]
        if np.isfinite(q[list(f)]).all():
            for j in range(1, len(f) - 1): tri.append([f[m] for m in (0, j, j + 1)]); tuv.append(own[k][[0, j, j + 1]])
    if tri:
        P, _, _, F = raster(tri, tuv, np.c_[np.nan_to_num(q, nan=9.0), np.zeros(len(q))], NR['VN'], n); P = dilate(np.nan_to_num(P, nan=9.0), F >= 0, 3)[::-1]; T, G = tongue_seen(P[..., :2]); rose = np.clip(np.asarray(mouth, float) * MOUTH_ROSE, 0, 1)
        lum = np.median(c, 0).mean(-1); dark = np.clip(lum / max(lum[: w // 3].max(), 1e-4), 0.02, 1)[None]      # (how dark each depth of the mouth is painted, against its lips)
        c = c * (1 + (TONGUE_PALE[0] * T)[..., None] * (rose ** (TONGUE_PALE[1] - 1) - 1)) * ((1 + TONGUE_LIGHT[0] * T) * (1 - TONGUE_LIGHT[1] * G) * dark ** (-TONGUE_LIGHT[2] * T))[..., None]
    for k in mine: half[k] = [(0.5 + 0.5 * a, b) for a, b in own[k]]
    if C is not None and (C.get('openings') or {}).get('gill_rows') and any(t == 'gill' for t in NR['tags']):
        gc, go, place = near_gills(C, base, orm, C['mouth_paint'], (m, w), n); plain[:, m:], plain_o[:, m:] = gc, go
        for k, t in enumerate(NR['tags']):
            if t == 'gill': half[k] = place(NR['uv'][k])
    byte = lambda A: np.clip(A + 0.5, 0, 255).astype(np.uint8)
    return np.concatenate([byte(plain), byte(np.clip(c, 0, 1) ** (1 / 2.2) * 255)], 1), np.concatenate([byte(plain_o), byte(o)], 1), half


def bounced(ao, albedo):
    """light left in a cavity whose walls light each other, per channel (Jimenez et al. 2016, Practical Realtime Strategies for
    Accurate Indirect Occlusion, eq. 'multi-bounce'): one-bounce occlusion alone turns pale flesh to dull brown, and the light that
    goes round between the walls takes their colour.
    Structure rule: this light is given once. The base colour and the occlusion map are multiplied by every engine (the lining takes
    ambient light only), so each carries a share (the map sqrt(ao), the colour the rest). Up to 0.7 both carried all of it: the throat
    was ao squared, 0.02 of the lining's colour, the same brown-black tube on every species."""
    a, b, c = 2.0404 * albedo - 0.3324, -4.7951 * albedo + 0.6417, 2.7552 * albedo + 0.6903; x = ao[..., None]
    return np.maximum(x, ((x * a + b) * x + c) * x)


def island_box(C):
    U = np.array([uv for f, t, u in zip(C['faces'], C['ftag'], C['uv']) if t in INNER for uv in u])
    lo, hi = U.min(0), U.max(0); return lo, hi


GILL_ARCHES = 3                 # DEFAULT: arches that show behind a lifted cover (a bony fish has four a side; the last hides behind the others)
GILL_COMB = 34                  # DEFAULT, ESTIMATE from photos: filaments along an arch, as many as the map can draw
GILL_SPAN = (0.10, 0.80)        # DEFAULT: the arches stand over this stretch of the passage (0 the slit, 1 the hole in the throat's wall)
GILL_DEEP, GILL_TIP = 0.30, 1.45    # DEFAULT: the red between two arches, and at a filament's lit tip, times the record's


def gill_place(C, nv):
    """per vertex of the gill passages: (depth 0 at the slit .. 1 at the throat's wall, place along the slit 0..1, 1 = on a passage)."""
    q = np.zeros((nv, 3))
    for rows in C['openings'].get('gill_rows', []):
        n = max(len(rows) - 1, 1); h = max(len(rows[0]) // 2, 1)
        for r, row in enumerate(rows):
            for m, v in enumerate(row): q[v] = (r / n, (m if m <= h else len(row) - m) / h, 1.0)
    return q


def gills(q, red):
    """the gills themselves: crescents one behind another along the slit, each a comb of filaments, blood red, dark in the gaps between and
    lit at the filaments' tips. (One flat red over the whole passage read as a brown hole behind an open cover, 22 Dec.) q as gill_place, a texel."""
    s = (q[..., 0] - GILL_SPAN[0]) / (GILL_SPAN[1] - GILL_SPAN[0]) * GILL_ARCHES; k = np.floor(s); p = np.clip(s - k, 0, 1)      # p: across one arch, its tips toward the slit
    ends = np.clip(np.minimum(q[..., 1], 1 - q[..., 1]) / 0.08, 0, 1); body = np.clip(p / 0.12, 0, 1) * np.clip((1 - p) / 0.35, 0, 1)
    comb = 0.5 + 0.5 * np.cos(2 * np.pi * (q[..., 1] * GILL_COMB + 0.5 * (k % 2) + 0.25 * np.sin(3 * q[..., 1] + k)))
    v = GILL_DEEP + body * (0.75 + 0.25 * comb) * (1 - GILL_DEEP) + (GILL_TIP - 1) * np.exp(-((p - 0.2) / 0.12) ** 2) * comb
    v = np.where((s < 0) | (s >= GILL_ARCHES), GILL_DEEP, v); v = GILL_DEEP + (v - GILL_DEEP) * ends
    return red * v[..., None]


GILL_SHEETS = (0.10, 0.22, 0.36, 0.54, 0.90)      # DEFAULT, ESTIMATE from photos of lifted covers: seen from outside the gills lie one under another like the leaves of a book; of those that lie behind only the tips' edge shows, of the
                                       # foremost its whole sheet of filaments. Where each begins on the way from the slit (0) to the hole in the throat's wall (1), and where the last ends
GILL_FINE = 110                 # DEFAULT, ESTIMATE from photos: filaments a gill shows along the slit, on the near level's own map
GILL_LEAF = (0.34, 0.020, 0.42)    # DEFAULT: how dark the groove between two filaments is, how unlike they are in length (share of the way in), and how much of the red a tip loses: thin, it lets light through
GILL_SHADE = (0.10, 0.34, 0.34)    # DEFAULT: the light under the edge of the gill above, over this share of a sheet; and what is left of it at the foremost gill's root
COVER_PEARL = (0.86, 0.46, 0.43)   # DEFAULT, ESTIMATE from photos (linear): a cover's inner side is a thin pale rose skin over bone, no coat ...
COVER_OWN = 0.5                    # DEFAULT: ... and so much of the fish's own colour at the cover's edge shines through it (one beige for all was a plaster on a green wrasse and in a clownfish's white band: a blind critic, 29 Dec)
COVER_IN = (0.05, 0.22, 0.42)      # DEFAULT: ... from here to here on the way in from its edge the coat gives way to it; and what is left of its light where the gills hide it
COVER_GILL = (0.36, 0.50, 0.66, 0.90)      # DEFAULT, ESTIMATE from photos (as GILL_SHEETS, seen from the cover's side): ... for the gills fill the room under a cover: past a hand's breadth of rose skin their tips come toward one, and from there in it is they one sees (the pocket is an empty bag here: its
                                       # whole wall in rose was a plaster over the moon wrasse's slit)
GILL_AIR = 0.75                # DEFAULT, ESTIMATE: ... and of the light round the fish so much reaches the gills under a cover that stands wide open
NEAR_GILL = 0.02                # DEFAULT: the bare margin round each of the two strips of the near map (share of its half)


def leaves(d, y, red, seed=3, sheets=GILL_SHEETS):
    """the gills as a close look has them (d the way in from the slit 0..1, y the place along it 0..1; linear light) -> (colour, 1 = gill). Each filament is a round thread across its sheet, from its root to a tip of its own length; their tips make
    one soft, uneven edge, pale where the light comes through, and lay a shade on the sheet below. sheets: where each begins, and where the last ends. gills() above says the same in the few texels the plain levels have."""
    d, y = np.asarray(d, float), np.asarray(y, float); red = np.asarray(red, float); rng = np.random.default_rng(seed); n = GILL_FINE; ss = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1)); v = np.full(d.shape, 0.45); tip = np.zeros(d.shape); on = np.zeros(d.shape); lit = np.ones(d.shape)
    for k in range(len(sheets) - 1):      # from the hindmost, that lies lowest, to the foremost
        a, b = sheets[k], sheets[k + 1]; w = b - a; off = 0.37 * k; bow = 0.10 * w * np.sin(np.pi * y) ; j = y * n + off + 0.5 * np.sin(5 * y + 2 * k) + 0.35 * (d - a) / w * np.sin(9 * y + k); i = np.floor(j).astype(int); f = j - i
        l = rng.random(n + 8); l = 0.5 * l + 0.5 * np.interp(np.arange(n + 8), np.arange(0, n + 9, 4), rng.random(len(np.arange(0, n + 9, 4)))); e = a - bow + GILL_LEAF[1] * l[np.clip(i, 0, n + 7)] + 0.25 * GILL_LEAF[1] * (2 * f - 1) ** 4      # (rounded tips)
        px = max(abs(float(np.median(np.diff(d, axis=1)))) if d.ndim > 1 and d.shape[1] > 1 else 0.01, 0.004); here = ss((d - e) / (1.5 * px)); s = np.clip((d - e) / w, 0, 1); lit = lit * (1 - (1 - GILL_SHADE[0]) * np.exp(-np.maximum(e - d, 0) / (GILL_SHADE[1] * w)) * (d < e + px))
        groove = 1 - GILL_LEAF[0] * (np.abs(2 * f - 1) ** 3) * (0.75 + 0.5 * rng.random(n + 8)[np.clip(i, 0, n + 7)]); body = groove * (1 - (1 - GILL_SHADE[2]) * ss((s - 0.35) / 0.65)) * (0.86 + 0.22 * rng.random(n + 8)[np.clip(i, 0, n + 7)])
        v = (1 - here) * v + here * body; tip = (1 - here) * tip + here * np.exp(-s / 0.14); on = np.maximum(on, here); lit = np.where(d >= e, 1.0, lit)
    ends = ss(np.minimum(y, 1 - y) / 0.07); past = 1 - ss((d - sheets[-1]) / 0.08); light = v * (0.35 + 0.65 * ends) * past + (1 - past) * 0.12
    pale = red ** (1 - GILL_LEAF[2]) ; col = red * (1 - tip[..., None]) + pale * tip[..., None]
    return col * (light * np.where(on > 0, 1.0, 1.0))[..., None] * lit[..., None] ** 0.5, on


def near_gills(C, base, orm, paint, box, n):
    """the gill passages' own two strips of the near map -> (colour as its file holds it, occlusion/roughness, texture place of a plain one). A lifted cover showed the plain map's passage, 12 texels of red across and the coat's own colours down the inside of the cover, where
    life has red combs and a pale rose skin (29 Dec; Gary: "Do we need gills or something cheap that looks like gills"). Same points, same map: the plain half's mouth, which this level does not use, makes the room.
    paint: the record's mouth colours; box: (first, last) column of the room, in texels of a map n high."""
    from creature_maker.maps import raster, dilate
    lo, hi = island_box(C); mg = 0.02; own = lambda uv: mg + (1 - 2 * mg) * (np.asarray(uv, float) - lo) / (hi - lo); w = base.shape[1]; R = C['openings'].get('gill_rows') or []; Q = gill_place(C, len(C['P']) if 'P' in C else 1 + max(max(f) for f in C['faces'])); where = {}; side = np.zeros(len(Q))
    for k, rows in enumerate(R):
        h = max(len(rows[0]) // 2, 1)
        for row in rows:
            for m_, v in enumerate(row): where[v] = k; side[v] = 1.0 if m_ < h and m_ > 0 else 0.0 if m_ > h else 0.5
    wide = (box[1] - box[0]) // max(len(R), 1); col = np.zeros((n, box[1] - box[0], 3)); out = np.zeros((n, box[1] - box[0], 3)); span = []; red, mouth = np.asarray(paint['gill'], float), np.asarray(paint['mouth'], float); ss = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
    for k in range(len(R)):
        mine = [i for i, t in enumerate(C['ftag']) if t == 'gill' and where.get(C['faces'][i][0]) == k]; uv = [own(C['uv'][i]) for i in mine]; A = np.concatenate(uv); u0, u1 = float(A[:, 0].min()), float(A[:, 0].max()); g = NEAR_GILL; to = lambda q: np.c_[g + (1 - 2 * g) * (q[:, 0] - u0) / (u1 - u0), q[:, 1]]; span.append((u0, u1))
        P, _, _, F = raster([C['faces'][i] for i in mine], [to(q) for q in uv], np.c_[Q[:, 0], Q[:, 1], side], np.ones((len(Q), 3)), n); P = dilate(np.nan_to_num(P), F >= 0, 10)[::-1]; F_ = dilate((F >= 0).astype(float)[..., None], F >= 0, 10)[::-1][..., 0]
        x = ((u0 + ((np.arange(n) + 0.5) / n - g) / (1 - 2 * g) * (u1 - u0)) * w - 0.5); i = np.clip(np.floor(x).astype(int), 0, w - 2); t = np.clip(x - i, 0, 1)[None, :, None]; c = ((base[:, i] * (1 - t) + base[:, i + 1] * t) / 255.0) ** 2.2; o = orm[:, i] * (1 - t) + orm[:, i + 1] * t
        d, y, cover = P[..., 0], P[..., 1], ss((P[..., 2] - 0.25) / 0.5); G, on = leaves(d, y, red); edge_ = (d > 0.005) & (d < 0.05) & (cover > 0.5) & (F_ > 0); own_ = np.array([c[q, m_].mean(0) if m_.any() else [np.nan] * 3 for q, m_ in enumerate(edge_)]); has = np.where(np.isfinite(own_[:, 0]))[0]
        own_ = np.stack([np.convolve(np.pad(np.interp(np.arange(n), has, own_[has, q]), n // 24, mode='edge'), np.ones(2 * (n // 24) + 1) / (2 * (n // 24) + 1), 'valid') for q in range(3)], 1) if len(has) else np.tile(np.asarray(COVER_PEARL), (n, 1))      # the coat along the cover's edge, evened out: one tint, no stripes
        pearl = ((1 - COVER_OWN) * np.asarray(COVER_PEARL) + COVER_OWN * own_[:, None]) * (1 - (1 - COVER_IN[2]) * ss((d - 0.08) / 0.28))[..., None]; pearl = pearl * (1 - 0.10 * (0.5 + 0.5 * np.cos(2 * np.pi * (y * 9 + 0.6 * np.sin(4 * y)))) * ss(d / 0.3))[..., None]
        rim = (1 - ss((d - COVER_IN[0]) / (COVER_IN[1] - COVER_IN[0])))[..., None]; body = (1 - ss((d - 0.02) / 0.07))[..., None]
        G2, on2 = leaves(d, y, red, 5, COVER_GILL); near_ = np.exp(-np.maximum(COVER_GILL[0] - d, 0) / 0.05)[..., None]; pearl = (1 - on2[..., None]) * pearl * (1 - 0.35 * near_) + on2[..., None] * G2
        a = cover[..., None] * (rim * c + (1 - rim) * pearl) + (1 - cover[..., None]) * (body * c + (1 - body) * G); a = np.where(F_[..., None] > 0, a, c)
        o[..., 0] = np.maximum(o[..., 0], np.where(F_ > 0, 255 * GILL_AIR * (1 - 0.6 * ss((d - 0.45) / 0.4)), 0))      # (the plain map's shade was baked with the cover down: it left a fifth of the light on the foremost comb. How far the cover stands open is the engine's to say)
        s = slice(k * wide, (k + 1) * wide); e = np.linspace(0, n, wide + 1); pick = np.clip(((np.arange(4 * wide) + 0.5) / (4 * wide) * n).astype(int), 0, n - 1); sq = lambda M: M[:, pick].reshape(n, wide, 4, 3).mean(2); col[:, s] = sq(a); out[:, s] = sq(o)
    W = 2 * w
    def place(uv):      # plain texture place -> the near map's
        u = np.asarray(uv, float); k = int(np.argmin([abs(u[:, 0].mean() - 0.5 * (a + b)) for a, b in span])); a, b = span[k]
        return [((box[0] + wide * (k + NEAR_GILL + (1 - 2 * NEAR_GILL) * (x - a) / (b - a))) / W, float(v)) for x, v in u]
    return np.clip(col, 0, 1) ** (1 / 2.2) * 255, out, place


VILLI_WIDE = 0.8               # DEFAULT, ESTIMATE: a villiform band (record teeth row, crown 'villiform') is this many lining rows wide (one: about 0.5 % SL): the strip
                               # of sandpaper along the gum of a sweeper, a soldierfish, a flashlight fish
BAND_RAGGED = 0.35             # DEFAULT, ESTIMATE: a villiform band's edges wander by up to this share of a lining row
BAND_IVORY = 0.40              # DEFAULT, ESTIMATE: ... its ivory over the lining: minute teeth with the gum's flesh between them
BAND_FROM = 0.85               # DEFAULT: ... and it starts here, in lining rows from the lips (row 1 is the gum's edge, where single teeth stand)


def band_place(C, nv):
    """per vertex of the mouth's first rows: (row / 4, place along the jaw 0 tip .. 1 corner, 1 = upper jaw), and whether it is one."""
    q = np.zeros((nv, 3)); O = C['openings']; jr = O['jr']; rows = O['cavity_rows'][:5]; n0 = len(rows[0]); on = np.zeros(nv, bool)
    for k, row in enumerate(rows):
        n = len(row); j_ = jr * n / n0
        for c, v in enumerate(row):
            m = min(c, n - c); up = m <= j_; q[v] = (k / 4, m / j_ if up else (n / 2 - m) / max(n / 2 - j_, 1e-9), float(up)); on[v] = True
    return q, on


def tooth_band(q, spans):
    """share of ivory at a texel (q as band_place, ... x 3): a strip of sandpaper along the gum, grained tooth by tooth, thinning out at its ends"""
    k = 4 * q[..., 0]; t = q[..., 1]; rng = np.random.default_rng(7); out = np.zeros(k.shape); grain = rng.random(k.shape)
    wander = BAND_RAGGED * np.sin(41 * t + 2 * np.sin(17 * t)); ramp = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
    for up, S in ((True, spans.get('up') or []), (False, spans.get('lo') or [])):
        for a, b in S:
            e = ramp((b - t) / 0.12) * (ramp((t - a) / 0.05) if a > 0.06 else 1.0)
            w = ramp((k - BAND_FROM) / 0.25) * ramp((BAND_FROM + VILLI_WIDE * (0.5 + 0.5 * e) + 0.3 * wander - k) / 0.35) * e
            out = np.maximum(out, np.where((q[..., 2] > 0.5) == up, w, 0))
    return BAND_IVORY * out * (0.7 + 0.3 * grain)


def tissue(C, nv):
    """per vertex: 0 = mucosa, 1 = gill red. Gill passage rows: row 0 is the slit (lining), the last row the hole in the cavity wall."""
    t = np.zeros(nv)
    for rows in C['openings'].get('gill_rows', []):
        n = len(rows) - 1
        for r, row in enumerate(rows):
            # Structure rule: the filaments hang in the passage between its two ends; the hole's own rim in the pharynx wall is
            # the wall's lining (gill rakers, mucosa). Red run right out to that rim made the rim's edge-on faces, seen straight
            # down the open mouth and lit by the mouth's light, a hard red sliver on the passage opening (export r11)
            s_ = r / max(n, 1); t_ = (4 * s_ * (1 - s_)) ** 1.5 if s_ > 0.5 else min(1.0, s_ / GILL_SPAN[0])
            for v in row: t[v] = max(t[v], t_)
    skin = set(v for f, tg in zip(C['faces'], C['ftag']) if tg not in INNER for v in f)
    for v in skin: t[v] = 0.0                                       # the lip roll and the slit lip are skin-side: lining colour
    return t


def slot(body, C):
    """puts every interior face on its own material slot, with a throwaway bake target, and returns (slot index, that material).
    Called before the skin is baked: Blender bakes every face of the object into its material's active image, and the interior
    island lies over the skin islands in 0-1 UV space (it belongs to another texture), so on one shared material the cavity and
    passage faces baked the form from the inside straight over the cheek, throat and tail-root texels of the skin maps."""
    me = body.data; idx = len(me.materials); inner = np.array([t in INNER for t in C['ftag']])
    dummy = bpy.data.images.new('bake_dummy', 8, 8); skip = bpy.data.materials.new('bake_skip'); skip.use_nodes = True
    tn = skip.node_tree.nodes.new('ShaderNodeTexImage'); tn.image = dummy; skip.node_tree.nodes.active = tn
    me.materials.append(skip)
    for p in me.polygons:
        if inner[p.index]: p.material_index = idx
    return idx, skip


def setup(body, body_m, C, out, idx, skip, res=512, V=None, open_co=None, flare_co=None):
    """remaps the interior UV island to fill its own texture, bakes its maps and returns (slot index, stats). idx and skip come
    from slot()."""
    me = body.data
    inner = np.array([t in INNER for t in C['ftag']])
    lo, hi = island_box(C); asp = (hi[0] - lo[0]) / max(hi[1] - lo[1], 1e-9)
    W = res; H = int(2 ** round(np.log2(max(64, res / max(asp, 1e-3))))) if asp > 1 else res
    if asp < 1: W = int(2 ** round(np.log2(max(64, res * asp))))
    m = 0.02; uvl = me.uv_layers['UV0']
    for p in me.polygons:
        if inner[p.index]:
            for li in p.loop_indices:
                u, v = uvl.data[li].uv; uvl.data[li].uv = (m + (1 - 2 * m) * (u - lo[0]) / (hi[0] - lo[0]), m + (1 - 2 * m) * (v - lo[1]) / (hi[1] - lo[1]))
    # bake materials: the body slot gets the throwaway target so the skin maps already in memory are never overwritten
    tmp = bpy.data.materials.new('interior_bake'); tmp.use_nodes = True; nt = tmp.node_tree
    at = nt.nodes.new('ShaderNodeAttribute'); at.attribute_name = 'tissue'; at.attribute_type = 'GEOMETRY'
    em = nt.nodes.new('ShaderNodeEmission'); nt.links.new(at.outputs['Color'], em.inputs['Color'])
    outn = nt.nodes['Material Output']; nt.links.new(em.outputs['Emission'], outn.inputs['Surface'])
    MUCOSA, GILL_RED, IVORY = (np.array(C['mouth_paint'][k]) for k in ('mouth', 'gill', 'teeth'))
    t = tissue(C, len(me.vertices)); col = (1 - t)[:, None] * MUCOSA + t[:, None] * GILL_RED
    plant = os.environ.get('CREATURE_PLANT_BAKE_FAULT', '') == 'lining_pink_at_rim'      # tests only: the fault back, to show EX9 catches it
    rw, rcol, rim = rim_blend(C, np.asarray(V, float), out) if V is not None and not plant else (np.ones(len(col)), col, [])
    # Structure rule: round the mouth the lining turns from the lip's skin to mucosa at the same depth all the way round (one band
    # per ring of the cavity). Measured along the lining's edges the depth zigzags from column to column, so the skin-to-mucosa
    # edge did too, and through the closed lips' gap it showed as broken pale, pink and dark specks along the mouth (export
    # r9-r11). Each mouth ring takes its mean share.
    if not plant and V is not None:
        for r in C['openings']['cavity_rows']: rw[r] = rw[r].mean()
        # ... and behind a gill cover the body's lip is one skin fold thick: its first passage row is gill already, where the cover's own lining
        # stays skin. (Skin to RIM_FADE on both, a lifted cover showed a brown groove in the coat's colours and no gills, 23 Dec)
        # ... but not at the slit's low, forward foot: the cover is hinged above and hardly lifts there, and the fold shut under it showed a violet
        # thread along the trevally's throat (23 Dec)
        for rows_ in C['openings'].get('gill_rows', []):
            h_ = len(rows_[0]) // 2; b_ = np.array(rows_[1][h_ + 1:]); P_ = np.asarray(V, float); foot = P_[rows_[0]][P_[rows_[0], 0].argmin()]
            q_ = np.clip((np.linalg.norm(P_[b_] - foot, axis=1) - GILL_FOOT[0]) / (GILL_FOOT[1] - GILL_FOOT[0]), 0, 1); rw[b_] = np.maximum(rw[b_], q_ * q_ * (3 - 2 * q_))
    col = rw[:, None] * col + (1 - rw)[:, None] * rcol
    # Structure rule: the mouth's wall is mucosa all over; gill red belongs to the passage behind the hole in that wall. The
    # tissue is therefore set per face corner: a cavity face is mucosa at every corner, a passage face grades to red. Set per
    # vertex, the hole's own loop was red for the cavity faces round it too, and where the hole turns forward along the floor
    # (a gill V) the red ran out over the floor of the mouth in streaks (export r7).
    red_wall = os.environ.get('CREATURE_PLANT_BAKE_FAULT', '') == 'gill_red_on_cavity_wall'      # tests only: per vertex again, to show EX10 catches it
    lv = np.zeros(len(me.loops), int); me.loops.foreach_get('vertex_index', lv); lgill = np.zeros(len(me.loops), bool)
    inner_loop = np.zeros(len(me.loops), bool)
    for p in me.polygons: lgill[p.loop_start:p.loop_start + p.loop_total] = C['ftag'][p.index] == 'gill' or red_wall; inner_loop[p.loop_start:p.loop_start + p.loop_total] = inner[p.index]
    mcol = rw[:, None] * MUCOSA + (1 - rw)[:, None] * rcol
    lcol = np.where(lgill[:, None], col[lv], mcol[lv])
    ca = me.color_attributes.new('tissue', 'FLOAT_COLOR', 'CORNER'); ca.data.foreach_set('color', np.c_[lcol, np.ones(len(lcol))].ravel())
    me.materials[0] = skip; me.materials[idx] = tmp
    scn = bpy.context.scene
    for o in scn.objects: o.select_set(False)
    body.select_set(True); bpy.context.view_layer.objects.active = body
    def bake(kind, name, samples):
        img = bpy.data.images.new(name, W, H, float_buffer=True); img.colorspace_settings.name = 'Non-Color'
        n = nt.nodes.new('ShaderNodeTexImage'); n.image = img; nt.nodes.active = n
        scn.cycles.samples = samples
        bpy.ops.object.bake(type=kind, use_selected_to_active=False, margin=8, use_clear=True)
        return np.array(img.pixels[:], np.float32).reshape(H, W, 4)
    base = bake('EMIT', 'interior_emit', 1)[..., :3]; ring = None
    if V is not None and not plant and C['openings'].get('cavity_rows'):      # the mouth's wall, a texel at a time: skin, then its own tissue
        rho = np.zeros(len(col))
        for k, r in enumerate(C['openings']['cavity_rows']): rho[r] = k
        wall = (~lgill & inner_loop).astype(float); ca.data.foreach_set('color', np.c_[rho[lv], wall, np.zeros(len(lv)), np.ones(len(lv))].ravel()); q = bake('EMIT', 'interior_rings', 1); ring = np.where(q[..., 1] > 0.5, q[..., 0], np.nan)
        ca.data.foreach_set('color', np.c_[rcol[lv], np.ones(len(lv))].ravel()); q = bake('EMIT', 'interior_rim', 1)[..., :3]; w = np.clip((np.nan_to_num(ring) - MOUTH_SKIN[0]) / (MOUTH_SKIN[1] - MOUTH_SKIN[0]), 0, 1); w = (w * w * (3 - 2 * w))[..., None]
        rose = np.clip(MUCOSA * MOUTH_ROSE, 0, 1)
        base = np.where(np.isfinite(ring)[..., None], w * rose + (1 - w) * q, base)
    ca.data.foreach_set('color', np.c_[rw, rw, rw, np.ones(len(rw))][lv].ravel()); own = bake('EMIT', 'interior_own', 1)[..., 0]
    if ring is not None: own = np.where(np.isfinite(ring), w[..., 0], own)
    # the gills hang in the passage: their arches and filaments are drawn a texel at a time, where the passage is gill tissue
    gq = gill_place(C, len(me.vertices)); gq[:, 2] = np.where(gq[:, 2] > 0, t * rw, 0.0); flat = os.environ.get('CREATURE_PLANT_BAKE_FAULT', '') == 'gills_flat' or red_wall      # tests only: one flat red
    ca.data.foreach_set('color', np.c_[np.where(lgill[:, None], gq[lv], 0.0), np.ones(len(lv))].ravel()); GQ = bake('EMIT', 'interior_gill', 1)[..., :3]; gs = np.clip(GQ[..., 2:3], 0, 1)
    if not flat: base = base + gs * (gills(GQ, GILL_RED) - GILL_RED)
    spans = (C.get('teeth') or {}).get('bands') or {}
    if any(spans.values()):
        bq, bon = band_place(C, len(me.vertices)); lon = np.zeros(len(lv), bool)
        for p in me.polygons: lon[p.loop_start:p.loop_start + p.loop_total] = C['ftag'][p.index] == 'cavity' and all(bon[v] for v in p.vertices)
        ca.data.foreach_set('color', np.c_[np.where(lon[:, None], bq[lv], 0.0), np.ones(len(lv))].ravel()); band = tooth_band(bake('EMIT', 'interior_band', 1)[..., :3], spans)
        base = base + band[..., None] * (np.clip(IVORY * TOOTH_WARM, 0, 1) - base)
    base = np.clip(base, 0, 1)
    # Structure rule: a lining is lit as it is seen, and the mouth's lining is only seen with the mouth open. Baked with the
    # lips closed the whole cavity is a sealed tube: every texel at the floor but the few a ray reaches through the lips'
    # gap, so the lining was one flat near-black with a black dither where it meets the rim's skin band (export r7). The
    # occlusion is baked with the jaw at the record's gape (open_co: the body's vertices in that pose) and smoothed over
    # AO_SMOOTH texels inside the island: occlusion has no detail finer than the passage it comes from.
    at_rest = os.environ.get('CREATURE_PLANT_BAKE_FAULT', '') == 'lining_lit_with_the_mouth_shut'      # tests only: the old bake, to show EX11 catches it
    co0 = np.zeros(3 * len(me.vertices)); me.vertices.foreach_get('co', co0)
    if open_co is not None and not at_rest: me.vertices.foreach_set('co', np.asarray(open_co, float).ravel()); me.update()
    ao4 = bake('AO', 'interior_ao', AO_SAMPLES); ao = ao4[..., 0]
    # ... and the gills with their cover lifted, the only time they are seen from outside: baked under a shut cover they were black
    if flare_co is not None and not at_rest:
        me.vertices.foreach_set('co', np.asarray(flare_co, float).ravel()); me.update()
        near = np.clip((0.85 - GQ[..., 0]) / 0.35, 0, 1) * gs[..., 0]; ao = ao + near * np.maximum(bake('AO', 'interior_ao_flare', AO_SAMPLES)[..., 0] - ao, 0)
    me.vertices.foreach_set('co', co0); me.update()
    if not at_rest:
        from scipy.ndimage import gaussian_filter
        m_ = (ao4[..., 3] > 0).astype(float); ao = np.where(m_ > 0, gaussian_filter(ao * m_, AO_SMOOTH) / np.maximum(gaussian_filter(m_, AO_SMOOTH), 1e-6), ao)
        ao = np.where(m_ > 0, np.maximum(ao, 1e-4), ao)      # a texel of the island stays one (0 means outside it, below)
    # Structure rule: the mouth's first rings are what the closed lips' gap shows, and they are lit alike all the way round (one
    # light per ring, as one tissue per ring above). Baked per texel at the open pose, the light changed from face column to face
    # column there, and in an engine (which lights the lining as baked, not by the gap) the closed mouth's slit showed flat dark
    # and pink blocks along its length (export r12 front, unchanged with roughness 1 or specular 0).
    rows = C['openings'].get('cavity_rows', [])
    if not at_rest and rows:
        luv = np.zeros(2 * len(me.loops)); uvl.data.foreach_get('uv', luv); luv = luv.reshape(-1, 2)
        px = np.clip((luv[:, 0] * W).astype(int), 0, W - 1); py = np.clip((luv[:, 1] * H).astype(int), 0, H - 1)
        lin = np.zeros(len(me.loops), bool)
        for p_ in me.polygons: lin[p_.loop_start:p_.loop_start + p_.loop_total] = inner[p_.index]
        va = np.zeros(len(me.vertices)); vn = np.zeros(len(me.vertices))
        np.add.at(va, lv[lin], ao[py[lin], px[lin]]); np.add.at(vn, lv[lin], 1.0); va = va / np.maximum(vn, 1)
        wv = np.zeros(len(me.vertices))
        for k, r in enumerate(rows[:len(SLIT_RINGS)]):
            r = np.asarray(r); va[r] = va[r][vn[r] > 0].mean() if (vn[r] > 0).any() else va[r]; wv[r] = SLIT_RINGS[k]
        ca.data.foreach_set('color', np.c_[va[lv], wv[lv], np.zeros(len(lv)), np.ones(len(lv))].ravel())
        R2 = bake('EMIT', 'interior_ring', 1); w_ = R2[..., 1]
        ao = np.where((ao > 0) & (w_ > 0), w_ * np.maximum(R2[..., 0], 1e-4) + (1 - w_) * ao, ao)
    low = np.full_like(ao, AO_FLOOR); wall_ = None
    if not at_rest and rows:      # the mouth's own lining: by its depth from the lips
        ml = mouth_light(C, np.asarray(V, float) if V is not None else co0.reshape(-1, 3)); wall = np.zeros(len(lv)); wall[~lgill & inner_loop] = 1.0
        ca.data.foreach_set('color', np.c_[ml[lv], wall, np.zeros(len(lv)), np.ones(len(lv))].ravel()); R3 = bake('EMIT', 'interior_depth', 1); on_ = (ao > 0) & (R3[..., 1] > 0.5)
        ao = np.where(on_, np.maximum(R3[..., 0], MOUTH_DARK), ao); low = np.where(on_, MOUTH_DARK, low); wall_ = on_
    ao = np.where(ao > 0, 1 - own * (1 - ao), ao)      # a rim is lit as the skin it is
    me.color_attributes.remove(me.color_attributes['tissue'])
    # Structure rule: inside the head the only light is what comes in by the mouth. An engine shades the lining with its lights as
    # if the head were glass wherever its shadow map is coarser than the mouth (a 5 cm fish: always), and the occlusion map only
    # dims ambient light, so a gill passage turned to an unshadowed light lit up as a hard bright-red sliver in the open mouth and
    # the closed lips' gap showed pink and dark specks (export r9, r10, Godot creature_check fill light). The open mouth's own
    # visibility (the occlusion baked above, 1 at the rims) is therefore carried in the lining's colour as well: the passages and
    # the deep throat read as shade under any light, the rims keep their skin colour (EX9), the tissue's hue is kept (EX10)
    lit = np.where(ao > 0, np.sqrt(np.clip(ao, low, 1)), np.sqrt(AO_FLOOR))
    if wall_ is not None: lit = np.where(wall_, 1.0, lit)      # ... and the mouth's own lining carries all of it in its colour: with half of it left to the occlusion map, which no sun and no lamp heeds, the throat stood open as one flat brown (snapper, 28 Dec)
    if os.environ.get('CREATURE_PLANT_BAKE_FAULT', '') != 'passage_lit_by_any_light':     # tests only: the old colour, to show EX12 catches it
        base = np.where((ao > 0)[..., None], base * bounced(np.clip(ao, low, 1), base) / lit[..., None], base)
    # the teeth's strip: ivory, going over to the lining at the gum; v runs up the tooth. They stand at the lips, in the mouth's light
    h_ = np.clip((np.arange(H) + 0.5) / H, 0, 1); g_ = GUM_IN * np.clip(1 - 5 * h_, 0, 1)[:, None]
    glass = (TOOTH_ROOT + (1 - TOOTH_ROOT) * np.clip(h_ / 0.7, 0, 1))[:, None] ** np.array([1.0, 1.15, 1.5])      # (warm and denser at the gum, clear and white to the tip: one ivory from end to end was a paper tooth)
    base[:, :TOOTH_PX] = np.clip((1 - g_) * IVORY * TOOTH_WARM * glass + g_ * MUCOSA * MOUTH_ROSE, 0, 1)[:, None]; lit[:, :TOOTH_PX] = 1.0
    from PIL import Image
    srgb = lambda c: np.where(c <= 0.0031308, 12.92 * c, 1.055 * np.clip(c, 0, 1) ** (1 / 2.4) - 0.055)
    Image.fromarray((srgb(base[::-1]) * 255 + 0.5).clip(0, 255).astype(np.uint8)).save(os.path.join(out, 'interior_base.png'))
    orm = np.dstack([lit[::-1], np.full_like(ao, ROUGH_WET), np.zeros_like(ao)])
    Image.fromarray((orm * 255 + 0.5).astype(np.uint8)).save(os.path.join(out, 'interior_orm.png'))
    me.materials[0] = body_m
    return idx, dict(rim_vertices=len(rim),
                     interior_faces=int(inner.sum()), interior_tex=[W, H], interior_ao_mean=round(float(ao[ao > 0].mean()) if (ao > 0).any() else 0, 3))
