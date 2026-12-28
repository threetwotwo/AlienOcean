"""The outlines of an eye: no living fish's eye, iris or pupil is a circle (Gary 28 Dec 2026: "Fish in real life do not have perfectly round
eyes/iris. Some like puffer fish or octopi or sharks have different eyes"). One form serves the opening in the skin and the pupil:

  form = [long, turn, egg, square]
    long     how much longer than tall (1 = round, 1.45 a triggerfish's pupil, under 1 = upright: 0.2 is a shark's slit)
    turn     degrees its long way rises toward the snout
    egg      how much narrower its front end is than its hind end (0 = none, 0.4 a hawkfish's; under 0 = the hind end is)
    square   2 = an oval, higher = a bar with blunt ends (an octopus's, about 4)

A record says skeleton.eye.outline (the opening) and paint.eye.look.hole (the pupil), as a dict of those words. What it leaves out is
round. Twelve reef fish are measured (38 photos, 28 Dec 2026, iNaturalist, measured only): plans/handover/living/eye_outlines.json. An outline
takes the place of a round pupil's small point (look.point): both together drew a dent.
The pupil goes into the maps and, as numbers, to the engine's silver (creature_school.gdshader eye_hole). The opening is laid on last, at the
export: one smooth field moves the skin, the clear ball and the far disc together, so nothing can part and no body has to be built again."""
import numpy as np

ROUND = (1.0, 0.0, 0.0, 2.0)
PUPIL = OPENING = ROUND      # DEFAULT: a record that says nothing keeps its circle. (The measured middle: pupil 1.15 long, egg 0.1; opening 1.06 long. Look at the living fish and say it.)
WORDS = ('long', 'turn', 'egg', 'square')
REACH = 2.0            # DEFAULT (x eye radius): the skin that goes with the opening runs out here
DEEP = 1.2             # DEFAULT (x eye radius): ... and as deep under the rim's plane as this


def form(said, default):
    """the four numbers of a record's outline block (or list); None = the default."""
    if said is None: return tuple(default)
    if isinstance(said, (list, tuple)): said = dict(zip(WORDS, said))
    bad = set(said) - set(WORDS) - {k for k in said if k.startswith('_')}
    if bad: raise ValueError(f'eye outline: unknown words {sorted(bad)}, known are {WORDS}')
    f = tuple(float(said.get(k, d)) for k, d in zip(WORDS, default))
    if not (0.1 <= f[0] <= 6 and -0.6 <= f[2] <= 0.6 and 1.5 <= f[3] <= 8): raise ValueError(f'eye outline out of range: {dict(zip(WORDS, f))}')
    return f


def share(th, f):
    """how far out the outline lies at the angles th (0 = the snout, a quarter turn = up), x its mean radius. An oval keeps its circle's area."""
    long, turn, egg, p = f; t = np.asarray(th, float) - np.radians(turn); a = np.sqrt(long); c, q = np.cos(t) / a, np.sin(t) * a
    b = (np.abs(c) ** p + np.abs(q) ** p) ** (2 / p); m = egg * c * q * q; r = b ** -0.5      # an egg: x2 / a2 + y2 (1 + egg x / a) / b2 = 1, three steps to its root
    for _ in range(3): r = r - (b * r * r + m * r ** 3 - 1) / (2 * b * r + 3 * m * r * r)
    return r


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


def clouded(col, r0, f, k):
    """pigment clouds in the iris (record paint.eye.look.cloud = k, 0 .. 1): a living iris is no even ring (Gary's moray close-ups, 28 Dec 2026): bright by the pupil, and darker patches that gather
    outward and over the pupil, brown above and olive below. The bright rim round the pupil stays whole. col: (H, W, 3) linear; r0, f: the pupil's mean radius and outline. The clouds follow from the eye's own numbers."""
    from scipy.ndimage import gaussian_filter, map_coordinates
    from .maps import grid
    if not k: return col
    x, y, s, th = grid(col.shape[0]); edge = np.minimum(r0 * share(th, f), 0.95 * IRIS_EDGE); q = (s - edge) / np.maximum(IRIS_EDGE - edge, 1e-3); step = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
    rng = np.random.default_rng(int(1e4 * (r0 + f[0] + abs(f[1]) + f[2]))); nt, nq = 720, 64; at = [th / (2 * np.pi) % 1.0 * nt, np.clip(q, 0, 1) * (nq - 1)]
    def field(st, sq): a = gaussian_filter(rng.standard_normal((nt, nq)), (st, sq), mode=('wrap', 'nearest')); a = (a - a.mean()) / a.std(); return map_coordinates(np.vstack([a, a[:8]]), at, order=1)
    up = np.sin(th); dark = step(-0.3, 1.3, 0.55 * field(26, 16) + 0.75 * field(11, 8) + 0.35 * field(4, 3) + 0.75 * up + 1.2 * (q - 0.45)); lit = step(0.2, 1.6, field(12, 8) - 0.8 * (q - 0.3))
    tone = np.array([0.34, 0.50, 0.30]) + step(-0.5, 0.5, up)[..., None] * (np.array([0.30, 0.20, 0.24]) - np.array([0.34, 0.50, 0.30]))
    w = (k * step(0.08, 0.30, q) * (1 - step(0.9, 1.08, q)))[..., None]; return col * (1 + w * (dark[..., None] * (tone - 1) + 0.45 * (lit * (1 - dark))[..., None]))
