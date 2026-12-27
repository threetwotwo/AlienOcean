"""Corals for the bare sides of a solid wall (wall_solid.py), 27 Dec 2026, Gary: "Polish the bare south side first". The Canyons plant only what is seen from the canyon; this side the garden sees, so its corals are the garden's own.
  python3 tools/blockout/wall_life.py <raw folder> <piece> <SHELL,SHELL,...>      -> sandboxes/calm_garden/wall_life.json, on the garden's axes ("forest": {"more": ...} in its profile)
Grown, not strewn: larvae settle where light and current are best, on the rim of a ledge first. A colony is one kind, largest in its middle, with small ones of a second kind at its edge; the next begins some metres on, and the rock between stays bare. Fans hang under the lips.
Only kinds the Canyons' walls already carry, few of them: every kind is one more batch to draw in each block of water."""
import json, os, sys
import numpy as np
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import canyons_level as CL, first_cave_light as FC
from wall_solid import sand, spread
SUN = [(('staghorn_gold_0_w0', 'staghorn_gold_0_w2'), 'bush_rose_0'), (('tiers_ochre_1', 'tiers_ochre_1'), 'bush_teal_0'), (('thicket_cream_0_w0', 'thicket_cream_0_w0'), 'fingers_lilac_1'), (('staghorn_violet_0', 'staghorn_violet_0'), 'bush_teal_0'), (('bush_rose_0', 'bush_teal_0'), 'fingers_lilac_1')]      # what stands in the middle, what fills its edge
FAN = ['hfan_orange_0', 'hfan_rose_0', 'hfan_violet_0']
APART, BARE_M, MOST = 5.2, .55, 34      # m between colonies' middles; m from the front that stays the Canyons'; colonies

def main():
    RAW, piece, shells = sys.argv[1:4]; r = np.random.default_rng(7); D = os.path.join(CL.HERE, 'sandboxes'); L = json.load(open(os.path.join(D, 'calm_garden', 'profile.json'))); x0, y0, a = L['ledges']['from']; c, s = np.cos(np.radians(a)), np.sin(np.radians(a)); turn = lambda v: np.c_[c * v[:, 0] - s * v[:, 1], s * v[:, 0] + c * v[:, 1], v[:, 2]]
    v, N, _, t = FC.read(os.path.join(RAW, piece + '.raw')); front = np.concatenate([(lambda q: q[0][q[3]].mean(1))(FC.read(os.path.join(RAW, p + '.raw'))) for p in shells.split(',')]); have = np.array([q[1] for q in json.load(open(os.path.join(D, 'canyons', 'profile.json')))['forest']['life']], float)
    P, i = spread(v[t], .3); n = N[t].mean(1)[i]; n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9; up = P[:, 2] - sand()(P); ok = (up > .35) & (P[:, 2] < -2.6) & (cKDTree(front).query(P)[0] > BARE_M) & (cKDTree(have).query(P)[0] > .9); P, n, up = P[ok], n[ok], up[ok]
    sky = np.zeros(len(P)); solid = cKDTree(np.r_[P, front])      # open to the sun: how much rock stands over it within 4 m
    for h in (1., 2., 3.5): sky += solid.query(P + [0, 0, h] + n * .35 * h)[0] > .4 * h
    tree = cKDTree(P); m = np.array([n[q].mean(0) for q in tree.query_ball_point(P, .45)]); m /= np.linalg.norm(m, axis=1, keepdims=True) + 1e-9; flat = n[:, 2] > .5; rim = np.array([flat[q].mean() for q in tree.query_ball_point(P, .7)]); rim = np.clip(1 - np.abs(rim - .55) / .4, 0, 1)      # half ledge, half drop: the rim
    good = np.where(flat, (.25 + rim) * (sky / 3) * np.clip(1.25 - .75 * up / 9, .4, 1.25), 0) * r.uniform(.6, 1, len(P)); wall = np.where((n[:, 2] < -.35) & (up > 1.) & (up < 9), 1., 0) * r.uniform(.3, 1, len(P)); used = np.zeros((0, 3)); rows = []; colonies = [0, 0]

    def put(j, kind, size, mine, gap):
        if mine and np.min(np.linalg.norm(np.array([q[0] for q in mine]) - P[j], axis=1) - gap * (np.array([q[1] for q in mine]) + size)) < 0: return
        mine.append((P[j], size)); w = np.cross(m[j], r.normal(size=3)); w /= np.linalg.norm(w); lean = .6 * m[j] + .4 * np.array([0, 0, 1.]) * (m[j, 2] > .3); at = turn((P[j] - .04 * m[j])[None])[0] + [x0, y0, 0]; rows.append(['pic_' + kind, at.round(2).tolist(), turn((lean / np.linalg.norm(lean))[None])[0].round(2).tolist(), round(float(size), 3), 0, round(float(.5 + .14 * sky[j]), 2), turn(w[None])[0].round(2).tolist()])
    for k in range(6 * MOST):
        if sum(colonies) >= MOST: break
        fan = k % 3 == 2; g = wall if fan else good; j = int(np.argmax(g))
        if g[j] < .25: continue
        near = np.array(tree.query_ball_point(P[j], 3.6)); d = np.linalg.norm((P[near] - P[j]) * [1, 1, 2.2], axis=1); R = r.uniform(1.3, 1.9) if fan else r.uniform(1.7, 3.2); mine = []; was = len(rows)      # (a colony follows its ledge: a step up or down counts double)
        if fan:
            kind = FAN[r.integers(3)]; q = near[(d < R) & (n[near, 2] < -.2)]; many = r.integers(6, 13)
            for z in [j, *q[np.argsort(d[(d < R) & (n[near, 2] < -.2)] + r.uniform(0, .6, len(q)))][:400]]:
                if len(mine) < many: put(z, kind, r.uniform(1.1, 1.5) if not mine else r.uniform(.4, 1.0), mine, .3)
        else:
            (big, small) = SUN[r.integers(len(SUN))]; q = near[(d < R) & (n[near, 2] > .4)]; e = d[(d < R) & (n[near, 2] > .4)]; put(j, big[0], r.uniform(1.6, 2.4), mine, 0)
            for z, f in sorted(zip(q, e / R), key=lambda a: a[1] + .15 * r.random())[:1500]:
                if r.random() > f * f: put(z, big[r.integers(2)], np.clip(1.9 * (1 - .75 * f) * np.exp(r.normal(0, .3)), .4, 2.4), mine, .26)
            q = near[(d < R + .3) & (n[near, 2] > .1)]; body = cKDTree(np.array([a[0] for a in mine]))
            for z in r.permutation(q)[:90]:
                if body.query(P[z])[0] < .9 and r.random() < .5: put(z, small, r.uniform(.35, .75), mine, .27)      # small ones keep close: one alone on bare rock is a sticker
        if len(mine) < (4 if fan else 6): del rows[was:]; g[near[d < .8]] = 0; continue
        colonies[fan] += 1; far = np.linalg.norm(P - P[j], axis=1) < (R + 1.2 if fan else R * .5 + APART * r.uniform(.5, 1.1)); g[far] = 0
    json.dump(rows, open(os.path.join(D, 'calm_garden', 'wall_life.json'), 'w'), separators=(',', ':')); print(piece, ':', len(P), 'places,', colonies[0], 'colonies on ledges,', colonies[1], 'of fans,', len(rows), 'corals of', len({q[0] for q in rows}), 'kinds')

if __name__ == '__main__': main()
