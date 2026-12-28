"""What makes each species' iris its own (Gary 28 Dec 2026: "the iris can add another level of personality and fingerprint to each species", "As long as they don't look copy pasted"). A living iris is
marked as a coat is: a triggerfish wears a yellow cap over a smoky eye, a hawkfish a white rim in hot red, a snapper dark wedges in gold, an idol golden flecks before and behind the pupil.

Record paint.eye.look.marks: a list, laid on in order, each a dict of
  kind    rim     a line round the pupil, of uneven width             wide = its width (share of the iris), 0.12
          halo    a soft shade that starts at the pupil               wide = how far out it goes, 0.5
          edge    the same from the outside in                        wide = how far in, 0.4
          ring    a band between the two                              at = its middle, 0.5; wide, 0.2
          cap     a field on one side, its edge ragged                to = where (degrees over the snout, 90 = above); from = where its line lies (-1 .. 1 of the eye, 0.25)
          wedges  streaks from the pupil outward, no two alike        many = about how many, 7; wide = how much of the way round they take, 0.4
          flecks  small shining grains                                to, spread = where and how far round (degrees; 180 = everywhere); many = share of the ground, 0.25
          pores   the skin's own fine dark points, on an iris that is skin (a boxfish's)      many = share of the ground, 0.1; size = of one, in eye radii, 0.02; out = how much they gather toward the edge, 0.5
          clouds  patches that gather outward and above               wide = how much of the ground they take, 0.45
  rgb     its colour '#rrggbb'
  much    how much of it covers the ground (0 .. 1), 0.8
  soft    how soft its border is, 0.12
Every border is bent and broken by the same grown noise, the iris's own strands show through, and the seed is the species' name: no two species share a pattern."""
import zlib
import numpy as np
from .outline import IRIS_EDGE, share

KINDS = dict(rim=dict(wide=0.12, soft=0.05), halo=dict(wide=0.5, soft=0.35), edge=dict(wide=0.4, soft=0.3), ring=dict(at=0.5, wide=0.2, soft=0.12), cap={'to': 90.0, 'from': 0.25, 'soft': 0.10},
             wedges=dict(many=7, wide=0.4, soft=0.5), flecks=dict(to=0.0, spread=180.0, many=0.25, soft=0.9), clouds=dict(wide=0.45, soft=0.8), pores=dict(many=0.1, size=0.02, out=0.5, soft=0.35))
STRANDS = 0.6          # DEFAULT: how much of the iris's own light and dark shows through a mark
RAGGED = 0.055          # DEFAULT (share of the iris): how far a border wanders

_step = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / np.maximum(b - a, 1e-6), 0, 1))


def said(marks):
    """the record's list with every word filled in; an unknown kind or word is an error."""
    out = []
    for m in marks or []:
        k = m.get('kind')
        if k not in KINDS: raise ValueError(f'iris mark: unknown kind {k!r}, known are {sorted(KINDS)}')
        bad = {w for w in m if not w.startswith('_')} - {'kind', 'rgb', 'much'} - set(KINDS[k])
        if bad or 'rgb' not in m: raise ValueError(f'iris mark {k}: unknown words {sorted(bad)}' if bad else f'iris mark {k}: no rgb')
        out.append({**KINDS[k], 'much': 0.8, **{w: v for w, v in m.items() if not w.startswith('_')}})
    return out


def grown(col, r0, f, marks, name):
    """col: the eye's map (H, W, 3), linear, its pupil already of the outline f (mean radius r0) -> the same with the species' marks in the iris. Pupil and eyeball stay as they are."""
    from scipy.ndimage import gaussian_filter, map_coordinates
    from .maps import grid
    from ..record import hex_rgb
    marks = said(marks)
    if not marks: return col
    x, y, s, th = grid(col.shape[0]); edge = np.minimum(r0 * share(th, f), 0.95 * IRIS_EDGE); q = (s - edge) / np.maximum(IRIS_EDGE - edge, 1e-3); inside = _step(0.0, 0.035, q) * (1 - _step(0.94, 1.08, q))
    lum = col @ np.array([0.2126, 0.7152, 0.0722]); on = (q > 0.2) & (q < 0.9); grain = np.clip(lum / max(float(np.median(lum[on])), 1e-4), 0.4, 2.0) ** STRANDS; out = col.copy()
    nt, nq = 720, 96; at = [th / (2 * np.pi) % 1.0 * nt, np.clip(q, 0, 1) * (nq - 1)]
    for i, m in enumerate(marks):
        rng = np.random.default_rng(zlib.crc32(f'{name}/{i}/{m["kind"]}'.encode()))
        def field(st, sq):      # st, sq: how long its patches are round the eye and outward
            a = gaussian_filter(rng.standard_normal((nt, nq)), (st, sq), mode=('wrap', 'nearest')); a = (a - a.mean()) / a.std(); return map_coordinates(np.vstack([a, a[:8]]), at, order=1)
        k, soft = m['kind'], m['soft']; wander = RAGGED * (field(30, 50) + 0.4 * field(9, 18) + 0.15 * field(3, 6)); a = m.get('wide', 0)
        if k == 'rim': g = 1 - _step(a, a + soft, q / (1 + 0.22 * np.clip(field(45, 60), -1.6, 1.6)))
        elif k == 'halo': g = 1 - _step(a - soft, a + soft, q + wander)
        elif k == 'edge': g = _step(1 - a - soft, 1 - a + soft, q + wander)
        elif k == 'ring': g = 1 - _step(a / 2 - soft / 2, a / 2 + soft / 2, np.abs(q + wander - m['at']))
        elif k == 'cap': t = np.radians(m['to']); g = _step(m['from'] - soft, m['from'] + soft, x * np.cos(t) + y * np.sin(t) + 1.2 * wander)
        elif k == 'wedges':
            w = field(180.0 / max(m['many'], 1), 60) + 0.5 * field(60.0 / max(m['many'], 1), 40) + 0.35 * field(2.5, 8); lim = np.quantile(w[on], 1 - a); g = _step(lim - soft, lim + soft, w - 0.5 * np.abs(q - 0.45))
        elif k == 'flecks':
            d = np.degrees(np.abs(np.angle(np.exp(1j * (th - np.radians(m['to'])))))); w = field(1.1, 1.5) + 0.8 * field(7, 9); lim = np.quantile(w[on], 1 - m['many']); g = _step(lim - soft, lim + soft, w) * (1 - _step(0.45 * m['spread'], 1.1 * m['spread'] + 1, d)) * (0.65 + 0.35 * _step(-1, 1, field(4, 5)))
        elif k == 'pores':      # (round on the eye itself, not drawn out along its strands)
            w = gaussian_filter(rng.standard_normal(s.shape), 0.25 * m['size'] * s.shape[0] / 2); w = w / w.std() + m['out'] * 1.5 * (np.clip(q, 0, 1) - 0.5) + 0.25 * field(20, 20); lim = np.quantile(w[on], 1 - m['many']); g = _step(lim - soft, lim + soft, w)
        else: w = 0.55 * field(26, 24) + 0.75 * field(11, 12) + 0.35 * field(4, 4) + 0.75 * np.sin(th) + 1.2 * (q - 0.45); lim = np.quantile(w[on], 1 - a); g = _step(lim - soft, lim + soft, w)
        g = (g * inside * m['much'])[..., None]; tone = np.asarray(hex_rgb(m['rgb']), float); tone = np.where(tone <= 0.04045, tone / 12.92, ((tone + 0.055) / 1.055) ** 2.4)
        out = out * (1 - g) + tone * (grain[..., None] if k not in ('rim', 'flecks', 'pores') else 1.0) * g
    return np.clip(out, 0, 1)
