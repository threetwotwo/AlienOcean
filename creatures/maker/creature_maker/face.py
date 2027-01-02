"""The head as one form, from the skull out: the skin a lens at half a metre sees (the near level, cage/near.py).

Built like the real thing: the loft (form.sd_body) is the trunk and the skull's outline; on it lie the parts a bony fish's face is made
of, each where the record's own bones put it and each a volume of its own, joined by flesh (smooth unions), not lines drawn on a skin:
  lips       two round rolls of flesh along the jaws' edges (record lips.up / lips.lo), full at the snout, thinner to the corner
  gum fold   the skin turns in behind the rolls, so a roll has a back
  maxilla    a flat bar behind the upper lip that widens to its rounded end (record maxilla.line, mouth.maxilla_h)
  cheek      the jaw muscle's mound between the eye, the jaw joint and the preopercle
  covers     preopercle and gill cover end in soft edges that stand off the skin behind them (record cover.preop / cover.rear)
Every length is in body lengths (SL). `Face(form).sd(P)` is a signed distance like form.sd_body's.

The older route (form.sd_full: bone plates and lips as 0.3 % SL steps over the loft) is what the plain levels are laid on; seen from a
metre away both draw the same outline, and the bake carries the difference.
"""
import numpy as np
from scipy.ndimage import map_coordinates, spline_filter
from scipy.spatial import cKDTree
from .form import smax, smin, sstep

LIP_R = 0.38       # DEFAULT: a lip roll's radius / the record's lip height
LIP_TOP = 0.42     # DEFAULT: ... never over this share of the snout's height above the mouth (a low snout)
LIP_LEN = (0.16, 0.18)     # DEFAULT: ... nor over these shares of the jaw's length (upper, lower): a tiny mouth has thin lips
LIP_PROUD = 0.08   # DEFAULT: how far a roll stands out of the skin, x its radius (0.3 with a fold of 0.45 was a shelf round the snout, a flat beak from the front, 22 Dec)
FOLD = 0.2         # DEFAULT: depth of the gum fold behind the rolls, x the larger roll's radius
CHEEK = 0.004      # DEFAULT: height of the cheek's mound (CC0 scans of giant and bigeye trevally and a snapper, 22 Dec: the whole cheek has 0.15-0.23 % SL of relief at 2 % SL; 0.012 drew 0.53)
COVER, PREOP = 0.0036, 0.0013      # DEFAULT: step at the gill cover's and the preopercle's free edge (the same scans: 0.23 and under 0.15 % SL; skin runs over both bones)
EDGE = (0.0075, 0.0065)      # DEFAULT: width of those steps, the cover's and the preopercle's (soft skin over bone, not a cut), all of it behind the bone's own edge, which stands at full height
MAXI_W = 0.005     # DEFAULT: ... and how wide its edge's slope is: a sheer step cannot be carried by the near level's quads and came out in teeth
MAXI = 0.0025      # DEFAULT: how far the maxilla's bar stands out of the skin
PLATE_R = (0.7, 0.36)      # DEFAULT: with a plate (record mouth.plate) the maxilla is a blade, half as tall as this: x the upper roll's radius where it begins, x the eye's radius at its blunt end (living bluestripe
                   # snappers, iNaturalist 25906811 and 14126203: 0.31 to 0.39 of the eye's width from edge to edge there)
RIM = (0.0005, 0.0065, 0.0045)      # DEFAULT: the cover's soft rear rim is a small roll: its height, how far before the edge its crest lies, its half width. On living snappers, trevallies and wrasses it catches a pale line, with a wide soft shade
                   # behind it, and the preopercle hardly shows; two equal sharp lines read as engraved (two blind judges, 25 Dec); twice as high and bright, as a pasted disc (26 Dec)
PLATE_OUT, PLATE_W = 0.0044, 0.0042      # DEFAULT: how far it stands out over the lower lip and the cheek, and how wide its edge's slope is
PLATE_FROM, PLATE_PAST, PLATE_DIP = 0.22, 0.10, 0.25     # DEFAULT: it leaves the lip at this share of the jaw, runs past the corner by this share of the jaw's length, and hangs under the mouth's line by this share of its half height there
SPATULA = (0.55, 0.1, 0.6)      # DEFAULT: ... a blade that ends cut straight (record mouth.plate_end) hangs this much instead, is cut this far past its last point and rounded by this, x its half height there
LOWER_FULL = (1.15, 0.6)   # DEFAULT: ... and the lower lip is a cushion, this x its own height at the middle and at the corner, that sinks under the blade: not a roll that thins to a spike
GROWN = (0.6, 0.2)       # DEFAULT: lips grown out of the snout (record mouth.grown, 0 .. 1): how much wider the skin's sweep from the snout onto the roll is, x its radius, and how much further round a small beak thins out, x the
                          # jaw's length. Unset, the roll is set on the snout with a crease: on a sergeant major two grey pads, on a jack a ledge (blind judges, 26 Dec); living ones' lips run on into the snout and the cheek's fold
BLADE_UNDER = 1.2         # DEFAULT: how far back the blade's upper edge keeps under the cheek, x its length: past 1 its upper hind corner is under it too
UNDER_EYE = (0.0004, 0.0009, 0.0030, 0.014)      # DEFAULT: the blade's upper edge slides under the bone before the eye: the groove's depth there, how far the skin over it stands proud, the groove's half width, how far up
                   # the skin takes to come back. (Raised all round, 25 Dec, the blade was a chip laid on the cheek: blind judge)
CHIN_GROOVE = (0.0014, 0.0038)    # DEFAULT: under the lower lip the skin turns in before the chin: depth, half width
JAW = (0.18, 1.1, (2.0, 0.80), 0.3)      # DEFAULT: the lower jaw's bone under the skin: how far it stands out and its half width x the lower roll's radius (a small mouth has a small jaw), and where it runs: how far behind the mouth's front (x that radius) it is the chin, how far out it ends (x the head's half width at the jaw joint), how much of it is there on the midline (all of it was a boss under the snapper's chin, 28 Dec)
FURROW = (0.34, 0.7, (4.4, 0.55), 0.35)      # DEFAULT: ... and the furrow inside it, where the throat's skin hangs between the two jaw bones, likewise, and how much of it is there on the midline
RICTUS = (0.30, 0.55, 0.22, (1.0, 2.8))      # DEFAULT, from living mouths (28 Dec): at the mouth's corner the lips' skin folds: a short crease runs on from the lips' line and down, this deep and its half width x the lower roll's radius, a soft pad behind it stands out so much, and it goes so far back and down (x that radius)
PLEATS = (0.0008, 0.0085, 3)      # DEFAULT, ESTIMATE: the thin bones in the gill cover's membrane show under the throat as shallow pleats beside its free edge: how deep, how far apart (SL), how many
MEMBRANE = (0.0026, 0.0055, 0.0009)     # DEFAULT: the free edge of the gill cover's membrane runs on forward under the throat, till the two sides nearly meet: how far it stands off, how wide its slope is, and the soft furrow behind it
SINK = 0.3         # DEFAULT: how deep the lips' rolls sink toward the corner where the skin is thick, x their radius
SOFT = (0.16, 0.9, 0.8, 0.45)      # DEFAULT: ... soft lips: how much further they stand out in the middle, how deep they sink toward the corner (x their radius), how much of the line's and the folds' shade goes there,
                   # how much thinner they get
PRESS = (0.74, 1.12, 0.30, 0.30)      # DEFAULT: shut lips lie on each other: a roll's middle stands this far from the line where they meet (x its radius: at 1 they only touch, two tubes with a groove as deep as they are thick), the rolls that much bigger for it, the
                        # turn into the line this round, and the face they meet on rises so much inward: the upper lip closes over the lower one, whose top was a ledge in the sun (28 Dec)
OVER = (0.05, 0.16)     # DEFAULT: ... and how much further out than its own place the upper lip stands, and further in the lower one, x their radius, past the middle
LINE = 0.65        # DEFAULT: ... the half width of the dark line between them (record mouth.dark), x their radius
BARE = (2.0, 3.2)  # DEFAULT: no scales nearer to the lips' line than the first, all of them from the second on, x the lips' radius
LIPS = (0.25, 0.7) # DEFAULT: the lips' own colour is whole on their rolls and out this far off them, x their radius
LIP_ROUND = (0.005, 0.009)      # DEFAULT (SL): ... and where there is no jaw plate, the soft skin right round the lips and their corners, likewise
PLATE_FOLD = (0.003, 0.006)      # DEFAULT (SL): the fold of skin round the jaw plate's edge and end, whole this far off the plate and gone over this much more: it lies under the plate's rim, and as a mirror it was a chip of chrome when the jaw swung out (bluefin trevally biting, 2 Jan)
LIP_LINE = (0.0012, 0.0095)    # MEASURED, LOW (living bluefin trevally, iNaturalist 307755714): the blue line over its upper lip and jaw plate: how far off their edge it is whole, and over how much more it fades up the cheek (SL)
ARCH_EVEN = 0.0035  # DEFAULT (SL): the mouth's line is faired over this much of its length
EVEN_ROLL = 0.6     # DEFAULT: ... or over this x the roll's radius, where that is more
EVEN_OUT = 1.0      # DEFAULT: ... and the way out of the skin along it over this, x the lower roll's radius
ARCH_FINE = 97      # DEFAULT: ... and the lips' rolls run on this many points of it
TIP_MID = (0.03, 0.0005)      # DEFAULT (SL): on a snout's tip (x under the first) the body's distance jumps by half within this much of the midline, where its rings run together; the skin is even across it, so what stands closer is read from there (a little beak on both lips of an open mouth, clownfish, 28 Dec)
FRONT_STEP = 0.0018 # DEFAULT (SL): the grid the head's front has its true distance on
FRONT_FROM = (0.0004, 0.0018)       # DEFAULT (SL): ... which takes over from the body's own first guess this far off the skin
CORNER = 0.8       # DEFAULT: from this share of the jaw's length on the two lips grow into one at the corner
SEAM_IN = 0.6       # DEFAULT: the line the jaws' rims meet on lies this far in behind the lips' own line, x their radius: from there each lip turns in over itself
SEAM = -0.0003     # DEFAULT: a jaw's rim passes the seam by this, behind the rolls, so no slit is left to look through (22 Dec: a gap this size drew black dots along the snapper's lips at 0.5 m)
NEAR = 0.05        # DEFAULT: the face's parts act within this distance of the loft's skin


def _resample(C, n):
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))]; t = np.linspace(0, L[-1], n)
    return np.stack([np.interp(t, L, C[:, k]) for k in range(C.shape[1])], -1), L[-1]


def _faired(C, n=60, it=60):
    C, _ = _resample(np.asarray(C, float), n)
    for _ in range(it): C[1:-1] = 0.25 * C[:-2] + 0.5 * C[1:-1] + 0.25 * C[2:]
    return C


def _arch(A, n=0, even=ARCH_EVEN):
    """a line that runs from the midline back (A[0] on it) as the half of one arch: faired over `even` of its own length, the other half its mirror image (even 0: as it is), at its own number of points or at n
    (as many shares of its index). A thick roll laid on a kink folds into itself: the mouth's line turned 17 degrees at one of its 25 points, and the sergeant major's lower lip ended in steps (28 Dec)."""
    from scipy.interpolate import CubicSpline
    from scipy.ndimage import gaussian_filter1d
    k = len(A) - 1; f = np.array([1, 1, -1.0]); E = np.vstack([A[:0:-1] * f, A]); fit = CubicSpline(np.arange(-k, k + 1), E); m = 40 * k
    if even:
        X = fit(np.linspace(-k, k, 2 * m + 1)); long = np.linalg.norm(np.diff(X[m:], axis=0), axis=1).sum(); S = gaussian_filter1d(X, even * m / max(long, 1e-9), axis=0, mode='nearest'); w = np.clip((k - np.abs(np.linspace(-k, k, 2 * m + 1))) / 3, 0, 1)[:, None]; X = X + w * (S - X); A = X[m::40].copy(); A[0, 2] = 0
        return A if not n else _arch(A, n, 0)
    B = fit(np.linspace(0, k, n or k + 1)); B[0, 2] = 0; return B


def tube(P, C, R):
    """signed distance to a chain of round cones through C (n, 3) with radii R, and the share along the chain of the nearest point."""
    best = np.full(len(P), 1e9); u = np.zeros(len(P)); n = len(C) - 1
    if n > 48 and len(P):      # a fine chain: only the links next to each point's two nearest ends
        k = cKDTree(C).query(P, k=2)[1]
        for i in (np.clip(k[:, 0] - 1, 0, n - 1), np.clip(k[:, 0], 0, n - 1), np.clip(k[:, 1] - 1, 0, n - 1), np.clip(k[:, 1], 0, n - 1)):
            A = C[i]; e = C[i + 1] - A; q = P - A; t = np.clip((q * e).sum(1) / ((e * e).sum(1) + 1e-15), 0, 1); d = np.linalg.norm(q - t[:, None] * e, axis=1) - (R[i] + (R[i + 1] - R[i]) * t); m = d < best
            best = np.where(m, d, best); u = np.where(m, (i + t) / n, u)
        return best, u
    x, y, z = np.ascontiguousarray(P.T)      # (column by column: half a near head's build went into this and edge_side, and most of that into norm over an axis of three)
    for i in range(n):
        e = C[i + 1] - C[i]; a, b, c = x - C[i, 0], y - C[i, 1], z - C[i, 2]; t = np.clip((a * e[0] + b * e[1] + c * e[2]) / (e @ e + 1e-15), 0, 1)
        a -= t * e[0]; b -= t * e[1]; c -= t * e[2]; d = np.sqrt(a * a + b * b + c * c) - (R[i] + (R[i + 1] - R[i]) * t); m = d < best
        np.copyto(best, d, where=m); np.copyto(u, (i + t) / n, where=m)
    return best, u


def edge_side(p, C, past=0.3):
    """(signed distance to the plate edge C seen from the side, + in front of it; a smooth distance for the fall-off behind the
    edge; the share along it). The edge runs on straight past both ends, so its two sides are told apart there too; the share is
    clipped to 0 or 1 past the ends, where the callers' weight is 0."""
    a, b = C[0] - C[3], C[-1] - C[-4]; X = np.vstack([C[0] + past * a / np.linalg.norm(a), C, C[-1] + past * b / np.linalg.norm(b)])
    best = np.full(len(p), 1e9); s = np.zeros(len(p)); x, y = np.ascontiguousarray(p.T)
    for i in range(len(X) - 1):
        e = X[i + 1] - X[i]; a, b = x - X[i, 0], y - X[i, 1]; t = np.clip((a * e[0] + b * e[1]) / (e @ e + 1e-15), 0, 1); a -= t * e[0]; b -= t * e[1]; d = np.sqrt(a * a + b * b); m = d < best - 1e-12
        np.copyto(s, np.sign(a * e[1] - b * e[0]), where=m); np.copyto(best, d, where=m)
    w = np.maximum((x[:, None] - C[:, 0]) ** 2 + (y[:, None] - C[:, 1]) ** 2, 1e-12) ** -2.0
    return best * s, np.mean(w, 1) ** -0.25, w @ np.linspace(0, 1, len(C)) / w.sum(1)


def _top_first(C): return C if C[0, 1] >= C[-1, 1] else C[::-1]


def cheek(pre, ex, ey, er):
    """(middle, radii) of the jaw muscle's mound on the head's side: between the eye and the preopercle's margin `pre` (faired, its top first). The engine swells the same place as the
    jaw shuts (head_clip.extras)."""
    low = pre[np.argmin(pre[:, 1])]; pf = float(pre[np.argmin(np.abs(pre[:, 1] - (ey - 1.6 * er))), 0])
    return np.array([0.45 * ex + 0.55 * pf, 0.5 * (ey - 1.25 * er) + 0.5 * low[1]]), np.array([max(0.62 * (pf - 0.75 * ex), 0.02), max(0.62 * (ey - 1.1 * er - low[1]), 0.02)])


def cheek_of(rec): e = rec['eye']; return cheek(_faired(_top_first(np.array(rec['cover']['preop'], float))), e['x'], e['y'], e['d'] / 2)


class Face:
    def __init__(self, form):
        self.form = F = form; r = F.rec; M, length = _resample(np.asarray(F._lips(r)['L3'], float), 25)
        for _ in range(6):     # the arch turns round the snout: smooth across the midline
            E = np.vstack([M[2:0:-1] * [1, 1, -1], M]); E[1:-1] = 0.25 * E[:-2] + 0.5 * E[1:-1] + 0.25 * E[2:]; M[:-1] = E[2:][:-1]; M[0, 2] = 0
        N = np.stack([F.sd_body(M + v) - F.sd_body(M - v) for v in np.eye(3) * 1e-3], -1); unit = lambda A: A / np.linalg.norm(A, axis=1, keepdims=True)
        N = unit(N); M = M - F.sd_body(M)[:, None] * N; M[0, 2] = N[0, 2] = 0
        M = _arch(M)
        for _ in range(3): N[1:-1] = (N[:-2] + N[1:-1] + N[2:]) / 3; N[0] = (N[0] + 2 * N[1]) / 3 * [1, 1, 0]      # (the midline too, its other neighbour being its mirror image)
        # a roll as thick as the ground under it turns (a triggerfish's lips on a snout that ends in a blunt wall) needs its way out evened over its own thickness: the wall's edge tipped it up and aside within one point, and the
        # roll's middle swung forward and back again, an upright crease down both sides of the lower lip (titan triggerfish, 2 Jan)
        wide = (EVEN_OUT * min((r.get('lips') or dict(lo=[0.02]))['lo'][0] * LIP_R, LIP_LEN[1] * length) * (len(M) - 1) / max(length, 1e-9)) ** 2 - 2.0; N = unit(N)
        for _ in range(int(np.clip(np.ceil(1.5 * wide), 0, 60))): N[1:-1] = (N[:-2] + N[1:-1] + N[2:]) / 3; N[0] = (N[0] + 2 * N[1]) / 3 * [1, 1, 0]
        N = unit(N); T = np.gradient(M, axis=0); T[0] = [0, 0, 1]; U = np.cross(unit(T), N); U *= np.sign(U[:, 1:2])
        s = np.linspace(0, 1, len(M)); taper = (1 - 0.45 * s ** 2) * np.where(s > 0.93, 1 - 0.35 * (s - 0.93) / 0.07, 1)
        snout = np.maximum(F.TOP(np.clip(M[:, 0] + 0.012, 0, 1)) - M[:, 1], 0.004); lips = r.get('lips') or dict(up=[0.02, 0.014], lo=[0.02, 0.014])
        up, lo = (np.interp(s, [0, 1], lips[k]) * LIP_R * taper for k in ('up', 'lo'))
        self.ru = up = np.minimum(np.minimum(up, LIP_TOP * snout), LIP_LEN[0] * length); self.rl = lo = np.minimum(lo, LIP_LEN[1] * length)
        out = LIP_PROUD * sstep(0.25 + s / 0.25); self.plate = pl = float(r['mouth'].get('plate') or 0.0); low = out
        # the lower lip as a cushion of its own with a fold of skin under it before the chin (record mouth.lower_lip, 0 .. 1; unsaid: what the plate is, for it is a perch-like fish's too). Without it the lower lip of a
        # wrasse, thick and lobed in life, was a line drawn across the pattern of its face once the lips met (judge 39, 28 Dec)
        self.cushion = cu = pl if r['mouth'].get('lower_lip') is None else float(r['mouth']['lower_lip'])
        if cu:
            full = lips['lo'][0] * LIP_R * np.interp(s, [0, 0.45, 1], [1.0, LOWER_FULL[0], LOWER_FULL[1]]); self.rl = lo = lo + cu * (np.minimum(full, LIP_LEN[1] * length) - lo)
            self.groove = M - U * (2.0 * lo)[:, None]; self.groove = self.groove - F.sd_body(self.groove)[:, None] * N; self.groove[0, 2] = 0
        if pl:      # the jaws of a perch-like fish: one blunt blade over the corner, that thick lip under it
            # record mouth.plate_end: half the blade's height at its rear end, x the eye's radius. A jack's widens to the back and ends cut straight, a spatula (iNaturalist, three living bluefin trevallies); unsaid: blunt and round, a snapper's
            end = r['mouth'].get('plate_end'); h, grow, dip = (PLATE_R[1], 0.8, PLATE_DIP) if end is None else (float(end), 1.3, SPATULA[0])
            R = np.interp(s, [PLATE_FROM, 1], [PLATE_R[0], 0]) * up + h * F.er * sstep((s - PLATE_FROM) / (1.0 - PLATE_FROM)) ** grow; k = s >= PLATE_FROM; C = (M + U * (R * (1 - dip * sstep((s - 0.55) / 0.45)))[:, None])[k]; e = C[-1] - C[-4]
            C = np.vstack([C, C[-1] + e / np.linalg.norm(e) * PLATE_PAST * length]); self.blade = _faired(C * [1, 1, 0], 61, 40); self.bladeR = np.interp(np.linspace(0, 1, 61), np.linspace(0, 1, k.sum() + 1), np.r_[R[k], 0.96 * R[-1]]); a = self.blade[-1] - self.blade[-8]; self.cut = None if end is None else (self.blade[-1], a / np.linalg.norm(a), float(self.bladeR[-1]))
            out = out - 1.1 * pl * sstep((s - 0.3) / 0.45); low = low - 1.2 * pl * sstep((s - 0.5) / 0.35)
        # under thick skin (record mouth.maxilla_show under 1: a clownfish) neither the bone nor the lips' rear ends show: the rolls sink into the cheek toward the corner and the gum fold runs out before it
        self.show = float(r['mouth'].get('maxilla_show', 1.0)); sink = SINK * (1 - self.show) * sstep((s - 0.35) / 0.65); out = out - sink; low = low - sink
        # soft lips (record mouth.soft, 0 .. 1; living clownfish head-on, iNaturalist, 26 Dec): full and rolled in the middle third, where the slit is, and grown into the cheek past it. Unsaid: one line as deep all the way round,
        # which on a broad face is a flat slit with a heavy crease down both sides (blind judge)
        self.dark = float(r['mouth'].get('dark') or 0.0); self.soft = float(r['mouth'].get('soft') or 0.0); full = self.soft * (SOFT[0] * (1 - sstep((s - 0.25) / 0.35)) - SOFT[1] * sstep((s - 0.3) / 0.5)); out = out + full; low = low + full
        # lips that stand off the snout as a small thick beak (record mouth.pout, x their radius; living sergeant majors, eight from the side): in the middle, grown back into the cheek toward the corners: standing out along its whole length it was one heavy frown head-on
        self.edged = float(r['mouth'].get('plate_edge') or 1.0)      # how deep the fold is where the jaw plate slides under the cheek, x UNDER_EYE: a thin-skinned bony face (a jack) shows its plate from across the reef, a snapper's hardly (judge 31: a jack's jaw "less modelled", 27 Dec)
        self.grown = float(r['mouth'].get('grown') or 0.0); pout = float(r['mouth'].get('pout') or 0.0) * (1 - sstep((s - 0.2) / (0.45 + GROWN[1] * self.grown))); out = out + pout; low = low + pout
        thin = 1 - SOFT[3] * self.soft * sstep((s - 0.35) / 0.55); self.ru = up = up * thin; self.rl = lo = lo * thin
        self.ru = up = up * PRESS[1]; self.rl = lo = lo * PRESS[1]; past = sstep((s - 0.1) / 0.3); self.U = U
        self.Cu = M + U * (PRESS[0] * up)[:, None] - N * (up * (1 - out - OVER[0] * past))[:, None]; self.Cl = M - U * (PRESS[0] * lo)[:, None] - N * (lo * (1.05 - low + OVER[1] * past))[:, None]
        self.Cu[0, 2] = self.Cl[0, 2] = 0; self.M, self.N = M, N; self.rm = float(max(up.max(), lo.max()))
        fine = lambda R: np.interp(np.linspace(0, len(M) - 1, ARCH_FINE), np.arange(len(M)), R); self.Cu, self.Cl = (_arch(C, 0, max(ARCH_EVEN, EVEN_ROLL * float(R[0]))) for C, R in ((self.Cu, up), (self.Cl, lo)))      # (a roll thicker than its own bend is round folds into itself)
        self._front = None; self._fine = dict(M=_arch(M, ARCH_FINE, 0), Cu=_arch(self.Cu, ARCH_FINE, 0), Cl=_arch(self.Cl, ARCH_FINE, 0), ru=fine(up), rl=fine(lo), N=np.stack([fine(N[:, c]) for c in range(3)], -1), U=np.stack([fine(U[:, c]) for c in range(3)], -1), no=np.zeros(ARCH_FINE))
        # where the upper jaw's blade hangs over the lower jaw the two meet along the blade's lower edge, not on the mouth's own line above it: rims that met on the line cut the blade off flat, a dark step at a jack's corner (28 Dec)
        self.drop = np.zeros(ARCH_FINE)
        if pl:
            m_ = self._fine['M']; low_ = np.interp(m_[:, 0], self.blade[:, 0], self.blade[:, 1] - self.bladeR - PLATE_W); t_ = np.linspace(0, 1, ARCH_FINE); d_ = np.clip(m_[:, 1] - low_, 0, 2 * self.rm) * (m_[:, 0] > self.blade[0, 0]) * sstep((t_ - PLATE_FROM) / 0.12) * pl
            for _ in range(60): d_[1:-1] = 0.25 * d_[:-2] + 0.5 * d_[1:-1] + 0.25 * d_[2:]
            self.drop = d_
        self.pre = _faired(_top_first(np.array(r['cover']['preop'], float))); self.rear = _faired(_top_first(np.array(r['cover']['rear'], float)), it=40)
        self.shows = r['cover'].get('show', (1.0, 1.0))      # how plainly the gill cover's and the preopercle's edges stand under this species' skin (record skeleton.gills.show)
        self.cheek_c, self.cheek_r = cheek(self.pre, F.ex, F.eyy, F.er)
        # a record with no maxilla of its own (an older trace) gets the bone where it lies on every one that has: along the back two thirds of the jaw
        mx = np.array(r['maxilla']['line'], float) if (r.get('maxilla') or {}).get('line') else (M + 0.6 * up[:, None] * U)[8:, :2]; mx = _faired(np.c_[mx, np.zeros(len(mx))], 17, 8); self.mx = mx      # (a bone has no corners: along the record's few points the bar's edge caught the light in two lines with a kink, 25 Dec)
        self.mxr = 0.8 * (r['mouth'].get('maxilla_h') or 0.14 * length) * np.interp(np.linspace(0, 1, len(mx)), [0, 1], [0.3, 0.5]); self.end = r['gill_u'] + 0.05

        # what lies under the skin of chin and throat (28 Dec: from below every close fish's was a smooth balloon): two arches seen from below, from the chin back to under the jaw joints, each half an oval laid on the loft
        xj = float(r['jaw_joint'][0]) + 0.02; r0 = float(lo[0]); self.chin = float(r['mouth'].get('chin', 1.0)) * (0.5 + 0.5 * float(np.clip(r['mouth'].get('maxilla_show', 1.0), 0, 1)))      # (thick skin lies over the lower jaw's bone as it does over the upper one's)
        def arch(front, side):
            t = np.linspace(0, 1, 41); a = t * np.pi / 2; x0 = M[:, 0].min() + front * r0; x = x0 + (xj - x0) * (1 - np.cos(a)); z = side * float(F.HW(xj)) * np.sin(a)
            C = F.loft_point(x, F.th_below(x, np.minimum(z, 0.97 * F.HW(x)))); C[0, 2] = 0; return _faired(C, 40, 20)
        self.jawline, self.furrow = arch(*JAW[2]), arch(*FURROW[2]); self.jawline[0, 2] = self.furrow[0, 2] = 0; self.jr = r0
        self.vee = None
        if F.vedge is not None: x = np.linspace(F.vedge['xc'], F.vedge['xa'], 24); self.vee = _faired(F.loft_point(x, F.vedge_th(x)), 40, 10)

        # the flank fin stands on its muscle: the form's own fleshy base, the one its root row is laid in. (A lower lobe of the face's own, 22 Dec, left
        # the trevally's root 0.5-1 % SL out in the open: a square stump.)
        self.base = next((p for p in form.PLATES if p.get('flesh')), None)
        if self.base: self.end = max(self.end, float(self.base['poly'][:, 0].max()) + 0.01)

    def meet(self, q, u):
        """how far over (+) or under (-) the face the shut lips meet on: it lies on the mouth's line and rises inward (PRESS)."""
        i = u * (ARCH_FINE - 1); at = lambda A: np.stack([np.interp(i, np.arange(len(A)), A[:, c]) for c in range(3)], -1); L = self._fine; d = q - at(L['M'])
        return (d * at(L['U'])).sum(1) + PRESS[3] * np.minimum((d * at(L['N'])).sum(1), 0)

    def seam(self, P, up):
        """where the lips meet: for points of the mouth's rim, (their place on the seam, how far they are from it, their share in it: it runs out toward the corner, where the cage's own fold is right). The rolls touch along
        the mouth line; the seam lies a little behind it, between them, each jaw's rim on its own side (up: +1 upper, -1 lower)."""
        P = np.asarray(P, float); q = P * [1, 1, 0] + np.abs(P[:, 2:]) * [0, 0, 1]; best = np.full(len(q), 1e9); T = np.zeros_like(q); u = np.zeros(len(q)); L = self._fine; in_ = SEAM_IN * np.minimum(L['ru'], L['rl'])[:, None]; C = L['M'] - L['N'] * in_ + L['U'] * (PRESS[3] * in_ - self.drop[:, None])
        for i in range(len(C) - 1):
            e = C[i + 1] - C[i]; t = np.clip(((q - C[i]) @ e) / (e @ e + 1e-15), 0, 1); X = C[i] + t[:, None] * e; d = np.linalg.norm(q - X, axis=1); m = d < best
            best = np.where(m, d, best); T[m] = X[m]; u = np.where(m, (i + t) / (len(C) - 1), u)
        T[:, 1] += SEAM * np.asarray(up); T[:, 2] *= np.where(P[:, 2] < 0, -1, 1)
        return T, best, 1 - sstep((u - CORNER) / (0.97 - CORNER))

    def quiet(self, P):
        """how much of the mouth's lines and folds shows at each point: all of it, but under soft lips less and less past the middle third."""
        if not self.soft: return np.ones(len(P))
        q = np.asarray(P, float) * [1, 1, 0] + np.abs(np.asarray(P, float)[:, 2:]) * [0, 0, 1]; d = np.linalg.norm(q[:, None] - self.M[None], axis=2); i = d.argmin(1); s = i / (len(self.M) - 1)
        return 1 - SOFT[2] * self.soft * sstep((s - 0.25) / 0.4) * (1 - sstep((d[np.arange(len(q)), i] / self.rm - 2.5) / 2.0))

    def line(self, P):
        """how dark the shut lips' line is at each point (record mouth.dark, 0 .. 1): on both rolls about where they touch. The seam lies deeper between them, and a line laid along that alone is out of sight from the front."""
        q = np.asarray(P, float) * [1, 1, 0] + np.abs(np.asarray(P, float)[:, 2:]) * [0, 0, 1]
        if not self.dark: return np.zeros(len(q))
        d, u = tube(q, self._fine['M'], self._fine['no']); return self.dark * np.exp(-(d / (LINE * self.rm)) ** 2) * (1 - sstep((u - 0.8) / 0.2))

    def bare_lips(self, P):
        """how much of the head's scales stands at each point round the mouth: none on the lips' rolls and in the fold behind them."""
        P = np.asarray(P, float); k = np.ones(len(P)); m = np.where(P[:, 0] < self.M[:, 0].max() + BARE[1] * self.rm)[0]
        if len(m): d, _ = tube(P[m] * [1, 1, 0] + np.abs(P[m][:, 2:]) * [0, 0, 1], self.M, np.zeros(len(self.M))); k[m] = sstep((d / self.rm - BARE[0]) / (BARE[1] - BARE[0]))
        return k

    def stands(self, ub):
        """how much of the jaw plate still stands out, and wears the lip's colour, this far along it (0 front, 1 rear end): all of it, or, under a thick skin (record mouth.maxilla_show under 1), less and
        less toward its end. A bluestripe snapper's runs out into the cheek; left standing, its round end hung under the mouth's corner as a pale lobe and the fish sulked (blind judges, 26 Dec)."""
        return 1 - (1 - self.show) * sstep((ub - 0.25) / 0.6)

    def on_lips(self, P, part='lips'):
        """the skin of the lips themselves, 1 on both rolls and out in the fold behind them (record: a mark's `on`: "lips"). A lip has a colour of its own that ends where the lip ends; laid on by its
        place along and down the body it ran off a small mouth onto the chin, like a bruise, and left half of a big one grey (26 Dec). `part`: "lips" all of them, "upper_lip" the roll above the mouth's line with its jaw plate,
        "fold" the lips with the skin right round the jaw plate (or, without a plate, right round the lips), "over_lips" the fold of the cheek just over them (a bluefin trevally's blue line), 2 Jan. "rolls" the two lips without the plate."""
        P = np.asarray(P, float); k = np.zeros(len(P)); m = np.where(P[:, 0] < max(self.M[:, 0].max(), self.blade[:, 0].max() if self.plate else 0) + 4 * self.rm)[0]
        if not len(m): return k
        q = P[m] * [1, 1, 0] + np.abs(P[m][:, 2:]) * [0, 0, 1]; up, low = tube(q, self._fine['Cu'], self._fine['ru'])[0], tube(q, self._fine['Cl'], self._fine['rl'])[0]
        d = (up if part == 'over_lips' else np.minimum(up, low)) / self.rm; k[m] = 1 - sstep((d - LIPS[0]) / (LIPS[1] - LIPS[0]))
        if part == 'upper_lip': k[m] *= sstep(0.5 + (low - up) / (0.5 * self.rm))      # (the two rolls meet on the mouth's line: one colour above it, the other below)
        if part == 'over_lips':      # (the fold of the cheek over the upper lip and its plate: a line that begins at their edge and fades up the cheek, and runs out before the plate's end)
            bar = self.bar(q) if self.plate else np.full(len(q), 1.0); d = np.minimum(up, bar); end = (self.blade if self.plate else self.M)[-1, 0]; y = np.interp(q[:, 0], self.M[:, 0], self.M[:, 1])
            k[m] = sstep(d / LIP_LINE[0]) * (1 - sstep((d - LIP_LINE[0]) / LIP_LINE[1])) * sstep((q[:, 1] - y) / 0.004) * (1 - sstep((q[:, 0] - 0.8 * end) / (0.25 * end))); return k
        if part == 'fold' and not self.plate:      # (no jaw plate: the fold right round the lips and their corners. Left a mirror it was a chrome wire over the sergeant major's lip and a spark at its corner, 3 Jan 2027)
            k[m] = np.maximum(k[m], 1 - sstep((d * self.rm - LIPS[0] * self.rm - LIP_ROUND[0]) / LIP_ROUND[1]))
        if self.plate and part != 'rolls':      # (the upper lip of a perch-like fish is the front of its jaw plate: one colour to the plate's rear end)
            ub = np.clip((q[:, 0] - self.blade[0, 0]) / (self.blade[-1, 0] - self.blade[0, 0]), 0, 1); k[m] = np.maximum(k[m], self.stands(ub) * sstep(ub / 0.35) * sstep(q[:, 2] / 0.004) * (sstep((0.5 * PLATE_W - self.bar(q)) / PLATE_W) if part != 'fold' else 1 - sstep((self.bar(q) - PLATE_FOLD[0]) / PLATE_FOLD[1])))
        return k

    def off_lips(self, P):
        """where a coat's own specks may lie: lips and jaw plate are bare rolls of skin of one colour. A trevally's black specks ran on over them, and one on the mouth's line was a chip in it (27 Dec)."""
        return (1 - self.on_lips(P)) ** 3

    def edge(self, Q, C):
        """signed distance to a plate's free edge C (pre, rear), seen from the side (+ in front of it); nan past its ends, where its step has no height."""
        a, _, u = edge_side(np.asarray(Q, float)[:, :2], C); return np.where((u > 0.03) & (u < 0.97), a, np.nan)

    def relief(self, Q):
        """height over the loft of what lies under the skin of the head's side: the cheek's muscle, the two covers' edges."""
        p = Q[:, :2]; R = CHEEK * np.exp(-1.3 * (((p - self.cheek_c) / self.cheek_r) ** 2).sum(1))
        for C, h, k, w1, wide, rim in ((self.pre, PREOP * self.shows[1], 0.02, 0.3, EDGE[1], 0.0), (self.rear, COVER * self.shows[0], 0.045, 0.35, EDGE[0], RIM[0] * self.shows[0])):
            a, far, u = edge_side(p, C); R += (h * sstep((a + wide) / wide) * np.exp(-np.maximum(far - 0.03, 0) / k) + rim * np.exp(-((a - RIM[1]) / RIM[2]) ** 2)) * sstep(u / 0.35) * sstep((1 - u) / w1)
        if self.base: R = np.maximum(R, self.form.flesh_rise(Q))
        return R

    def under(self, q):
        """height over the loft of what lies under the skin of chin and throat: the lower jaw's bone, the furrow behind it (JAW, FURROW), the edge of the gill cover's membrane (MEMBRANE). Record: mouth.chin, 0 none .. 1."""
        R = np.zeros(len(q))
        if self.chin:
            for C, h, w, mid in ((self.jawline, JAW[0], JAW[1], JAW[3]), (self.furrow, -FURROW[0], FURROW[1], FURROW[3])):
                d, u = tube(q, C, np.zeros(len(C))); R += self.chin * h * self.jr * np.exp(-(d / (w * self.jr)) ** 2) * (mid + (1 - mid) * sstep(u / 0.35)) * (1 - sstep((u - 0.6) / 0.4))
            r = self.jr; at = self._fine['M']; back = at[-1] - at[int(0.85 * len(at))]; back = back * [1, 0, 0] / max(np.linalg.norm(back * [1, 0, 0]), 1e-9); w = np.linspace(0, 1, 9)[:, None]
            C = at[int(0.90 * len(at))] * (1 - w) ** 2 + (at[-1] + back * RICTUS[3][0] * r) * 2 * w * (1 - w) + (at[-1] + back * RICTUS[3][0] * r - [0, RICTUS[3][1] * r, 0]) * w ** 2; e = q * [1, 1, 0]; C2 = C * [1, 1, 0]      # (seen from the side: the cheek there is flat)
            side = sstep((q[:, 2] / np.maximum(at[-1, 2], 1e-6) - 0.45) / 0.35)
            for K, h, w_ in ((C2, -RICTUS[0], RICTUS[1]), (C2 + back * 1.3 * r, RICTUS[2], 1.0)): d, u = tube(e, K, np.zeros(len(K))); R += self.chin * h * r * np.exp(-(d / (w_ * r)) ** 2) * sstep(u / 0.25) * (1 - sstep((u - 0.55) / 0.45)) * side
        if self.vee is not None:
            C = self.vee; d, u = tube(q, C, np.zeros(len(C))); t = np.stack([np.interp(u, np.linspace(0, 1, len(C)), g) for g in np.gradient(C, axis=0).T], -1); i = u * (len(C) - 1); p = np.stack([np.interp(i, np.arange(len(C)), C[:, c]) for c in range(3)], -1)
            a = np.cross(t, np.stack([np.zeros(len(q)), -np.ones(len(q)), np.zeros(len(q))], -1)); a = np.sign(((q - p) * a).sum(1)) * d      # (+ on the cover's own side, out from the midline)
            R += self.shows[0] * (MEMBRANE[0] * sstep(0.5 + a / MEMBRANE[1]) * np.exp(-(np.maximum(a, 0) / 0.022) ** 2) - MEMBRANE[2] * np.exp(-((a + 0.004) / 0.004) ** 2)) * sstep(u / 0.35) * (1 - 0.8 * sstep((u - 0.7) / 0.3))
            k = a / PLEATS[1]; R -= self.shows[0] * PLEATS[0] * 0.5 * (1 - np.cos(2 * np.pi * k)) * sstep((k - 0.2) / 0.8) * (1 - sstep((k - PLEATS[2] + 0.6) / 0.6)) * sstep((u - 0.1) / 0.3) * (1 - sstep((u - 0.75) / 0.25))
        return R

    def bar(self, q):
        """signed distance to the blade, seen from the side (record mouth.plate; its end cut straight where the record says plate_end)"""
        d, _ = tube(q * [1, 1, 0], self.blade, self.bladeR)
        if self.cut: c, a, h = self.cut; d = smax(d, (q * [1, 1, 0] - c) @ a - SPATULA[1] * h, SPATULA[2] * h)
        return d

    def off(self, q, d):
        """the body's distance d at points q (z >= 0) put right in front of the snout. The body's own (form.sd_body) is a first guess that holds near the skin; before a blunt front it is out by up to double and jumps, and the lips,
        blended against it, ended in steps underneath (sergeant major, 28 Dec). Outside the skin the true distance to the body's own surface takes over."""
        if self._front is None:
            F = self.form; h = FRONT_STEP; A = np.vstack([self.Cu, self.Cl]); far = 3.0 * self.rm; lo, hi = A.min(0) - far, A.max(0) + far; lo[2] = -3 * h; X = hi[0]; n = np.ceil((hi - lo) / h).astype(int) + 1
            x = (X + 0.02) * np.linspace(0, 1, 200)[:, None] ** 2; th = np.linspace(0, np.pi, 180)[None]; x, th = np.broadcast_arrays(x, th); L = F.loft_point(x.ravel(), th.ravel()).reshape(x.shape + (3,)); W = np.cross(np.gradient(L, axis=1), np.gradient(L, axis=0)); c = F.loft_point(x[:, :1].ravel(), np.zeros(len(x))) * 0.5 + F.loft_point(x[:, :1].ravel(), np.full(len(x), np.pi)) * 0.5
            W *= np.sign(np.nansum((L - c[:, None]) * W, -1).sum()); L, W = L.reshape(-1, 3), W.reshape(-1, 3); ok = np.isfinite(L).all(1) & np.isfinite(W).all(1) & ((L > lo - 0.02) & (L < hi + 0.02)).all(1); L, W = L[ok], W[ok]; b = L[:, 2] < 0.01; L, W = np.r_[L, L[b] * [1, 1, -1]], np.r_[W, W[b] * [1, 1, -1]]
            G = np.stack(np.meshgrid(*(lo[a] + h * np.arange(n[a]) for a in range(3)), indexing='ij'), -1).reshape(-1, 3); W /= np.maximum(np.linalg.norm(W, axis=1, keepdims=True), 1e-15); t, k = cKDTree(L).query(G); e = G - L[k]; h_ = (e * W[k]).sum(1); aside = np.sqrt(np.maximum(t * t - h_ * h_, 0)); near = aside < 0.0025      # (its foot lies between the samples: straight out of the nearest one's plane)
            self._front = (lo, X, spline_filter(np.where(G[:, 0] < 0, t, np.where(near, h_, np.where(h_ < 0, -t, t))).reshape(n), order=2), n)
        lo, X, T, n = self._front; deep = 1.5 * FOLD * self.rm; m = (d > -3 * deep) & (q[:, 0] < X); i = (q[m] - lo) / FRONT_STEP; ok = ((i >= 1) & (i <= n - 2)).all(1); m[np.where(m)[0][~ok]] = False
        if not m.any(): return d
        t = map_coordinates(T, i[ok].T, order=2, prefilter=False); w = sstep((np.abs(t) - FRONT_FROM[0]) / (FRONT_FROM[1] - FRONT_FROM[0])) * sstep((t + 2 * deep) / deep)      # (and under it as deep as the fold behind the lips lays bare: the first guess had a notch there, one under each corner of a titan triggerfish's lower lip, 2 Jan)
        w = w * sstep((np.minimum(i[ok][:, :2].min(1), (n - 1 - i[ok]).min(1)) * FRONT_STEP) / self.rm); d = d.copy(); d[m] += w * (t - d[m]); return d

    def sd(self, P, jaw=None):
        """jaw: +1 / -1 a point = of the upper / lower jaw alone (its own roll, not the one it meets), 0 = both."""
        F = self.form; P = np.asarray(P, float); sh = P.shape[:-1]; Q = P.reshape(-1, 3).copy(); Q[:, 2] = np.where(Q[:, 0] < TIP_MID[0], np.maximum(np.abs(Q[:, 2]), TIP_MID[1]), np.abs(Q[:, 2])); d0 = F.sd_body(Q); out = d0.copy()
        m = (np.abs(d0) < NEAR) & (Q[:, 0] < self.end); q, b = Q[m], d0[m]
        if len(q):
            b = self.off(q, b); b = b - self.relief(q) * sstep(q[:, 2] / (0.35 * np.maximum(F.HW(np.clip(q[:, 0], 0, 1)), 1e-3)))      # (the sides' alone: none over the crown and throat)
            b = b - self.under(q)
            L = self._fine; du, _ = tube(q, L['Cu'], L['ru']); dl, _ = tube(q, L['Cl'], L['rl']); dm, um = tube(q, L['M'], L['no']); rm = self.rm; h = self.meet(q, um); du = smax(du, -h, PRESS[2] * rm); dl = smax(dl, h, PRESS[2] * rm)
            if jaw is not None: j = np.reshape(jaw, -1)[m] * (1 - sstep((um - CORNER) / (0.97 - CORNER))); du = du + rm * np.maximum(-j, 0); dl = dl + rm * np.maximum(j, 0)
            b = b + FOLD * rm * (0.5 + 0.5 * self.show) * (1 - sstep((dm - 1.6 * rm) / (1.4 * rm))) * (1 - (1 - 0.5 * self.show) * sstep((um - 0.75 + 0.45 * (1 - self.show)) / 0.25))
            bar, _ = tube(q * [1, 1, 0], self.mx, self.mxr); b = b - MAXI * self.show * (1 - self.plate) * sstep((0.5 * MAXI_W - bar) / MAXI_W) * sstep(q[:, 2] / 0.004)
            f = smin(b, smin(du, dl, 0.0004), (0.45 + GROWN[0] * self.grown) * rm)
            inside, lower = 0.0, 1.0 if jaw is None else 1 - np.maximum(j, 0)
            if self.plate:
                bar = self.bar(q); ub = np.clip((q[:, 0] - self.blade[0, 0]) / (self.blade[-1, 0] - self.blade[0, 0]), 0, 1); on = self.plate * sstep(ub / 0.35) * sstep(q[:, 2] / 0.004)
                if jaw is not None: on = on * (1 - np.maximum(-j, 0))      # (the lower jaw's skin runs on under it, and into it at the corner)
                R = np.interp(q[:, 0], self.blade[:, 0], self.bladeR); over = sstep(0.5 + (q[:, 1] - np.interp(q[:, 0], self.blade[:, 0], self.blade[:, 1])) / (1.5 * R)) * sstep((BLADE_UNDER - ub) / 0.2)      # 1 on its upper edge, 0 on the lower one and round the end (the upper hind corner stays under the cheek's fold as in living jacks and snappers: left out in the open its step faced up into the light: a shiny knob on a jack, a white sliver on a snapper, 26 Dec)
                inside = on * sstep((0.5 * PLATE_W - bar) / PLATE_W); g, proud, w, back = UNDER_EYE
                f = f + inside * (np.minimum(f, b) - f) - inside * PLATE_OUT * (1 - 0.85 * over) * self.stands(ub) + on * sstep(ub / 0.7) * over * self.edged * (g * np.exp(-(bar / w) ** 2) - proud * sstep(bar / w) * sstep((back - bar) / back))
            if self.cushion:
                dg, ug = tube(q, self.groove, np.zeros(len(self.groove)))
                f = f + self.cushion * lower * (1 - inside / max(self.plate, 1e-6)) * CHIN_GROOVE[0] * np.exp(-(dg / CHIN_GROOVE[1]) ** 2) * (1 - sstep((ug - 0.45) / 0.35))
            out[m] = f
        return F.horned(out, P.reshape(-1, 3)).reshape(sh)      # (the near level lays the head's skin on this field: without its horns it tore them down to the brow)
