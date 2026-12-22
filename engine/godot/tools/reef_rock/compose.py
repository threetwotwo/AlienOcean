#!/usr/bin/env python3
"""compose.py 0.5.0 (reef rock, 22 Dec 2026): the masses of a head nobody authored by hand, from its site (site.py) and one seed.
A patch reef is a stack of beds: colonies grew up to the low water of their day and then sideways, so every head is one wide bed low down, one great
shelf that reaches past it on the open side, and a few summits of uneven height standing back from the lip. What differs from head to head is how
many beds there was height for, where the summits stand and which way the shelf reaches. The sea works all heads from one side (`open`, the layout's
own compass), so their deep shade lies on the same side with a little sheltering either way: that is what makes twenty heads read as one reef.
usage: compose.py <site.json> <seed> --rot <the item's turn, rad> [--open -70] [--form table|ledge|steps|dome|twins|tower|spire|low|lowdome] --out rec.json
"""
import argparse, json, math
import numpy as np
from grow_head import scaled

# beds: share of the height, share of the mean outline, how far the bed's middle lies from the head's middle (share of the outline) and the side it lies
# on, in degrees from the open side; 1 = the long shelf: a thick root thinning to a blunt nose, a hand lower than the bed beside it, reaching out over the
# deep hollow. The first is always the wide bed the head stands on. Every head so has one thick, one thin and one long tier.
# summits: the bed each stands on, its rise over that bed (share of the height), its size and its distance from the bed's middle (shares of that bed), side.
# under: the side of the deep hollow. On a tall narrow head the long shelf is as broad as the head and low: a narrow one high up reads as a beak. One great summit a head, off the middle as the open side sees it; two of a size side by side read as ears.
FORM = {
    'table':  dict(beds=[(.28, .98, .00, 0, 0), (.62, .66, .28, -100, 0), (.58, .50, .46, 40, 1), (.48, .40, .44, 100, 0)], summits=[(1, .34, .80, .70, -140), (3, .24, .62, .60, 120), (1, .17, .42, .95, -45)], under=20),
    'ledge':  dict(beds=[(.24, .98, .00, 0, 0), (.68, .60, .36, -95, 0), (.62, .60, .36, 70, 1), (.42, .52, .36, 130, 0)], summits=[(1, .28, .84, .40, -120), (3, .30, .56, .70, 160), (2, .24, .44, .70, 75)], under=70),
    'steps':  dict(beds=[(.22, .98, .00, 0, 0), (.42, .74, .24, 70, 0), (.68, .54, .36, -70, 0), (.62, .42, .42, -15, 1)], summits=[(2, .28, .80, .40, -110), (1, .22, .52, .72, 115), (0, .34, .38, .95, 175)], under=-10),
    'dome':   dict(beds=[(.30, .98, .00, 0, 0), (.62, .74, .16, 150, 0), (.50, .46, .50, -30, 1)], summits=[(1, .34, .90, .20, 170), (0, .36, .36, .97, 85), (2, .20, .46, .50, -60)], under=-25),
    'twins':  dict(beds=[(.27, .98, .00, 0, 0), (.64, .56, .40, -75, 0), (.49, .52, .44, 90, 0), (.58, .42, .44, -5, 1)], summits=[(1, .32, .78, .55, -160), (2, .24, .56, .60, 95), (3, .17, .50, .55, 10)], under=0),
    'tower':  dict(beds=[(.26, .98, .00, 0, 0), (.50, .86, .16, 35, 1), (.66, .74, .16, -80, 0)], summits=[(2, .34, .70, .42, -110), (1, .27, .50, 1.3, 60)], under=20),
    'spire':  dict(beds=[(.22, .98, .00, 0, 0), (.44, .84, .16, -45, 1), (.70, .64, .26, 95, 0)], summits=[(2, .28, .90, .20, 110), (0, .32, .54, 1.0, -150)], under=-50),
    'low':    dict(beds=[(.38, .98, .00, 0, 0), (.72, .62, .24, -90, 0), (.67, .46, .42, 35, 1)], summits=[(1, .28, .66, .65, -150), (1, .15, .50, 1.0, 25)], under=20),
    'lowdome': dict(beds=[(.34, .98, .00, 0, 0), (.62, .70, .18, 130, 0), (.56, .42, .48, -30, 1)], summits=[(1, .38, .74, .45, 150), (1, .16, .48, 1.05, -30)], under=-20),
}

# The cast (Gary 22 Dec 14:04Z): three or four rocks of a garden lead and may be built up like the forms above; the others are quiet relatives. A quiet rock is ONE
# mass that takes most of its place, a low step on one side, a shoulder on another, one hollow under its rim. No summits: small knobs set on beds read as hats and heads.
# masses: height share, size share, distance and side (degrees from the open side), where it starts (height share), how it closes below. under: hollow's height share, depth share, side.
QUIET = {
    'boulder': dict(masses=[(.97, .90, .07, 165, .28, 1.7), (.40, .64, .50, -55, -.05, 1.6), (.70, .60, .42, 85, .18, 1.7)], under=(.44, .20, 0)),
    'slab':    dict(masses=[(.60, .92, .05, 180, .05, 1.6), (.95, .86, .14, 15, .66, .85), (.36, .60, .52, 120, -.05, 1.6)], under=(.54, .30, 5)),
    'ridge':   dict(masses=[(.97, .72, .28, -95, .26, 1.7), (.74, .76, .26, 80, .16, 1.7), (.34, .60, .50, 10, -.05, 1.6)], under=(.42, .19, -35)),
    'stump':   dict(masses=[(.97, .90, .05, 160, .34, 1.7), (.56, .66, .38, 70, .10, 1.7), (.26, .62, .50, -60, -.05, 1.6)], under=(.40, .17, 0)),
}


def quiet(site, seed, rot, open_, form):
    rng = np.random.default_rng(3000 + seed); o = np.array(site['outline'], float); H = site['top']; Rm = float(o.mean()); face = math.radians(open_) - rot + rng.uniform(-.5, .5); s = 1 if rng.uniform() < .5 else -1; M = []; Q = QUIET[form]
    rim = lambda a: float(np.interp(a % (2 * math.pi), np.radians(np.arange(0, 370, 10)), np.r_[o, o[0]])); k = min(1.0, Rm / 1.5)
    for i, (top, r, off, side, z0, kd) in enumerate(Q['masses']):
        j = rng.uniform(-1, 1, 5); a = face + s * math.radians(side + 22 * j[0]); r_ = r * Rm * (1 + .06 * j[1]); st = H * top * (1 + (.07 * j[2] if 0 < top < .97 else .02 * j[2])); d = off * rim(a) * (1 + .25 * j[3]); dome = (.20 + .06 * j[4]) * r_
        M.append(dict(id=('the mass', 'second', 'third')[i], at=[round(d * math.cos(a), 2), round(d * math.sin(a), 2)], r=round(r_, 2), stand=round(st - dome, 2), n=6 if i == 0 else 5, z=round(H * z0, 2), ku=round(max(1.1, 1.2 * (st - H * z0) / r_), 2), kd=kd, rim=round(.17 * k, 3), dish=round(-dome, 3), clone=900))
    deg = lambda x: round(math.degrees(face + s * math.radians(x))) % 360; z, dp, side = Q['under']; cut = dp * Rm; t = rng.uniform(.10, .20); ta = face + s * rng.uniform(1.2, 2.6)   # beds lie clearly tilted: a level crease right round makes a lid on a pot
    return dict(site, seed=seed, form=form, masses=M, undercut=dict(z=round(z * H, 2), depth=round(min(.75, cut), 2), az=deg(side), sill=round(min(.40, .22 * H), 2), back=.03),
        notches=[dict(z=.16, depth=.10, az=0, sill=.10, back=1.0)], breaks=[],
        dip=[round(-t * math.cos(ta), 3), round(-t * math.sin(ta), 3)], bay=True, warp=.09, uneven=round(.26 * min(1.2, max(.6, Rm / 1.4)), 3), knoll=.05, lip=.10, snap=.20, hollow=.03, foot_n=8, wear_m=.014, small=dict(juveniles=[0, [0, 0]], spalls=[0, [0, 0]], bores=[0, [2, 4]]),
        cracks=dict(deep=.05, wide=.018), pits=dict(deep=.55, sizes=[round(q * max(.6, k), 3) for q in (.30, .17, .10)]), joints=dict(size=round(.95 * max(.6, k), 2), tall=round(.55 * max(.6, k), 2), bite=.45, step=.04, keep=.12, plane=.6, swell=.5, **{'from': .05}))


def form_of(top, r, seed=0):
    """Room decides the form: tall and narrow stacks beds, wide ones split in two or spread one shelf, a knee-high head has room for two beds."""
    k = top / r; return (('low', 'lowdome') if k < .7 else ('tower', 'spire') if k > 1.45 else ('table', 'steps', 'ledge', 'dome', 'twins'))[seed % (2 if k < .7 or k > 1.45 else 5)]


def compose(site, seed, rot, open_=-70.0, form=None):
    small = float(np.mean(site['outline']))
    if small < 1.0:   # grown at the size of a real bommie and set down at its own (grow_head.py: grown_at), so its shelves, joints and wear keep their proportions
        f = 1.35 / small; return dict(scaled(compose(scaled(dict(site, masses=[], undercut={}), f), seed, rot, open_, form), 1 / f), grown_at=round(f, 4))
    if form in QUIET: return quiet(site, seed, rot, open_, form)
    rng = np.random.default_rng(1000 + seed); o = np.array(site['outline'], float); H = site['top']; Rm = float(o.mean()); form = form or form_of(H, Rm, seed)
    face = math.radians(open_) - rot + rng.uniform(-.6, .6); s = 1 if rng.uniform() < .5 else -1; M = []   # s: the same form left or right handed
    rim = lambda a: float(np.interp(a % (2 * math.pi), np.radians(np.arange(0, 370, 10)), np.r_[o, o[0]]))
    k = min(1.0, Rm / 1.5); F = FORM[form]; beds, summits = F['beds'], F['summits']; at = lambda x, y, d, a: (x + d * math.cos(a), y + d * math.sin(a))
    for i, (z, r, off, side, long) in enumerate(beds):
        j = rng.uniform(-1, 1, 4); a = face + s * math.radians(side + (14 * j[0] if i else 0)); R = r * Rm * (1 + .10 * j[1] * (i > 0)); st = H * z * (1 + (.045 if i else .02) * j[3]); x, y = at(0, 0, off * rim(a) * (1 + .12 * j[2]), a)
        M.append(dict(id='bed %d' % i, at=[round(x, 2), round(y, 2)], r=round(R, 2), stand=round(st, 2), n=6 if i == 0 else 5, z=round(-.05 if i == 0 else max(.05, st - .75 * R), 2), ku=1.35, kd=1.6, rim=round(.10 * k, 3), dish=0.0 if i == 0 else -.05, clone=900))
        if long: M[-1].update(id='long shelf', n=3, z=round(st - .24 * k, 2), ku=1.0, kd=.7, rim=round(.12 * k, 3), tilt=-.03)
    for i, (on, rise, r, d, side) in enumerate(summits):   # a summit started on its bed while the bed still grew: it stands broad and low in it, never on a neck
        j = rng.uniform(-1, 1, 4); b = M[on]; R = r * b['r'] * (1 + .12 * j[1]); a = face + s * math.radians(side + 18 * j[0]); x, y = at(*b['at'], d * (b['r'] - .55 * R) * (1 + .1 * j[2]), a); dome = .21 * R / .7; st = min(H, b['stand'] + H * rise * (1 + .15 * j[3])) - dome; zc = b['stand'] - .55 * R
        if any(math.dist(e['at'], (x, y)) < .8 * R + e.get('r', .2) for e in site['seats']): continue   # a coral stands there: it is the high point
        M.append(dict(id='summit %d' % i, at=[round(x, 2), round(y, 2)], r=round(R, 2), stand=round(st if i else max(st, .96 * H - dome), 2), n=4, z=round(max(.05, zc), 2), ku=round(max(1.2, 1.15 * (st + dome - zc) / R), 2), kd=1.6, rim=round(.09 * k, 3), dish=round(-dome, 3), clone=900))
    deg = lambda x: round(math.degrees(face + s * math.radians(x))) % 360; b = beds; z0, z1 = H * b[0][0], H * next(q[0] for q in b if q[4]); cut = min(.78, (.48 if H > 1.45 * Rm else .5) * Rm)   # a tall narrow head keeps its trunk
    notches = [dict(z=round(z0 * .55, 2), depth=round(.50 * cut, 2), az=deg(F['under'] - 65), sill=.13, back=.35), dict(z=round(z0 + .4 * (z1 - z0), 2), depth=round(.26 * cut, 2), az=deg(F['under'] + 85), sill=.12, back=0.0), dict(z=.16, depth=.10, az=0, sill=.10, back=1.0)]   # the last is the moving sand's own line, all round: under it the foot flares
    # a second overhang, shorter and at another height, on the side the long shelf leaves bare and no small summit stands on
    bare = max((F['under'] + 115, F['under'] - 115), key=lambda q: min(abs((q - e[4] + 180) % 360 - 180) for e in summits[1:]))
    notches.append(dict(z=round(z1 - .10 * H, 2), depth=round(.40 * cut, 2), az=deg(bare), sill=.18, back=0.0))
    under = dict(z=round(z0 + .50 * (z1 - z0), 2), depth=round(cut, 2), az=deg(F['under']), sill=round(min(.28, .42 * (z1 - z0)), 2), back=.08 if H > 1.45 * Rm else .35)   # the hollow's floor is the bed's own top: deeper, and the bed's rim stands up as a wall
    t = rng.uniform(.06, .11); ta = face + s * rng.uniform(1.5, 2.5)   # the beds dip gently along the head and away from the open side: its tiers never lie level to the eye, and the long lip is the high edge
    return dict(site, seed=seed, form=form, masses=M, undercut=under, notches=notches, breaks=[],
        dip=[round(-t * math.cos(ta), 3), round(-t * math.sin(ta), 3)], warp=.07, uneven=round(.22 * min(1.1, max(.6, Rm / 1.4)), 3), knoll=.12, lip=.10, snap=.16, hollow=.03, foot_n=8, wear_m=.012, small=dict(juveniles=[0, [0, 0]], spalls=[0, [0, 0]], bores=[0, [2, 4]]),
        joints=dict(size=round(.66 * max(.6, k), 2), tall=round(.4 * max(.6, k), 2), bite=.5, step=.03, keep=.1, plane=.6, swell=.35, **{'from': .05}))


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('site'); ap.add_argument('seed', type=int); ap.add_argument('--rot', type=float, default=0.0); ap.add_argument('--open', type=float, default=-70.0); ap.add_argument('--form', choices=list(FORM) + list(QUIET)); ap.add_argument('--out', required=True); a = ap.parse_args()
    r = compose(json.load(open(a.site)), a.seed, a.rot, a.open, a.form); json.dump(r, open(a.out, 'w'), indent=1); print(r['name'], r['form'], 'undercut', r['undercut'], len(r['masses']), 'masses')


if __name__ == '__main__': main()
