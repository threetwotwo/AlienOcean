"""Stage 5, MAPS: body textures from the cage, its UVs and the form (numpy). The normal and AO bakes happen in Blender
(blender/export_glb.py) in Blender's own tangent frame; this stage writes what Blender does not compute:
  body_base.png      record ground colours by body-height band (countershading) + scale-pocket pigment
  body_orm_pre.png   R = 1 (AO filled in by Blender), G = roughness, B = metalness
  body_height.npy    fine relief (scales by row rule, lateral line) as UV-space height, never in the SDF
  body_mask.npy      texels covered by the skin
Light (AO, sheen) is never painted into the base colour.
"""
import os
import numpy as np
from PIL import Image
from .mesh import SKIN_TAGS
from .uv import slits_shut
from .coat import grown as grown_coat, pigment, plates, skin, stack
from .form import TAIL_TIP
from .fins import ATLAS
from . import ao_style, garden_light, horns
from .cage.small import pits

HAMP = 0.0011    # relief height in SL at H = 1 (scales ~1/10 of their length)


SS_OFF = (-0.75, -0.25, 0.25, 0.75)   # DEFAULT: sub-texel read offsets (texels) of the scale lattice, a 4 x 4 box filter 2 texels wide, so an
                                      # edge steps at most half its height between neighbouring texels (round 6 anti-aliasing; 2 x 2 at +-0.25 left whole steps)
NYQ_LO, NYQ_HI = 4.0, 8.0   # DEFAULT: texels per scale under which the scale relief is gone / over which it is whole (sampling limit with margin)
SCALE_FADE_SL = 0.06     # DEFAULT (SL): width over which the scaled skin starts across the gill opening (was a 0.03 ramp starting at it)
HEAD_SEAM_DE = 4.0       # DEFAULT: the head region's colour change per 0.01 SL across the gill opening at most this (CC5 limit 5 with margin)
LEAN_TEXELS = 1.8, 3.5     # DEFAULT: texels per scale from which its lean is drawn / drawn whole
BARE_CELL = 0.0048         # ESTIMATE from photos (bluefin trevally, snapper, close; SL): a field of bare skin between its pores
LEAN_BARE = 0.5            # DEFAULT: share of the scales' common lean on bare skin (a silver face is a soft foil, not a mirror)
SLICK_RELIEF = 0.5       # DEFAULT: share of the scale relief and pocket shade on slick (cycloid, embedded) skin, against rough (ctenoid) skin
BARE_GRAIN = 0.016       # DEFAULT (SL): the grain of a fish that has no scales at all is that of one with scales this long
HBAR = 0.61              # mean of the scale lattice's height over the skin (scale_lattice on a uniform sample of the lattice: 0.610)


MID_AT, MID_R = 0.30, (0.20, 0.31)      # ESTIMATE from photos (sergeant major, iNaturalist 120274840; bluestripe snapper): the middle of the part of a scale that shows, behind the scale's own
                                        # middle, and how far it reaches along and up (scale lengths): an upright oval, twice as tall as long to the eye


LINE_ARCH = 1.04      # ESTIMATE (bluestripe snapper: 48 to 51 scales, 0.0141 of its length each, record scales.step_SL): how much longer the row of scales is than the straight way from the gill cover to the tail


def scale_step(rec, xend=1.0):
    """how long the part of a scale that shows is, body lengths. The scales are counted from the upper end of the gill opening to the tail's root, not from the snout: spread over the whole length
    (until 25 Dec) every fish wore scales 1.4 times too large, and two blind judges called the sergeant major a toy covered in roof tiles."""
    n = rec['scales']['lateral_line']; return LINE_ARCH * (xend - rec['gill_u']) / n if n > 0 else float(rec['scales'].get('grain') or BARE_GRAIN)      # (record scales.grain, SL; a fish without scales, a boxfish in its shell of plates: what is measured in scales is measured in its skin's grain)


def soft_lips(col, metal, rough, lip, roll, marked=0.0, plate=True, seen=False):
    """a silver fish's lips, its jaw plate and the fold round that (`lip`, 0 to 1; face.on_lips 'fold') are soft skin, rough and hardly a mirror; the lips themselves (`roll`) are no paler than LIP_L. In chrome they were
    a white wire between the jaws, hooks at the mouth's corners and, from the front, a bar like false teeth (blind judge, bluefin trevally, 2 Jan 2027). Where no mark gives them a colour of their own (`marked`) they
    are plain grey, LIP_SKIN: the cool paint that lies under a mirror turned mint green there, bare in blue water. The plate stays as pale as the chin: part of the skin it lies on goes down with the lower jaw, and
    any darker it was a stain under the corner of the open mouth (bigeye trevally biting, 2 Jan). A plate without a colour of its own is silver skin like the chin under it and goes only PLATE_SOFT of the way: as dull as
    the lips it lay on the silver face like plaster (the same fish, the same day). seen: the fish's colours are what the picture is to show (record paint.as_seen): its bare skin is the grey paint that is SEEN as grey at each
    lightness (garden_light.grey). One paint for every lightness was brown and olive on the pale fold round a sergeant major's lips, a dirty outline (blind judge, 3 Jan 2027)."""
    if plate: lip = lip * (PLATE_SOFT + (1 - PLATE_SOFT) * np.maximum(roll, marked))      # (without a plate all of `lip` is the soft skin of the mouth)
    lab = skin.to_lab(col); own = lip * (1 - marked); L = lab[:, 0] + roll * (np.minimum(lab[:, 0], LIP_L) - lab[:, 0]); ab = lab[:, 1:] + own[:, None] * ((garden_light.grey(L) if seen else np.array(LIP_SKIN)) - lab[:, 1:])
    return np.where((lip > 0)[:, None], skin.to_rgb(np.c_[L, ab]), col), metal * (1 - LIP_DULL * lip), rough + LIP_DULL * lip * np.maximum(LIP_ROUGH - rough, 0)


def silver_share(face, mirror=1.0):
    """how much of its full mirror a silver fish's skin holds: `mirror` on the scaled flank, 1 - FACE_DULL on the bare face, never more on the face than on the flank"""
    return mirror * (1 - face) + min(mirror, 1 - FACE_DULL) * face


def scale_rows(x, fh, cap, sp0):
    """where each point lies in the scale lattice: how many scales from the snout, how many rows down from the ridge. x: along the body (SL), fh: the way
    round it (0 the ridge .. 1 the keel), cap: how long that way is here (SL), sp0: a flank scale (SL). Scales are smaller on the tail's root, the belly and the
    back's ridge, so both counts are SUMS of the sizes passed on the way there: the length's along the body alone, the rows' round it alone. Up to 26 Dec
    the distance from the snout was divided by the size at the point itself, and a hundred scales from the snout a belly's slightly smaller size slid each
    row far past the next: its scales were drawn out into long slanted streaks, and a silver belly had no scales to flash with."""
    g = np.linspace(0, 1.2, 1201); along = np.r_[0, np.cumsum(1.2 / 1200 / (1 - 0.2 * np.clip((g[:-1] + 0.0005 - 0.8) / 0.15, 0, 1)))]
    q = np.linspace(0, 1, 1001); m = q[:-1] + 0.0005; round_ = np.r_[0, np.cumsum(0.001 / (1 - 0.22 * np.exp(-((m - 0.9) / 0.12) ** 2) - 0.18 * np.exp(-((m - 0.02) / 0.06) ** 2)))]
    return np.where(x < 0, x, np.interp(x, g, along)) / sp0, np.interp(fh, q, round_) * cap / (0.82 * sp0)


def scale_lattice(a_, b_, mid=False, free=False):
    """the scale row lattice (row rule): a_ along the body in scale lengths, b_ round it in rows (offset by half a scale every other row).
    -> (h, SID): the exposed height of the scale on top (the most anterior covering scale, 0 at its front edge rising to 1 at its free
    edge) and that scale's id. mid: and how near a point lies to the middle of what shows of its scale (1 there, 0 at the scale's edges).
    free: and how far it lies in front of its scale's rounded free edge, in scale lengths (0 on the edge itself)."""
    best = np.full(a_.shape, 1e9); h = np.zeros(a_.shape); SID = np.zeros(a_.shape); mid_ = np.zeros(a_.shape) if mid else None; free_ = np.full(a_.shape, 1.0) if free else None
    for dk in (-1, 0, 1):
        k = np.floor(b_) + dk; off = 0.5 * (np.mod(k, 2))
        for dj in (-1, 0, 1):
            jx = np.floor(a_ - off) + dj + off
            du = a_ - jx; dv = (b_ - (k + 0.5)) * 0.82
            rr = np.sqrt(du ** 2 + dv ** 2); cov = rr < 0.78
            take = cov & (jx < best)                       # the most anterior covering scale lies on top
            best = np.where(take, jx, best); h = np.where(take, np.clip((du + 0.78) / 1.56, 0, 1) ** 1.6, h)
            SID = np.where(take, jx * 7919.0 + k * 104729.0, SID)
            if mid: mid_ = np.where(take, np.exp(-((du - MID_AT) / MID_R[0]) ** 2 - (dv / MID_R[1]) ** 2), mid_)
            if free: free_ = np.where(take, np.sqrt(np.clip(0.78 ** 2 - dv ** 2, 0, None)) - du, free_)
    return (h, SID) + ((mid_,) if mid else ()) + ((free_,) if free else ())


def head_scaled(kind, x, y, eye, preop):
    """how much of the head's scales stands at each point (0 .. 1), by what the record says of its cheek, its gill cover (behind preop, the x of the preopercle's free edge) and its nape (above the eye):
    1 scaled, 0 bare, 0.5 only the upper half (record scales.grow.regions; a jack's cheek)."""
    q = lambda k: 1.0 if kind.get(k, 1.0) >= 1 else 0.0 if kind[k] <= 0 else skin.smooth(eye['y'] - 0.9 * eye['d'], eye['y'] - 0.2 * eye['d'], y)
    up = skin.smooth(eye['y'], eye['y'] + 0.5 * eye['d'], y); back = skin.smooth(preop - 0.01, preop + 0.01, x)
    return up * q('nape') + (1 - up) * (back * q('opercle') + (1 - back) * q('cheek'))


def scaled_from(nape, gill, y, eye):
    """where the body's scales begin: at the gill opening, and above the eye already at x = nape where the record says so (scales.nape): a squirrelfish's large scales run on over its nape to the bare forehead
    (iNaturalist 611895881), and ended in a straight line down from the back's top they were a coat put on."""
    return gill if nape is None else gill - (gill - nape) * skin.smooth(eye['y'] + 0.5 * eye['d'], eye['y'] + 0.9 * eye['d'], y)


def line_off(SC, x, fh, cap, hs=None, half=None):
    """how far a point of the skin lies under the lateral line (SL). The line's course: record scales.grow.lateral_line.path_SL, [[place along the body (SL), height (-1 belly .. 1 back)], ...], measured
    on the species; unset, ll_frac of the way round from the back, falling toward the stalk as on an ordinary fish. (A jack's line rises in an arch over the side fin and then runs level to the tail with
    its scutes on it: on the ordinary course the plates stood in a row of their own over their dark colour, a line with a ghost, 2 Jan.)"""
    if SC.get('ll_path'):
        q = np.asarray(SC['ll_path'], float); return (np.interp(x, q[:, 0], q[:, 1]) - hs) * half
    return (fh - SC['ll_frac'] * (1 + 0.6 * np.clip((x - 0.55) / 0.4, 0, 1))) * cap


LINE_IN = (-0.02, 0.05)      # DEFAULT (SL from the gill cover's rearmost point): the line down the side rises out of the skin over this stretch


def side_line(off, x, gill):
    """how plainly the lateral line lies at each place of the skin (off: how far under the line, share of the way round, line_off; x: SL). It begins at the gill opening, as in life, and rises out of the skin there. (It was cut off at 0.3 of
    every fish's length, wherever its gill was: a blunt line with a hook at its end on the hawkfish's shoulder, seen close in the garden, 29 Dec)"""
    t = np.clip((x - gill - LINE_IN[0]) / (LINE_IN[1] - LINE_IN[0]), 0, 1); return np.exp(-(off / 0.006) ** 2) * t * t * (3 - 2 * t)


def scutes(rec, x, off, g=None):
    """a jack's scutes: along the straight, hinder part of its lateral line the scales have become a row of hard plates, each with a keel that ends in a point toward the tail, the largest on the stalk
    (record scales.scutes: s [first, last] in SL, n plates, high_SL the largest one's height). Without them a trevally's stalk was "any fish's" (blind judge, 25 Dec). off: how far a point of the
    skin lies from the line (SL). -> (relief 0 .. 1, how much of the skin here is plate)"""
    a, b = rec['s']; big = 0.35 + 0.65 * np.clip((x - a) / (0.75 * (b - a)), 0, 1); v = np.abs(off) / (0.5 * rec['high_SL'] * big)
    ph = np.mod((x - a) / (b - a) * rec['n'] + 0.35 * v, 1.0); soft = 0.08 if g is None else np.clip(np.hypot(*g) * rec['n'] / (b - a), 0.05, 0.5)
    edge = 1 - np.clip((ph - (1 - soft)) / soft, 0, 1); plate = (0.25 + 0.4 * ph) * np.sqrt(np.clip(1 - v * v, 0, 1)) + 0.35 * ph * np.exp(-(v / 0.2) ** 2)
    k = np.clip((1 - v) / 0.18, 0, 1) * np.clip((x - a) / 0.03, 0, 1) * np.clip((b - x) / 0.01, 0, 1); return plate * edge, k * k * (3 - 2 * k)


def texel_grad(v, M):
    """per-texel derivative of a skin quantity v (values at the mask's texels) along the texture's x and y, central where both
    neighbours are skin, one-sided at a chart's edge, 0 where the texel has no skin neighbour. -> (d/dx, d/dy) at the mask's texels."""
    A = np.full(M.shape, np.nan); A[M] = v; out = []
    for ax in (1, 0):
        p = np.roll(A, -1, ax); m = np.roll(A, 1, ax)
        if ax == 1: p[:, -1] = np.nan; m[:, 0] = np.nan
        else: p[-1, :] = np.nan; m[0, :] = np.nan
        d = np.where(np.isfinite(p) & np.isfinite(m), (p - m) / 2, np.where(np.isfinite(p), p - A, np.where(np.isfinite(m), A - m, 0.0)))
        out.append(np.nan_to_num(d[M]))
    return out


def lstar(rgb):
    """CIE L* of linear sRGB rows."""
    Y = np.asarray(rgb, float) @ np.array([0.2126, 0.7152, 0.0722])
    return np.where(Y > 0.008856, 116 * np.cbrt(np.maximum(Y, 0)) - 16, 903.3 * Y)


def lab_rows(rgb):
    """CIE Lab (D65) of linear sRGB rows."""
    M_ = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    XYZ = np.asarray(rgb, float) @ M_.T / np.array([0.95047, 1.0, 1.08883])
    f = np.where(XYZ > 0.008856, np.cbrt(np.maximum(XYZ, 0)), 7.787 * XYZ + 16 / 116)
    return np.stack([116 * f[:, 1] - 16, 500 * (f[:, 0] - f[:, 1]), 200 * (f[:, 1] - f[:, 2])], -1)


def dark_layer(L, g, cells_rgb, PA):
    """a melanophore layer: its marks are darker than the back they lie on (record lab, else the cells' melanin share)."""
    from .coat.grown import mark_rgb
    try: m = mark_rgb(L, g, cells_rgb)
    except Exception: return False
    return float(lstar(np.asarray(m)[None])[0]) < float(lstar(np.asarray(PA['back'])[None])[0]) - 3


def _hash01(ids, seed):
    return np.mod(np.sin(ids * 12.9898 + 78.233 * (seed + 1)) * 43758.5453, 1.0)


def seat_scales(core, SID, SIDS, w, tone_sd=0.15, seed=7):
    """seat "scale" (Paint r8 grow_rd.js, ported to the maker's scale lattice): the drawn marks are read per scale (mean cover over the
    scale's exposed plate on scaled skin, w > 0.5); the scales whose mean is highest are switched on, as many as carry the drawn marks'
    area (cover kept), each at the r8 tone 0.65 + 0.35 smoothstep(thr, thr + 0.15, mean) less tone_sd x a per-scale draw. A texel takes
    the mean over its sub-texel lattice reads (anti-aliased plate margins); on naked skin (w 0) the unseated marks stay.
    -> (core, info)"""
    on = (w > 0.5) & (SID != 0)
    if on.sum() < 10: return core, dict(scales=0, on=0)
    ids, inv = np.unique(SID[on], return_inverse=True)
    sm = np.bincount(inv, core[on]); cnt = np.bincount(inv).astype(float); g = sm / cnt
    o_ = np.argsort(-g); n_on = int(np.searchsorted(np.cumsum(cnt[o_]), sm.sum()))    # whole scales, highest mean first, until they hold the drawn area
    if n_on <= 0: return core * (1 - w), dict(scales=len(ids), on=0)
    thr = g[o_][min(n_on, len(g)) - 1]
    sst = lambda a, b, v: np.clip((v - a) / max(b - a, 1e-9), 0, 1) ** 2 * (3 - 2 * np.clip((v - a) / max(b - a, 1e-9), 0, 1))
    tone = np.where((g >= thr) & (g > 0.02), np.minimum(1, 0.65 + 0.35 * sst(thr, thr + 0.15, g)) * (1 - tone_sd * _hash01(ids, seed)), 0.0)
    acc = np.zeros(len(core))
    for S_ in SIDS:
        k = np.clip(np.searchsorted(ids, S_), 0, len(ids) - 1); acc += np.where(ids[k] == S_, tone[k], 0.0) / len(SIDS)
    return acc * w + core * (1 - w), dict(scales=int(len(ids)), on=int((tone > 0).sum()), thr=float(thr))


def scale_partial(core, SID, w):
    """share of the marked scales (mean cover over the plate >= 0.1 of the layer's top) that are only partly covered (mean < 0.5 of the
    top): a mark seated on scales covers its scales whole; a disc laid over the lattice cuts most of the scales it touches."""
    on = (w > 0.5) & (SID != 0)
    if on.sum() < 10: return None
    ids, inv = np.unique(SID[on], return_inverse=True); g = np.bincount(inv, core[on]) / np.bincount(inv)
    top = np.percentile(g[g > 0], 95) if (g > 0).any() else 0
    if top <= 0: return None
    mk = g >= 0.1 * top
    return float(((g < 0.5 * top) & mk).sum() / max(mk.sum(), 1))


SNOUT_X = (0.008, 0.022)      # DEFAULT (SL from the front): the bare upper lip ends and the scaled brow begins between these


def face_height(hs, x, gill, face, snout=1.0, snout_x=SNOUT_X):
    """the section height (-1 belly .. 1 back) as the countershading reads it. The dark of the back stops at the nape on many fish: a living clownfish's brow and nose
    are its flank's orange, whatever its back is, and with the back's tone run on to the snout it met you with a dark red nose (24 Dec). face (record
    paint.ground.face): the share of the way up from mid flank to the back that the top of the head still wears; 1 = all of it. It comes in over the band where the scales start. snout (paint.ground.snout, over snout_x): the same share for its front end alone: a sergeant
    major's dusky brow ends at its eyes, over a white snout and lips; run on to the front, where the head's top comes to a point, it left a black wedge in the middle of the lip."""
    w = np.clip((gill - x) / SCALE_FADE_SL + 0.5, 0, 1); u = 1 - np.clip((x - snout_x[0]) / (snout_x[1] - snout_x[0]), 0, 1)
    return np.where(hs > 0, hs * (1 - (1 - face) * w * w * (3 - 2 * w)) * (1 - (1 - snout) * u * u * (3 - 2 * u)), hs)


NARE = (0.2, 1.1, 0.3)      # DEFAULT (0.8, 1.3, 0.45 until 2 Jan 2027: a grey floor in a grey ring, as if drilled): a nostril's dusky inside, a soft dark middle: whole to this many of its radii, gone by this many, and how much of the skin's light is left there
LIP_TOP, LIP_IN, LIP_PAST = 0.2, 0.016, (0.5, 0.06)      # DEFAULT: the height the skin over the mouth counts as, how far over the lips' line it does so whole (body lengths), and where that runs out toward the cheek: from this share of the mouth's length to so far past its corner


def over_mouth(hd, P, line, much):
    """a head coloured from the top goes down in front as far as the mouth, not to one height (record paint.ground.to_mouth 0..1). A trevally's silver began at one height on the whole fish; toward the
    snout the body is thin and low, so the upper jaw lay under that height and wore the belly's mirror: a white smear over the lip in the sun (two blind judges, 31 Dec and 1 Jan). Living ones are the brow's
    grey green to the lip, silver from the lower jaw back. line: the closed mouth's line, tip to corner"""
    q = np.asarray(line, float); q = q[np.argsort(q[:, 0])]; x, y = P[:, 0], P[:, 1]; s = (q[-1, 1] - q[0, 1]) / max(q[-1, 0] - q[0, 0], 1e-9)
    at = np.where(x > q[-1, 0], q[-1, 1] + s * (x - q[-1, 0]), np.interp(x, q[:, 0], q[:, 1])); up = np.clip((y - at) / LIP_IN, 0, 1); a, b = q[0, 0] + LIP_PAST[0] * (q[-1, 0] - q[0, 0]), q[-1, 0] + LIP_PAST[1]; back = np.clip((b - x) / (b - a), 0, 1)
    w = much * up * up * (3 - 2 * up) * back * back * (3 - 2 * back); return hd + w * (np.maximum(hd, LIP_TOP) - hd)


def skin_stats(col, metal, rough, P, hs, wb, h, amp, per, M, rec, h_c=None, col_ground=None, off_bone=None):
    """round 6 skin coat stats: the back band's mean Lab, with and without the marks (CC4: hs 0.5..0.8, x 0.3..0.75), the ground's colour and
    material profile across the gill opening (CC5, gill_profile; skin off the bones: a bone's measured colour ends at its own outline, an
    anatomical edge, the gill cover's free edge, not a seam), the height map's steps between neighbouring texels where the relief is whole
    (CC6, and the same for the centre-only read h_c, the old drawing), and the fewest texels per scale where relief is drawn."""
    x = P[:, 0]; g_ = rec['gill_u']; out = {}
    bk = (hs > 0.5) & (hs < 0.8) & (x > 0.3) & (x < 0.75)
    if bk.sum() > 20:
        out['back_lab'] = lab_rows(col[bk].mean(0)[None])[0].round(2).tolist()
        if col_ground is not None: out['back_lab_ground'] = lab_rows(col_ground[bk].mean(0)[None])[0].round(2).tolist()
    out['gill_profile'] = gill_profile(col if col_ground is None else col_ground, metal, rough, x, hs, g_, off_bone)
    def steps(H_):
        A = np.zeros(M.shape); A[M] = H_; W = np.zeros(M.shape, bool); W[M] = amp > 0.5 * max(float(amp.max()), 1e-9); d = np.zeros(M.shape)
        for ax in (0, 1):
            dd = np.abs(np.diff(A, axis=ax)); ok = np.diff(W.astype(int), axis=ax) == 0
            ok &= (np.take(W, range(0, M.shape[ax] - 1), axis=ax))
            pad = [(0, 0), (0, 0)]; pad[ax] = (0, 1); d = np.maximum(d, np.pad(np.where(ok, dd, 0), pad))
        return float((d[W] > STEP_MAX * 0.55).mean()) if W.any() else None
    an = np.maximum(amp, 1e-9)        # steps against the local full step (0.55 x amp)
    out['relief_step_share'] = steps(h / an * 0.55)
    if h_c is not None: out['relief_step_share_centre_read'] = steps(h_c / an * 0.55)
    out['relief_min_texels_per_scale'] = float(per[amp > 0.05].min()) if (amp > 0.05).any() else None
    return out


def gill_profile(cg, metal, rough, x, hs, g_, off_bone=None, n_min=10):
    """CC5's profile across the gill opening: 0.005 SL bins of x over gill_u -+ 0.06, each split into 0.05 bands of section height (belly
    side hs -0.85..-0.15, back side 0.15..0.85), skin off the bones only; per cell the mean Lab, metalness, roughness and count. Bins are
    compared band by band (checks.coat_skin_checks), so a bin whose skin sits at another height (the throat ahead of the gill opening, the
    flank behind it) is not read as a step."""
    ok = np.ones(len(x), bool) if off_bone is None else np.asarray(off_bone, bool)
    edges = np.arange(g_ - 0.06, g_ + 0.06 + 1e-9, 0.005); prof = {}
    xi = np.floor((x - edges[0]) / 0.005).astype(int)
    for side, (lo, hi) in (('belly', (-0.85, -0.15)), ('back', (0.15, 0.85))):
        nb_ = int(round((hi - lo) / 0.05)); hj = np.floor((hs - lo) / 0.05).astype(int)
        m = ok & (xi >= 0) & (xi < len(edges) - 1) & (hs > lo) & (hs < hi) & (hj >= 0) & (hj < nb_)
        rows = []
        for i in range(len(edges) - 1):
            cells = []
            for j in range(nb_):
                c = m & (xi == i) & (hj == j)
                cells.append(lab_rows(cg[c].mean(0)[None])[0].round(2).tolist() + [round(float(metal[c].mean()), 3), round(float(rough[c].mean()), 3), int(c.sum())] if c.sum() >= n_min else None)
            rows.append([round(float(edges[i] + 0.0025), 4), cells])
        prof[side] = rows
    return prof


VELVET = 0.35      # DEFAULT: how much rougher a skin is that wears no wet film at all (record paint.ground.wet 0)
SCALE_UNEVEN = 0.8     # DEFAULT: how much one scale's colour cells differ from the next one's where a mark or the back's colour runs out (share of the step from a scale's edge to its middle)
STEP_MAX = 0.6   # DEFAULT: a height step between neighbouring texels over this share of a scale's full step (0.55 H) is a hard edge (CC6)


CREST_FLOOR = 0.05   # DEFAULT: a grown mark is the connected skin where its core is over this share (crest_whole)


def crest_whole(core, M, side=None):
    """level "crest" drawn whole (round 6): each grown mark (connected atlas texels with core over CREST_FLOOR, split where the skin's two
    sides meet) is scaled so its own crest reaches full tone; its outline is the field's. The solver's crest level is followed by a cover
    threshold with a soft window, and at a small cover (trevally flecks, cover 0.015) the window's top lay over the crests: the flecks were
    drawn at 0.41 of their tone on the back (median crest), faint grey smudges (Fable 11 Dec; export r19 'small dark flecks' wanted). A
    pigment mark is all or nothing (grow_rd.js v33): every mark grown is drawn at full tone at its crest; where marks should be fewer
    (belly, face) the solve grows fewer (zones' density_rel, regions), not paler ones."""
    from scipy import ndimage as _nd
    I = np.zeros(M.shape); I[M] = core; lb, n = _nd.label(I > CREST_FLOOR)
    if n == 0: return core
    pk = np.asarray(_nd.maximum(I, lb, range(1, n + 1)), float)
    gain = np.r_[1.0, 1.0 / np.maximum(pk, 1e-6)]
    return np.clip(core * gain[lb[M]], 0, 1)


def whole_off(core, M, at):
    """grown marks that reach into `at` (texels of M) are left out, each one whole. The free edge of a gill cover is a thin clear skin, and what stands on it is drawn out: as the cover lifts,
    its fold and the first of its lining turn into view wearing the edge's own colour, and a trevally's speck there became a long black dash, a few of them the teeth of a comb (26 Dec)."""
    from scipy import ndimage as _nd
    I = np.zeros(M.shape); I[M] = core; lb, n = _nd.label(I > 0.15); hit = np.unique(lb[M][np.asarray(at, bool)]); hit = hit[hit > 0]
    if not len(hit): return core
    gone = np.isin(lb, hit); gone |= _nd.binary_dilation(gone, iterations=6) & (lb == 0)      # (with its soft edge)
    return np.where(gone[M], 0.0, core)


def raster(faces, fuv, V, VN, res):
    """rasterise cage triangles in UV space -> per-texel position, normal, tangent frame, face id."""
    Pm = np.full((res, res, 3), np.nan); Nm = np.zeros((res, res, 3)); Tm = np.zeros((res, res, 3)); Fm = -np.ones((res, res), int)
    for fi, (f, uv) in enumerate(zip(faces, fuv)):
        tris = [(0, 1, 2)] if len(f) == 3 else [(0, 1, 2), (0, 2, 3)]
        for t in tris:
            A = uv[list(t)] * res; P = V[[f[k] for k in t]]; N = VN[[f[k] for k in t]]
            x0, y0 = np.floor(A.min(0)).astype(int); x1, y1 = np.ceil(A.max(0)).astype(int)
            xs, ys = np.meshgrid(np.arange(max(x0, 0), min(x1 + 1, res)), np.arange(max(y0, 0), min(y1 + 1, res)))
            px, py = xs + 0.5, ys + 0.5
            d = (A[1, 1] - A[2, 1]) * (A[0, 0] - A[2, 0]) + (A[2, 0] - A[1, 0]) * (A[0, 1] - A[2, 1])
            if abs(d) < 1e-12: continue
            w0 = ((A[1, 1] - A[2, 1]) * (px - A[2, 0]) + (A[2, 0] - A[1, 0]) * (py - A[2, 1])) / d
            w1 = ((A[2, 1] - A[0, 1]) * (px - A[2, 0]) + (A[0, 0] - A[2, 0]) * (py - A[2, 1])) / d
            w2 = 1 - w0 - w1; m = (w0 >= -1e-4) & (w1 >= -1e-4) & (w2 >= -1e-4)
            if not m.any(): continue
            W = np.stack([w0[m], w1[m], w2[m]], -1)
            yy, xx = ys[m], xs[m]
            Pm[yy, xx] = W @ P; n = W @ N; Nm[yy, xx] = n / np.linalg.norm(n, axis=1, keepdims=True)
            e1, e2 = P[1] - P[0], P[2] - P[0]; du1, du2 = A[1] - A[0], A[2] - A[0]       # tangent = dP/du
            r = du1[0] * du2[1] - du2[0] * du1[1]
            Tm[yy, xx] = (e1 * du2[1] - e2 * du1[1]) / (r if abs(r) > 1e-12 else 1)
            Fm[yy, xx] = fi
    return Pm, Nm, Tm, Fm


def sunk_shade(faces, uvs, n, sink, res, least):
    """occlusion in the faces round the cage's sunk vertices (a nostril's floor, the pit of the mouth's corner), as a share of the baked one, per texel:
    `least` at the floor, 1 where the skin comes up again. (One share over whole faces ringed the mouth's corner with a dark hard-edged triangle:
    seen in the game's light, 23 Dec.) n: how many vertices the cage has."""
    deep = np.zeros((n, 3)); deep[sorted(sink)] = 1.0; up = np.tile([0.0, 0.0, 1.0], (n, 1))
    w = np.clip(np.nan_to_num(raster(faces, uvs, deep, up, res)[0][..., 0]), 0, 1)
    return 1 - (1 - least) * w * w * (3 - 2 * w)


def slopes(H, M, k):
    """the slope of a height map along its columns and rows, times k. The skin's heights first run on past the edge of their island (M): bare texels hold 0, and read
    against them the last texel of skin leaned like a wall. Both flanks meet at such an edge, so every head wore a hard line down the middle of its forehead (judge 22,
    26 Dec: 10 degrees each way on the snout, where the skin itself turns under 2)."""
    H = dilate(np.asarray(H, float), M, 3); return np.gradient(H, axis=1) * k, np.gradient(H, axis=0) * k

def dilate(A, M, n=12):
    """the painted texels grown n steps over the bare ones, each new texel the mean of its painted neighbours. Only the front is touched at each step (whole maps were rolled eight times a step up
    to 25 Dec: 29 s of a build, same numbers)."""
    A = A.copy(); M = M.copy(); h, w = M.shape; C = A.reshape(h * w, -1); m = M.reshape(-1); S = ((0, 1), (0, -1), (1, 0), (-1, 0))
    by = lambda i, dy, dx: ((i // w - dy) % h) * w + (i % w - dx) % w
    def front(i): j = np.unique(np.concatenate([by(i, *s) for s in S])); return j[~m[j]]
    new = front(np.flatnonzero(m))
    for _ in range(n):
        if not len(new): break
        acc = np.zeros((len(new), C.shape[1])); cnt = np.zeros(len(new))
        for dy, dx in S: j = by(new, dy, dx); k = m[j]; acc += C[j] * k[:, None]; cnt += k
        C[new] = acc / cnt[:, None]; m[new] = True; new = front(new)
    return A


def save_png(a, path, srgb=True):
    a = np.clip(a, 0, 1)
    if srgb: a = np.where(a <= 0.0031308, 12.92 * a, 1.055 * a ** (1 / 2.4) - 0.055)
    Image.fromarray((a[::-1] * 255 + 0.5).astype(np.uint8)).save(path)


def texel_stats(P, TA, TOK, rec, form):
    """texels per SL^2 (median) by body area: face (3 eye radii), head (ahead of the gill opening), flank, belly (below the section's mid
    height behind the gill), tail root (x > 0.8)."""
    E_ = rec['eye']; R_ = E_['d'] / 2; x = P[:, 0]
    de = np.sqrt((x - E_['x']) ** 2 + (P[:, 1] - E_['y']) ** 2 + (np.abs(P[:, 2]) - abs(E_.get('z', 0.0))) ** 2)
    c_, a_, _ = form.sec(np.clip(x, 0, form.XEND)); hs = (P[:, 1] - c_) / np.maximum(a_, 1e-9)
    g = rec['gill_u']; A = dict(face=de < 3 * R_, head=(x < g) & (de >= 3 * R_), flank=(x > g + 0.05) & (x < 0.8) & (hs > -0.3),
                               belly=(x > g + 0.05) & (x < 0.8) & (hs <= -0.3), tail_root=x >= 0.8)
    return {k: float(np.median(1.0 / np.maximum(TA[m & TOK], 1e-12))) if (m & TOK).any() else None for k, m in A.items()}


def mark_diameter(IMG, AI, min_area):
    """CT5's built spot diameter (SL): the median equivalent diameter of the connected marks of IMG (bool atlas), each mark's area the sum
    of its texels' own skin areas AI (SL^2 per texel). 5 Dec: was the texel count over the flank's texel density, so a mark on the face
    (TX1: twice the flank's texels per SL^2) read 1.4x its size, and a head round that moved the face's texels moved CT5. Marks under three
    flank texels (min_area) are noise and skipped."""
    from scipy import ndimage as _nd
    lb_, n_ = _nd.label(IMG)
    if not n_: return None
    ar = _nd.sum(AI, lb_, range(1, n_ + 1)); ar = ar[ar >= min_area]
    return float(np.median(2 * np.sqrt(ar / np.pi))) if len(ar) else None


def fin_points(fins, out, FR=ATLAS):
    """fin cards for the grown solve: vertices, triangles and one 3D point per fin-atlas texel inside a card (fins.py FR), paired fins
    by their left card (left and right share one atlas rectangle). -> (Vf, Ff, Pf, (rows, cols))"""
    Vs, Fs, P_, R_, C_ = [], [], [], [], []; nv = 0
    for nm, fd in fins.items():
        if nm.endswith('_R'): continue
        V_ = np.asarray(fd['V'], float); UV = np.asarray(fd['UV'], float); Fq = [list(q) for q in fd['F']]
        Pm, _, _, _ = raster(Fq, [UV[q] for q in Fq], V_, np.tile([0.0, 0.0, 1.0], (len(V_), 1)), FR)
        m = ~np.isnan(Pm[..., 0]); rr, cc = np.nonzero(m)
        P_.append(Pm[m]); R_.append(rr); C_.append(cc)
        for q in Fq: Fs += [[q[0] + nv, q[i] + nv, q[i + 1] + nv] for i in range(1, len(q) - 1)]
        Vs.append(V_); nv += len(V_)
    if not P_: return None
    return np.concatenate(Vs), np.asarray(Fs, int), np.concatenate(P_), (np.concatenate(R_), np.concatenate(C_))


def on_fins(fins, names, r, c, FR=ATLAS):
    """which texels (rows, cols of the fin atlas) lie on the fins of these names (a pair by its one name, 'pelvic')"""
    on = np.zeros(len(r), bool); u, v = (np.asarray(c) + 0.5) / FR, (np.asarray(r) + 0.5) / FR
    for nm, f in fins.items():
        if (nm[:-2] if nm[-2:] in ('_L', '_R') else nm) in names: q = np.asarray(f['UV'], float); (u0, v0), (u1, v1) = q.min(0), q.max(0); on |= (u >= u0) & (u <= u1) & (v >= v0) & (v <= v1)
    return on


RIM_OVER_POCKET = 0.8      # DEFAULT, read off one sharp close-up of a living bluestripe snapper: a scale whose free edge holds the pigment is pale to its edge, so its pocket's shade (dark in front, light behind) gives way by this much of the edge's
                     # own share (record paint.ground.scales); laid over one another they cancelled out, and the dark rims all but went (26 Dec)
OWN_COAT = ('body_base_own.png', 'body_orm_own.png')      # the body's coat without the tail's join, for the close level (export_glb)
JOIN_TAIL = 1.6      # DEFAULT, ESTIMATE: the tail fin's colour runs forward into the stalk's skin over this many stalk depths at the edge (photos: the
                     # scaled skin thins out over the ray bases and takes the fin's colour, no line)
JOIN_PAIR = 0.3      # DEFAULT, ESTIMATE: a flank fin's colour runs into the skin round its root over this share of the root's length
RAY_RISE = 0.28      # DEFAULT, ESTIMATE from photos: a ray's dark line and ridge come up to full over this share of the rays past the skin's line
JOIN_FOOT = 0.2      # DEFAULT, ESTIMATE: and past the join the fin's own membrane is thick, not a film, thinning over this share of its rays (the ray
                     # bases and their muscle lie in it): a film there showed the water behind it beside the solid skin, a line of its own
SKIN_OUT_PAIR = (1.6, 2.2)      # DEFAULT: ... x these on a side fin or pelvic, whose base is flesh (share of the rays, most)
SKIN_OUT_LOBE = 0.45      # DEFAULT, ESTIMATE from photos (jacks, snappers): the fleshy lobe of a side fin runs out on to its rays by this share of the root's own width
SKIN_OUT_MAX = 0.018     # DEFAULT (SL): the skin's colour runs out on to a fin no further than this
SKIN_CLIMB = (0.8, 1.5)  # DEFAULT, ESTIMATE from photos (living bluefin trevally, side fin's root): ... x these midway between two rays and on a ray's back. The skin over the
                     # ray bases climbs them in streaks and the fin's pigment comes down the web between; turned at one height all along, a yellow fin began in one drawn arc
PALE_SKIN = (15.0, 20.0)  # DEFAULT: skin counts as pale beside a fin whose colour is this much stronger (Lab chroma), and wholly so this much on; only where it is lighter too
GREY_SKIN = (25.0, 10.0, 50.0, 15.0)      # DEFAULT: ... or where it has next to no colour of its own (chroma under 25, wholly from 15) and is not dark (lightness from 50 to 65). (A trevally's silver flank is as light as its yellow side
                          # fin: it counted as pigment, the foot wore it to the last and the yellow began behind it at one straight cut, 25 Dec)
PALE_CLIMB = 0.22    # ESTIMATE from photos: ... and climbs a fin this share of the way other skin does
SOFT_LEAST = 0.07    # ESTIMATE from photos (living bluefin trevally, face): the back's colour gives way to the belly's over at least this much skin, however low the body is there (SL)
FACE_DULL = 0.5      # ESTIMATE from photos (living bluefin trevally): the bare skin of a silver fish's face holds this much less mirror than its scaled flank: jaw and lips are drawn in their own pale
                     # skin. As good a mirror as the flank it gave back the water in front of it, and the face was gone (both blind judges, 25 Dec)
LIP_MIRROR = 0.25     # DEFAULT: a fish that is silver only by its marks: lips that are this much of a mirror get the whole of soft_lips, duller ones their share
PLATE_SOFT = 0.4      # DEFAULT, by eye on the bigeye trevally (2 Jan 2027): how far a silver fish's jaw plate without a mark goes toward the lips' skin (soft_lips)
LIP_DULL, LIP_ROUGH, LIP_L, LIP_SKIN = 0.75, 0.5, 76.0, (3.5, -12.0)      # DEFAULT, ESTIMATE from photos (four living bluefin trevallies): a silver fish's lips hold this much less mirror still, are this rough, and no paler than this (L*): a belly's white paint lies under its mirror, and bare it shone like lipstick; their skin where no mark colours it (a*, b*): plain grey as seen in blue water (the paint under the mirror, -3, -12, came out mint green; 6, 2 was tan, with lipstick; 3.5, -7 a shade too warm beside the cheek)
JOIN_MIN = 0.010     # DEFAULT, ESTIMATE (SL): and a back or belly fin's along its base; no fin's join is shorter (a small pelvic fin's was three texels, a line again)


def pale_beside(skin, fin):
    """how much a skin colour is bare pale skin beside a fin's pigment (Lab rows), 0 .. 1 (PALE_SKIN)."""
    C = lambda q: np.hypot(q[:, 1], q[:, 2]); bare = np.clip((GREY_SKIN[0] - C(skin)) / GREY_SKIN[1], 0, 1) * np.clip((skin[:, 0] - GREY_SKIN[2]) / GREY_SKIN[3], 0, 1)
    return np.clip((C(fin) - C(skin) - PALE_SKIN[0]) / PALE_SKIN[1], 0, 1) * np.maximum(np.clip((skin[:, 0] - fin[:, 0]) / 12, 0, 1), bare)


def skin_climb(ph):
    """how far the skin runs out on to a fin at each place across its rays (ph: 0 on the first ray, 1 on the next), x its mean way out: in a streak up each ray's back, no two the same length, and least
    midway between them (SKIN_CLIMB)."""
    k = np.round(ph); ray = SKIN_CLIMB[1] * (0.65 + 0.7 * ((k * 0.618) % 1.0)); web = SKIN_CLIMB[0] * (0.85 + 0.3 * ((np.floor(ph) * 0.382 + 0.3) % 1.0))
    return web + (ray - web) * np.exp(-((ph - k) / 0.32) ** 2)      # (steeper, 0.6 to 1.9 and narrow, it read as a comb)


def fin_exit(fins, nm, out, form, FR):
    """where a fin comes out of the skin: per column of its atlas rectangle the first texel outside the body (the root row lies under
    the skin, a flank fin's under its fleshy plate, so the root line is not the line seen). -> (points, atlas rows, columns, T there)"""
    fd = fins[nm]; fp = fin_points({nm.replace('_R', '_L'): fd}, out, FR)
    if fp is None: return None
    Q, (r, c) = fp[2], fp[3]; v = np.asarray(fd['UV'], float)[:, 1]; t = ((r + 0.5) / FR - v.min()) / max(np.ptp(v), 1e-9)
    k = np.nonzero(t < 0.9)[0]; at = Q[k]
    if nm[-2:] in ('_L', '_R') and hasattr(form, 'sd_flank'):      # (the close fin lies on the flank from its root on, cage/near_fins.off_flank: read where the flat card comes out, the skin's silver was painted a third of the
        from .cage.near_fins import off_flank                      # way up a trevally's yellow fin, which then began behind it at one straight cut, 25 Dec)
        at = off_flank(at, t[k], form)
    k = k[np.asarray(form.sd_full(at, cleft=False)) > 0]; k = k[np.lexsort((t[k], c[k]))]; k = k[np.unique(c[k], return_index=True)[1]]
    return Q[k], r[k], c[k], t[k]


def foot_read(lin, nrm, r, c, t, rr, gaps):
    """how much of a fin's rays shows where it leaves the skin, as a share of what shows at mid length (JN1): dark lines in the colour, ridges
    in the relief. Read off the finished atlas over the first texels past the line, against the same columns half way up."""
    from scipy.ndimage import gaussian_filter1d
    H = len(rr); lo = np.clip(r + 2, rr[0], rr[-1]); mid = np.full(len(c), rr[0] + H // 2)
    def lines(at):
        L = np.mean([lin[np.clip(at + k, 0, len(lin) - 1), c].mean(-1) for k in range(3)], 0); return float(np.std(L / np.maximum(gaussian_filter1d(L, len(c) / gaps, mode='nearest'), 1e-4)))
    def ridges(at): return float(np.mean([np.abs(nrm[np.clip(at + k, 0, len(nrm) - 1), c, 0]).mean() for k in range(3)]))
    return dict(lines=round(lines(lo), 4), lines_mid=round(lines(mid), 4), **({} if nrm is None else dict(ridges=round(ridges(lo), 4), ridges_mid=round(ridges(mid), 4))))


PAIR_ALIKE = (0.03, 0.06)      # DEFAULT (SL): within the first of a side fin's root the fish's two sides wear one coat, from the second on each its own


def both_alike(P, fins, reach=PAIR_ALIKE):
    """the two fins of a pair read one map, painted from the left side's skin; the right side's own freckles, veins and shades met it at the right fin's root as another skin (23 Dec: a line there on every
    fish, 9 to 23 levels of colour, and no light in the game could take it away). Round the roots of a pair the right flank wears the left one's coat, texel for texel, and goes back to its own farther off.
    P: the map's texels on the fish; fins: the cards. -> a function that lays it on any array over the texels (None: no pair)."""
    from scipy.spatial import cKDTree
    q = []
    for k, f in fins.items():
        if k[-2:] == '_L': v, t = np.asarray(f['V'], float), np.asarray(f['UV'], float)[:, 1]; q.append(v[(t - t.min()) <= 0.35 * np.ptp(t)])
    if not q: return None
    q = np.concatenate(q); s = 1.0 if np.median(q[:, 2]) >= 0 else -1.0; far = lambda A: cKDTree(q).query(A, distance_upper_bound=1.6 * reach[1])[0]; mir = P * [1.0, 1.0, -1.0]
    right = np.nonzero(P[:, 2] * s < 0)[0]; d = far(mir[right]); right, d = right[d < reach[1]], d[d < reach[1]]; left = np.nonzero(P[:, 2] * s >= 0)[0]; left = left[np.isfinite(far(P[left]))]
    if not len(right) or len(left) < 6: return None
    e, i = cKDTree(P[left]).query(mir[right], k=6); g = np.exp(-((e - e[:, :1]) / (0.5 * np.median(e[:, 3] - e[:, 0]) + 1e-12)) ** 2); g /= g.sum(1, keepdims=True); w = np.clip((reach[1] - d) / (reach[1] - reach[0]), 0, 1); w = w * w * (3 - 2 * w)
    def lay(A):
        A = np.array(A, float); one = A.ndim == 1; B = A[:, None] if one else A; B[right] = B[right] * (1 - w[:, None]) + (B[left[i]] * g[..., None]).sum(1) * w[:, None]; return B[:, 0] if one else B
    return lay


def join_coat(col, metal, rough, P, fins, out, form, fin_rough, marks=None, ground=None, skin_out=0.0):
    """where a fin leaves the body the skin wears the fin's own colour, dull as a fin (no mirror), and runs back to the body's coat over
    a short way: one skin over both. Without it the coat met the fin at a line: the stalk ended in a square cut and the flank fin
    lay on the side like a sticker. Reads the painted fin atlas, so what meets is the colour drawn.
    marks: each texel's grown-mark cover (0-1): only the ground between the marks turns; the spots, stripes and bars are the species' own and run
    on to the fin, over the ground as it turns (ground: each texel's coat without its marks). (A join over everything wiped the grouper's spots and the snapper's stripes off the stalk).
    skin_out: the other way about (a style's coat): the fin's foot wears the skin's colour, silver and gloss (fin_orm.png) and turns into its own over this share of the rays past
    the line; the body keeps its coat but at the tail stalk. (A pale side fin on a yellow flank left a grey patch on it.)
    -> (col, metal, rough, each texel's share of fin, {fin: the colour step (dE) over the join before and after, JC1})"""
    from scipy.spatial import cKDTree
    skin_at = cKDTree(P)
    from scipy.ndimage import gaussian_filter1d, median_filter
    rgba = np.asarray(Image.open(os.path.join(out, 'fin_base.png')).convert('RGBA'), float)[::-1] / 255.0; fb = rgba[..., :3]; FR = len(fb)
    lin = np.where(fb <= 0.04045, fb / 12.92, ((fb + 0.055) / 1.055) ** 2.4)
    col, metal, rough = np.array(col, float), np.array(metal, float), np.array(rough, float); J = np.zeros(len(P)); st = {}; gr = np.array(col if ground is None else ground, float); free = 1 - np.clip(np.zeros(len(P)) if marks is None else marks, 0, 1)
    orm = np.stack([np.ones((FR, FR)), np.full((FR, FR), float(fin_rough)), np.zeros((FR, FR))], -1)
    fn = os.path.join(out, 'fin_normal.png'); nrm = np.asarray(Image.open(fn).convert('RGB'), float)[::-1] / 127.5 - 1 if skin_out and os.path.exists(fn) else None
    for nm in fins:
        ex = fin_exit(fins, nm, out, form, FR)
        if ex is None or not len(ex[0]): continue
        Q, r, c, t = ex; banded = bool(fins[nm].get('banded'))      # (one band of the coat lies over the stalk and the fin's foot: nothing to join)
        if nm[-2:] != '_R':           # (left and right share one rectangle)
            uv = np.asarray(fins[nm]['UV'], float); (u0, v0), (u1, v1) = uv.min(0), uv.max(0); cc = np.arange(int(np.ceil(u0 * FR - 0.5)), int(np.ceil(u1 * FR - 0.5))); rr = np.arange(int(np.ceil(v0 * FR - 0.5)), int(np.ceil(v1 * FR - 0.5)))
            q = np.clip(1 - (((rr + 0.5) / FR - v0)[:, None] / (v1 - v0) - np.interp(cc, c, t)[None]) / JOIN_FOOT, 0, 1); q = q * q * (3 - 2 * q)
            A = rgba[np.ix_(rr, cc, [3])][..., 0]; rgba[np.ix_(rr, cc, [3])] = np.where(A > 0.25, A + (1 - A) * q, A)[..., None]
            # ... and its rays rise out of that foot: thick flesh lies over their heads. Drawn at full strength from the first texel, dark lines and
            # ridges began at one straight cut on the skin (Gary, 23 Dec: "the root bases of the fins"; the skin sheath that hid it went on 12 Dec)
            if skin_out and not banded:
                q = np.clip(1 - (((rr + 0.5) / FR - v0)[:, None] / (v1 - v0) - np.interp(cc, c, t)[None]) / RAY_RISE, 0, 1); q = (q * q * (3 - 2 * q))[..., None]; ix = np.ix_(rr, cc)
                nr_ = max(int(fins[nm]['rays']) - 1, 1); run = getattr(form, 'FIN_RUN', None); run = run[ix][..., None] if run is not None and run.shape == (FR, FR) else np.zeros((len(rr), len(cc), 1))
                # (the rays sink into the foot, a band of the coat does not: blurred with them a butterflyfish's five grey lines paled to tan at the fin's root, a gap in each line, 26 Dec)
                even = lambda a: gaussian_filter1d(a, len(cc) / nr_, axis=1, mode='nearest'); free_ = even(1 - run); film = np.where(free_ > 0.02, even(lin[ix] * (1 - run)) / np.maximum(free_, 0.02), lin[ix]); lin[ix] = lin[ix] * (1 - q * (1 - run)) + film * q * (1 - run)
                rgba[np.ix_(rr, cc, [0, 1, 2])] = np.where(lin[ix] <= 0.0031308, 12.92 * lin[ix], 1.055 * np.clip(lin[ix], 0, 1) ** (1 / 2.4) - 0.055)
                if nrm is not None: n_ = nrm[ix] * (1 - q) + np.array([0.0, 0.0, 1.0]) * q; nrm[ix] = n_ / np.maximum(np.linalg.norm(n_, axis=-1, keepdims=True), 1e-9)
        # the fin's ground along its foot, not the mark that happens to sit on the line (a spot there ran up the stalk as a white wedge)
        if skin_out and nm != 'caudal' and nm[-2:] != '_R':
            pair_ = nm[-2:] == '_L'      # (a side fin's fleshy base is skin, stripes and all: in the ground's yellow it lay on the snapper's blue stripe as a cut edge, 23 Dec)
            _, ks = skin_at.query(Q, k=12); cs = np.stack([np.interp(cc, c, gaussian_filter1d((col if pair_ else gr)[ks].mean(1)[:, m_], max(0.03 * len(c), 1.0), mode='nearest')) for m_ in range(3)], -1)
            # (a share of the rays, but no wider than SKIN_OUT_MAX: on a sickle fin a quarter of the body long the share alone was a pale stump, trevally 22 Dec)
            F_ = np.asarray(fins[nm]['V'], float); o_ = np.argsort(uv[:, 1]); m_ = max(3, len(o_) // 20); ray = float(np.linalg.norm(F_[o_[-m_:]][:, None] - F_[o_[:m_]][None], axis=-1).min(1).max()); so = min(skin_out * (SKIN_OUT_PAIR[0] if pair_ else 1.0), SKIN_OUT_MAX * (SKIN_OUT_PAIR[1] if pair_ else 1.0) / max(ray, 1e-6), SKIN_OUT_LOBE * float(np.linalg.norm(np.ptp(F_[o_[:m_]], axis=0))) / max(ray, 1e-6) if pair_ else 1.0)      # (... and on a paired fin no longer than its lobe is wide: a jack's sickle on its narrow root had a grey slab, blind judge 26 Dec)
            # pale skin has no pigment to climb with: under a strongly coloured fin it stops at the root and the fin's own pigment comes down to it (living bluestripe snapper, clownfish: yellow and
            # orange to the root. With the belly's white over a quarter of its height the snapper's belly fin burnt out white there in the garden's sun, 24 Dec). A pad of the record's own keeps its place too
            fl_ = lab_rows(np.stack([np.interp(cc, c, gaussian_filter1d(median_filter(lin[r, c], (max(3, int(0.35 * len(c))) | 1, 1), mode='nearest'), 0.08 * len(c), axis=0, mode='nearest')[:, m_]) for m_ in range(3)], -1)); sl_ = lab_rows(cs)
            pale = pale_beside(sl_, fl_); so = so * (1 - (1 - PALE_CLIMB) * np.maximum(pale, 1.0 if fins[nm].get('root') else 0.0))[None]
            so = so * skin_climb(((cc + 0.5) / FR - u0) / (u1 - u0) * max(int(fins[nm]['rays']) - 1, 1))[None]
            q = 1 - np.clip((((rr + 0.5) / FR - v0)[:, None] / (v1 - v0) - np.interp(cc, c, t)[None]) / so, 0, 1); q = (q * q * (3 - 2 * q))[..., None]
            if getattr(form, 'FIN_RUN', None) is not None and form.FIN_RUN.shape == (FR, FR): q = q * (1 - form.FIN_RUN[np.ix_(rr, cc)])[..., None]      # (a band drawn over body and fin is one band: the white ground between the marks climbed over a moorish idol's black band at its foot, a row of pale stitches, 25 Dec)
            # ... and its silver and gloss: matte paint of the flank's own colour beside a mirror of blue water was a white block (trevally, 22 Dec)
            for m_, v_ in ((1, rough), (2, metal)): a_ = orm[np.ix_(rr, cc, [m_])]; orm[np.ix_(rr, cc, [m_])] = a_ * (1 - q) + np.interp(cc, c, gaussian_filter1d(v_[ks].mean(1), max(0.03 * len(c), 1.0), mode='nearest'))[None, :, None] * q
            foot = lin[np.ix_(rr, cc)] * (1 - q) + cs[None] * q; lin[np.ix_(rr, cc)] = foot; rgba[np.ix_(rr, cc, [0, 1, 2])] = np.where(foot <= 0.0031308, 12.92 * foot, 1.055 * np.clip(foot, 0, 1) ** (1 / 2.4) - 0.055)
        n = len(c); cm = median_filter(lin[r, c], (max(3, int(0.35 * n)) | 1, 1), mode='nearest'); cg = gaussian_filter1d(cm, 0.08 * n, axis=0, mode='nearest')
        W = JOIN_TAIL * 2 * float(form.sec(form.XEND - TAIL_TIP)[1]) if nm == 'caudal' else max(JOIN_MIN, JOIN_PAIR * float(np.linalg.norm(np.ptp(Q, axis=0)))) if nm[-2:] in ('_L', '_R') else JOIN_MIN
        near = np.nonzero(np.all((P > Q.min(0) - W) & (P < Q.max(0) + W), axis=1))[0]
        if not len(near): continue
        d, i = cKDTree(Q).query(P[near]); u = np.clip((1 - d / W) / 0.85, 0, 1); w = u * u * (3 - 2 * u) * (0.0 if (skin_out and nm != 'caudal') or banded else 1.0)
        # every stretch of the foot colours the skin by its nearness (Shepard, 4th power), so two tones of one foot meet softly; by the nearest one alone they met in a hard wedge on the stalk
        k = np.unique(np.linspace(0, n - 1, 96).astype(int)); q = 1 / (((P[near][:, None] - Q[k][None]) ** 2).sum(-1) + (0.02 * W) ** 2) ** 2; cf = (q / q.sum(1, keepdims=True)) @ cg[k]
        # (the mirror goes after the colour has turned: half a mirror over pale silver is a white rim)
        at = (d <= max(min(0.003, 0.2 * W), np.sort(d)[min(15, len(d) - 1)])); at = at & (free[near] > 0.8) if (at & (free[near] > 0.8)).sum() >= 8 else at; step = lambda: round(float(np.median(np.linalg.norm(lab_rows(col[near][at]) - lab_rows(cm[i][at]), axis=1))), 2)     # (against the ground the fin is drawn in at that place, its marks left out; the texels on the line itself: 0.003 SL out, a short join is already half back to the coat)
        was = step(); J[near] = np.maximum(J[near], w); turn = w[:, None] * (cf - gr[near]); gr[near] += turn; col[near] = np.clip(col[near] + free[near][:, None] * turn, 0, None);     # (the ground itself turns: the next fin's join, a pelvic's beside its twin, starts from it)
        metal[near] *= 1 - w ** 3; rough[near] = rough[near] * (1 - w) + fin_rough * w; st[nm] = dict(before=was, after=step(), read=bool(np.sort(d)[min(15, len(d) - 1)] <= 0.15 * W) and not banded)     # (read: the map has texels on the line, where the turn is whole; a 64 px proof map has none inside a short join)
        if skin_out and nm[-2:] != '_R' and not banded: st[nm]['foot'] = foot_read(lin, nrm, r, c, t, rr, max(int(fins[nm]['rays']) - 1, 1))
    Image.fromarray((np.clip(rgba[::-1], 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(out, 'fin_base.png'))
    if nrm is not None: Image.fromarray((np.clip(nrm[::-1] * 0.5 + 0.5, 0, 1) * 255).astype(np.uint8)).save(fn)
    fo = os.path.join(out, 'fin_orm.png')
    if skin_out: Image.fromarray((np.clip(orm[::-1], 0, 1) * 255 + 0.5).astype(np.uint8)).save(fo)
    elif os.path.exists(fo): os.remove(fo)
    return col, metal, rough, J, st


def bake_body(B, uvr, res, out, fins=None):
    form, chart, rec, mesh = B.form, B.chart, B.rec, B.mesh; V, VN = B.V, B.VN; XEND = form.XEND
    sk = [k for k, t in enumerate(mesh.ftag) if t in SKIN_TAGS]          # skin faces only (the interior has its own texture)
    Pm, Nm, Tm, Fm = raster([mesh.faces[k] for k in sk], [uvr['face_uv'][k] for k in sk], V, VN, res)
    M = ~np.isnan(Pm[..., 0])
    P = Pm[M]
    # texel density (Ptex idea, Gary 4 Dec): skin area per texel from the raster's own neighbours, so a check can see whether the face (the focal
    # point) gets at least the flank's texels per SL^2 (checks.py TX1)
    du_ = np.gradient(np.nan_to_num(Pm), axis=1); dv_ = np.gradient(np.nan_to_num(Pm), axis=0)
    ok_ = M & np.roll(M, 1, 0) & np.roll(M, -1, 0) & np.roll(M, 1, 1) & np.roll(M, -1, 1)
    TA = np.linalg.norm(np.cross(du_, dv_), axis=-1)[M]; TOK = ok_[M]
    # the gill cover's edge as the mesh has it (coat/skin.real_edges): the cover's margin from one end of the slit to the other, and the body's lip under it
    EDGES = skin.real_edges(form.PLATES, V, [mesh.faces[k] for k in sk], [(s['rows'][0][:len(s['A']) + 2], s['B']) for s in getattr(B.gill, 'slits', [])], Fm[M])
    _, PID, PW = form.plates(P)          # which bone lies under the skin, and its share of that bone's step (0 at its outline)
    # a fleshy plate (the pectoral's base) is scaled skin, not bone: no head skin, no duller sheen over it (r2: the damsel's base
    # came out a bare pad in front of the fin, its outline drawn by the scales stopping round it)
    fl_ = np.array([0] + [bool(p_.get('flesh')) for p_ in form.PLATES], bool)[PID]; soft_ = np.where(fl_, PW, 0.0); PID = np.where(fl_, 0, PID); PW = np.where(fl_, 0.0, PW)
    # fine relief = UV-space height (scales by row rule from the record count, lateral line); never in the SDF
    x = P[:, 0]; th = form.theta_of(P[:, 0], P[:, 1], P[:, 2]); arc = chart.arc_of(x, th)
    SC = rec['scales']; sp0 = scale_step(rec, XEND)        # (0 rows = naked skin: relief zeroed below)
    cap = chart.arc_of(x, np.full(x.shape, np.pi))
    fh = arc / np.maximum(cap, 1e-6)                       # 0 dorsal .. 1 ventral
    la_, lb_ = scale_rows(x, fh, cap, sp0)                  # body-area pass: smaller scales on belly, tail root, back ridge
    # anti-aliased relief (critic loop round 6, Fable 11 Dec "texel stair-stepping on scale outlines"; LESSONS normals 9 Nov "let the edge
    # ease with texels per scale"): the scale on top switches with a step at every scale's free edge, and read once per texel centre that step
    # was drawn as a staircase. The lattice is read at SS x SS points inside each texel (its own UV derivatives) and averaged (a box filter),
    # and where a scale spans fewer than NYQ_LO texels in any direction (stretched or crowded charts: snapper streaks, the belly keel's
    # sparkle) its relief and pigment fade to their mean, so no pattern finer than the texture can carry is drawn.
    ga, gb = texel_grad(la_, M), texel_grad(lb_, M)
    h = np.zeros(x.shape); SIDS = []; mid = np.zeros(x.shape); PALE = rec['paint'].get('scales'); pale = np.zeros(x.shape); plate = np.zeros(x.shape)
    if PALE: cb_ = form.sec(np.clip(x, 0, XEND)); hb_ = np.clip((P[:, 1] - cb_[0]) / cb_[1], -1, 1)
    for oy in SS_OFF:
        for ox in SS_OFF:
            hk, sid_k, mk_, *fk = scale_lattice(la_ + ox * ga[0] + oy * ga[1], lb_ + ox * gb[0] + oy * gb[1], mid=True, free=True)
            h += hk / len(SS_OFF) ** 2; plate += skin.plate(fk[0]) / len(SS_OFF) ** 2; SIDS.append(sid_k); mid += mk_ / len(SS_OFF) ** 2
            if PALE: pale += skin.pale_edge(fk[0], hb_, PALE) / len(SS_OFF) ** 2
    SID = scale_lattice(la_, lb_)[1]
    per = 1.0 / np.maximum(np.maximum(np.hypot(*ga), np.hypot(*gb)), 1e-9)      # texels per scale (the shorter way)
    nyq = np.clip((per - NYQ_LO) / (NYQ_HI - NYQ_LO), 0, 1); nyq = nyq * nyq * (3 - 2 * nyq)
    # scaled skin starts gradually behind the head (round 6: the scales stopped over 0.03 SL at the gill opening and on every bone's outline,
    # and the pigment, sheen and occlusion that ride on the relief stopped with them: the hard vertical head/body seam). The relief fades in
    # over SCALE_FADE_SL across the gill opening and over each bone's own step (PW, 0 at its outline); every material term that rides on the
    # relief reads hh = HBAR + (h - HBAR) x amp, whose mean is the same on scaled and naked skin, so the scales' end draws no line.
    g_ = rec['gill_u']; sw = np.clip((x - (scaled_from(SC.get('nape'), g_, P[:, 1], rec['eye']) - SCALE_FADE_SL / 2)) / SCALE_FADE_SL, 0, 1); sw = sw * sw * (3 - 2 * sw)
    sw = sw * (1 - np.clip(PW, 0, 1))
    if SC['lateral_line'] <= 0: sw = np.zeros_like(sw)
    sw = sw * np.clip((1.004 - x / XEND) / 0.012, 0, 1)      # (to the stalk's very end: from there they run out onto the tail's root, near_fins.root_skin. Stopped 4 % before it they left a bald cuff)
    # slick (cycloid) skin (record scales.grow.touch, SCALES.md 4E): thin, smooth free edges sunk in the skin: half the edge relief and pocket
    # (round 6: the trevally's 'small, embedded' scales read as deep-cut tiles)
    tch = str(SC.get('touch') or '').lower(); rk = (SLICK_RELIEF if 'slick' in tch else 1.0) * SC.get('show', 1.0)
    amp = sw * nyq * rk
    OWN = []; LK = rec.get('_look')                       # AO_STYLE candidate (ao_style.py); None = today's coat
    amp0 = amp; h0 = h
    inked = sw * nyq * SC.get('net', rk)                  # how plainly the PIGMENT draws the scales (record scales.net; unset: as plainly as they stand up). A sergeant major's white scales lie flat, and yet its black bars are a net of black round blue plates (26 Dec: with its relief turned down the net went too)
    if LK: amp = amp * LK['relief']
    hh = HBAR + (h - HBAR) * amp                          # mean-neutral relief for the material terms
    h = h * amp                                           # the height map itself (normal bake): no relief where amp is 0
    c_, a_, _ = form.sec(np.clip(x, 0, XEND)); off_ll = line_off(SC, x, fh, cap, (P[:, 1] - c_) / np.maximum(a_, 1e-9), a_)
    ll = side_line(off_ll / np.maximum(cap, 1e-9), x, SC['ll_path'][0][0] if SC.get('ll_path') else g_)      # (a measured line begins where it was measured to)
    if LK and LK.get('near_skin'):
        # what the style leaves off the school's fish because it is under a pixel there, the near level draws (cage/near.py, blender/export_glb.py):
        # the scales' own relief, the pigment in their pockets, a little of its own tone to every scale, the lateral line
        nk = LK['near_skin']; NS = np.zeros((res, res, 4)); r_ = np.mod(np.sin(SID * 61.7 + 11.3) * 9731.17, 1.0) - 0.5
        ll_ = ll * np.clip(rk, 0.2, 1)      # (a skin whose scales do not show has no furrow down its side either)
        sn = np.where(x < 0.9 * XEND, skin.whole_scales(sw, SIDS, P), sw); amp0 = sn * nyq * rk      # (up close a scale is there or it is not; at the stalk's end the tail's root takes them over)
        pocket = nk['pocket'] * (1 - RIM_OVER_POCKET * skin.edge_share(PALE, hb_)) if PALE and float(lstar(np.asarray([PALE['rgb']]))[0]) < float(lstar(np.asarray([rec['paint']['back']]))[0]) else nk['pocket']
        relief, tone = h0 * amp0 * 0.55 + ll_ * 0.5, (pocket * (h0 - HBAR) + nk['tone'] * 2 * r_) * amp0
        cheek = []      # (OWN: where on the skin which scales lie: their share, their ids, their length)
        if nk.get('cheek') and SC['lateral_line'] > 0:
            # the cheek, the cover and the nape are scaled too, with smaller scales that end round the eye and on the bare snout (a bare head on a
            # scaled body read as a rubber mask, 23 Dec)
            HK = SC.get('head') or {}; rh = float(HK.get('show', rk)); lo_ = -float(HK.get('front', 0.2))      # (record scales.head: how plainly they stand there, unset as plainly as the body's; how many eye diameters before the eye's middle they begin: a sergeant major is scaled to between its nostrils; size: how long they are, in scales of the flank; rim: the bare ring round the eye, from no scale to full, in eye radii)
            E_ = rec['eye']; de_ = np.sqrt((x - E_['x']) ** 2 + (P[:, 1] - E_['y']) ** 2) / (E_['d'] / 2); k_ = float(HK.get('size', nk['cheek_size'])); hc = np.zeros(len(x))
            on_ = np.nonzero(x < g_ + 0.12)[0]; hs_ = sp0 * k_; du, dv = [np.stack(q_, -1)[on_] for q_ in zip(*[texel_grad(P[:, k], M) for k in range(3)])]
            ph_ = hs_ / np.maximum(np.max([np.hypot(*texel_grad(P[:, k], M)) for k in range(3)], 0), 1e-9)      # texels to a head scale
            back_ = np.array([1.0, 0, 0]) - Nm[M][on_][:, :1] * Nm[M][on_]; back_ /= np.maximum(np.linalg.norm(back_, axis=1), 1e-6)[:, None]; at_ = skin.head_places(P[on_], hs_)      # (their own places, not the body's rows: coat/skin.head_scales)
            for oy in SS_OFF:
                for ox in SS_OFF: q_ = skin.head_scales(P[on_] + ox * du + oy * dv, at_, back_, hs_); hc[on_] += q_[0] / len(SS_OFF) ** 2; cheek.append(np.zeros(len(x))); cheek[-1][on_] = q_[1]
            rc = np.mod(np.sin(cheek[5] * 61.7 + 11.3) * 9731.17, 1.0) - 0.5
            nc = np.clip((ph_ - NYQ_LO) / (NYQ_HI - NYQ_LO), 0, 1); wc = nk['cheek'] * (1 - sn) * (x < g_ + 0.12) * nc * nc * (3 - 2 * nc) * rh
            wc = wc * skin.smooth(*HK.get('rim', (1.3, 1.9)), de_) * skin.smooth(E_['x'] + lo_ * E_['d'], E_['x'] + (lo_ + 1.1) * E_['d'], x)
            wc = wc * skin.bare_rim(P, EDGES, (E_['x'], E_['y']))
            from .face import Face
            wc = wc * Face(form).bare_lips(P)      # (lips are bare skin, however far forward the head is scaled: a sergeant major's wore scales to their very edge)
            wc = wc * head_scaled(HK, x, P[:, 1], E_, next((float(p_['poly'][:, 0].max()) for p_ in form.PLATES if p_['name'] == 'preopercle'), 0.5 * (E_['x'] + g_)))
            fr_, fo_ = skin.face_scales(rec.get('style'), nk); relief = relief + k_ * hc * wc * 0.55 * fr_; tone = tone + (pocket * (hc - HBAR) + nk['tone'] * 2 * rc) * wc * fr_
        # ... and where the skin is bare it has a grain of its own (coat/skin.grain)
        size_ = sp0; per_ = 1.0 / np.maximum(np.max([np.hypot(*texel_grad(P[:, k], M)) for k in range(3)], 0), 1e-9)      # texels to a length of 1 SL
        bare_ = np.clip(1 - sn - (wc / max(rh * nk['cheek'], 1e-6) if nk.get('cheek') and SC['lateral_line'] > 0 else 0.0), 0, 1); gr = np.zeros(len(x)); on_ = bare_ > 0.02
        gr[on_] = skin.grain(P[on_], size_, shown=lambda q: np.clip((q * per_[on_] - NYQ_LO) / (NYQ_HI - NYQ_LO), 0, 1)); relief = relief + nk.get('grain', 0.0) * float((rec.get('style') or {}).get('grain', 1.0)) * 0.55 * bare_ * gr      # (record.style grain, a share: a clownfish under its thick slime is smooth as velvet)
        if SC.get('granules'):
            from .face import Face, tube
            G_ = SC['granules']; up_, tip_ = np.zeros(len(x)), np.zeros(len(x)); up_[on_], tip_[on_] = skin.granules(P[on_], G_['size']); shown_ = np.clip((G_['size'] * per_ - NYQ_LO) / (NYQ_HI - NYQ_LO), 0, 1) * bare_
            fc_ = Face(form); wide_ = max(float(fc_.M[:, 2].max()), 1e-6); m_ = np.nonzero(x < fc_.M[:, 0].max() + 2 * wide_)[0]; shown_[m_] *= skin.smooth(*skin.GRANULES_OFF_LIPS, tube(P[m_] * [1, 1, 0] + np.abs(P[m_]) * [0, 0, 1], fc_.M, np.zeros(len(fc_.M)))[0] / wide_)
            shown_ = shown_ * (1 - skin.smooth(1.03, 1.15, np.abs(plates.height(form, P)))); relief = relief + G_.get('high', 1.0) * 0.55 * shown_ * up_; tone = tone + G_.get('pale', 0.0) * shown_ * (tip_ - skin.TIPS)
        if SC.get('scutes'):
            sc_, st_ = scutes(SC['scutes'], x, off_ll, texel_grad(x, M)); relief = relief * (1 - st_) + sc_ * st_; tone = tone * (1 - st_) + nk['pocket'] * 1.5 * (sc_ - 0.5) * st_; ll_ = ll_ * (1 - st_)
        # ... and every scale leans its own way, neighbours a little together (coat/skin.lean): a flat plate needs far fewer texels than its relief does. The
        # cheek's smaller scales lean less, and a bare face's silver only drifts
        le_ = np.zeros((len(x), 2))
        if nk.get('lean'):
            fine = lambda p_: np.clip((p_ - LEAN_TEXELS[0]) / (LEAN_TEXELS[1] - LEAN_TEXELS[0]), 0, 1)
            le_ = skin.lean_together(P, sp0, nk['lean'][1], (XEND - rec['gill_u']) / 24) * (LEAN_BARE + (1 - LEAN_BARE) * sn)[:, None]; q_ = np.zeros((res, res, 2), np.float32); q_[M] = le_; np.save(os.path.join(out, 'body_lean.npy'), q_)      # (what a block of muscle leans together is broad enough for the school's fish as well: blender/export_glb.py)
            le_ += skin.lean(SIDS, nk['lean'][0]) * (sn * fine(per))[:, None]
            if cheek: le_ += skin.lean(cheek, nk['lean'][0]) * (fo_ * wc / max(rh * nk['cheek'], 1e-6) * fine(ph_))[:, None]
            if nk.get('own'):
                # ... and its own paint and tone (coat/skin.own_paint): the body's scales, the head's smaller ones, and on bare skin the fields between its pores
                far_ = (0, 3, 12, 15); full = lambda p_: skin.smooth(NYQ_LO, NYQ_HI, p_); head_ = np.clip(wc / max(rh * nk['cheek'], 1e-6), 0, 1) if cheek else np.zeros(len(x)); left_ = np.clip(1 - sn - head_, 0, 1); on_ = np.nonzero(left_ > 0.01)[0]
                OWN.append((sn * full(per), np.arange(len(x)), [SIDS[k] for k in far_], sp0, False))
                if cheek: OWN.append((head_ * fo_, np.arange(len(x)), [cheek[k] for k in far_], sp0 * k_, False))
                sh_ = float((rec.get('style') or {}).get('own', 1.0))      # (record.style own, a share: a wrasse's head is wet leather, a clownfish's slime velvet; the grains lie under it)
                bs_ = min(BARE_CELL, sp0 * nk['cheek_size']); du, dv = [np.stack(q_, -1)[on_] for q_ in zip(*[texel_grad(P[:, k], M) for k in range(3)])]
                OWN.append(((left_ * full(per_ * bs_))[on_], on_, [skin.bare_cells(P[on_] + SS_OFF[k % 4] * du + SS_OFF[k // 4] * dv, bs_) for k in far_], bs_, True)); le_[on_] += skin.lean(OWN[-1][2], 0.7 * nk['lean'][0]) * OWN[-1][0][:, None] * sh_      # (less than a scale does: under a chin, lit along the skin, the whole lean was stubble)
                OWN = [(w_ * sh_, *q_) for w_, *q_ in OWN]
        le_[:, 1] *= skin.smooth(0.0, 0.7 * sp0, np.abs(P[:, 2]))      # (a scale on the midline lies across it: its two halves, one on each flank's map, cannot each lean outward, a roof's ridge down every forehead and nape)
        NS[M] = np.stack([nk['relief'] * relief, tone - nk['line'] * ll_, le_[:, 0], le_[:, 1]], -1); np.save(os.path.join(out, 'near_skin.npy'), NS.astype(np.float32))
    if LK: ll = ll * LK['relief']
    PA = rec['paint']; c_, a_, _ = form.sec(np.clip(x, 0, XEND)); hs = np.clip((P[:, 1] - c_) / a_, -1, 1)   # section height: -1 belly .. 1 back
    # countershade line (record paint.ground.line, soft; Paint's rule: back weight = smoothstep over line -+ soft / 2 in section height)
    hd = face_height(hs, x, rec['gill_u'], PA.get('face', 1.0), PA.get('snout', 1.0), PA.get('snout_x') or SNOUT_X)      # the height the shading reads: a face need not wear the back's tone
    if PA.get('to_mouth') and (rec.get('mouth') or {}).get('line') is not None: hd = over_mouth(hd, P, rec['mouth']['line'], PA['to_mouth'])
    so_ = np.maximum(PA['soft'], SOFT_LEAST / np.maximum(np.asarray(form.sec(x)[1], float), 0.01)) if LK else PA['soft']      # (a share of the section's height is next to nothing on the snout: there the back ended in one hard line, a helmet over a pale jaw, trevally, both blind judges, 25 Dec)
    # no two scales hold the same number of cells: read alike, a mark's open net came out as rows of one white dot, perforated paper (blind judge on the sergeant major, 25 Dec)
    mid_u = mid + SCALE_UNEVEN * inked * (np.mod(np.sin(SID * 57.31 + 11.7) * 24634.63, 1.0) - 0.5)
    # the back's colour runs out down the flank scale by scale, its cells densest along a scale's edges (record paint.ground.net, in scales: how far the line reaches down along them;
    # a bluestripe snapper's yellow ends over its white belly in a ragged row of scales, iNaturalist 14126203): a soft ramp alone read as an airbrush
    hd_s, netted = hd, np.mean([skin.scale_mean(mid_u, S_) for S_ in SIDS], axis=0) if PALE else mid_u      # (where the record draws the scales' rims itself, back and belly meet in whole scales. hd_s: the height without the net: the back's depth of tone laid over a mark follows the body, not each scale. Read off the net it stood as a dark eye in every scale of a sergeant major's lemon back, 26 Dec)
    if LK and LK.get('skin') and PA.get('net'): hd = hd + float(PA['net']) * sp0 / np.maximum(np.asarray(form.sec(np.clip(x, 0, XEND))[1], float), 0.01) * inked * (netted - skin.MID_MEAN) * -2.0
    wb = np.clip((hd - (PA['line'] - so_ / 2)) / np.maximum(so_, 1e-6), 0, 1); wb = wb * wb * (3 - 2 * wb)
    # (the reflector's per-scale tilt, Gur et al. 2014, is parked: written as height it stepped at every scale edge and failed P6,
    # 125 specks and 44 deg at the 1st percentile on the trevally; it needs its own normal term, not the height map)
    H = np.zeros((res, res)); H[M] = h * 0.55 + ll * 0.5
    np.save(os.path.join(out, 'body_height.npy'), H.astype(np.float32))
    # the scale pockets' occlusion share for the export (blender/export_glb.py): 1 - hh, mean-neutral like the pigment (round 6: the export
    # darkened only where H > 0, so the occlusion stopped with the scales at the gill opening)
    PK = np.zeros((res, res)); PK[M] = 1 - hh; np.save(os.path.join(out, 'body_pocket.npy'), PK.astype(np.float32))
    # coat ground: the record's back over its belly through the countershade line (grown marks are laid over it below)
    c_back, c_bel = np.array(PA['back']), np.array(PA['belly'])
    col = c_back * wb[:, None] + c_bel * (1 - wb)[:, None]
    if LK: col, w_back, w_bel = ao_style.ground(PA, LK, hd, wb)      # nemo: blue-green back over a mirror; abzu: three flat zones
    if LK: col = ao_style.band(LK, col, fh, x, SC['ll_frac'])        # abzu: one bold band on the lateral line's course
    # head regions (record paint.ground.regions): 'head' fades in ahead of the gill opening below the countershade line, a plate's name over that bone (by its share
    # of the bone's step: 0 at the outline, 1 on the plate)
    COAT_STATS_HEAD = {}
    for nm, R_ in ((PA.get('regions') or {}).items() if not LK or LK['regions'] else ()):
        if nm == 'head':   # the cheek and the throat, under the countershade line: the nape keeps the back's colour (a head colour
            # laid over the whole head ahead of the gill opening cut the dark back with a vertical seam, trevally 29 Nov)
            # Round 6: it turns into the body's colour over at least the band where the scaled skin starts (SCALE_FADE_SL), and wider the more
            # it differs from the ground behind the gill opening, so no 0.01 SL carries more than HEAD_SEAM_DE (CC5): the record's soft
            # (0.02-0.03 SL, by eye) drew the head colour as a vertical line at gill_u on the snapper and grouper (dE 22-25 across it).
            bd_ = (x > rec['gill_u']) & (x < rec['gill_u'] + 0.03) & (wb < 0.5)
            dE_ = float(np.linalg.norm(lab_rows(np.array(R_['rgb'])[None] * PA.get('mirror_gain', 1.0) ** float(PA.get('silvery', False)))[0] - lab_rows(col[bd_].mean(0)[None])[0])) if bd_.sum() > 10 else 0.0
            soft_ = max(R_['soft'], SCALE_FADE_SL, 1.5 * dE_ / HEAD_SEAM_DE * 0.01)
            w_ = np.clip((rec['gill_u'] - x) / soft_ + 0.5, 0, 1) * (1 - wb * (1 - R_.get('above', 0.0)))
            COAT_STATS_HEAD.update(head_soft_SL=round(soft_, 4), head_dE=round(dE_, 1))
        else:
            ids_ = [i + 1 for i, p_ in enumerate(form.PLATES) if p_['name'].replace(' ', '_') == nm.replace(' ', '_')]
            if not ids_: continue
            w_ = np.isin(PID, ids_) * np.clip(PW, 0, 1)
            # the plate's measured colour on its own side of the countershade line (record.region_side): a belly-like median covers
            # the bone below the line, a back-like one above it, a colour unlike both the whole bone
            k_ = float(R_.get('side', 0.0)); w_ = w_ * (1 - max(k_, 0) * wb - max(-k_, 0) * (1 - wb))
        # a region measured on silvery skin is a mirror read in the same photos as belly_L (what it reflected there), not the strobe-lit
        # mirror the belly is painted with (mirror_L): on the mirror (1 - wb) its colour takes the belly's own gain to the mirror frame
        # (record.py mirror_gain). Round 6: the trevally's head (L* 69 in the photos' frame) beside its mirror belly (92) drew the hard
        # vertical head/body seam at the gill opening.
        rg_ = np.array(R_['rgb'])[None, :] * (1 + (PA.get('mirror_gain', 1.0) - 1) * (1 - wb))[:, None]
        rg_ = np.clip(rg_, 0, 1)
        w_ = w_ * w_ * (3 - 2 * w_)
        if R_.get('silver_below'): h0_, sh_ = R_['silver_below']; q = np.clip((hd - h0_) / max(sh_, 1e-6) + 0.5, 0, 1); w_ = w_ * q * q * (3 - 2 * q)
        col = col * (1 - w_[:, None]) + rg_ * w_[:, None]
    if PALE: col = skin.scale_tone(col, pale, sw, nyq, PALE, hb_)      # (part of the ground: a mark is laid over it)
    COAT_STATS = dict(layers=[], texels=texel_stats(P, TA, TOK, rec, form), **COAT_STATS_HEAD); col_g0 = None
    IR = PA.get('irid')
    if IR and IR['share'] > 0 and not (LK and LK.get('zones')):
        # blue iridophore layer over the back (record paint.ground.irid, "suffused with blue"): each scale's plates catch their own
        # share of blue, 2 share u with u uniform per scale, whose mean is the record's share of blue back pixels: a wash that
        # varies scale to scale (all-or-none or long-tailed shares read as stuck-on blue chips on the render). Where no scale is
        # drawn (head, fin roots) the layer is its mean, share. It fades in above lower_hs over half the countershade soft width.
        wi = np.clip((hs - IR['lower_hs']) / max(PA['soft'] / 2, 1e-6), 0, 1); wi = wi * wi * (3 - 2 * wi)
        r3 = np.mod(np.sin(SID * 93.9898 + 47.233) * 15731.743, 1.0)
        # where the scales fade out (head, bone, a chart too coarse for them) the per-scale share fades to its mean (round 6: was a switch at h > 0)
        q = IR['share'] + (np.minimum(2 * IR['share'] * r3, 1.0) - IR['share']) * amp
        col = col + (np.array(IR['ic'])[None, :] - col) * (q * wi)[:, None]
    col_g0 = col.copy()      # the ground (with its regions and iridophores), before the marks: CC4
    # coat marks grown on the skin (record paint.marks kind grown; Paint round 11's solver, coat/grown.py): solved on the skin mesh, read at
    # every texel, laid over the ground by their coverage
    if PA.get('grown'):
        from .record import cells_rgb, lab_to_lin
        T3 = []
        for k in sk:
            f = mesh.faces[k]; T3 += [[f[0], f[i], f[i + 1]] for i in range(1, len(f) - 1)]
        # fin membranes (ported 4 Dec): when a layer's record says fins true, the fin cards join the solve and their atlas texels are painted
        FP = fin_points(fins, out) if fins and any(L.get('fins') for L in PA['grown']) else None
        # the reaction runs on over the gill slits, as the flattening does (uv.slits_shut): a pattern lines its marks up along an edge, and an open slit is one. A trevally wore
        # a row of long black specks along its gill cover, like the teeth of a comb (26 Dec)
        weld, shut = slits_shut(V, getattr(B.gill, 'slits', [])); T3 = [[weld.get(int(v), int(v)) for v in t] for t in T3]
        Pg = raster([mesh.faces[k] for k in sk], [uvr['face_uv'][k] for k in sk], shut, VN, res)[0][M].astype(P.dtype) if weld else P
        G = grown_coat.grow(PA['grown'], shut, np.array(T3), Pg, form, chart, rec, cache=os.environ.get('GRD_CACHE') or os.path.join(out, 'grown_cache'),
                            fin=FP[:3] if FP else None)
        nb = len(P)
        # seat "scale" (Paint r8, advisor HP-PAINT-1 A, ported round 6): a reflector mark (iridophores in the scale pockets) is a property of whole
        # scales; drawn as the reaction's discs it read as stamped droplets that ignore the scales (Fable 11 Dec C-a, export r19 item 5)
        SEAT = {}
        for li, (L, g) in enumerate(zip(PA['grown'], G)):
            if L.get('level') == 'crest' and g['cls'] in ('spots',):
                g['core'] = np.r_[crest_whole(g['core'][:nb], M, P[:, 1] - form.sec(np.clip(P[:, 0], 0, XEND))[0]), g['core'][nb:]]
        rim_ = skin.free_rim(P, EDGES, (rec['eye']['x'], rec['eye']['y']))
        for L, g in zip(PA['grown'], G):
            if g['cls'] in ('spots',) and rim_.any(): g['core'] = np.r_[whole_off(g['core'][:nb], M, rim_), g['core'][nb:]]
        from .face import Face
        off = Face(form).off_lips(P) if any(L.get('flecks') for L in PA['grown']) else 1.0
        for L, g in zip(PA['grown'], G):
            if L.get('flecks'): g['core'][:nb] = skin.flecks(P, x, arc, off * skin.in_zones(L.get('zone'), x, hs), L['flecks'], float(np.sqrt(np.median(TA[TOK]))), int(L.get('seed', 0)))
        if any(L.get('plates') for L in PA['grown']):      # (a boxfish's bony plates, read in space so they run on over its ridges: coat/plates.py)
            hard_ = Face(form).off_lips(P) * (1 - np.clip(soft_, 0, 1)) * (1 - np.clip(rim_, 0, 1)); case_ = {}      # (no shell under the lips, the side fins' fleshy feet and the gill slit's edges)
            for n_ in rec.get('nostrils') or []: hard_ = hard_ * skin.smooth(1.2 * n_['r'], 2.0 * n_['r'], np.hypot(P[:, 0] - n_['x'], P[:, 1] - n_['y']))      # (nor at a nostril)
            for L, g in zip(PA['grown'], G):
                if L.get('plates'): g['core'][:nb] = plates.layer(P, L['plates'], shut, np.array(T3), form, rec['eye'], hard_, case_)
        if any(L.get('horn') for L in PA['grown']):      # (a horn's own colour, from where to where along it: a cowfish's are white from their feet up)
            t_, own_ = horns.along(P, form.HORNS)
            for L, g in zip(PA['grown'], G):
                if L.get('horn'): g['core'][:nb] = own_ * skin.smooth(*L['horn'], t_)
        for L, g in zip(PA['grown'], G):
            if L.get('on') in ('lips', 'upper_lip', 'over_lips'):
                on = Face(form).on_lips(P, L['on']); g['core'] = np.r_[g['core'][:nb] * on, g['core'][nb:]]
                if g['ring'] is not None: g['ring'] = np.r_[g['ring'][:nb] * on, g['ring'][nb:]]
        for L, g in zip(PA['grown'], G):
            if L.get('clump'): g['core'] = np.r_[g['core'][:nb] * skin.clumps(P, float(L['clump'][0]), float(L['clump'][1]), int(L.get('seed', 0))), g['core'][nb:]]
        for li, (L, g) in enumerate(zip(PA['grown'], G)):
            if L.get('seat') == 'scale':
                c0 = g['core'][:nb].copy(); c1, inf = seat_scales(c0, SID, SIDS, sw, float(L.get('tone_sd', 0.15)), int(L.get('seed', 7)))
                g['core'] = np.r_[c1, g['core'][nb:]]; SEAT[li] = dict(inf, partial_unseated=scale_partial(c0, SID, sw), partial=scale_partial(c1, SID, sw),
                                                                     scale_d_SL=float(2 * np.sqrt(0.82 * sp0 ** 2 / np.pi)))   # one scale's plate, as a disc (CT5's floor)
        if LK: ao_style.soften(PA['grown'], G, nb, P)      # style marks: a soft edge (ao_style.py nemo marks)
        SK = LK and LK.get('skin')
        HIDE = pigment.Hide(P, dict(PA['living']).get('cell', pigment.CELL) if isinstance(PA.get('living'), dict) else pigment.CELL) if SK and (PA.get('living') or any(L.get('living') for L in PA['grown'])) else None
        if HIDE and PA.get('living'): col = pigment.ground(col, HIDE, PA['living'])
        if SK:      # the pigment sits in the scales: densest along their edges, thinnest in the middle of each (coat/skin.py lace)
            for L, g in zip(PA['grown'], G):
                if L.get('stack') and (L.get('prepattern') or {}).get('lines'):      # (a stripe laid scale by scale from its measured course: coat/stack.py)
                    ids_, long_ = stack.scales_at(P, SIDS, sp0, OWN); q_ = form.sec(np.clip(x, 0, XEND)); st_ = stack.lay(P, P[:, 1] - q_[0], q_[1], L, ids_, plate, np.clip(sw * nyq, 0, 1), long_)
                    g['core'] = np.r_[st_['core'], g['core'][nb:]]; g['ring'] = np.r_[st_['ring'], np.zeros(len(g['core']) - nb) if g['ring'] is None else g['ring'][nb:]]; g['own_rgb'] = st_['rgb']; g['glow'] = st_['glow']; continue
                if L.get('rows'):      # (fine lines that are the rows of scales themselves: coat/stack.py rows)
                    st_ = stack.rows(P, L, hs, sw * nyq, lb_, mid, stack.scales_at(P, SIDS, sp0, OWN)[0]); g['core'] = np.r_[st_['core'], g['core'][nb:]]; g['own_rgb'] = st_['rgb']; continue
                if L.get('living') and L.get('step'): g['own_rgb'] = pigment.lay(g['core'][:nb], L['lab'], HIDE, float(L.get('fade_SL') or 0), pigment.placed(L, form))[1]      # (an edge that runs along whole scales, a sergeant major's bar, is lace's below; the colour inside it is pigment's)
                elif L.get('living'): a_, g['own_rgb'] = pigment.lay(g['core'][:nb], L['lab'], HIDE, float(L.get('fade_SL') or 0), pigment.placed(L, form)); g['core'] = np.r_[a_, g['core'][nb:]]; w_ = float((L.get('prepattern') or {}).get('lines_edge') or 0); g['ring'] = g['ring'] if g['ring'] is None or not w_ else np.r_[pigment.rim(a_, w_, HIDE, pigment._words(L)), g['ring'][nb:]]; continue      # (cells of pigment, dense or thin: coat/pigment.py)
                if L.get('flecks') or (L.get('airbrush') and L.get('fade_SL')): continue          # (record airbrush: one tone runs into the next over many scales with no net between them, a triggerfish's black into its cream; laced, it ended scale by scale like a torn edge)
                a_, b_ = skin.lace(P, g['core'][:nb], None if g['ring'] is None else g['ring'][:nb], mid_u, inked, sp0, SK, L.get('fade_SL'), float((L.get('prepattern') or {}).get('lines_edge') or 0), float(L.get('ring_soft') or 0), float(L.get('step') or 0), SIDS, float(L.get('melt') or 0)); g['core'] = np.r_[a_, g['core'][nb:]]
                if b_ is not None: g['ring'] = np.r_[b_, g['ring'][nb:]]
                if L.get('waver'):
                    a_, b_ = skin.waver(P, g['core'][:nb], None if g['ring'] is None else g['ring'][:nb], float(L['waver']), sp0); g['core'] = np.r_[a_, g['core'][nb:]]
                    if b_ is not None: g['ring'] = np.r_[b_, g['ring'][nb:]]
        by_scale = [any((L.get('heart') or {}).get(k_) for k_ in ('patch', 'down')) for L in PA['grown']]
        if any(by_scale): ids_ = skin.cell_ids(SIDS, P); G = [dict(g, ids=ids_, hs=hs) if b_ else g for b_, g in zip(by_scale, G)]      # (coat/grown.scale_patches, melted)
        for L, g in zip(PA['grown'], G):      # (the warm shade outside a stripe's dark border)
            if g.get('glow') is not None and (L['stack'] if isinstance(L['stack'], dict) else {}).get('glow_lab'): q_ = float(L['stack'].get('glow', 0.5)) * g['glow'][:, None]; col = col * (1 - q_) + np.asarray(lab_to_lin(L['stack']['glow_lab']), float)[None] * q_
        col_g = col.copy()
        col = grown_coat.paint(col, [dict(g, core=g['core'][:nb], ring=None if g['ring'] is None else g['ring'][:nb]) for g in G], cells_rgb, P, PA['grown'])
        if SK: col = skin.net(col, np.max([np.zeros(nb)] + [g['core'][:nb] for g in G if g.get('own_rgb') is None], axis=0), plate, inked, SK)
        if HIDE and isinstance(PA.get('living'), dict) and PA['living'].get('seams'): col = pigment.seams(col, plate, P, pigment.placed(dict(living=PA['living']['seams']), form, 'at'))
        # coat stats for the coat checks (checks.py coat_checks: CT2 face calm, CT3 fins carry a fins-true layer)
        E_ = rec['eye']; R_ = E_['d'] / 2; de = np.sqrt((P[:, 0] - E_['x']) ** 2 + (P[:, 1] - E_['y']) ** 2 + (np.abs(P[:, 2]) - abs(E_.get('z', 0.0))) ** 2)
        face = de < 3 * R_; head = (P[:, 0] < rec['gill_u']) & ~face; flank = (P[:, 0] > rec['gill_u'] + 0.05) & (P[:, 0] < 0.75)
        CS = []
        for L, g in zip(PA['grown'], G):
            a_ = np.maximum(g['core'][:nb], g['ring'][:nb] if g['ring'] is not None else 0)
            dia = None
            if g['cls'] in ('spots',):     # built mark diameter (CT5): connected marks (core > 0.5) on the atlas, each by its own skin area
                IMG = np.zeros((res, res), bool); IMG[M] = g['core'][:nb] > 0.5
                a_fl = float(np.median(TA[TOK & flank]))          # skin area of a flank texel (SL^2); texels at the atlas edge take it
                AI = np.zeros((res, res)); AI[M] = np.where(TOK, TA, a_fl); dia = mark_diameter(IMG, AI, 3 * a_fl)
            mk = g['core'][:nb] > 0.5; ctr = None
            if mk.sum() >= 10:      # the marks' built lightness against the ground they lie on (CC2), CIE L* of the base colour: each mark
                # (connected texels over 0.5 on the atlas) by its most expressed texel (its centre), median over the marks
                from scipy import ndimage as _nd
                pf = (0.86 + 0.14 * hh) / (0.86 + 0.14 * HBAR)
                IMG = np.zeros((res, res), bool); IMG[M] = mk; lbl_, n_ = _nd.label(IMG)
                CI = np.zeros((res, res)); CI[M] = g['core'][:nb]; LA = np.zeros((res, res)); LA[M] = lstar(col * pf[:, None]); LG = np.zeros((res, res)); LG[M] = lstar(col_g * pf[:, None])
                on_ = np.flatnonzero(lbl_)      # (only the marks' own texels are sorted, not the whole atlas)
                pk_ = pks_ = np.array(np.unravel_index(on_[np.ravel(_nd.maximum_position(CI.ravel()[on_], lbl_.ravel()[on_], range(1, n_ + 1)))], lbl_.shape))
                HS = np.zeros((res, res)); HS[M] = hs; pk_ = tuple(pk_[:, HS[tuple(pk_)] > PA['line']])    # marks above the countershade line (the measured upper flank)
                if len(pk_[0]) < 5: pk_ = tuple(pks_)
                ctr = dict(L_ground=float(np.median(LG[pk_])), L_mark=float(np.median(LA[pk_])), core_peak=float(np.median(CI[pk_])), n=int(n_), dark=bool(dark_layer(L, g, cells_rgb, PA)))
            CS.append(dict(cls=g['cls'], diameter_SL=dia, contrast=ctr, seat=SEAT.get(len(CS)), fins=bool(L.get('fins')), areas=L.get('areas', True), face=float(a_[face].mean()) if face.any() else None, head=float(a_[head].mean()) if head.any() else None,
                           flank=float(a_[flank].mean()) if flank.any() else None, fin=float(np.maximum(g['core'][nb:], 0).mean()) if FP and len(g['core']) > nb else None))
        import json as _json
        COAT_STATS['layers'] = CS; COAT_STATS['texels'] = texel_stats(P, TA, TOK, rec, form)
        if FP:
            fb = np.asarray(Image.open(os.path.join(out, 'fin_base.png')).convert('RGBA'), float)[::-1] / 255.0
            lin = np.where(fb[..., :3] <= 0.04045, fb[..., :3] / 12.92, ((fb[..., :3] + 0.055) / 1.055) ** 2.4)
            yy, xx = FP[3]; fc = lin[yy, xx]
            fc = grown_coat.paint(fc, [dict(g, own_rgb=None, ids=None, hs=None, core=g['core'][nb:], ring=None if g['ring'] is None else g['ring'][nb:]) for g in G], cells_rgb, FP[2], PA['grown'])
            if SK and getattr(form, 'FIN_SHADE', None) is not None:      # a mark on a fin lies in the same rays and web as the fin's own colour
                on_ = np.max([np.maximum(g['core'][nb:], 0 if g['ring'] is None else g['ring'][nb:]) for g in G], axis=0).clip(0, 1); sh_ = form.FIN_SHADE[yy, xx]
                fc = np.maximum(fc, 1e-4) ** (1 + on_ * sh_[:, 0])[:, None] * (1 - on_ * (1 - sh_[:, 1]))[:, None]
                if 'see_dense' in LK['fin']: a_ = fb[yy, xx, 3]; fb[yy, xx, 3] = np.where(a_ > 0.5, a_ + (1 - a_) * on_, a_)      # a mark's pigment fills the web it lies in: no light through a black edge (0.5: the outline's own soft edge is left)
            lin[yy, xx] = fc; fb[..., :3] = np.where(lin <= 0.0031308, 12.92 * lin, 1.055 * np.clip(lin, 0, 1) ** (1 / 2.4) - 0.055)
            Image.fromarray((np.clip(fb[::-1], 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(out, 'fin_base.png'))
    col = col * (0.86 + 0.14 * hh[:, None]) / (0.86 + 0.14 * HBAR)   # scale-pocket pigment only, mean-neutral (naked skin = a scale's mean)
    mt = PA['metal']; metal = mt['back'] * wb + mt['belly'] * (1 - wb)
    # skin over bone is duller, by the bone's share of its step: it runs out with the bone, so a buried outline draws no line
    metal = metal * (0.75 + 0.25 * hh) / (0.75 + 0.25 * HBAR) * (1 - 0.2 * PW) if not PA.get('silvery') else metal * (1 - 0.2 * PW)
    rough0 = PA['rough'] * wb + (PA.get('rough_mirror', PA['rough']) if PA.get('silvery') else PA['rough']) * (1 - wb)
    rough = rough0 + 0.18 * (1 - hh) * (wb if PA.get('silvery') else 1) + 0.1 * PW
    if LK: metal, rough = ao_style.material(LK, w_back, w_bel, PW)
    if LK and PA.get('shine') and not PA.get('silvery'): metal = np.maximum(metal, skin.shine(P, PA['shine'], wb, SID, sw, skin.smooth(rec['gill_u'] + 0.03, rec['gill_u'] - 0.05, x), sp0, list(zip(PA.get('grown') or [], G)), nb, bare=skin.face_plates(OWN[1:], len(P)) if len(OWN) > 1 else None) * (1 - 0.2 * PW))
    if LK and rec.get('ao_wet') is not None: rough = rough + VELVET * (1 - rec['ao_wet'])
    if LK and PA.get('silvery'):
        # paint.ground.mirror: how much of its mirror the flank holds. A whole mirror shows whatever stands before it: as a trevally turned, its belly went from sand white to the dark blue of
        # open water within a quarter of a second while its duller cheek stayed white, with a hard edge at the gill cover (seen in film, 25 Dec; no still showed it). At 0.5 flank and cheek hold the same.
        face_ = skin.smooth(rec['gill_u'] + 0.03, rec['gill_u'] - 0.05, x); metal = metal * (1 - (1 - w_back) * (1 - silver_share(face_, float(PA.get('mirror', 1.0)))))
    if LK and PA.get('grown') and G: metal = ao_style.pigment_metal(metal, PA['grown'], G, nb)    # melanophores over the mirror
    JW = np.zeros(len(P))
    mark_cover = np.max([np.maximum(g['core'][:nb], 0 if g['ring'] is None else g['ring'][:nb]) for g in G], axis=0) if PA.get('grown') and G else None
    if LK and (PA.get('silvery') or (metal > LIP_MIRROR).any()):
        from .face import Face
        F_ = Face(form); k_ = 1.0 if PA.get('silvery') else np.clip(metal / LIP_MIRROR, 0, 1)      # (a fish that is silver by its marks alone, a sergeant major: as far as its lips are a mirror)
        if mark_cover is not None and not F_.plate: mark_cover = np.max([np.zeros(nb)] + [g['core'][:nb] for L_, g in zip(PA['grown'], G) if L_.get('on')], axis=0)      # (round such lips only a mark of the lips' own counts as their colour: the turquoise that lies
        # under a sergeant major's silver cheek stood bare round its mouth, mint green, 3 Jan 2027)
        col, metal, rough = soft_lips(col, metal, rough, k_ * F_.on_lips(P, 'fold'), k_ * F_.on_lips(P, 'rolls'), 0 if mark_cover is None else np.clip(mark_cover, 0, 1), plate=bool(F_.plate), seen=bool(PA.get('as_seen')))
    if LK and LK.get('skin'):
        SK = skin.of_species(LK['skin'], rec.get('style'), PA.get('silvery'))
        # (a mark is fullest in its middle; a tone the ground runs into, record airbrush or fade_SL, is ground and has no middle: a sergeant major's pearl throat was lit 12 L* over the belly it is one with, 26 Dec)
        marks_ = [np.maximum(g['core'][:nb], 0 if g['ring'] is None else g['ring'][:nb]) for L, g in zip(PA['grown'], G) if not (L.get('airbrush') or L.get('fade_SL'))] if mark_cover is not None else []
        pure = col; col = skin.living(col, P, hd_s, SK, np.max(marks_, axis=0) if marks_ else None, col_g0)
        E_ = rec['eye']; eye_ = (E_['x'], E_['y'], E_['d'] / 2); feet = np.concatenate([np.asarray(f_['V'], float)[np.asarray(f_['UV'], float)[:, 1] < np.asarray(f_['UV'], float)[:, 1].min() + 0.02] for f_ in fins.values()]) if fins else np.zeros((0, 3))
        T_, blood = skin.thin(P, hs, feet, eye_, rec['gill_u'], float(P[:, 0].min())); yy_, xx_ = np.nonzero(M); e_ = np.array([np.cos(np.linspace(0, 6.283, 9)), np.sin(np.linspace(0, 6.283, 9))]).T * eye_[2] * 1.15 + eye_[:2]
        z_ = lambda q: np.concatenate([np.c_[q, np.full(len(q), s_ * form.sec(np.clip(eye_[0], 0, XEND))[2] * 0.8)] for s_ in (1, -1)]); g_x = np.full(5, rec['gill_u'] + 0.01); c_g, a_g, _ = form.sec(g_x)
        roots = np.concatenate([z_(e_), z_(np.c_[g_x, c_g + a_g * np.linspace(-0.8, 0.7, 5)]), feet[::max(len(feet) // 60, 1)]])
        VE = skin.vessels(P, np.c_[xx_, yy_], roots, res)[M]; scaled = np.clip(amp0, 0, 1)
        col = skin.layers(col, P, hs, SK, T_, blood, VE, SID, scaled, h0, [v_ * (wb if PA.get('silvery') else 1) for v_ in skin.flesh(P, hs, eye_, rec['gill_u'], XEND, float(P[:, 0].min()))], cover=mark_cover); col = skin.keep_hue(pure, col, P); own_c = col
        if LK.get('near_skin') and OWN:      # up close every scale wears one colour (coat/skin.own_paint); the school's copy stays smooth, its scales are under a pixel
            hard = np.max([np.zeros(len(P))] + [np.maximum(g['core'][:nb], 0 if g['ring'] is None else g['ring'][:nb]) for L, g in zip(PA['grown'], G) if not (L.get('airbrush') or L.get('fade_SL'))], axis=0) if PA.get('grown') else None
            own_c = col.copy()
            for i_, (w_, on_, ids_, size_, bare_) in enumerate(OWN): own_c[on_] += skin.own_share(w_, sn[on_] if PALE else None)[:, None] * (skin.own_paint(col[on_], P[on_], skin.cell_ids(ids_, P[on_]), size_, seed=i_, hard=None if hard is None else hard[on_], bare=bare_) - col[on_])
        own_c, col = [skin.margins(c_, P, EDGES, eye_, SK) for c_ in (own_c, col)]; np.save(os.path.join(out, 'skin_vein.npy'), VE.astype(np.float32))
        if fins:      # the fins are the same skin: the back fin takes the back's deep end of the pigment, the anal fin the belly's
            Q_, (r_, c_i) = fin_points(fins, out)[2:]; at_ = os.path.join(out, 'fin_base.png'); fb = np.asarray(Image.open(at_).convert('RGBA'), float)[::-1] / 255.0
            q_ = fb[r_, c_i, :3]; q_ = np.where(q_ <= 0.04045, q_ / 12.92, ((q_ + 0.055) / 1.055) ** 2.4); own_ = q_; hq_ = np.clip(Q_[:, 1] / (1.6 * float(np.max(form.sec(np.linspace(0.1, XEND, 60))[1]))), -1, 1); hq_ = np.where(on_fins(fins, PA.get('fins_own_hue') or (), r_, c_i), np.maximum(hq_, 0), hq_)      # (but a fin of a pigment of its own holds it whole below as well: a bluestripe snapper's belly fins are its strongest lemon, and in the belly's pale end they came out cream, 26 Dec)
            q_ = skin.living(q_, Q_, hq_, dict(LK['skin'], drift=0.0))
            Tq, bq = skin.thin(Q_, np.zeros(len(Q_)), feet, eye_, -1.0, -9.0); q_ = skin.layers(q_, Q_, np.zeros(len(Q_)), LK['skin'], Tq, bq, None if getattr(form, 'FIN_SHADE', None) is None else 0.8 * form.FIN_SHADE[r_, c_i, 2]); q_ = skin.fin_tone(own_, skin.keep_hue(own_, q_, Q_))      # (as on the body: a clear yellow side fin leaned 15 deg to red and stood there as a brown plank, 25 Dec)
            fb[r_, c_i, :3] = np.where(q_ <= 0.0031308, 12.92 * q_, 1.055 * np.clip(q_, 0, 1) ** (1 / 2.4) - 0.055); Image.fromarray((np.clip(fb[::-1], 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(at_)
    else: own_c = col
    lay = both_alike(P, fins) if fins else None
    if lay:
        own_c = lay(own_c)
        col, metal, rough = lay(col), lay(metal), lay(rough)
    if LK and LK.get('near_skin'):
        at_ = os.path.join(out, 'near_skin.npy'); NS = np.load(at_); q_ = NS[M]; q_[:, 2:] *= skin.lean_share(metal, float((rec.get('style') or {}).get('lean', 1.0)))[:, None]
        at2_ = os.path.join(out, 'body_lean.npy')
        if os.path.exists(at2_):
            bl_ = np.load(at2_); v_ = bl_[M] * skin.lean_share(metal, float((rec.get('style') or {}).get('lean', 1.0)))[:, None]; bl_[M] = lay(v_) if lay else v_; np.save(at2_, bl_)
        for i_, (w_, on_, ids_, size_, bare_) in enumerate(OWN): q_[on_, 1] += w_ * skin.own_tone(P[on_], skin.cell_ids(ids_, P[on_]), size_, metal[on_], seed=i_, silvery=bool(PA.get('silvery')), bare=bare_, light=(own_c[on_] @ np.array([0.2126, 0.7152, 0.0722])))
        NS[M] = lay(q_) if lay else q_; np.save(at_, NS.astype(np.float32))
    for n_ in pits(getattr(B, 'nostrils', []), V):      # (a nostril's inside is bare dusky skin with no silver on it: the lower wall of each pit, turned to the sun, was a white crumb on a dark brow)
        in_ = 1 - skin.smooth(NARE[0] * n_['r'], NARE[1] * n_['r'], np.where(P[:, 2] * n_['side'] > 0, np.hypot(P[:, 0] - n_['x'], P[:, 1] - n_['y']), 1.0)); col, own_c, metal = [q * (1 - (1 - k_) * (in_[:, None] if q.ndim > 1 else in_)) for q, k_ in ((col, NARE[2]), (own_c, NARE[2]), (metal, 0.2))]
    own = (own_c if LK and LK.get('near_skin') else col, metal, rough)      # (the coat before the tail's colour runs forward into the stalk: up close the tail stands in a foot of the stalk's own skin, cage/fin_foot.py, and that tint stood on it as a blue corner, 24 Dec)
    if fins: col, metal, rough, JW, COAT_STATS['join'] = join_coat(col, metal, rough, P, fins, out, form, LK['fin']['rough'] if LK else 0.5, marks=mark_cover, ground=None if mark_cover is None else col_g0 * ((0.86 + 0.14 * hh) / (0.86 + 0.14 * HBAR))[:, None], skin_out=LK['fin'].get('skin_out', 0.0) if LK else 0.0)
    if LK: ys_, xs_ = np.nonzero(M); COAT_STATS['own'] = skin.own_range(col, P, np.c_[xs_ + 0.5, res - ys_ - 0.5] / res, G if PA.get('grown') else None, len(P), XEND)
    # skin coat stats (round 6 gates, checks.coat_skin_checks): back colour (CC4), the colour/material profile across the gill opening (CC5),
    # relief steps and sampling (CC6)
    COAT_STATS.update(skin_stats(col, metal, rough, P, hs, wb, h, amp, per, M, rec, h_c=scale_lattice(la_, lb_)[0] * amp, col_ground=col_g0 * ((0.86 + 0.14 * hh) / (0.86 + 0.14 * HBAR))[:, None], off_bone=((PID == 0) | (PW < 0.02)) & (JW < 0.02)))     # (the gill opening's profile reads the coat, not a fin's join beside it)
    import json as _json
    _json.dump(COAT_STATS, open(os.path.join(out, 'coat_stats.json'), 'w'), indent=1)

    def img(a, fill):
        o = np.zeros((res, res) + a.shape[1:]) + fill; o[M] = a; return o
    BASE = img(col, 0); ORM = np.stack([img(np.ones(len(P)), 1), img(rough, 0.5), img(metal, 0)], -1)
    np.save(os.path.join(out, 'body_mask.npy'), M)
    BASE = dilate(BASE, M); ORM = dilate(ORM, M)
    save_png(BASE, os.path.join(out, 'body_base.png')); save_png(ORM, os.path.join(out, 'body_orm_pre.png'), False)
    if LK and fins: save_png(dilate(img(own[0], 0), M), os.path.join(out, OWN_COAT[0])); save_png(dilate(np.stack([img(np.ones(len(P)), 1), img(own[2], 0.5), img(own[1], 0)], -1), M), os.path.join(out, OWN_COAT[1]), False)
    return [dict(region='scales (height, UV)', source='row rule: record scales.lateral_line, body-area size pass'),
            dict(region='lateral line (height, UV)', source='record scales.ll_frac')]
