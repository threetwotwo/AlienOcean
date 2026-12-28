"""The fish as it comes towards you: what its form shows from straight ahead, beside what a living one shows on a head-on photo.

Every head was drawn from side photos until 28 Dec, and nobody looked at one from the front: the glassy sweeper's eyes leaned in, the squirrelfish lacked its two forehead stripes (Gary: "Fish should have front view
checks"). The numbers are shares of a picture, so they are read off a photo with a ruler and need no scale:
  width   the body at its widest over its height from back to belly, fins and horns left out
  eyes    from the middle of one eye to the middle of the other over the body's greatest width
A record says what was read: `front: {width, eyes, away, from}`, away = how many body lengths off the photographer was (AWAY when not known: near parts of a face look larger). A number left out is not judged, and a fish
without the word is printed as not looked at, never as passed. What decides is the picture (tools/fish_close.gd, view meet): does it look pleasing, and would you name the species from it? The living
one's marks on its forehead are most of that; the photo is a guide, not a target."""
import numpy as np

AWAY = 2.4        # DEFAULT: body lengths from the camera to the snout, as in fish_close's view `meet`
WITHIN = 0.25     # DEFAULT: how far a share may lie off the photo's. Gary, 28 Dec: "doesnt have to match photo 100% as long as front view looks pleasing and can be identified correctly as the species": this only catches a head that is plainly another one's (a squirrelfish's eyes a third too far apart); two photos of one species already differ by .10


def seen(form, away=AWAY):
    """{'width', 'eyes'} of the form through a camera straight ahead of its snout, `away` body lengths off."""
    X, y, z = np.linspace(0.004, 0.9, 64), np.linspace(-0.55, 0.55, 181), np.linspace(0, 0.5, 201)      # (as wide as a box: at .25 a boxfish, .29 to a side, was cut off and read as narrow)
    horns, form.HORNS = form.HORNS, []                                          # a horn is no part of how deep the body is
    try: G = np.stack(np.meshgrid(X, y, z, indexing='ij'), -1); inside = form.sd_full(G.reshape(-1, 3), cleft=False).reshape(G.shape[:3]) < 0
    finally: form.HORNS = horns
    near = away / (away + X)                                                    # a slice further back looks smaller
    half = ((inside * z[None, None]).max((1, 2)) * near).max(); rows = inside.any(2); on = rows.any(1)
    top = max(y[r].max() * k for r, k in zip(rows[on], near[on])); low = min(y[r].min() * k for r, k in zip(rows[on], near[on]))
    zd = form._orb['zd'] if form._orb else np.nan
    return dict(width=float(2 * half / (top - low)), eyes=float(zd * away / (away + form.ex) / half))


def check(form, rec):
    """[(name, passed or None when there is nothing to compare with, value, wanted)]"""
    w = (rec.get('record') or rec).get('front') or {}; got = seen(form, w.get('away') or AWAY)
    return [(k, None if w.get(k) is None else bool(abs(v / w[k] - 1) <= w.get('within', WITHIN)), round(v, 3), w.get(k)) for k, v in got.items()]
