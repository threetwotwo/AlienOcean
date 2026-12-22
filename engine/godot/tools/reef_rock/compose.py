#!/usr/bin/env python3
"""compose.py 0.3.0 (reef rock, 22 Dec 2026): the masses of a head nobody authored by hand, from its site (site.py) and one seed.
A patch reef is a stack of beds: colonies grew up to the low water of their day and then sideways, so every head is one wide bed low down, one great
shelf that reaches past it on the open side, and a few summits of uneven height standing back from the lip. What differs from head to head is how
many beds there was height for, where the summits stand and which way the shelf reaches. The sea works all heads from one side (`open`, the layout's
own compass), so their deep shade lies on the same side with a little sheltering either way: that is what makes twenty heads read as one reef.
usage: compose.py <site.json> <seed> --rot <the item's turn, rad> [--open -70] [--form table|tower|twins|low] --out rec.json
"""
import argparse, json, math
import numpy as np
from grow_head import scaled

# beds: share of the height, share of the mean outline, how far the bed's middle lies from the head's middle (share of the outline) and the side it lies
# on, in degrees from the open side. The first is always the wide bed the head stands on; the great shelf is two lobes a hand apart in height (one flat
# rim right across a wide head is a ruler line).
# summits: the bed each stands on, its rise over that bed (share of the height), its size and its distance from the bed's middle (shares of that bed), side.
FORM = {
    'table': ([(.29, .98, .00, 0), (.67, .62, .30, -24), (.60, .48, .38, 42), (.48, .36, .52, 105)], [(1, .30, .74, .90, 176), (2, .22, .56, .70, 115), (1, .15, .42, .85, -75)]),
    'tower': ([(.21, .98, .00, 0), (.46, .82, .14, 20), (.76, .68, .18, -25)], [(2, .22, .72, .80, 172), (2, .13, .46, .95, 20), (1, .20, .48, .95, 120)]),
    'twins': ([(.27, .98, .00, 0), (.64, .56, .42, -70), (.50, .54, .44, 85)], [(1, .32, .62, .60, -160), (2, .20, .50, .60, 70), (1, .13, .38, .90, 10)]),
    'low':   ([(.40, .98, .00, 0), (.74, .66, .26, 0), (.58, .40, .44, 80)], [(1, .26, .60, .85, 168), (2, .24, .46, .70, 110), (1, .12, .36, .85, -60)]),
}


def form_of(top, r):
    """Room decides the form: tall and narrow stacks beds, wide ones split in two or spread one shelf, a knee-high head has room for two beds."""
    return 'low' if top / r < .7 else 'tower' if top / r > 1.45 else 'table'


def compose(site, seed, rot, open_=-70.0, form=None):
    small = float(np.mean(site['outline']))
    if small < 1.0:   # grown at the size of a real bommie and set down at its own (grow_head.py: grown_at), so its shelves, joints and wear keep their proportions
        f = 1.35 / small; return dict(scaled(compose(scaled(dict(site, masses=[], undercut={}), f), seed, rot, open_, form), 1 / f), grown_at=round(f, 4))
    rng = np.random.default_rng(1000 + seed); o = np.array(site['outline'], float); H = site['top']; Rm = float(o.mean()); form = form or form_of(H, Rm)
    face = math.radians(open_) - rot + rng.uniform(-.6, .6); s = 1 if rng.uniform() < .5 else -1; M = []   # s: the same form left or right handed
    rim = lambda a: float(np.interp(a % (2 * math.pi), np.radians(np.arange(0, 370, 10)), np.r_[o, o[0]]))
    k = min(1.0, Rm / 1.5); beds, summits = FORM[form]; at = lambda x, y, d, a: (x + d * math.cos(a), y + d * math.sin(a))
    for i, (z, r, off, side) in enumerate(beds):
        j = rng.uniform(-1, 1, 4); a = face + s * math.radians(side + (14 * j[0] if i else 0)); R = r * Rm * (1 + .10 * j[1] * (i > 0)); st = H * z * (1 + (.045 if i else .02) * j[3]); x, y = at(0, 0, off * rim(a) * (1 + .12 * j[2]), a)
        M.append(dict(id='bed %d' % i, at=[round(x, 2), round(y, 2)], r=round(R, 2), stand=round(st, 2), n=6 if i == 0 else 5, z=round(-.05 if i == 0 else max(.05, st - .75 * R), 2), ku=1.35, kd=1.6, rim=round(.10 * k, 3), dish=-.02 if i == 1 else 0.0, clone=900))
    for i, (on, rise, r, d, side) in enumerate(summits):   # a summit started on its bed while the bed still grew: it stands broad and low in it, never on a neck
        j = rng.uniform(-1, 1, 4); b = M[on]; R = r * b['r'] * (1 + .12 * j[1]); a = face + s * math.radians(side + 18 * j[0]); x, y = at(*b['at'], d * (b['r'] - .55 * R) * (1 + .1 * j[2]), a); st = min(H, b['stand'] + H * rise * (1 + .15 * j[3])); zc = b['stand'] - .9 * R
        if any(math.dist(e['at'], (x, y)) < .8 * R + e.get('r', .2) for e in site['seats']): continue   # a coral stands there: it is the high point
        M.append(dict(id='summit %d' % i, at=[round(x, 2), round(y, 2)], r=round(R, 2), stand=round(st if i else max(st, .96 * H), 2), n=4, z=round(max(.05, zc), 2), ku=round(max(1.5, 1.1 * (st - zc) / R), 2), kd=1.6, rim=round(.075 * k, 3), dish=0.0, clone=900))
    deg = lambda x: round(math.degrees(face + s * math.radians(x))) % 360; b = beds; z0, z1 = H * b[0][0], H * b[min(1, len(b) - 1)][0]; cut = min(.55, .36 * Rm)
    notches = [dict(z=round(z0 * .55, 2), depth=round(.55 * cut, 2), az=deg(-45), sill=.13, back=.35), dict(z=round(z0 + .4 * (z1 - z0), 2), depth=round(.30 * cut, 2), az=deg(75), sill=.12, back=0.0)]
    if form == 'tower': notches.append(dict(z=round(z1 + .45 * H * (b[2][0] - b[1][0]), 2), depth=round(.45 * cut, 2), az=deg(35), sill=.12, back=.2))
    under = dict(z=round(z0 + .42 * (z1 - z0), 2), depth=round(cut, 2), az=deg(0), sill=round(min(.28, .55 * (z1 - z0)), 2))
    t = rng.uniform(.045, .075); ta = face + math.pi + rng.uniform(-.7, .7)   # the beds dip gently away from the open side: the lip is the high edge
    return dict(site, seed=seed, form=form, masses=M, undercut=under, notches=notches, breaks=[],
        dip=[round(-t * math.cos(ta), 3), round(-t * math.sin(ta), 3)], warp=.07, uneven=round(.09 * max(.6, Rm / 1.4), 3), hollow=.05, foot_n=9, wear_m=.012, small=dict(juveniles=[0, [0, 0]], spalls=[0, [0, 0]], bores=[0, [2, 4]]),
        joints=dict(size=round(.66 * max(.6, k), 2), tall=round(.4 * max(.6, k), 2), bite=.5, step=.03, keep=.1, **{'from': .05}))


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('site'); ap.add_argument('seed', type=int); ap.add_argument('--rot', type=float, default=0.0); ap.add_argument('--open', type=float, default=-70.0); ap.add_argument('--form', choices=list(FORM)); ap.add_argument('--out', required=True); a = ap.parse_args()
    r = compose(json.load(open(a.site)), a.seed, a.rot, a.open, a.form); json.dump(r, open(a.out, 'w'), indent=1); print(r['name'], r['form'], 'undercut', r['undercut'], len(r['masses']), 'masses')


if __name__ == '__main__': main()
