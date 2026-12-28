"""The outlines of an eye: no living fish's eye, iris or pupil is a circle (Gary 28 Dec 2026: "Fish in real life do not have perfectly round
eyes/iris. Some like puffer fish or octopi or sharks have different eyes"). One form serves the opening in the skin and the pupil:

  form = [long, turn, egg, square]
    long     how much longer than tall (1 = round, 1.45 a triggerfish's pupil, under 1 = upright: 0.2 is a shark's slit)
    turn     degrees its long way rises toward the snout
    egg      how much narrower its front end is than its hind end (0 = none, 0.4 a hawkfish's; under 0 = the hind end is)
    square   2 = an oval, higher = a bar with blunt ends (an octopus's, about 4)
  and, only where a record says it, a fifth
    flat     how much of the upper half's height a straight upper edge takes off (0 = none, 0.2 a boxfish's, 0.3 a cowfish's: the iris hangs into the pupil
             from above, and leaves it a soft corner before and one behind)
    slant    degrees that upper edge rises toward the snout, on top of the turn (under 0 = it comes down toward the snout)
    sag      how far that edge hangs in at its middle, a share of its height (0 = straight, 0.25 a cowfish's: a bean)

A record says skeleton.eye.outline (the opening) and paint.eye.look.hole (the pupil), as a dict of those words. What it leaves out is
round. `hand` = this fish's own share of the way off the circle in place of HAND: only for a fish of which Gary has asked it. Twelve reef fish are measured (38 photos, 28 Dec 2026, iNaturalist, measured only): plans/handover/living/eye_outlines.json. An outline
takes the place of a round pupil's small point (look.point): both together drew a dent.
The pupil goes into the maps and, as numbers, to the engine's silver (creature_school.gdshader eye_hole). The opening is laid on last, at the
export: one smooth field moves the skin, the clear ball and the far disc together, so nothing can part and no body has to be built again."""
import numpy as np

ROUND = (1.0, 0.0, 0.0, 2.0)
PUPIL = OPENING = ROUND      # DEFAULT: a record that says nothing keeps its circle. (The measured middle: pupil 1.15 long, egg 0.1; opening 1.06 long. Look at the living fish and say it.)
HAND = 1.0             # DEFAULT: how much of a living eye's way off the circle is drawn: all of it, as measured. (28 Dec 2026, morning: "If the eyes are too lopsided they might ruin the finding Nemo look. Find the
                       # balance", half; 29 Dec: "The iris can be even more lopsided. Disregard my note about keeping finding Nemo look", "Yes other fish can get more lopsided eyes".) One number for every fish: nobody bends a record for it.
WORDS = ('long', 'turn', 'egg', 'square', 'flat', 'slant', 'sag')
CORNER = 4             # DEFAULT, measured (14 boxfish and 12 cowfish pupils: least left over at 4 to 8): how tight the corners of a flat upper edge are (the power of the mean that joins it to the oval; creature_school.gdshader eye_edge has the same)
REACH = 2.0            # DEFAULT (x eye radius): the skin that goes with the opening runs out here
DEEP = 1.2             # DEFAULT (x eye radius): ... and as deep under the rim's plane as this


def form(said, default, hand=None):
    """the four numbers to draw, from a record's measured outline block (or list), brought back toward the circle by HAND; None = the default."""
    if said is None: return tuple(default)
    if isinstance(said, (list, tuple)): said = dict(zip(WORDS, said))
    bad = set(said) - set(WORDS) - {'hand'} - {k for k in said if k.startswith('_')}
    if bad: raise ValueError(f'eye outline: unknown words {sorted(bad)}, known are {WORDS}')
    f = tuple(float(said.get(k, d)) for k, d in zip(WORDS, default)); flat, slant, sag = (float(said.get(k, 0.0)) for k in WORDS[4:]); hand = float(said.get('hand', HAND)) if hand is None else hand
    if not (0.1 <= f[0] <= 6 and -0.6 <= f[2] <= 0.6 and 1.5 <= f[3] <= 8 and 0 <= flat <= 0.6 and abs(slant) <= 45 and 0 <= sag <= 0.4 and 0 <= hand <= 1): raise ValueError(f'eye outline out of range: {dict(zip(WORDS, f + (flat, slant, sag)), hand=hand)}')
    return (f[0] ** hand, f[1] * hand, f[2] * hand, 2 + (f[3] - 2) * hand) + ((flat * hand, slant * hand, sag * hand) if slant or sag else (flat * hand,) if flat else ())


def share(th, f):
    """how far out the outline lies at the angles th (0 = the snout, a quarter turn = up), x its mean radius. An oval keeps its circle's area."""
    long, turn, egg, p = f[:4]; t = np.asarray(th, float) - np.radians(turn); a = np.sqrt(long); c, q = np.cos(t) / a, np.sin(t) * a
    b = (np.abs(c) ** p + np.abs(q) ** p) ** (2 / p); m = egg * c * q * q; r = b ** -0.5      # an egg: x2 / a2 + y2 (1 + egg x / a) / b2 = 1, three steps to its root
    for _ in range(3): r = r - (b * r * r + m * r ** 3 - 1) / (2 * b * r + 3 * m * r * r)
    if len(f) > 4: line, even, m, q = upper(f); r = even * (r ** -CORNER + _near(t, line, m, q) ** CORNER) ** (-1 / CORNER)
    return r


def _near(t, line, m, q):
    """1 / how far out the upper edge lies at the angles t from the pupil's own long way (0 = it is not there): a line at the height 1 / line over the middle, that rises m toward the snout and
    hangs in at its middle (q); the engine has the same (creature_school.gdshader eye_edge)."""
    b = np.maximum(np.sin(t) - m * np.cos(t), 0); return line * b * (1 + q * b ** 3)


def upper(f):
    """a flat, slanting or hanging upper edge as the engine takes it: (1 / its height over the middle, what brings the area back to the circle's, how it rises toward the snout, how it hangs); (0, 1, 0, 0) where there is none."""
    if len(f) < 5: return 0.0, 1.0, 0.0, 0.0
    slant, sag = f[5:] or (0.0, 0.0); line, m, q = float(np.sqrt(f[0]) / (1 - f[4])), float(np.tan(np.radians(slant))), float(sag / (1 - sag)); a = np.radians(np.arange(720) / 2); r = share(a + np.radians(f[1]), f[:4])
    r = (r ** -CORNER + _near(a, line, m, q) ** CORNER) ** (-1 / CORNER); return line, float((r ** 2).mean() ** -0.5), m, q


def engine(f):
    """the numbers that ride to the engine: the form's four, and a flat upper edge's two behind them (four, where it slants or hangs)."""
    return [round(float(v), 4) for v in tuple(f[:4]) + (upper(f)[:2 if len(f) == 5 else 4] if len(f) > 4 else ())]


def across(th, f):
    """how much shorter the way straight across the outline is than the way out from the middle, at the angles th (1 on a circle): a ring round a pupil keeps its width past a corner and along an edge that hangs in."""
    d = 1e-3; return (1 + (np.log(share(np.asarray(th) + d, f) / share(np.asarray(th) - d, f)) / (2 * d)) ** 2) ** -0.5


def farthest(f): return float(share(np.linspace(-np.pi, np.pi, 721), f).max())
def nearest(f): return float(share(np.linspace(-np.pi, np.pi, 721), f).min())


def opened(P, eyes, f):
    """points P (n, 3) with every eye's opening brought from its even rim to the outline f. eyes: the cage's rows (c, n, r)."""
    from ..cage.eye import frame
    P = np.array(P, float); S = lambda q: (lambda q: q * q * (3 - 2 * q))(np.clip(q, 0, 1))
    for e in eyes:
        e1, e2, n = frame(e['n']); d = P - np.asarray(e['c'], float); r = float(e['r']); x, y, h = d @ e1, d @ e2, d @ n; R = np.hypot(x, y) / r
        w = np.where(R < 1, R * R, 1 - S((R - 1) / (REACH - 1))) * (1 - S((np.abs(h) / r - 0.6) / (DEEP - 0.6))); k = np.where(w > 0)[0]
        g = (share(np.arctan2(y[k], x[k]), f) - 1) * w[k]
        P[k] += (x[k] * g)[:, None] * e1 + (y[k] * g)[:, None] * e2      # (inside the rim it fades with the square: the pupil keeps the outline its own words give it)
    return P


IRIS_EDGE = 0.922      # the iris's own edge on the eye's map (cage.eye IRIS_UV)


def redraw(im, r0, point, f, undo=False):
    """a map (H, W[, C]) with a round pupil of mean radius r0 -> the same map with the pupil's outline f, the iris's rings and strands drawn along with it. undo: the other way (what a check measures round the eye)."""
    from scipy.ndimage import map_coordinates
    from .maps import grid, pointed
    n = im.shape[0]; x, y, s, th = grid(n); round_ = r0 * pointed(x, y, point); own = np.minimum(r0 * share(th, f), 0.95 * IRIS_EDGE); new, old = (round_, own) if undo else (own, round_)
    k = np.clip((s - new) / np.maximum(IRIS_EDGE - new, 1e-6), 0, 1); q = np.where(s < new, s * old / new, np.where(s < IRIS_EDGE, old + k * (IRIS_EDGE - old), s)) / np.maximum(s, 1e-9)
    at = [((-y * q) + 1) * n / 2 - 0.5, ((x * q) + 1) * n / 2 - 0.5]; one = im.ndim == 2; im = im[..., None] if one else im
    out = np.stack([map_coordinates(im[..., c].astype(float), at, order=1, mode='nearest') for c in range(im.shape[2])], -1); return out[..., 0] if one else out

