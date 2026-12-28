"""Horns and spines: a bone that stands out of the body, wearing the body's own skin (a cowfish's two over its eyes and two behind its belly; a unicornfish's; any single bony point).

Record word skeleton.horns = {name: {line, r, blend}}, all in the record's own length units (outline.end = the standard length):
  line    [[u, y, z], ...]   the horn's middle, from inside the body at its foot to its tip. z > 0: it has a twin on the right side; z = 0 all along: one on the midline
  r       [a, b, ...]        its half thickness at evenly spaced places along that line, foot to tip (its end is round)
  blend   b                  how wide its foot grows out into the skin (not given: FOOT x its thickness there)
The form carries it as part of the solid (form.Form.sd_full: a rounded cone grown into the body), so the bake, the normals and the dense form have it; the cage grows its skin out over it
(cage/horn.py); the UV map gives it a strip of its own (uv.unwrap). A record without the word is built exactly as before."""
import numpy as np
from scipy.interpolate import CubicSpline

FOOT = 0.9          # DEFAULT: the foot's flare, share of the horn's half thickness at its root (living cowfish: the brow draws out into the horn over about its own thickness)
EYE_NEAR, EYE_FAR, EYE_FOOT, EYE_CLEAR = 1.1, 2.0, 0.5, 1.15      # DEFAULT: beside an eye a horn's foot flares less: from EYE_FAR to EYE_NEAR eye radii round the eye's axis its flare falls to the share EYE_FOOT, and nothing of the horn stands within EYE_CLEAR (living cowfish head-on)
EVEN = (0.0005, 0.005)      # DEFAULT (SL): the body's distance is evened from this far off the skin, whole from the second on and over that width
EVEN_MOST = 0.5         # DEFAULT: ... and by no more than this share of itself, so that open water stays open (a jump of .3 SL before a cowfish's brow made two thin blades there)
AROUND = np.array([(i, j, k) for i in (-1, 0, 1) for j in (-1, 0, 1) for k in (-1, 0, 1)], float); AROUND /= np.maximum(np.linalg.norm(AROUND, axis=1, keepdims=True), 1)
STEPS = 40          # DEFAULT: pieces the line is cut into


class Horn:
    def __init__(self, name, line, r, blend, side):
        P = np.array(line, float) * [1, 1, side]; L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; q = np.linspace(0, 1, STEPS + 1)
        self.name, self.side = name, side; self.P = CubicSpline(L / L[-1], P)(q) if len(P) > 2 else P[0] + q[:, None] * (P[-1] - P[0])
        self.R = np.interp(q, np.linspace(0, 1, len(r)), r); self.R = np.maximum(self.R, 1e-4); self.blend = float(blend)
        self.S = np.r_[0, np.cumsum(np.linalg.norm(np.diff(self.P, axis=0), axis=1))]; self.length = float(self.S[-1])
        pad = self.R.max() + self.blend; self.box = self.P.min(0) - pad, self.P.max(0) + pad

    def at(self, s):
        """(middle, half thickness) at the length s along it"""
        return np.stack([np.interp(s, self.S, self.P[:, k]) for k in range(3)], -1), np.interp(s, self.S, self.R)

    def sd(self, Q):
        """distance of the points Q (n, 3) to its skin, inf where it is further off than its foot reaches"""
        out = np.full(len(Q), np.inf); m = np.nonzero(((Q > self.box[0]) & (Q < self.box[1])).all(1))[0]
        for i in range(0, len(m), 50000):
            k = m[i:i + 50000]; A, E = self.P[:-1], np.diff(self.P, axis=0); w = Q[k][:, None] - A[None]; t = np.clip((w * E[None]).sum(2) / (E * E).sum(1), 0, 1)
            out[k] = (np.linalg.norm(w - t[..., None] * E[None], axis=2) - (self.R[:-1] + t * np.diff(self.R))).min(1)
        return out


def read(rec):
    """the record's horns, each side its own"""
    out = []
    for name, h in (rec.get('horns') or {}).items():
        twin = max(abs(p[2]) for p in h['line']) > 1e-6
        out += [Horn(name, h['line'], h['r'], h['blend'] if h.get('blend') is not None else FOOT * h['r'][0], sg) for sg in ((1, -1) if twin else (1,))]
    return out


PAINT_FOOT = 0.45     # DEFAULT: a horn's own colour has run out into the body's this share of its flare away from its bare cone


def along(P, horns):
    """how far out along a horn each point lies (0 at its line's start inside the body, 1 at its tip), and how much of the point is that horn's: 1 on it, running out over its flare. For a horn's own colour (record
    paint.marks[].horn): it stands above the body, where no mark placed by length and height comes."""
    P = np.asarray(P, float); t, own = np.zeros(len(P)), np.zeros(len(P))
    for h in horns:
        m = np.nonzero(((P > h.box[0]) & (P < h.box[1])).all(1))[0]
        for i in range(0, len(m), 50000):
            k = m[i:i + 50000]; A, E = h.P[:-1], np.diff(h.P, axis=0); w = P[k][:, None] - A[None]; q = np.clip((w * E[None]).sum(2) / (E * E).sum(1), 0, 1); d = np.linalg.norm(w - q[..., None] * E[None], axis=2) - (h.R[:-1] + q * np.diff(h.R))
            j = d.argmin(1); r = np.arange(len(k)); o = np.clip(1 - d[r, j] / max(PAINT_FOOT * h.blend, 1e-6), 0, 1); o = o * o * (3 - 2 * o); new = o > own[k]; k = k[new]; own[k] = o[new]; t[k] = ((h.S[j] + q[r, j] * np.diff(h.S)[j]) / h.length)[new]
    return t, own


def beside(Q, eye, share):
    """how far points lie from an eye's own room, in eye radii (negative inside it): round the eye's axis, `share` radii wide, from one radius behind its middle outward."""
    c, n, r = eye; w = (Q - c) / r; t = w @ n; a, b = np.linalg.norm(w - t[:, None] * n, axis=1) - share, -1 - t
    return np.hypot(np.maximum(a, 0), np.maximum(b, 0)) + np.minimum(np.maximum(a, b), 0)


def join(d, Q, horns, smin, eyes=(), body=None):
    """the body's distance d at the points Q with the horns grown into it. eyes: (middle, aim, radius) of each: a horn's foot gives way to an eye it stands at (a cowfish's brow lies round the eye's upper
    edge, it does not grow over the ball). Its flare does, not the horn: cut off by a round wall it left a cave between brow and eye.
    body: the bare body's distance. It is taken along rays in each section, and off the skin it can jump from one ray to the next (before a blunt face by .5 % SL, a nick in the flare): there its mean
    over EVEN is taken; at the skin itself it stays."""
    for h in horns:
        hd = h.sd(Q); m = np.nonzero(np.isfinite(hd))[0]
        if not len(m): continue
        a, k = hd[m], np.full(len(m), h.blend)
        for eye in eyes:
            f = np.clip(beside(Q[m], eye, EYE_NEAR) / (EYE_FAR - EYE_NEAR), 0, 1); k = np.minimum(k, h.blend * (EYE_FOOT + (1 - EYE_FOOT) * f * f * (3 - 2 * f)))
            a = -smin(-a, beside(Q[m], eye, EYE_CLEAR) * eye[2], EYE_FOOT * h.blend)
        d = d.copy(); q = np.flatnonzero((a < d[m] + k) & (d[m] < a + k) & (d[m] > EVEN[0])) if body else ()
        if len(q):
            P = Q[m[q]]; e = d[m[q]]; f = np.clip((e - EVEN[0]) / (EVEN[1] - EVEN[0]), 0, 1); by = body((P[:, None] + EVEN[1] * AROUND).reshape(-1, 3)).reshape(len(q), -1).mean(1) - body(P)
            d[m[q]] = e + f * f * (3 - 2 * f) * np.clip(by, -EVEN_MOST * e, EVEN_MOST * e)
        d[m] = smin(d[m], a, k)
    return d
