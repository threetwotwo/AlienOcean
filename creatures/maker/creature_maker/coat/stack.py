"""A stripe the way a scaled fish wears it: a stack of single scales (record layer word `stack`, 30 Dec).

Close up a bluestripe snapper's blue line is no ribbon (iNaturalist observations 147415269, 25906811, 14126203): every scale it crosses holds its own field of platelets. Each field ends at its own
height, so the line has a saw's edge; its rim is combed into three or four streaks; the scales' free edges stand in it as thin dark seams with a pale plate between; the dark border is thick on one
scale and missing on the next, brown and warm on its outer side; and toward its ends the line goes out scale by scale. Drawn as one course with one breadth and one border it read as a ribbon, hard
and even, to blind judges on 25 and 29 Dec, whatever was done to its edge afterwards (lace, waver).

So the line is laid scale by scale from the measured course itself (prepattern.lines, lines_w, lines_taper, lines_strength, lines_edge), and the scales are the skin's own (maps' scale ids). On
the head and on bare skin the scales are far smaller than the line is broad: there it swings slowly and its border is a soft shade."""
import numpy as np
from .skin import _toss, grid_noise, smooth, to_lab, to_rgb

STRAY = 0.22        # ESTIMATE from the three photos: how far one scale's field ends above or below its neighbours', as a share of the line's half breadth
DRIFT = 0.16        # ... and how far the line swells and thins along its run (over DRIFT_RUN scales)
DRIFT_RUN = 5.0
COMB = 0.16         # ... and the streaks of its rim, across the run
COMB_WIDE = 0.24    # their breadth, in scale lengths
BORDER_LEAST = 0.85      # how faint the dark border is on the scale where it is faintest
BORDER_SOFT = 2.2      # its outer side runs out this much softer than the blue ends
END = 0.40          # toward an end, how much later one scale goes out than the next
BARE_BORDER = 0.70  # what is left of the border on skin without scales (the snout: there the line lies soft in the skin)
SEAM = 0.30         # how plainly the scales' free edges stand in the line: a whisper. At 0.55 the line was snakeskin, a braided cord (blind judge 44, 30 Dec)
TONE = 5.0          # ESTIMATE: how far one scale's lightness lies from its neighbours', L*
LOW = -0.05, -0.35  # over these heights (half depths) a line comes to face the sand, whose warm light turns its blue to mint: `low` answers that
SOFT = 0.045        # the edge of one scale's field, in scale lengths


def cut(pl, n=2):
    """a course through its measured stations, corners cut and ends kept (coat/grow_rd.js cutCorners)"""
    q = np.asarray(pl, float)
    for _ in range(n): q = np.r_[q[:1], np.stack([0.75 * q[:-1] + 0.25 * q[1:], 0.25 * q[:-1] + 0.75 * q[1:]], 1).reshape(-1, 2), q[-1:]]
    return q


def taper_at(T, j, a, b):
    q = (T[j] if j < len(T) else (0, 0)) if isinstance(T, (list, tuple)) else (T, T); e = lambda d, w: np.clip(d / w, 0, 1) if w > 0 else np.ones(len(d)); return np.minimum(e(a, q[0]), e(b, q[1]))


def lay(P, dy, hu, L, ids, plate, scaled, size):
    """P: skin points (SL); dy: height over the section's middle (SL), hu: half the section's height there (SL): a course's stations are read in it; ids: the scale each point lies on,
    at some of its sub-points (skin.cell_ids; the flank's scales, the head's smaller ones); plate: 0 on a scale's free edge .. 1 on its plate; scaled: how much of the skin is scaled; size: a scale's length there (SL, one per point). -> dict(core, ring, glow 0..1, rgb linear, a colour at every point)"""
    PB, W = L['prepattern'], dict(L['stack'] if isinstance(L['stack'], dict) else {}); g_ = lambda k, d: float(W.get(k, d)); n = len(P); s = P[:, 0]; core, ring, glow = np.zeros(n), np.zeros(n), np.zeros(n)
    he = float(PB.get('lines_edge') or 0); gl = g_('glow_SL', 0.004); side = np.where(P[:, 2] >= 0, 0.0, 41.0); comb_, slow = grid_noise(61), grid_noise(67); across = np.zeros(n)
    for j, pl in enumerate(PB['lines']):
        q = cut(pl); s0, s1 = q[0, 0], q[-1, 0]; w0 = float(PB['lines_w'][j]) / 2; st = float((PB.get('lines_strength') or [1] * (j + 1))[j]); on = np.nonzero((s > s0 - w0) & (s < s1 + w0))[0]
        if not len(on): continue
        so = s[on]; yl = np.interp(so, q[:, 0], q[:, 1]) * hu[on]; near = np.abs(dy[on] - yl) < 3 * w0 + he * 2 + 3 * gl; on, so, yl = on[near], so[near], yl[near]
        if not len(on): continue
        m = (np.interp(so + 0.004, q[:, 0], q[:, 1]) - np.interp(so - 0.004, q[:, 0], q[:, 1])) / 0.008 * hu[on]; d = (dy[on] - yl) / np.sqrt(1 + m * m); up = d > 0; sz = size[on]; sd = side[on]; sc = scaled[on]
        tp = taper_at(PB.get('lines_taper') or 0, j, so - s0, s1 - so); swell = 1 + g_('drift', DRIFT) * slow(so / (DRIFT_RUN * sz) + sd + 7 * j, np.where(up, 3.0, 9.0) + j)
        # on scales the field ends with each scale; the head's scales and bare skin are far smaller than the line is broad, and there it swings slowly instead (cut off by every tiny scale it grew a fur)
        big = max(float(size.max()), 1e-6); swing = 1.5 * (1 - sc) * slow(so / (1.6 * big) + sd + 11 * j, np.where(up, 13.0, 19.0) + j); stray = g_('stray', STRAY); shade = BARE_BORDER + (1 - BARE_BORDER) * sc
        rough = g_('comb', COMB) * w0 * comb_(so / (COMB_WIDE * big) + sd, d / (0.7 * big) + 5 * j) * (0.35 + 0.65 * sc); e = SOFT * big * (1 + 0.8 * (1 - sc)); a, r, o = np.zeros(len(on)), np.zeros(len(on)), np.zeros(len(on)); D = np.abs(d)
        run = w0 * swell * (0.25 + 0.75 * tp ** 0.8)      # the line's half breadth here, before any scale has its say
        for S in ids:
            S = np.asarray(S)[on]; own = 2 * np.where(up, _toss(S, 71), _toss(S, 72)) - 1; half = run * (1 + stray * (sc * own + swing)); here = sc * smooth(0.0, 0.22, tp - END * _toss(S, 73) * (1 - tp)) + (1 - sc) * smooth(0.0, 0.6, tp)
            # the border is one calm shade along the whole line, and the scales' fields reach into it: broad beside a short one, thin beside a long one. Drawn round every field by itself it broke into crumbs
            much = BORDER_LEAST + (1 - BORDER_LEAST) * (sc * np.where(up, _toss(S, 74), _toss(S, 75)) + (1 - sc) * 0.5); rim = run * (1 + 0.35 * stray * (sc * own + swing)) + he * (0.45 + 0.55 * tp)
            a += (1 - smooth(half - e, half + e, D + rough)) * here; r += (1 - smooth(rim - BORDER_SOFT * e, rim + BORDER_SOFT * e, D + 0.4 * rough)) * much * shade * here; o += np.exp(-(np.clip(D - rim, 0, None) / gl) ** 2) * here
        k = st / len(ids); hit = a * k > core[on]; core[on] = np.maximum(core[on], a * k); ring[on] = np.maximum(ring[on], r * k); glow[on] = np.maximum(glow[on], o * k * (0.4 + 0.6 * sc)); across[on] = np.where(hit, np.clip(np.abs(d) / w0, 0, 1), across[on])
    # inside: a pale plate, the scale's free edge as a darker seam, each scale a tone of its own, and the rim deeper than the middle
    from ..record import lab_to_lin
    rgb = np.repeat(np.asarray(lab_to_lin(L['lab']), float)[None], n, 0); on = np.nonzero(core > 0.004)[0]
    if len(on):
        base, mid, seam = (np.asarray(v, float) for v in (L['lab'], W.get('plate_lab', L['lab']), W.get('seam_lab', L['lab']))); tone = np.mean([_toss(np.asarray(S)[on], 76) for S in ids], 0) - 0.5; sc = scaled[on]
        pale = np.clip(1.15 - across[on] ** 2 + 0.5 * tone * (0.45 + 0.55 * sc), 0, 1) * (0.45 + 0.55 * np.where(sc > 0, plate[on], 1)); pale = pale * (1 - (0.08 + 0.22 * sc) * np.clip(comb_(s[on] / (0.5 * COMB_WIDE * size[on]) + side[on] + 17, dy[on] / size[on]), 0, 1)); dark = sc * (1 - plate[on]) * g_('seam', SEAM)
        lab = base[None] + (mid - base)[None] * pale[:, None]; lab = lab + (seam[None] - lab) * dark[:, None]; lab = lab + np.asarray(W.get('low') or (0, 0, 0), float)[None] * smooth(-LOW[0], -LOW[1], -dy[on] / np.maximum(hu[on], 1e-6))[:, None]; lab[:, 0] = np.clip(lab[:, 0] + g_('tone', TONE) * tone * (0.45 + 0.55 * sc), 2, 100); rgb[on] = to_rgb(lab)
    return dict(core=core, ring=np.clip(ring, 0, 1), glow=np.clip(glow, 0, 1), rgb=rgb)


def scales_at(P, SIDS, size, own, reads=(0, 3, 12, 15)):
    """-> (ids at some of each point's sub-points, scale length): the flank's scales, and where the head's smaller ones or the fields of bare skin cover more than half, those. own: maps' OWN list"""
    from .skin import cell_ids
    ids = [np.array(S, float) for S in cell_ids([SIDS[k] for k in reads], P)]; long = np.full(len(P), float(size))
    for i, (w, on, Q, z, _) in enumerate(own[1:]):
        w = np.asarray(w) if len(w) == len(on) else np.asarray(w)[on]; here = w > 0.5 * max(float(w.max()) if len(w) else 0.0, 1e-6); at = np.asarray(on)[here]
        for S, q in zip(ids, cell_ids([np.asarray(q)[here] for q in Q], P[at])): S[at] = q + 3.7e6 * (i + 1)
        long[at] = z
    return ids, long


ROW_STRAY = 0.22      # ESTIMATE from the same photos: how far the line between two rows of scales swings, of half a row, from scale to scale


def rows(P, L, hs, scaled, row, mid, ids):
    """the fine lines along a belly (record layer word `rows`): no lines at all up close but the rows of scales themselves, every scale with a pale field in its middle and the ground's warm pigment left
    between one row and the next, so from a little way off they read as thin pale and gold lines, and near by as strings of pale beads (iNaturalist observations 147415269, 25906811). Painted as courses of
    their own beside the scales' they cut through them and smeared (blind judge, 29 Dec). hs: height in half depths; scaled: how much of the skin is scaled; row: a point's place among the rows of scales
    (whole numbers between two rows); mid: how near it lies to its scale's middle. rows: {top: [[s, h], ..] the course they begin under, soft: over how much of the half depth, end: over how much of the
    body they come and go at its two ends (SL), bottom: [h where they are whole, h where they are gone], dot_lab, line_lab, dot, line: how strong, fill: how much of a scale the pale field fills}.
    -> dict(core, rgb)"""
    from ..record import lab_to_lin
    W = L['rows']; g_ = lambda k, d: float(W.get(k, d)); q = cut(W['top']); s = P[:, 0]; e = g_('end', 0.06); hs = np.asarray(hs); lo, hi = W.get('bottom') or [-0.9, -0.6]; toss = [np.mean([_toss(np.asarray(S), k) for S in ids], 0) for k in (81, 82)]
    under = np.interp(s, q[:, 0], q[:, 1]) - hs + 0.5 * g_('soft', 0.1) * (toss[0] - 0.5)      # (they begin scale by scale)
    zone = smooth(0, g_('soft', 0.1), under) * smooth(q[0, 0], q[0, 0] + e, s) * (1 - smooth(q[-1, 0] - e, q[-1, 0], s)) * smooth(min(lo, hi), max(lo, hi), hs) * np.clip(scaled, 0, 1)
    off = np.abs(2 * np.mod(row, 1.0) - 1) + ROW_STRAY * (2 * toss[0] - 1); line = smooth(0.50, 0.95, off) * (0.6 + 0.4 * toss[1]) * g_('line', 0.8); f = 0.62 - 0.55 * g_('fill', 0.6); dot = smooth(f - 0.2, f + 0.2, mid) * (0.65 + 0.35 * toss[1]) * g_('dot', 0.7) * (1 - line)
    a = line + dot; share = line / np.maximum(a, 1e-6); rgb = np.asarray(lab_to_lin(W['line_lab']), float)[None] * share[:, None] + np.asarray(lab_to_lin(W['dot_lab']), float)[None] * (1 - share)[:, None]
    return dict(core=np.clip(a, 0, 1) * zone, rgb=rgb)
