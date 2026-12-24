"""The calm garden's sand, laid from its scene: low swells, ripples, a bank at every stone's foot and the seam of broken coral and shell there (floor thread, 25 Dec 2026).

engine/godot/tools/blockout/calm_garden_level.py calls lay() on every run, so the sand follows the garden lead's stones and corals and nothing here is ever placed
by hand. What it lies on is the level's own joined ground (the lead's sand, then the map's), without the ripples that came with it."""
import base64, json, os
import numpy as np, trimesh
from scipy.interpolate import LinearNDInterpolator, RectBivariateSpline
from scipy.ndimage import gaussian_filter
from scipy.spatial import Delaunay, cKDTree
from garden_feet import CELL, FROM, SEAM, Feet, noise, smooth
from ripples import SHELL, Ripples

MIDDLE, OUT_TO = np.array([0., -1.]), 32.0     # m: this sand is drawn as far as this from the middle of reef and way in; past it the map's ground goes on
BOTTOM = .011                                 # m: the closest cells; each next size is twice as wide
COARSE = .62                                  # the most of a ripple's hollow that broken shell covers
SWELL, LONG = .075, 4.1                       # m: the low swells of sand on the open mound: half their height, and from crest to crest
# the seam: kind | wear | variant of the Debris Maker, how often, largest side (m, from .. to)
PIECES = [('thicket|broken|0', 5, .04, .14), ('thicket|rubble|0', 5, .02, .055), ('thicket|rubble|1', 4, .02, .045), ('crest_coral|broken|0', 4, .03, .08), ('crest_coral|rubble|0', 3, .04, .09),
          ('brain|rubble|1', 3, .02, .05), ('halimeda|rubble|1', 3, .02, .04), ('cockle|broken|1', 1.2, .025, .04), ('cockle|fresh|0', .8, .035, .05), ('cone|fresh|0', .7, .035, .055), ('top_shell|broken|0', .6, .03, .05)]
A_METRE, SEEN = 24.0, 14.0                    # pieces for each metre of a stone's foot, at feet no farther than this from her way


def swells(x, y):
    f = FROM / np.linalg.norm(FROM); u, v = x * f[0] + y * f[1], -x * f[1] + y * f[0]; p = u / LONG + .16 * np.sin(v / 2.6 + .5) + .22 * np.sin(v / 5.9 + u / 11 + 1.7)
    s = np.sin(2 * np.pi * p); return SWELL * (s + .28 * np.cos(4 * np.pi * p)) * (.72 + .28 * np.sin(v / 4.3 - u / 7.1))


def grid(want):
    """Corners on nested square grids: where want(Q) asks for cells of a size, the grid of that size and all wider ones."""
    n = 7; s = BOTTOM * 2 ** n; k = int(np.ceil((OUT_TO + 1) / s)); g = np.arange(-k, k + 1); X, Y = np.meshgrid(g, g); N = np.c_[X.ravel(), Y.ravel()] * 2 ** n; o = np.array([[i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)]); keep = [N]
    for l in range(n - 1, -1, -1):            # cells still too wide are cut in four
        s = BOTTOM * 2 ** l; w = np.min([want((N + q * 2 ** l) * BOTTOM + MIDDLE) for q in o], 0) < s * 1.5; N = np.unique((N[w][:, None] + o * 2 ** l).reshape(-1, 2), axis=0); keep.append(N)
    return np.unique(np.concatenate(keep), axis=0) * BOTTOM + MIDDLE


def seam(bake, feet, drawn, near, seed):
    """-> the seam's pieces as things of the scene, and their meshes {name: glb}"""
    bake = json.load(open(bake))['meshes']; rng = np.random.default_rng(seed); files, things, made = {}, [], {}; X, Y = np.meshgrid(feet.x, feet.y); Q = np.c_[X.ravel(), Y.ravel()]
    seen = (near(Q).reshape(X.shape) < SEEN) & (np.hypot(X - MIDDLE[0], Y - MIDDLE[1]) < OUT_TO - 2); on = (feet.d > 0) & (feet.d <= CELL) & seen; metres = on.sum() * CELL / 1.2; count = int(metres * A_METRE)
    p = feet.seam ** 1.6 * (feet.d > .01) * (feet.coral > .02) * seen; pick = rng.choice(p.size, count, p=p.ravel() / p.sum()); often = np.array([q[1] for q in PIECES]); kind = rng.choice(len(PIECES), count, p=often / often.sum())
    for i, k in zip(pick, kind):
        key, _, b0, b1 = PIECES[k]; q = Q[i] + rng.uniform(-.5, .5, 2) * CELL; gap = feet.gap(q[None])[0]; size = b0 * (b1 / b0) ** (rng.beta(1.2, 2.2) * (1 - .5 * np.clip(gap / SEAM, 0, 1)))      # the big ones lie closest
        g = drawn(np.array([q, q + [.03, 0], q - [.03, 0], q + [0, .03], q - [0, .03]])); up = np.array([-(g[1] - g[2]) / .06, -(g[3] - g[4]) / .06, 1.]) + np.r_[rng.normal(0, .3, 2), 0]
        up /= np.linalg.norm(up); v = rng.uniform(0, 2 * np.pi); f = np.array([np.cos(v), np.sin(v), 0]); f -= up * (f @ up); f /= np.linalg.norm(f); made.setdefault(key, []).append(np.c_[np.stack([f, np.cross(up, f), up], 1) * size, np.r_[q, g[0] - .22 * size]])
    for key, mine in made.items():      # each file as large as its largest piece: the level draws a thing as far as its scale beside its file says
        name = 'seam_' + key.replace('|', '_'); big = max(np.linalg.norm(m[:, 0]) for m in mine); mine = [np.c_[m[:, :3] / big, m[:, 3]] for m in mine]
        for l, detail in enumerate(('sketch', 'tiny', 'mini')):
            e = bake[key + '|' + detail]; pos = np.frombuffer(base64.b64decode(e['pos']), '<f4').reshape(-1, 3); idx = np.frombuffer(base64.b64decode(e['idx']), '<i4' if e['i32'] else '<u2').reshape(-1, 3); nn = np.frombuffer(base64.b64decode(e['nrm']), 'i1').reshape(-1, 3) / 127.
            if l == 0: one = np.ptp(pos, axis=0).max()
            col = np.frombuffer(base64.b64decode(e['col']), 'u1').reshape(-1, 4)[:, :3] / 255.; col = np.c_[(col ** 2.2 * 255).round(), np.full(len(col), 255)].astype('uint8'); pos = pos / one * big
            files['%s%s.glb' % (name, '_l%d' % l if l else '')] = trimesh.Trimesh(np.c_[pos[:, 0], pos[:, 2], -pos[:, 1]], idx, vertex_normals=np.c_[nn[:, 0], nn[:, 2], -nn[:, 1]], vertex_colors=col, process=False).export(file_type='glb')
        things.append(dict(name=name, kind='shell', file='PACK ONLY: mesh/%s.glb' % name, fit=1.0, start_m_at_scale_1=[0, 1.5, 4.0], places=[m.round(4).ravel().tolist() for m in mine]))
    print('seam: %d pieces of %d kinds along %.0f m of feet' % (count, len(made), metres)); return things, files


def lay(ground, things, bake, depth, seed=17):
    """ground: the level's joined ground (calm_garden_ground.Ground, z from the sea's surface), which takes on this sand. things: the scene's (z from the picture's sand, `depth` lower);
    what stands on open sand rises with it. -> the seam's (things, meshes)"""
    way = cKDTree(ground.ways[0][:, :2]); near = lambda Q: way.query(Q, workers=-1)[0]
    X, Y = np.meshgrid(ground.x, ground.y); k = smooth(10, 14, np.hypot(X, Y - 3)); wide = gaussian_filter(ground.Z, 1.4 / ground.cell)      # past the picture its corners stand 1 to 3 m apart and would show as facets
    soft = RectBivariateSpline(ground.y, ground.x, gaussian_filter(ground.Z, .4 / ground.cell) * (1 - k) + wide * k + depth); base = lambda Q: soft.ev(Q[:, 1], Q[:, 0]); feet = Feet(things, base)

    def want(Q):
        x, y = Q.T; w = near(Q); gap = feet.gap(Q); meet = np.hypot(x + .3, y + 1); a = np.clip(.176 + .06 * np.maximum(w - 13, 0), .176, .704); a = np.where(w < 5, .088, a); a = np.where((np.abs(x) < 2.3) & (y > -3.4) & (y < 7.2) | (meet < 4.5), .044, a)
        a = np.where((np.abs(x) < 1.3) & (y > -.6) & (y < 3), .022, a); a = np.where(gap < .55, np.minimum(a, np.where(meet < 6, .044, np.where(w < 9, .088, .176))), a); return np.where((gap < -.3) & (feet.buried(Q) > .3), np.maximum(a, .704), a) / 1.02
    P = grid(want); P = P[np.hypot(*(P - MIDDLE).T) < OUT_TO + .3]; W = want(P); x, y = P.T; gap = feet.gap(P); z = base(P); r = np.hypot(x, y); e = np.array([.05, 0]); steep = np.hypot(base(P + e) - base(P - e), base(P + e[::-1]) - base(P - e[::-1])) / .1
    rim = 1 - smooth(OUT_TO - 6, OUT_TO - 1, np.hypot(*(P - MIDDLE).T)); lie = (1 - smooth(.38, .60, steep)) * rim; lane = np.clip(smooth(2.2, 3.4, np.abs(x)) + smooth(7, 8.5, y) + smooth(.6, 1.8, -y), 0, 1)      # the picture's lane keeps its own low ripples; beside it they stand higher
    hold = lambda wave: np.clip((wave / 2.8 - W) / (wave / 2.8 * .35), 0, 1); eye = np.hypot(x, y + 1.5); far = smooth(3.4, 4.8, near(P)) * smooth(4.5, 6, np.hypot(x + .3, y + 1)); s = seed
    one, long = Ripples(s, .48, .055, [.55, .83], .5, .85, aniso=.09, crisp=1.2)(x, y) * hold(.48) * lane * (1 - far), Ripples(s + 3, .74, .085, [.55, .83], .5, .85, aniso=.09, crisp=1.2)(x, y) * hold(.74) * far
    h = Ripples(s, .48, .02, [.1, 1], .7, .6, aniso=.05)(x, y) * hold(.48) * (1 - lane) + one + long      # the coarser sand nobody comes close to lies in longer ripples
    h = h + Ripples(s + 6, .19, .032, [.55, .83], .35, .9, aniso=.10)(x, y) * hold(.19) * (1 - smooth(4, 6.5, eye)) + Ripples(s + 9, .16, .04, [.72, .69], .22, .8, aniso=.12, crisp=1.6)(x, y) * hold(.16) * (1 - smooth(2.5, 4, eye))
    low = lambda Q: swells(*Q.T) * smooth(2.4, 4.2, np.hypot(*Q.T)) * smooth(.15, 1.5, feet.gap(Q)) * (1 - smooth(9, 13, np.hypot(Q[:, 0], Q[:, 1] - 3)))      # farther out the lead's terrace has its own
    rise = lambda Q: feet.bank(Q) + low(Q)
    # the swell rolls the broken shell off the crests and it stays in the hollows between: that is what draws ripples from afar, under any light
    hollow = COARSE * (smooth(0, .8, -one / .0275) + smooth(0, .8, -long / .0425)) * (.7 + .3 * np.sin(x / 1.9 + 2 * np.sin(y / 3.1)) * np.cos(y / 2.3)) * lie * smooth(.3, .8, gap)
    z = z + low(P) + h * lie * smooth(.02, .22, gap) + feet.bank(P) * rim
    F = Delaunay(P).simplices; q1, q2 = P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]; area = q1[:, 0] * q2[:, 1] - q1[:, 1] * q2[:, 0]; k = np.abs(area) > 1e-9; F, area = F[k], area[k]; F[area < 0] = F[area < 0][:, ::-1]
    n = trimesh.Trimesh(np.c_[P, z], F, process=False).vertex_normals; drawn = LinearNDInterpolator(P, z); c = np.c_[np.tile((SHELL * 255).round(), (len(P), 1)), (255 * (1 - np.maximum(.85 * feet.share(P) * rim, hollow))).round()].astype('uint8')
    if feet.on_sand:
        at = np.array([[t['places'][l][3], t['places'][l][7]] for t, l in feet.on_sand]); up = rise(at) * (np.hypot(*(at - MIDDLE).T) < OUT_TO - 6)
        for (t, l), u in zip(feet.on_sand, up): t['places'][l][11] += float(u)
        print('%d things on open sand moved with it, %.0f cm down to %.0f cm up' % (len(up), -100 * up.min(), 100 * up.max()))
    X, Y = np.meshgrid(ground.x, ground.y); Q = np.c_[X.ravel(), Y.ravel()]; k = np.hypot(*(Q - MIDDLE).T) < OUT_TO - 1; Z = ground.Z.ravel().copy(); Z[k] = drawn(Q[k]) - depth; ground.Z = Z.reshape(X.shape)
    ground.take(np.c_[P, z - depth], F, np.asarray(n), c, MIDDLE, OUT_TO); k = np.hypot(x, y) < 2; k &= gap > .35
    print('sand: banks up to %.0f cm, hollows to %.0f cm; open sand within 2 m of the meeting moved by %.1f cm at most' % (100 * feet.z.max(), -100 * feet.z.min(), 100 * np.abs(rise(P[k])).max()))
    return seam(bake, feet, drawn, near, seed)
