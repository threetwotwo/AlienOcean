"""A body that is a box: cross-sections for the record's outline.sections from a few read lines (boxfish, trunkfish, cowfish).

A round body's section follows from its height and width. A bony box does not: its sides are flat or hollow, its edges run along the body, its front is a face and its
rear a collar that the tail's stalk comes out of. One field w(x, y) = half-width at a place of the side view, made of three bodies grown into each other:
  the box     PROFILES (the section, read head-on) x its half-width (from above); toward its own outline in the side view (back, collar, belly, face) it turns in over `turn`
  the pout    a short tube round the mouth, with a bridge up to the brow
  the stalk   a round one behind the box
and cut into close cross-sections, which the maker draws as one curve (creature_maker.form SECT_RUN).

  E = drawn(base record, top, bot)            the outline as the maker draws it: the sections are laid on that one
  B = Box(E, back, belly, face, collar, profiles, wide, turn, pout, stalk)
  sections, above = B.cut(record's length)    -> living file: hand {'outline.sections': sections}, above
All in the living file's frame (living.py): x from the front of the mouth (0) to the tail's root (1), y up from it, shares of the standard length."""
import json, os, tempfile
import numpy as np
from matplotlib.path import Path
from scipy.interpolate import CubicSpline, PchipInterpolator
from scipy.ndimage import gaussian_filter1d

ROUND = 0.022        # DEFAULT: a profile's corners are rounded over this share of half the section's height (the points it is read at are no corners of the fish)
JOIN = 0.024         # DEFAULT (SL): box, pout and stalk grow into each other over this much
TURN_POWER = 1.9     # DEFAULT: the edge turns in as a superellipse of this power (2 = a quarter circle)
NEAR = 5             # DEFAULT: each stretch of the outline counts with its distance to the power -NEAR (field)
ROOM = 0.5           # DEFAULT: nowhere is the section narrower than this share of the ellipse through its widest place (a needle's edge folds the cage)
WIDTH_OFF = 0.0004   # DEFAULT (SL): the half-widths from above are given closely enough that the line between them is off by less
STATIONS = (0.010, 0.34, 0.004), (0.34, 0.62, 0.02), (0.62, 0.985, 0.005)      # DEFAULT: from, to, step: close where the shape turns, wider along the box's middle


def step(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def even(P, n):
    """n points along a line, evenly by its length (a brow stands almost upright: even steps along x left holes in it)."""
    P = np.asarray(P, float); L = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; q = np.linspace(0, L[-1], n); return np.c_[np.interp(q, L, P[:, 0]), np.interp(q, L, P[:, 1])]


def bow(P, n=400):
    """a smooth line through a few points."""
    P = np.asarray(P, float); L = np.r_[0, np.cumsum(np.sqrt(np.hypot(*np.diff(P, axis=0).T)))]; return CubicSpline(L, P)(np.linspace(0, L[-1], n))


def drawn(base, top, bot, species='box'):
    """(x, top, bot) as the maker draws the read outline over this record: it evens a traced one by up to .8 % SL, most at an upright brow. Sections laid on the read one slid on it and left an
    arch over the snout."""
    from creature_maker.form import Form
    from creature_maker.record import adapt
    from .living import apply
    r = apply(json.loads(json.dumps(base)), dict(species=species, photos=[], top=top, bot=bot, fins={}))
    with tempfile.TemporaryDirectory() as d:
        f = os.path.join(d, 'edge.json'); json.dump(r, open(f, 'w')); F = Form(adapt(f))
    x = np.linspace(0, 0.985, 4001); m = r['record']['mouth']['seam'][0][1] / r['record']['outline']['end']
    return dict(x=x, top=F._TOP0(x) - m * (1 - x), bot=F._BOT0(x) - m * (1 - x))


def profile(rows, soft=ROUND):
    """a section read head-on, [[height -1 belly .. 1 back, half-width 0 .. 1], ...], as a function, its corners rounded over `soft`. (Smoothed as a square, so that it still closes upright on the midline.)"""
    s = np.linspace(-1, 1, 2001); q = PchipInterpolator(*np.asarray(rows, float).T)(s) ** 2
    b = np.sqrt(np.clip(gaussian_filter1d(np.r_[-q[200:0:-1], q, -q[-2:-202:-1]], soft * 1000)[200:-200], 0, None)); return s, b / b.max()


class Box:
    def __init__(self, edge, back, belly, face, collar, profiles, wide, turn, pout=None, stalk=None, soft=ROUND, join=JOIN, hollow=None):
        """edge: drawn(). back, belly: (from, to) x of the box's own back and belly. face, collar: points between their ends, from the top down: the box's front behind the pout, and its rear.
        profiles: [(x, rows), ...] sections read at these places (one is enough). wide: [[x, half-width], ...]. turn(P) -> (rx, ry): how far in from the outline at its points P the box is as wide
        as its profile, along and up. pout(x, q, h) and stalk(x, q, h): half-width at q (-1 .. 1) of a section h high, 0 where there is none. hollow(x, y, u) -> 0 .. 1: share of the box left there.
        join: over how much they grow into each other, one number or join(x) (small at the pout: its lips' ring stands off the face with a crease)."""
        self.yT, self.yB = (lambda x: np.interp(x, edge['x'], edge['top'])), (lambda x: np.interp(x, edge['x'], edge['bot'])); self.pout, self.stalk, self.hollow, self.join = pout, stalk, hollow, join
        on = lambda f, x: [x, float(f(x))]; line = lambda f, a, b: even(np.c_[np.linspace(a, b, 3000), f(np.linspace(a, b, 3000))], 2400)
        R = [line(self.yT, *back), line(self.yB, *belly), even(bow([on(self.yT, back[0])] + list(face) + [on(self.yB, belly[0])]), 700), even(bow([on(self.yT, back[1])] + list(collar) + [on(self.yB, belly[1])]), 700)]
        self.rim = np.concatenate(R); part = np.concatenate([np.abs(np.gradient(q, axis=0)) for q in R]); self.inside = Path(np.r_[R[0], R[3], R[1][::-1], R[2][::-1]])
        self.rx, self.ry = (np.broadcast_to(np.asarray(v, float), len(self.rim)) for v in turn(self.rim)); self.ds = np.hypot(part[:, 0] / self.rx, part[:, 1] / self.ry)
        self.wide = PchipInterpolator(*np.asarray(wide, float).T); self.px = np.array([p[0] for p in profiles], float); self.s = profile(profiles[0][1], soft)[0]; self.pb = np.stack([profile(p[1], soft)[1] for p in profiles])

    def box(self, x, s):
        b = self.pb[0] if len(self.px) == 1 else PchipInterpolator(self.px, self.pb, axis=0)(float(np.clip(x, self.px[0], self.px[-1]))); return np.interp(s, self.s, b)

    def deep(self, x, y):
        """how deep inside the box's outline (1 = past its turn). Not the way to its nearest point: two edges equally near met in a crease all along the cheek. Every stretch counts with its way to
        the power -NEAR, which beside a straight edge is the way itself (3/4: over an endless one the sum is 4/3)."""
        u = np.zeros(len(y)); m = self.inside.contains_points(np.c_[0 * y + x, y])
        if m.any(): d2 = ((x - self.rim[None, :, 0]) / self.rx) ** 2 + ((y[m, None] - self.rim[None, :, 1]) / self.ry) ** 2; u[m] = (0.75 * (np.maximum(d2, 1e-7) ** (-NEAR / 2) * self.ds).sum(1)) ** (-1 / (NEAR - 1))
        return u

    def field(self, x, y, span=None):
        """half-width at the heights y of the station x. span: (low, high) the profile is laid between, where it is not the outline's own (a face's profile goes on the way the box's does)."""
        lo, hi = span(x) if span else (float(self.yB(x)), float(self.yT(x))); u = self.deep(x, y)
        b = self.box(x, np.clip((2 * y - lo - hi) / (hi - lo), -1, 1)); e = (1 - (1 - np.clip(u, 0, 1)) ** TURN_POWER) ** (1 / TURN_POWER)
        b = float(self.wide(x)) * np.clip(np.maximum(b, 1e-4) ** -4 + np.maximum(e, 1e-4) ** -4 - 1, 1, None) ** -0.25 * (b > 0) * (e > 0)      # the narrower of the two, rounded over (their product closed the roof as a tent)
        if self.hollow: b = b * self.hollow(x, y, u)
        c, h = 0.5 * float(self.yT(x) + self.yB(x)), 0.5 * float(self.yT(x) - self.yB(x)); q = np.clip((y - c) / h, -1, 1); k = self.join(x) if callable(self.join) else self.join
        T = [b] + [np.asarray(f(x, q, h), float) for f in (self.pout, self.stalk) if f]
        return k * np.log(1 + sum(np.exp(v / k) - 1 for v in T))      # grown into each other; one body alone comes out as it is

    def cut(self, length, stations=STATIONS, span=None, tips=(0.030, 0.036)):
        """-> (sections for the record's outline.sections, the half-widths from above for the living file)"""
        X = np.unique(np.round(np.concatenate([np.arange(*s) for s in stations]), 5)); secs, wide = [], []; q = np.cos(np.linspace(np.pi, 0, 241))
        for x in X:
            lo, hi = float(self.yB(x)), float(self.yT(x)); w = self.field(x, 0.5 * (lo + hi) + 0.5 * (hi - lo) * q, span)
            w = (w ** 4 + (ROOM * np.sqrt(1 - q ** 2) * w.max()) ** 4) ** 0.25; w[[0, -1]] = 0; hw = float(w.max()); wide.append([float(x), hw])
            secs.append(dict(u=round(float(x) * length, 4), w=[[round(float(a), 5), round(float(b), 5)] for a, b in zip(q[::3], w[::3] / hw)]))
        at = np.unique(np.round(np.r_[X[X < 0.010], np.arange(0.010, 0.10, 0.008), np.arange(0.10, 0.34, 0.015), np.arange(0.34, 0.70, 0.05), np.arange(0.70, 0.97, 0.0125)], 4))
        W = np.array(wide); at = list(at)
        while True:                              # a section is laid as its share of this width: where the line between two of these points leaves the read one, it slid (beside a tube of a mouth, whose face is ten times as wide .02 on: a sharp crest all round the tube's foot, 1 Jan 2027)
            off = np.abs(np.interp(X, np.sort(at), np.interp(np.sort(at), *W.T)) - W[:, 1]) * ((X > 0.010) & (X < .97)); k = int(off.argmax())
            if off[k] < WIDTH_OFF: break
            at.append(float(X[k]))
        at = np.unique(np.round(at, 4))
        return secs, [[0, tips[0]]] + [[round(float(x), 4), round(float(np.interp(x, *np.array(wide).T)), 5)] for x in at] + [[1.0, tips[1]]]
