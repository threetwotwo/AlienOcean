"""How pigment lies in a mark that a reader drew as an outline.

Gary, 26 Dec, on a Moorish idol and a Picasso triggerfish: their coats do "not look grown". Their marks were flat shapes: one colour from edge to edge, one even edge. A living triggerfish close up
(iNaturalist 473649583, Darren Obbard, CC BY) shows what lies there instead: cells a two hundredth of the body across, each holding pigment or not, so an edge is toothed cell by cell; black that is dense
at a mark's heart, warm brown where it thins, ochre where it has nearly gone, with the pale middles of the cells showing through first; and pale skin whose tone drifts between cream, rose and blue.
Asked for by the record: paint.marks layer `living` (true, or {thin: [[s, h, reach, how much], ...], under: [Lab, Lab], calm: 0..1..1, clean: true, the edge as drawn, with no teeth}), paint.ground.living (true or {cell, calm, seams})."""
import numpy as np
from .skin import _toss, bare_cells, field, grid_noise, smooth, to_lab, to_rgb

CELL = 0.0038        # ESTIMATE from the photo: a cell's width, body lengths
JAG = 0.24, 0.12     # ESTIMATE: how far one cell's threshold strays from the next at a sharp edge, and what a mark that fades out adds to it
UNDER = np.array([[30.0, 9.0, 16.0], [58.0, 5.0, 30.0]])      # ESTIMATE, Lab: black pigment at a half and at a fifth of its density over the yellow cells beneath it: warm brown, then ochre
SEAM = 0.27          # DEFAULT: two cells meet over this share of one: drawn texel by texel their borders were steps
DARK = 45.0          # Lab L: below it a mark is melanin and thins as melanin does
HALO = 1.05          # ESTIMATE from the same photo: how thin black runs at the rim of a mark that fades out: a brown and ochre halo lies between it and the pale skin
SOFT_AT = 0.02       # DEFAULT (SL): a mark that fades over this much or more has no edge of its own, only a dither


def _unit(v): return (v - v.mean()) / max(float(v.std()), 1e-9)


def _side(P): return np.where(P[:, 2] >= 0, 0.0, 37.0)


class Hide:
    """the cells of one skin and its slow drifts, made once a coat and shared by its marks."""

    def __init__(self, P, cell=CELL):
        self.P, self.cell = P, float(cell); self.id, self.mid = bare_cells(P, self.cell, middle=True); u, self.k = np.unique(self.id, return_inverse=True); self.n = np.bincount(self.k); self.u = u
        x, y = P[:, 0] + _side(P), P[:, 1]; self.slow = _unit(field(P, 301, 0.05)); self.hue = _unit(field(P, 303, 0.045)); self.some = _unit(grid_noise(305)(x / 0.018, y / 0.012) + 0.5 * grid_noise(306)(x / 0.008, y / 0.006)); self.streak = _unit(grid_noise(307)(x / 0.024, y / 0.0045))

    def part(self, i):
        """the same skin, only the points i: a mark is laid where it lies, not over the whole fish (38 layers of a triggerfish took ten minutes, 27 Dec)"""
        h = object.__new__(Hide); h.P, h.cell, h.mid = self.P[i], self.cell, self.mid[i]; q, h.k = np.unique(self.k[i], return_inverse=True); h.u, h.n = self.u[q], np.bincount(h.k); h.slow, h.hue, h.some, h.streak = (v[i] for v in (self.slow, self.hue, self.some, self.streak)); return h

    def toss(self, k): return _toss(self.u, k)[self.k]

    def mean(self, v): return (np.bincount(self.k, v) / self.n)[self.k]


def _words(L): w = L.get('living'); return dict(w) if isinstance(w, dict) else {}


def placed(L, form, key='thin'):
    """the words of a layer, the places where it runs thin as x, y on this body (the record says them as its outlines: s, and h in half depths)"""
    w = _words(L)
    if w.get(key): q = np.asarray(w[key], float); c, a = form.sec(np.clip(q[:, 0], 0.002, form.XEND))[:2]; w[key] = np.c_[q[:, 0], c + a * q[:, 1], q[:, 2:]].tolist()
    if float((L.get('prepattern') or {}).get('lines_edge') or 0): w['lined'] = True
    return w


def ground(col, H, words=True):
    """pale skin between the marks: slow drifts of warm and cold, small clouds, and every cell a tone of its own."""
    w = words if isinstance(words, dict) else {}; k = 1 - float(w.get('calm', 0.0)); L = to_lab(col); up = np.clip(L[:, 0] / 60, 0, 1) * k
    L[:, 0] += up * (1.1 * H.slow + 0.8 * H.some + 2.6 * (H.toss(4) - 0.5) - 1.6 * (smooth(0.3, 0.6, H.mid) - 0.5)); L[:, 1] += k * 0.9 * H.slow; L[:, 2] += k * (2.0 * H.hue + 1.0 * H.some)
    L[:, 0] = np.clip(L[:, 0], 0, 100); return to_rgb(L)


def lay(core, lab, H, fade=0.0, words=None):
    """core: how much of the mark each point holds, as grown or drawn (0..1); lab: its colour where it is dense; fade: the record's fade_SL. -> (core, colour at each point, linear RGB)"""
    from .grown import lowpass
    w = words or {}; P = H.P; c = np.clip(np.asarray(core, float), 0, 1); on = P[c > 0]; box = np.nonzero(((P >= on.min(0) - 9 * H.cell) & (P <= on.max(0) + 9 * H.cell)).all(1))[0] if len(on) else np.zeros(0, int)      # (the blur below reaches 8 cells: nothing of the mark lies outside this box)
    near = box[lowpass(P[box], c[box], 2 * H.cell) > 1e-3] if len(box) else box; lab = np.asarray(lab, float); dark = lab[0] < DARK; calm = 1 - float(w.get('calm', 0.0))
    if not len(near): return c, np.repeat(to_rgb(lab[None]), len(P), 0)
    if len(near) < 0.7 * len(P): a, o = c.copy(), np.repeat(to_rgb(lab[None]), len(P), 0); a[near], o[near] = lay(c[near], lab, H.part(near), fade, words); return a, o
    soft = float(np.clip((fade or 0) / SOFT_AT, 0, 1)); v = lowpass(P, c, 0.55 * H.cell); edge = 4 * v * (1 - v); v = v + edge * calm * (0.05 * H.some + 0.07 * soft * H.streak)
    k = 0.14 + 0.2 * soft; on = smooth(0.5 - k, 0.5 + k, H.mean(v) + calm * (LINED if w.get('lined') else 1) * (JAG[0] + JAG[1] * soft) * (H.toss(11) - 0.5) * smooth(0, 0.25, edge)); m_ = 0.8 - 0.4 * soft - 0.25 * float(np.clip((fade or 0) / SOFT_AT - 1, 0, 1)); a = np.clip(m_ * on + (1 - m_) * v, 0, 1); a = np.where(edge > 0.02, np.clip(lowpass(P, a, SEAM * H.cell), 0, 1), a)
    if w.get('clean'): a = c.copy()      # (Gary, 27 Dec, on a Moorish idol's bands and the line under its cheek, toothed cell by cell: "Can be cleaner". From an arm's length a living one's are ruled clean: the edge stays as drawn, the pigment inside keeps its tones)
    thin = np.zeros(len(P))
    for x, y, reach, much in w.get('thin') or []: thin = np.maximum(thin, much * np.exp(-2 * ((P[:, 0] - x) ** 2 + (P[:, 1] - y) ** 2) / reach ** 2))
    own = np.repeat(lab[None], len(P), 0)
    if dark:
        rim_ = float(w.get('halo', HALO)) * soft * smooth(0.75, 0.12, lowpass(P, c, 1.2 * H.cell)); u = np.clip(np.maximum(thin, rim_) + calm * (0.05 * np.clip(H.some, 0, 2) + 0.04 * np.clip(H.slow, 0, 2)), 0, 1); u = np.clip(u + u * (1 - 0.5 * u) * (0.7 * (H.toss(13) - 0.5) + 0.45 * (smooth(0.42, 0.1, H.mid) - 0.35)), 0, 1)      # (where it runs thin the cells' middles show first, and one cell before the next)
        U = np.asarray(w.get('under') or UNDER, float); q = smooth(0, 0.5, u)[:, None]; own = own * (1 - q) + U[0] * q; q = smooth(0.4, 0.85, u)[:, None]; own = own * (1 - q) + U[1] * q; a = a * (1 - 0.9 * smooth(0.6, 1.0, u))
        own[:, 0] += calm * (1.8 * H.slow + 1.2 * H.some + 2.0 * (H.toss(17) - 0.5)); own[:, 1] += calm * (1.2 + 1.2 * H.hue); own[:, 2] += calm * 2.2 * H.hue      # (black is brown here and blue there: in lightness as such, a share of it cannot be seen on black)
    else:
        a = a * (1 - np.clip(thin, 0, 1)); own[:, 0] += calm * (0.9 * H.slow + 1.0 * H.some + 2.6 * (H.toss(4) - 0.5) - 1.6 * (smooth(0.3, 0.6, H.mid) - 0.5)); own[:, 1] += calm * 0.9 * H.slow; own[:, 2] += calm * (1.6 + 0.05 * abs(lab[2])) * H.hue
    own[:, 0] = np.clip(own[:, 0], 2, 100); return a, to_rgb(own)


SEAM_AT = 0.42, 0.12   # DEFAULT: the skin between two scales is seen where a scale's plate (coat/skin.plate, 0 at its edge) holds less than the first, whole at the second
LINED = 1 / 3        # ESTIMATE from the same three photos: against such a line the band's own edge is this much as toothed as one that stands alone
LINE = 0.25, 1.9     # ESTIMATE from three close photos of living clownfish (the close fish thread, 26 Dec): the dark line round a band is no even stroke: a hair here and near twice its breadth there
FRAY = 0.55          # ESTIMATE from the same: ... and its outer side runs out into the coat in streaks a cell or two long, while the side against the band is crisp, one small scallop a cell. It frays here and there, most of its run is smooth (`torn`)


def rim(core, line, H, words=None):
    """the dark line round a mark, `line` wide (SL) on the mean: its breadth drifts along its run, its outer side frays, its inner side follows the mark's own cells. core: from lay(). -> 0..1 at each point"""
    from scipy.special import ndtri
    from .grown import lowpass
    calm = 1 - float((words or {}).get('calm', 0.0)); a = np.clip(core, 0, 1); s = max(1.2 * line, H.cell); v = lowpass(H.P, a, s); off = -s * ndtri(np.clip(v, 1e-4, 1 - 1e-4))      # (how far outside the mark, off its own blur)
    wide = line * np.clip(1 + calm * (0.45 * H.slow + 0.35 * H.hue), LINE[0] if calm else 1, LINE[1]); torn = 0.15 + 0.85 * smooth(0.5, 1.4, H.some - 0.4 * H.slow); wide = wide + calm * torn * FRAY * H.cell * (H.streak + 1.2 * (H.toss(19) - 0.5)); e = 0.35 * H.cell
    return (1 - smooth(-e, e, off - wide)) * (1 - smooth(0.4, 0.9, a)) * (v > 2e-4)


def seams(col, plate, P, w):
    """the pale lines of skin between the scales, where a living fish shows them (a triggerfish's yellow stripe is netted lemon, its breast ruled in pale blue): record paint.ground.living.seams
    {lab, much: everywhere, at: [[x, y, reach, how much], ...]}. Laid over every mark: the skin between two scales holds none of their pigment. plate: 0 at a scale's edge, 1 on it."""
    k = np.full(len(P), float(w.get('much', 0.0)))
    for x, y, reach, much in w.get('at') or []: k = np.maximum(k, much * np.exp(-2 * ((P[:, 0] - x) ** 2 + (P[:, 1] - y) ** 2) / reach ** 2))
    L = to_lab(col); a = k * smooth(SEAM_AT[0], SEAM_AT[1], plate); a = a * smooth(20, 45, L[:, 0]); own = np.asarray(w['lab'], float)[None]      # (not on black: there the seam lies under melanin too)
    own = np.c_[np.maximum(L[:, 0] + 0.5 * (own[:, 0] - L[:, 0]), L[:, 0]), 0.5 * (L[:, 1:] + own[:, 1:])]; return to_rgb(L * (1 - a[:, None]) + own * a[:, None])
