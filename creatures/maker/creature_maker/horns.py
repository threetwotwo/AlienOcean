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


def join(d, Q, horns, smin):
    """the body's distance d at the points Q with the horns grown into it"""
    for h in horns:
        hd = h.sd(Q); m = np.isfinite(hd); d = d.copy(); d[m] = smin(d[m], hd[m], h.blend)
    return d
