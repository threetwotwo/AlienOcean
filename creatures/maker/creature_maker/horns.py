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
RELIEF = (0.003, 0.006)      # DEFAULT (SL): what lies over the bare body (plates' steps, lips) counts whole this near its skin and not at all from the second on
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


PAINT_EVEN = 0.1      # DEFAULT: pieces of a horn's line this share of its flare farther off still have a say in how far along it a point lies
PAINT_FOOT = 0.45     # DEFAULT: a horn's own colour has run out into the body's this share of its flare away from its bare cone


def along(P, horns):
    """how far out along a horn each point lies (0 at its line's start inside the body, 1 at its tip), and how much of the point is that horn's: 1 on it, running out over its flare. For a horn's own colour (record
    paint.marks[].horn): it stands above the body, where no mark placed by length and height comes."""
    P = np.asarray(P, float); t, own = np.zeros(len(P)), np.zeros(len(P))
    for h in horns:
        m = np.nonzero(((P > h.box[0]) & (P < h.box[1])).all(1))[0]
        for i in range(0, len(m), 50000):
            k = m[i:i + 50000]; A, E = h.P[:-1], np.diff(h.P, axis=0); w = P[k][:, None] - A[None]; q = np.clip((w * E[None]).sum(2) / (E * E).sum(1), 0, 1); d = np.linalg.norm(w - q[..., None] * E[None], axis=2) - (h.R[:-1] + q * np.diff(h.R))
            j = d.argmin(1); r = np.arange(len(k)); o = np.clip(1 - d[r, j] / max(PAINT_FOOT * h.blend, 1e-6), 0, 1); o = o * o * (3 - 2 * o); new = o > own[k]; w = np.exp(-(d - d[r, j][:, None]) / max(PAINT_EVEN * h.blend, 1e-6)); at = (w * (h.S[:-1] + q * np.diff(h.S))).sum(1) / w.sum(1); k = k[new]; own[k] = o[new]; t[k] = (at / h.length)[new]
            # (read off the nearest piece of the line alone, all that lies outside a bend belongs to its corner: a foot's fade from gold to white went up in steps, rings round a cowfish's front horns)
    return t, own


def beside(Q, eye, share):
    """how far points lie from an eye's own room, in eye radii (negative inside it): round the eye's axis, `share` radii wide, from one radius behind its middle outward."""
    c, n, r = eye; w = (Q - c) / r; t = w @ n; a, b = np.linalg.norm(w - t[:, None] * n, axis=1) - share, -1 - t
    return np.hypot(np.maximum(a, 0), np.maximum(b, 0)) + np.minimum(np.maximum(a, b), 0)


def join(d, Q, horns, smin, eyes=(), body=None):
    """the body's distance d at the points Q with the horns grown into it. eyes: (middle, aim, radius) of each: a horn's foot gives way to an eye it stands at (a cowfish's brow lies round the eye's upper
    edge, it does not grow over the ball). Its flare does, not the horn: cut off by a round wall it left a cave between brow and eye.
    body: points -> (the bare body's field, its true distance). The field d is right at the skin and jumps from ray to ray off it; a foot this wide takes hold of the body from as far off as it is wide, and
    over a cowfish's eye it caught on those jumps: a torn flap of skin between eye and brow. So the foot is grown on the true distance, with what lies over the bare body carried along near its skin."""
    D = [h.sd(Q) for h in horns]; d = d.copy(); q = np.flatnonzero(np.isfinite(np.min(D, 0))) if body and len(D) else ()
    if len(q): b, e = body(Q[q]); f = np.clip((np.abs(e) - RELIEF[0]) / (RELIEF[1] - RELIEF[0]), 0, 1); f = 1 - f * f * (3 - 2 * f); d[q] = np.where(e > 0, e + (d[q] - b) * f, d[q])
    for h, hd in zip(horns, D):
        m = np.nonzero(np.isfinite(hd))[0]
        if not len(m): continue
        a, k = hd[m], np.full(len(m), h.blend)
        for eye in eyes:
            f = np.clip(beside(Q[m], eye, EYE_NEAR) / (EYE_FAR - EYE_NEAR), 0, 1); k = np.minimum(k, h.blend * (EYE_FOOT + (1 - EYE_FOOT) * f * f * (3 - 2 * f)))
            a = -smin(-a, beside(Q[m], eye, EYE_CLEAR) * eye[2], EYE_FOOT * h.blend)
        d[m] = smin(d[m], a, k)
    return d
