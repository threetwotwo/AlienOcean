"""coats.py 0.2.0: what each shrimp wears. One function a species: (part, points, u, v, info) -> (colour, relief height). The maker calls it for every piece; b = -1 .. 1 across a plate, 0 on the ridge of the back.
Marks are drawn as edges that wander with a noise the whole animal shares, and every colour lies in layers: ground, deeper flesh behind it, pigment stars, line at the edge."""
import numpy as np
from kit import A, cells, grown_spots, sown, lerp, maze, lin, mix, noise, ss, unit
from scipy.interpolate import PchipInterpolator

def across(v): return np.where(v > .5, 3 - 4 * v, 4 * v - 1)
def stars(P, f, seed, r=.22):
    """pigment stars: the small dots a shrimp opens and shuts, each its own size, crowding here and thin there. 0..1"""
    q = P * f; i = np.floor(q); best = np.zeros(P.shape[:-1])
    for d in np.ndindex(2, 2, 2):
        j = i + A(d); h = np.sin(j @ A([[127.1, 269.5, 113.5], [311.7, 183.3, 271.9], [74.7, 246.1, 124.6]]) + seed) * 43758.5; h = h - np.floor(h); size = r * (.45 + .9 * h[..., 0]) + 1e-4; best = np.maximum(best, ss(np.linalg.norm(q - j - .5 * (h - .5), axis=-1) / size, 1., .55))
    return best

def mosaic(P, f, seed):
    """a skin paved with pigment cells, each grown until it met its neighbours: (0 on a seam .. 1 in the middle, a number of its own 0..1). One unit holds f of them"""
    q = P * f; i = np.floor(q - .5); D = np.full(P.shape[:-1] + (2,), 9.); own = np.zeros(P.shape[:-1])
    for d in np.ndindex(2, 2, 2):
        j = i + A(d); h = np.sin(j @ A([[127.1, 269.5, 113.5], [311.7, 183.3, 271.9], [74.7, 246.1, 124.6]]) + seed) * 43758.5; h = h - np.floor(h); r = np.linalg.norm(q - j - .5 - .62 * (h - .5), axis=-1); near = r < D[..., 0]; D[..., 1] = np.where(near, D[..., 0], np.minimum(D[..., 1], r)); D[..., 0] = np.where(near, r, D[..., 0]); own = np.where(near, h[..., 0], own)
    return np.clip((D[..., 1] - D[..., 0]) / .55, 0, 1), own
def enamel(P, seed, deep, mid, light, seam, f=42., low=None, k=1.):
    """a dense field of colour as a shell carries it: not one paint but a pavement of pigment cells, each its own depth, brighter where they part, under slow clouds; low = 0..1, how far down its shaded side a point lies"""
    cell, own = mosaic(P, f, seed + 40); n = noise(P * 2.6, seed + 41); m = noise(P * 8, seed + 42); t = np.clip(.52 + .75 * n + .30 * m + .34 * (own - .5), 0, 1); C = mix(deep, mid, ss(t, .0, .55)); C = mix(C, light, .75 * ss(t, .55, 1.)); C = mix(C, seam, .20 * k * ss(cell, .30, .02)); C = mix(C, deep, .34 * ss(cell, .45, 1.) * ss(own, .35, .8))
    if low is not None: C = mix(C, deep * .62, .62 * low)
    return C, .0005 * k * ss(cell, .0, .5)

def facets(q3, ax, side, front, seam, line):
    """the skin of an eye: a net of fine facets over a ball that lightens toward where it looks, with the few pale lines a shrimp's or a crab's has. The dark spot and every glint are the shader's"""
    k = q3 @ ax; e1 = unit(np.cross(ax, [0, 0, 1.])); e2 = np.cross(ax, e1); x, y = q3 @ e1, q3 @ e2; net = np.maximum(np.abs(np.sin(x * 34)), np.abs(np.sin(y * 34 + 1.6 * np.floor(x * 34 / np.pi)))) ** 14; bar = np.exp(-(x / .022) ** 2) + np.exp(-((y - .12) / .022) ** 2) + .6 * np.exp(-((x - .5) / .02) ** 2) + .6 * np.exp(-((x + .5) / .02) ** 2)
    C = mix(side, front, ss(k, -.45, .65)); C = mix(C, seam, .45 * net); return mix(C, line, .38 * np.clip(bar, 0, 1))

def strokes(x, y, seed, gate=0.):
    """short dark strokes in wavy rows, as on the feelers of many shrimps: x counts the rows, y runs along them (about one stroke a unit); gate up to .4 thins them out"""
    t = x + .40 * noise(np.stack([y * .9, x * .22, 0 * x], -1), seed); i = np.floor(t); g = noise(np.stack([y * 1.25 + i * 5.3, i * 2.7, 0 * x], -1), seed + 1); return np.exp(-((t - i - .5) / .17) ** 2) * ss(g, -.22 + gate, .06 + gate)

def glaze(C, k): return np.concatenate([C, np.broadcast_to(np.clip(k, 0, 1), C.shape[:-1])[..., None]], -1)      # how glazed a dense piece is there: 1 wet and smooth, 0 dull

RED, DEEP, ORANGE, WINE = (lin(h) for h in ('#8e0613', '#50010e', '#cc4a1c', '#36020e'))
LIGHTRED = lin('#a80e16')
WHITE, CREAM = lin('#e4e6ec'), lin('#ecd2a8')
AMBER, HONEY, GLOW, OLIVE, SHADE = (lin(h) for h in ('#c98a34', '#e2b45c', '#b8541a', '#8a7a30', '#43201a'))

def lysmata_amboinensis(part, P, u, v, o):
    """the cleaner shrimp. Everything that is not red or white is clear golden flesh: glass 0 or 1 = the same skin over black and over white, what differs is clear"""
    WALL = .9; n = noise(P * 3.2, 11); m = noise(P * 9, 12); f = noise(P * 34, 13); b = across(v); q = np.abs(b); inner = v > .5; seed = o['seed']; top = np.cos((v - .25) * 2 * np.pi)      # top = 1 on the upper side of a limb
    def clear(P, haze=.10, dots=.65, HONEY=HONEY, veil=1., amber=0.):      # a breath of gold, pigment stars in two sizes, a glint of the silver ones
        HONEY = mix(lin('#e69c3c'), lin('#d07a20'), .55 * ss(m + n, -.4, .9)); HONEY = mix(HONEY, lin('#c87a00'), amber); g = o.get('glass'); C = np.full(P.shape, float(g)) if g is not None else np.broadcast_to(HONEY, P.shape); crowd = ss(noise(P * 2.2, 17), -.5, .6); C = mix(C, HONEY, haze * (1 + .6 * n)) if g is None else mix(C, HONEY, np.clip(np.clip((.055 + .30 * haze + .03 * ss(m, .0, .7)) * (1 + .25 * n), 0, .30) * veil, 0, .8)); C = mix(C, ORANGE, .55 * dots * stars(P, 44, seed + 8, .15) * crowd); C = mix(C, RED, dots * 1.2 * stars(P, 24, seed, .17) * crowd); return mix(C, CREAM, .5 * dots * stars(P, 30, seed + 9, .10)), .0008 * f
    def red(P, low=None): C, h = enamel(P, seed, mix(DEEP, RED, .35), RED, LIGHTRED, ORANGE, 66., None if low is None else .75 * low, 1.25); return C * A([.74, .60, .95]), h      # (crimson: a brighter one burned out to orange in the lagoon's sun)
    def white(P, edge):      # laid on in small mirrors: bright, a little blue where they thin out, rosy at the rim
        cell, own = mosaic(P, 44, seed + 60); C = WHITE * (1 - .10 * ss(cell, .35, .0) - .07 * own - .05 * ss(m, .1, .8))[..., None]; C = mix(C, lin('#b9cfe6'), .30 * ss(edge, .030, .012)); return mix(C, lin('#f0a49c'), .55 * ss(edge, .013, .002))
    def band(C, h, low, wide, P, along):
        """the back: a white line on the ridge, red down to `low` where it frays along the muscle fibres into single stars"""
        fray = .007 * noise(np.stack([along * 15, 0 * q + .3, np.sign(b)], -1), seed + 31) + .004 * noise(np.stack([along * 44, q * 3, np.sign(b)], -1), seed + 32) + .006 * m; d = low + .9 * fray - q; R, hr = red(P, ss(d, .16, .0)); R = mix(R, LIGHTRED, .40 * ss(d, .10, .26) * ss(q, .05, .20) * ss(low, .60, .46)); R = mix(R, WINE, np.clip(ss(low, .46, .75) * (.62 * ss(q, .22, .85) + .30 * ss(m + .8 * n, -.2, .7)), 0, .8)); R = R * (1 + .10 * noise(np.stack([along * 70, q * 5, 0 * q], -1), seed + 33))[..., None]; loose = np.maximum(.95 * stars(P, 40, seed + 5, .40 * ss(d, -.085, -.005)), .85 * stars(P, 72, seed + 6, .46 * ss(d, -.055, .0)))
        C = mix(C, ORANGE, .14 * ss(d, -.040, .0)); K = np.clip(.98 * ss(d, -.008, .008) + .7 * loose, 0, 1); C = mix(C, R, K); e = wide + .005 * noise(np.stack([along * 9, np.sign(b), 0 * q], -1), seed + 34) + .002 * m - q; C = mix(C, WINE, .60 * np.exp(-((e + .010) / .009) ** 2)); k = ss(e, -.007, .006); W_ = white(P, e) * (.94 - .30 * ss(q / np.maximum(wide, .02), .25, 1.) - .07 * ss(np.sin(along * 60 + 3 * m), .2, 1.) - .10 * ss(n + .4 * m, .0, .7))[..., None] * mix(np.ones(3), A([.86, .95, 1.08]), ss(q / np.maximum(wide, .02), .35, 1.)); return mix(C, W_, k), h * (1 - .7 * K) + hr * K * (1 - k) + .0030 * k
    def flap(C, k, along):      # what hangs past the flesh is gold itself, with fine folds in it: clear all the way down it was plastic wrap
        G = mix(lin('#edb562'), lin('#a65c20'), np.clip(-.05 + .75 * ss(q, .70, .97) + .35 * n + .12 * ss(np.sin(along * 46 + 5 * q + 1.5 * n), -.2, 1.), 0, 1)); return mix(C, G, k)
    def lining(C):      # the inside of a painted plate is honey: red there showed through the flesh as brown rags
        g = o.get('glass'); G = np.broadcast_to(mix(lin('#e0963a'), lin('#b8641c'), ss(n, -.5, .6)), C.shape); return np.where(np.asarray(inner)[..., None], mix(C, G, np.clip(ss(np.abs(C - (0. if g is None else g)).max(-1), .15, .5), 0, 1) if g is not None else .9), C)
    if part == 'carapace':
        x = P[..., 0]; C, h = clear(P, veil=WALL * .20, amber=.3);      # (the picture keeps this number on the colours' curve: .015 is seen as .13)
        low = PchipInterpolator([0, .35, .7, .95, 1.1], [.335, .335, .36, .44, .50])(np.clip(x, 0, 1.1)); C, h = band(C, h, low, .118 + .010 * ss(x, .25, .70), P, x); hem = np.exp(-((1 - q) / .022) ** 2); C = flap(C, ss(q + .02 * m, .68, .80) * ss(x, 1.02, .90), x); C = mix(C, lin('#ffd070'), .30 * hem); back = np.exp(-((u) / .012) ** 2) * ss(q, low - .01, low + .05); C = mix(C, lin('#ffdc8c'), .28 * back); return lining(C), (h + .003 * hem + .003 * back) * ~inner
    if part == 'ring':
        i = o['i']; k = lerp(*o['at'], u); C, h = clear(P, veil=WALL * .20, amber=.3); low = PchipInterpolator([-.3, 0, 1, 2, 3, 4, 5, 5.6, 6.3], [.385, .375, .335, .38, .44, .55, .80, 1.15, 1.2])(np.clip(k, -.3, 6.3)); wide = .106 + .016 * ss(u, .15, .85) - .006 * ss(u, .95, 1.); T_ = ss(np.abs(k - 5.50 - .10 * q), .24, .10) * .36 * (i == 5); wide = np.where(k > 5.72, -.1, np.maximum(wide, T_ - .05)) if i == 5 else wide; C, h = band(C, h, low, wide, P, k)
        bundle = noise(np.stack([k * 9 + q * 7, q * 1.5, 0 * q + i], -1), seed + 35); slant = np.mod(k * 2.0 + q * 1.5 + .06 * m, 1.); C = mix(C, HONEY, (.0 if o.get('glass') is not None else 1.) * (.06 * ss(bundle, .1, .6) + .05 * ss(np.abs(slant - .5), .40, .22) * ss(q, .93, .80)) * ss(q, low, low + .10))      # muscle bundles seen on the slant
        rim_ = np.exp(-((1 - u) / .024) ** 2) * (i > 0); C = mix(C, mix(C, CREAM, .6), .45 * rim_ * ss(q, low - .02, low + .05) + .02 * rim_); crease = np.exp(-((1 - u - .050) / .016) ** 2) * (i > 0) * ss(low + .03 - q, -.02, .02); C = C * (1 - (.30 + .45 * ss(wide - q, -.004, .006)) * crease)[..., None]; C = mix(C, lin('#b46a14'), .30 * np.exp(-((1 - u - .040) / .014) ** 2) * (i > 0) * ss(low + .03 - q, .02, -.02)); under = np.where(u > o['lap'][0], np.exp(-np.maximum(u - o['lap'][0], 0) / .055), 1.) + np.where(u < o['lap'][1], np.exp(-np.maximum(o['lap'][1] - u, 0) / .055), 1.); C = C * mix(np.ones(3), A([.62, .50, .46]), np.clip(under, 0, 1) * .70 * ss(q, low + .02, low - .02)); hem = np.exp(-((1 - q) / .030) ** 2) * (i < 5); C = flap(C, ss(q + .02 * m, .68, .80), k * 2.2) if i < 5 else C; C = mix(C, lin('#7a3a08'), .40 * ss(k + .03 * q, .20, -.02) * ss(q, low, low + .03)) if i == 0 else C; C = mix(C, lin('#ffd070'), .30 * hem); h = h + .0080 * rim_ + .003 * hem; g = o.get('glass'); C = C if g is None else mix(C, np.full(P.shape, float(g)), .85 * ss(u, .035, .008) * ss(q, low, low + .04)); return lining(C), h * ~inner      # (the front edge of a plate lies clear under the one before it)
    if part == 'brow': R, h = red(P); return R, h
    if part == 'organ':      # true bodies behind the clear wall: honey that is deep in the middle and thin at its rim, a dusky shadow behind the head, combs of gills, roe like grains of gold
        w = o['what']; bare = np.full(P.shape, float(o['glass'] if o.get('glass') is not None else .55)); x_, z_ = P[..., 0], P[..., 2]
        # two bodies in one another. The inner one is dense: muscle in blocks that lean back, the liver and the stomach dark behind the head, roe under the tail, combs of gills. Round it lies pale clear flesh that lets half of it through, so that all this is seen IN the body and shifts as one goes round it
        y_ = np.abs(P[..., 1]); tail = ss(x_, .12, -.12); up_ = ss(z_, 1.02, 1.50)
        if w == 'core':
            c = mix(lin('#efb052'), lin('#9f5a1e'), np.clip(1.0 * up_ + .30 * n + .12 * m, 0, 1)); wave = (x_ + .55 * np.abs(z_ - 1.36) + .03 * n + .012 * m) * 5.4; seam = np.mod(wave, 1.); block = ss(np.abs(seam - .5), .34, .50) * (.7 + .5 * n); c = mix(c, lin('#b5611a'), np.clip(.85 * tail * block * ss(z_, 1.02, 1.18), 0, 1)); c = mix(c, lin('#ffcf70'), .55 * tail * ss(np.abs(seam - .40), .24, .0) * ss(z_, 1.0, 1.2))
            roe = np.exp(-(np.abs((x_ + .52) / .44) ** 2.6 + np.abs((z_ - 1.15 + .02 * n) / .12) ** 2.6)); e = cells(x_ * 26 + P[..., 1] * 9, z_ * 26 + P[..., 1] * 17); c = mix(c, mix(lin('#8c8412'), lin('#d0b830'), ss(e + .25 * m, -.1, .6)), .85 * roe)
            r_ = np.hypot(x_ - .38, z_ - .70); t_ = np.arctan2(x_ - .38, z_ - .70); comb = np.sin(t_ * 58 + 9 * (r_ - .5) + 1.2 * n); c = mix(c, mix(lin('#8a4408'), lin('#eab868'), ss(comb, -.5, .6)), .55 * ss(r_, .33, .42) * ss(r_, .66, .52) * ss(np.abs(t_), .70, .42))
            liver = ss(1 - np.hypot((x_ - .42 - .45 * (z_ - 1.5)) / .38, (z_ - 1.52) / .23) + .20 * n + .10 * m, -.06, .42); c = mix(c, mix(lin('#4a2006'), lin('#8a4a12'), ss(m, -.4, .8)), .95 * liver); c = mix(c, lin('#2c0e04'), .88 * ss(1 - np.hypot((x_ - .53 - .4 * (z_ - 1.5)) / .23, (z_ - 1.51) / .135) + .22 * m + .22 * n, -.10, .62)); gut = np.exp(-((z_ - np.interp(x_, [-1.6, -1., -.4, .1], [1.24, 1.45, 1.60, 1.54]) + .010 * m) / .020) ** 2) * tail; c = mix(c, lin('#5a2408'), .7 * gut)
            return mix(c, mix(lin('#c25e10'), lin('#ec9a38'), ss(z_, 1.16, 1.60)), ss(x_, .66, .86)), 0 * u
        front = ss(x_, .66, .88); c = mix(lin('#ffe2ae'), lin('#efae60'), np.clip(.80 * up_ + .25 * n + .10 * m, 0, 1)); k = .017 + .004 * n + .30 * ss(z_, 1.13, .99) * ss(x_, .75, .55) + .95 * tail * ss(z_ - .10 * ss(x_, -.7, -1.3), 1.09, 1.03)      # (kept on the colours' curve: .036 is seen as .22)
        # the face: amber cheeks, a white mark down its middle as the living one has, dark folds the mouth limbs lie in
        c = mix(c, mix(lin('#b85e1a'), lin('#eeab5a'), ss(z_ + .05 * n, 1.16, 1.60)), np.maximum(front, ss(x_, .50, .62) * ss(z_, 1.12, 1.02))); c = mix(c, lin('#7c3a08'), front * np.clip(.95 * np.exp(-((y_ - .042 - .18 * np.clip(1.60 - z_, 0, .3)) / .020) ** 2) * ss(z_, 1.64, 1.54) + .80 * np.exp(-((y_ - .150 - .10 * np.clip(z_ - 1.36, 0, .3)) / .026) ** 2) * ss(z_, 1.68, 1.56) + .75 * ss(z_, 1.36, 1.12) + .50 * np.exp(-((z_ - 1.735 + .25 * y_) / .040) ** 2), 0, .88)); c = mix(c, lin('#ffcf80'), front * .70 * np.exp(-((y_ - .094) / .036) ** 2 - ((z_ - 1.50) / .10) ** 2)); mark = front * ss(y_ + .004 * np.sin(z_ * 24), .021 + .006 * m, .002) * ss(z_, 1.38, 1.44) * ss(z_, 1.69, 1.64)
        c = mix(c, lin('#f7e6c4'), .82 * mark); return (c if o.get('glass') is None else mix(bare, c, np.clip(np.maximum(k, ss(x_, .56, .96) ** 2.2), 0, 1))), 0 * u      # (asked without a ground it gives its own colour: grey here was grey haze in the clear flank)
    if part == 'core': C, h = clear(P, .22 + .5 * ss(P[..., 0], .80, .94), veil=2.6, amber=.6); zz = P[..., 2]; mark = ss(P[..., 0], .84, .90) * ss(np.abs(P[..., 1] - .006 * np.sin(zz * 40)) / (.0085 + .013 * np.exp(-((zz - 1.475) / .022) ** 2) + .009 * np.exp(-((zz - 1.60) / .03) ** 2) + .004 * m), 1.15, .75) * ss(zz, 1.448, 1.462) * ss(zz, 1.70, 1.66); y_ = np.abs(P[..., 1]); front = ss(P[..., 0], .82, .92); jaw = np.exp(-((y_ - .085 - .10 * np.clip(P[..., 2] - 1.35, 0, .3)) / .050) ** 2) * ss(P[..., 2], 1.68, 1.50); fold = np.exp(-((np.mod(P[..., 2] * 7.5 + 9 * (y_ - .1) ** 2 + .15 * n, 1.) - .5) / .13) ** 2) * ss(y_, .05, .12); C = mix(C, lin('#7a3209'), front * np.clip(.62 * jaw + .22 * fold + .40 * ss(P[..., 2], 1.42, 1.18), 0, .72)); return mix(C, mix(white(P, 0 * u + .1), CREAM, .35), .9 * mark), h + .004 * mark + .003 * front * (jaw - fold)
    if part == 'rostrum':      # a red blade, its ridge white, its teeth clear
        R, h = red(P, ss(b, .2, -.8)); C = mix(clear(P, .3)[0], R, ss(b + .05 * m, -.80, -.62) * ss(b + .05 * m, .97, .88)); e = b - .30 + .02 * m; return mix(C, white(P, .05 * e), ss(e, -.05, .05) * ss(b, .96, .84)), h
    if part == 'telson': R, h = red(P, ss(q, .5, 1.) * .7); d = (.86 - .30 * ss(u, .55, 1.)) * ss(u, .10, .30) - q + .05 * n; C = mix(R, WINE, .55 * np.exp(-((d + .05) / .05) ** 2)); C = mix(C, white(P, .10 * d), ss(d, -.02, .03)); C = mix(C, clear(P, .3)[0], .8 * ss(np.maximum(q, u), .93, .985)); return C, h + .003 * np.sin(b * 9) * ss(u, .1, .3)
    if part == 'fan':      # red blades with white ends and a clear hem the fringe grows from; ribs stand up
        R, h = red(P, .6 * ss(u, .30, .05))
        if o.get('root'): return R, h
        ray = np.sin(b * 30 + 2 * n + 1.2 * np.sin(u * 5)) * ss(u, .10, .35); C = mix(R, LIGHTRED, .30 * ss(ray, .3, 1.)); C = C * (1 - .22 * ss(ray, -.4, -1.))[..., None]; w = .035 * n + .02 * m; sgn = np.sign(b) * o.get('sd', 1)
        if o['outer']: spot = [((u - .86 - .08 * (.8 - q * sgn)) / .22) ** 2 + ((q * sgn - .60) / .92) ** 2, ((u - .29) / .17) ** 2 + ((sgn * q - .90) / .62) ** 2]
        else: spot = [((u - .92) / .15) ** 2 + ((b - .1) / .80) ** 2]
        for s in spot: d = 1 - np.sqrt(s) + 3 * w; C = mix(C, WINE, .6 * np.exp(-((d + .10) / .08) ** 2)); C = mix(C, white(P, .08 * d), ss(d, -.04, .05))
        return mix(C, clear(P, .35, .3)[0], .85 * ss(np.maximum(u + .03 * q ** 2, .02 + .93 * q ** .5 * ss(u, .2, .4)) + .3 * w, .945, .975)), h * .6 + .0035 * ray
    if part == 'eye':      # a golden ball netted with darker facets (the dark spot is the shader's), held in a cup of white and gold
        q3 = unit(P - o['c']); ax = A(o['ax']); g = ss(u, o['edge'] - .012, o['edge'] + .012); C = mix(mix(lin('#f6d79c'), lin('#dc8c34'), np.clip(ss(top, .2, -.8) + .3 * n, 0, 1)), white(P, 0 * u + .1), .9 * ss(top + .20 * m, .30, .70) * ss(u, .02, .12)); C = mix(C, RED, .8 * stars(P, 34, seed + 3, .20) + .55 * np.exp(-((u - o['edge'] + .055) / .012) ** 2)); C = mix(C, SHADE, .75 * np.exp(-((u - o['edge'] + .02) / .018) ** 2)); ball = facets(q3, ax, lin('#1a120a'), lin('#735526'), lin('#120b06'), lin('#c0a470')); ball = mix(ball, lin('#c07a1e'), .70 * ss((q3 * ax).sum(-1), -.12, -.38))      # dark, a silver net over it, amber where it sits in its cup
        return mix(C, ball, g), .0006 * f * (1 - g)
    if part == 'feeler': R, h = red(P); d = top - .74 + .04 * n; C = mix(R, WINE, .6 * np.exp(-((d + .09) / .08) ** 2)); C = mix(C, white(P, .05 * d), ss(d, -.03, .04)); return C * (1 - (.12 * np.exp(-((1 - u) / .05) ** 2) if 'joints' not in o else sum(.38 * np.exp(-((u - x_) / .010) ** 2) for x_ in o['joints'])))[..., None], h
    if part == 'scale': C, h = clear(P, .10, .3, veil=2.2, amber=.3); e = .22 - np.abs(b * o.get('sd', 1) + .52) + .04 * m; C = mix(C, white(P, .1 * e), ss(e, -.02, .03) * ss(u, .05, .12) * ss(u, .96, .88)); C = mix(C, ORANGE, .9 * ss(np.abs(q - .96), .09, .0) * (b * o.get('sd', 1) < 0)); return C, h + .002 * np.sin(b * 16)
    if part == 'horn' and 'joints' in o:      # the root of the long feeler: honey like the cheek it grows out of, clearer toward its end, its joints fine lines
        C = mix(lin('#efa348'), lin('#c26a14'), np.clip(.60 * ss(top, .5, -.9) + .25 * n + .30 * ss(u, .30, .0), 0, 1)); C = mix(C, mix(RED, ORANGE, .6), np.clip(sum(.55 * np.exp(-((u - x_) / .010) ** 2) for x_ in o['joints']) + .35 * ss(u + .02 * m, .90, .97), 0, 1)); C = mix(C, RED, .7 * stars(P, 30, seed, .13)); g = o.get('glass'); k = 1.; return (C if g is None else mix(np.full(P.shape, float(g)), C, k)), .0008 * f
    if part == 'horn': C, h = clear(P, .22, veil=2.3, amber=1.); C = mix(C, GLOW, .10 * ss(np.abs(np.sin(v * 2 * np.pi)), .5, .9)); return mix(C, ORANGE, .45 * np.exp(-((1 - u) / .07) ** 2)), h
    if part == 'palp': C = mix(mix(lin('#dc862a'), lin('#f3c078'), ss(u, .5, .95)), lin('#9c4c0c'), np.clip(.90 * ss(u, .40, .02) + .50 * ss(top, .3, -.9) + .12 * n, 0, 1)); C = mix(C, mix(RED, ORANGE, .6), .50 * np.exp(-((u - .50) / .022) ** 2) + .25 * np.exp(-((u - .78) / .022) ** 2)); return C, .0006 * f
    if part == 'whip':      # a thousand short rings, each white with a clear golden joint; red where the front ones begin
        w = u * o['long']; r = np.sin(w * 100); C = mix(clear(P, .5, 0)[0], np.minimum(WHITE * 1.18, 1.), (.86 + .14 * ss(r, -.7, -.2)) * ss(u, .0, .02)); C = mix(C, HONEY, .25 * ss(u, .7, 1.)); C = mix(C, red(P)[0], (.25 if o.get('long', 0) > 6 else 1.) * np.clip(ss(u + .006 * n, .040, .022) + .85 * ss(np.sin(w * 26 + 1.), .35, .6) * ss(u, .11, .03), 0, 1)); return C, .0016 * r
    if part == 'limb':      # clear golden tubes: a pale cord of muscle inside, orange at the joints
        C, h = clear(P, .15, .5, veil=2.0, amber=.30); j = (np.exp(-((1 - u) / .040) ** 2) + np.exp(-(u / .030) ** 2) * (o['j'] > 0)) * (o['j'] >= 0); C = mix(C, GLOW, .10 * ss(np.abs(top), .5, .1)); C = mix(C, mix(RED, ORANGE, .4), .60 * np.clip(j, 0, 1)); C = mix(C, CREAM, .08 * np.exp(-((1 - u - .085) / .022) ** 2)); C = mix(C, SHADE, .08 * ss(top, .1, -.8)); s = lerp(*o['span'], u); C = mix(C, WINE, .16 * ss(noise(np.stack([s * 9, 0 * s, 0 * s], -1), 19), -.1, .4))
        if o['j'] < 1: C = C * (1 - (.30 * ss(u, .45, .0)))[..., None] if o['j'] == 0 else mix(C, lin('#7a4204'), .28)      # where the limbs leave the breast it is dim: one shadow, not a heap of beads
        if o['key'] == 'jaw' and o['j'] >= 1: C = mix(C, white(P, 0 * u + .1) * (1 - .34 * ss(top, .55, -.5))[..., None] * mix(np.ones(3), A([.88, .96, 1.06]), ss(top, .4, -.5)), ss(top + .10 * n + .03 * m, -.46, -.28) * ss(s + .02 * m, .33, .36))
        if o['key'] == 'pick' and o['j'] in (1, 2): C = mix(C, white(P, 0 * u + .1) * (1 - .25 * ss(top, .9, .2))[..., None], .92 * ss(top + .12 * n + .03 * m, .08, .26))
        if o['key'] == 'claw' and o['j'] == 3: C = mix(C, mix(ORANGE, WHITE, .5), .7 * ss(u, .5, .9))
        if o.get('beads'): r = np.sin(u * np.pi * 22); C = C * (1 - .18 * ss(r, .5, 1.))[..., None]; h = h + .003 * r
        return C, h
    if part == 'hair': return mix(clear(P, .3, 0)[0], CREAM, .55), 0 * u
    C, h = clear(P, .20, .8, amber=.7); return mix(C, lin('#d89020'), .30 * ss(np.maximum(q, u), .80, 1.)), h + .0016 * np.sin(b * 14) * ss(u, .1, .3)      # swimmerets


def inside_lysmata_amboinensis(X, Z, s):
    """what one sees through its clear flanks: (colour, half width) over the side view. Muscle fills the tail in slanting bundles, roe hangs under it; in the chest the brown liver, the dark stomach, a pale heart, and the gills in combs along each side"""
    Z = 1.74 - (1.74 - Z) / .88; P = np.stack([X, 0 * X, Z], -1); n = noise(P * 3, 31); m = noise(P * 8, 32); C = np.ones(X.shape + (3,)) * HONEY; w = np.zeros(X.shape)
    def lay(c, k, width):      # a soft body: k = 1 in its middle, 0 at its rim
        nonlocal C, w
        t = ss(k, .0, .35); C = mix(C, c, t); w = np.where(k > 0, np.maximum(w * (1 - t), width * np.sqrt(np.clip(1 - (1 - np.clip(k, 0, 1)) ** 2, 0, 1))), w)
    x = np.clip(X, -1.7, 1.); low = np.interp(X, [-1.6, -1.2, -.7, -.1, .1], [1.05, 1.02, .93, .92, .95]); tail = ss(X, .16, -.12)
    lay(mix(lin('#d08a28'), lin('#dc9c3a'), ss(n, -.5, .6)), np.clip((Z - 1.02) / .30, 0, 1) * ss(X, 1.05, .80) * ss(X, -.02, .16), .05)      # thin flesh fills the breast between them
    band = np.sin((X + .55 * np.abs(Z - 1.32) + .02 * n) * 34); lay(mix(lin('#e2a64e'), lin('#c27c26'), .70 * ss(band, .1, -1.)) * (1 + .12 * m)[..., None], np.clip((Z - low - .16 + .02 * n) / .12, 0, 1) * tail, .30)
    egg = cells(X * 24, Z * 24); lay(mix(lin('#6a6410'), lin('#c8bc3c'), ss(egg, .08, .60)), np.clip((low + .27 + .04 * n - Z) / .11, 0, 1) * np.clip((Z - low - .015) / .05, 0, 1) * ss(X, -.02, -.14) * ss(X, -1.02, -.80), .26)
    gut = 1 - np.abs(Z - np.interp(X, [-1.6, -1., -.4, .1], [1.20, 1.42, 1.60, 1.52]) + .012 * m) / .026; lay(lin('#4a2010'), gut * tail * 1.4, .05)
    ball = lambda a, c, r, q, tilt=0.: 1 - np.hypot((X - a + tilt * (Z - c)) / r, (Z - c) / q) + .16 * n + .10 * m
    lobe = np.sin(np.arctan2(Z - 1.30, X - .60) * 13 + 2.2 * n) * .5 + .5; lay(mix(lin('#b86414'), lin('#d08424'), np.clip(.55 * lobe + .3 * m + .2, 0, 1)), ball(.43, 1.33, .30, .20, .5) * 1.5, .35); lay(mix(lin('#9c5410'), lin('#b8701c'), ss(m, -.4, .6)), (ball(.68, 1.42, .19, .15, -.35) + .22 * m) * .95, .27); lay(mix(lin('#a88a34'), lin('#d8b862'), ss(cells(X * 26, Z * 26), .05, .6)), (ball(.10, 1.40, .17, .11, .45) + .15 * m) * 1.1, .30); lay(lin('#e6b060'), ball(.27, 1.50, .10, .09) * 1.8, .13)
    w0 = np.arctan2(X - .34, Z - .62); r0 = np.hypot(X - .34, Z - .62); comb = np.sin(w0 * 38 + 6 * (r0 - .5) + 1.2 * n); k = np.clip(1.25 * (1 - ((r0 - .47) / .13) ** 2), 0, 1) * ss(np.abs(w0), .66, .30); lay(mix(lin('#b4681a'), lin('#e4a848'), ss(comb, -.8, .9)), k * (.45 + .55 * ss(comb, -.9, .2)), .37)
    fine = np.sin((X * .8 + Z * .55 + .035 * n) * 78) * .5 + .5; C = C * (1 - .30 * ss(fine, .55, .95) * ss(X, -.05, .1))[..., None]      # the thin muscles that move the gill chamber
    from scipy.ndimage import gaussian_filter as g; px = X.shape[1] / (X[0, -1] - X[0, 0]); return np.clip(np.stack([g(C[..., i], .011 * px) for i in range(3)], -1), 0, 1), g(w, .022 * px)      # soft bodies: no hard line lies inside


# ---- the harlequin shrimp, purple variety: pearl white, peach where no spot is near; spots with a purple rim melting inward to rose; each ringed by a thin line of straw
IVORY, WARM, PEACH, HALO, RIM, INK, HEART, MAUVE, ROSE, COOL, NET, RUSSET, SKIN, OCHRE = (lin(h) for h in ('#c0b6c6', '#dcc3b8', '#d8938a', '#dcc07a', '#641a76', '#2a0834', '#842660', '#ac5a9c', '#e2a2b2', '#c2bfe8', '#a05a5a', '#5a1c30', '#d3a596', '#b8743c'))
GILT, VIOLET, ORCHID, MALLOW, BLUSH = (lin(h) for h in ('#dcae48', '#3f1470', '#843094', '#c878b8', '#f2bcc8'))
BANDS = [(-.1, .20), (.33, .48), (.62, .76), (.83, .975)]
def _spots(s):
    """where they start: read off side photographs 44194805 and 481023626, a little different on either side"""
    r = np.random.default_rng(s.seed); J = lambda d: r.normal(0, d); out = []; c, q = s.plates[0], s.plates[1:]
    def on(fn, u, b, rad, ax=(1, 0, 0), st=1., both=True):
        for sd in ((-1, 1) if both else (1,)): out.append((fn(A(np.clip(u + J(.02), 0, 1)), A(b * sd + J(.010))), 1.34 * rad * (1 + J(.12)), A(ax, float) * [1, -sd, 1], st))
    on(c, .26, .25, .145, (.4, .2, 1), 1.35); on(c, .37, .64, .235, (.1, .1, 1), 1.12); on(c, .80, .58, .155, (.5, 0, -1), 1.6); on(c, .64, 0, .115, (1, 0, .4), 1.6, False)
    on(q[0], .60, 0, .17, (0, 1, 0), 1.7, False); on(q[1], .20, .52, .20, (-1, .2, -.7), 1.5); on(q[1], .60, .24, .105, (-.3, .2, 1), 1.3); on(q[1], .40, .93, .18, (1, 0, -.3), 1.4); on(q[2], .55, 0, .14, (1, 0, 0), 1.3, False); on(q[2], .62, .56, .185, (0, .2, 1), 1.05); on(q[2], .80, .86, .07, (1, 0, 1), 1.4)
    on(q[3], .62, .32, .115, (-.4, 0, 1), 1.6); on(q[3], .72, .76, .145, (-.3, 0, -1), 1.3); on(q[4], .55, 0, .11, (0, 1, 0), 1.6, False); on(q[5], .45, .36, .14, (-1, 0, .2), 1.5); return out
_KEEP = {}
def hymenocera_picta(part, P, u, v, o):
    seed = o['seed']; b = across(v); inner = v > .5; n = noise(P * 7, seed + 20); fine = noise(P * 38, seed + 21); m = noise(P * 2.1, seed + 23); s = o.get('shrimp')
    def coat(P, seeds, gap, glow, hem=0.):      # hem: a plate's own pale edge, where every patch ends
        f, R, who = grown_spots(P, seeds, gap, .125, 2.1, seed); f = f - hem; own = np.random.default_rng(seed + 90).random((len(seeds), 3))[who]; f = f + .0012 * fine; C = mix(IVORY, WARM, .7 * ss(m, -.4, .7)); C = mix(C, PEACH, .40 * ss(-f, .040, .12) * (.75 + .25 * n)); C = mix(C, ROSE, .22 * ss(-f, .09, .17)); ed = .5 + .5 * noise(P * 3.3, seed + 25)
        C = mix(C, HALO, (.22 + .6 * ed ** 1.5) * np.exp(-((f + .010 + .006 * ed) / (.007 + .009 * ed)) ** 2)); C = mix(C, IVORY, .5 * np.exp(-((f + .045) / .018) ** 2)); r = np.maximum(f, 0) / np.maximum(R, .05); wob = .16 * n + .30 * (own[..., 0] - .5)
        dark = mix(RIM, HEART, .85 * ss(r + wob, .12, .60)); dark = mix(dark, MAUVE, .40 * ss(r + wob, .45, 1.)); pearl = mix(RIM, MAUVE, ss(r + wob, .14, .40)); pearl = mix(pearl, ROSE, ss(r + wob, .32, .66)); pearl = mix(pearl, IVORY, (.35 + .4 * own[..., 1]) * ss(r + wob, .45, .95)); S = mix(dark, pearl, glow); k = np.maximum(f, 0) / .13 + .18 * n + .25 * (own[..., 0] - .5); S = mix(VIOLET, mix(ORCHID, HEART, .30), ss(k, .05, .55)); S = mix(S, mix(MALLOW, HEART, .20), .70 * ss(k, .45, 1.35))
        S = mix(S, INK, (.55 + .4 * ed) * np.exp(-((f - .006) / (.008 + .010 * ed)) ** 2)); cell, tone = mosaic(P, 40, seed + 44); S = S * (1 + .20 * (tone - .5) + .05 * fine)[..., None]; S = mix(S, MAUVE, .12 * ss(cell, .30, .02) * (1 - glow)); C = C * (1 - .055 * ss(cell, .30, .0) - .05 * (tone - .5))[..., None]; C = mix(C, MAUVE, .30 * stars(P, 34, seed + 45, .13) * ss(noise(P * 2.5, seed + 46), -.2, .6))
        return mix(C, S, ss(f, -.006, .005)), .0050 * ss(f, -.03, .06) - .0030 * np.exp(-((f + .004) / .008) ** 2) + .0006 * fine * (f < 0) + .0010 * n + .0005 * ss(cell, 0., .5), f
    def lace(across_, along, k, tip=IVORY):      # winding lines on clear skin
        p_ = np.stack([np.where(inner, 1 - v, v) * 4 * across_ * (1.25 - .55 * u) * .9, u * along * .16 + inner * 7, 0 * u + .5], -1); w = np.maximum(np.exp(-(noise(p_, seed + 71) / .10) ** 2), .8 * np.exp(-(noise(p_ * 1.9, seed + 72) / .12) ** 2)) * (.45 + .55 * ss(noise(P * 6, seed + 73), -.5, .4)); k = k * (1 - .75 * ss(np.abs(b), .55, .98)); C = mix(mix(IVORY, PEACH, .25), mix(MAUVE, NET, .35), np.clip(.44 * ss(w, .15, .9) * k, 0, 1)); g = o.get('glass'); return mix(mix(C, tip, 1 - k), np.full(3, float(g)), .55 * ss(w, .55, .10) * ss(np.abs(b), .97, .85)) if g is not None else mix(C, tip, 1 - k), .0005 * w * k
    def quill(rows, across_, k, gate=0.):      # skin one half sees through, russet strokes in rows over it, thinner toward a white rim
        w = strokes(u * rows, b * across_ * .5 + 9 * inner, seed + 71, gate) * k * ss(np.abs(b), .99, .80); C = mix(IVORY, SKIN, np.clip(.85 * k * ss(np.abs(b), 1., .55) + .15 * n, 0, 1)); C = mix(C, RUSSET, .85 * np.clip(w, 0, 1)); g = o.get('glass'); return (mix(C, np.full(3, float(g)), .42 * (1 - np.clip(1.6 * w, 0, 1)) * ss(np.abs(b), .97, .80)) if g is not None else C), .0006 * w
    if part in ('carapace', 'ring'):
        if seed not in _KEEP: _KEEP[seed] = _spots(s)
        C, h, f = coat(P, _KEEP[seed], .070, .16, .07 * (np.exp(-((1 - u) / .045) ** 2) * (o['i'] > 0) if part == 'ring' else 0.) * ~inner); q = np.abs(b); bare = (f < -.02) * ~inner; C = mix(C, COOL, .50 * ss(q, .62, 1.) * bare); C = mix(C, IVORY, .8 * np.exp(-((1 - q) / .05) ** 2) * (f < 0)); lip = np.exp(-(np.minimum(u, 1 - u) / .035) ** 2) * ~inner; C = mix(C, HALO, .25 * lip * (f < 0))
        thr = noise(np.stack([u * 13, b * 1.6, 0 * u], -1), 73); C = mix(C, mix(PEACH, MAUVE, .35), .20 * ss(thr, .1, .7) * ss(q, .35, .8) * bare)
        if part == 'ring': lap = o['lap']; under = np.where(u > lap[0], np.exp(-np.maximum(u - lap[0], 0) / .05), 1.) + np.where(u < lap[1], np.exp(-np.maximum(lap[1] - u, 0) / .05), 1.); C = C * mix(np.ones(3), A([.46, .33, .42]), np.clip(under, 0, 1) * .8); C = mix(C, IVORY * 1.05, .5 * np.exp(-((1 - u) / .028) ** 2) * (o['i'] > 0))
        if o.get('glass') is not None: film = .97 - .74 * ss(q, .14, .55) * ss(-f, .0, .03) * (1 - .35 * ss(m, .1, .8)); film = np.maximum(film, .9 * np.exp(-((1 - q) / .04) ** 2)); C = mix(np.full(P.shape, float(o['glass'])), C, film)      # a milky pane: thick on the back and under each spot, thin on the flanks
        return np.where(inner[..., None], mix(C, lin('#d9b6b0'), .6) * .6, C), h * ~inner
    if part == 'shield':      # fields of colour as on a living claw: a violet line, orchid, then a pearl that glows in the middle and darkens again where the field runs off the plate; a line of straw round each; peach clouds in the lanes
        f = o['deep'](P) + .0012 * fine; t_, h_ = o['at'](P); e = np.abs(b); far = np.maximum(ss(e, .60, 1.), ss(t_, .86, 1.) * .8) * ~inner; ed = .5 + .5 * noise(P * 3.3, seed + 25); bare = f < -.012; cell, tone = mosaic(P, 40, seed + 44)
        C = mix(IVORY, WARM, .55 * ss(m, -.4, .7)); C = mix(C, PEACH, (.62 * ss(noise(P * 2.3, 61), -.05, .55) + .18) * ss(-f, .035, .12)); C = mix(C, COOL, .45 * far * ss(-f, .0, .05)); C = mix(C, GILT, (.55 + .40 * ed) * np.exp(-((f + .015 + .006 * ed) / (.009 + .008 * ed)) ** 2)); C = mix(C, IVORY, .5 * np.exp(-((f + .044) / .014) ** 2)); C = mix(C, mix(OCHRE, RUSSET, .5), .40 * stars(P, 22, seed + 82, .24) * ss(noise(P * 2.4, seed + 83), .0, .5) * ss(-f, .02, .05))
        k = f / .17 + .16 * n; S = mix(VIOLET, ORCHID, ss(k, .05, .34)); S = mix(S, MALLOW, .92 * ss(k, .34, .86)); S = mix(S, BLUSH, .85 * ss(k, .78, 1.35)); S = mix(S, mix(VIOLET, HEART, .55), .78 * far * ss(k, .02, .3)); S = mix(S, INK, .75 * np.exp(-((f - .003) / (.005 + .005 * ed)) ** 2)); S = S * (1 + .16 * (tone - .5) + .05 * fine)[..., None]; C = C * (1 - .05 * ss(cell, .30, .0) - .05 * (tone - .5))[..., None]; C = mix(C, S, ss(f, -.0035, .0035))
        w = ss(t_, .15, .02) * ~inner; net = cells(t_ * 26, h_ * 14); C = mix(C, mix(IVORY, NET, .55 * ss(net, .25, .75)), .7 * w); slit = ss(t_, .58, .64) * (h_ < -.2) * ~inner * (not o.get('finger')); C = mix(C, IVORY * 1.06, .85 * np.exp(-((1 - e) / .030) ** 2) * (1 - ss(f, .0, .01) * .5) * (1 - slit)); C = mix(C, INK, .75 * slit * np.exp(-((1 - e) / .022) ** 2))
        if o.get('finger'): C = mix(C, INK, .9 * ss(b, .86, .99) * ~inner)      # the slit where it shuts
        return glaze(np.where(inner[..., None], mix(C, IVORY, .30) * .84, C), .97 - .22 * ss(noise(P * 5, seed + 81) + .4 * fine, -.1, .6) - .3 * w), -.0025 * ss(f, -.02, .01) + .0006 * fine * bare + .0010 * n + .0005 * ss(cell, 0., .5) + .005 * w * net + .006 * noise(P * 4.2, seed + 77) * ~inner
    if part == 'pad':      # plump lobes: ivory, a rosy brown field under a fine pale net on the outer face, ochre drops before the pale hem
        on = o['j'] > 0; a = v * 2 * np.pi; ca = np.cos(a); front = ss(np.sin(a), -.15, .35); d = np.hypot((u - .46) * 1.7, ca * .82) + .08 * n; k = ss(d, .74, .36) * front * on; net = cells(u * 10.5 + 3 * o['j'], ca * 3.9 + 9 * (np.sin(a) < 0), seed)
        C = mix(IVORY, WARM, np.clip(.25 + .4 * m, 0, .6)); F = mix(mix(PEACH, OCHRE, .30), mix(OCHRE, MAUVE, .45), ss(d + .1 * n, .05, .55)); C = mix(C, F, .62 * k * ss(net, .04, .30)); C = mix(C, mix(OCHRE, RUSSET, .22), .55 * stars(P, 15, seed + 74, .42) * ss(np.abs(d - .74), .16, .06) * front * on); C = mix(C, mix(PEACH, OCHRE, .4), .35 * strokes(u * 5, v * 6, seed + 75) * (not on))
        C = mix(C, IVORY * 1.05, .6 * np.exp(-(np.sin(a) / .13) ** 2)); C = mix(C, mix(MAUVE, RUSSET, .4), .45 * ss(u, .12, .02) * on); return C, .0022 * noise(P * 6, seed + 73) * on + .0016 * k * ss(net, .3, .0)
    if part == 'strap':      # the broad stiff scale of the second feeler: brown winding lines packed close, a pale rim
        g = maze(u * 19 + inner * 3.3, b * 2.9); k = ss(np.abs(b), 1., .88) * ss(u, 1.02, .93); C = mix(mix(IVORY, SKIN, .35), mix(RUSSET, OCHRE, .22 + .15 * n), np.clip(.92 * ss(g, .30, .66) * k * (1 - .35 * ss(u, .6, 1.)), 0, 1)); return C, .0012 * g * k
    if part == 'scale': return quill(26, 5.2, ss(u, 1.03, .90))
    if part == 'flap':      # a painted paddle: strokes at its foot, a soft mauve hem
        C, h = quill(21, 4.6, ss(u, .85, .35), .22 * ss(u, .3, .8)); q = np.hypot((u - .60) * 2.35, b * .98) + .06 * n; k = ss(q, .80, .98) * ss(u, .40, .55); C = mix(C, GILT, .35 * np.exp(-((q - .80) / .04) ** 2) * ss(u, .40, .55)); return mix(C, mix(MAUVE, ORCHID, .4), .75 * k), h
    if part == 'feeler': g = maze(u * 5 * np.ptp(o['span']) * 4, v * 2.2); return mix(mix(IVORY, SKIN, .45), mix(RUSSET, OCHRE, .2), .85 * ss(g, .32, .62)), .001 * g
    if part == 'rostrum': C, h = quill(16, 3, ss(u, 1., .6) * ss(u, .05, .3)); return mix(C, MAUVE, .5 * ss(u, .7, 1.)), h
    if part == 'brow': return mix(mix(SKIN, RUSSET, .20), RUSSET, .7 * strokes(P[..., 0] * 26, P[..., 1] * 15, seed + 78)), 0 * u
    if part == 'core': C = mix(lin('#4a2348'), lin('#c98f88'), np.clip(.30 + .3 * n + .5 * ss(P[..., 0], .5, .9), 0, 1)); return mix(C, mix(mix(SKIN, RUSSET, .30 + .12 * n), RUSSET, .75 * strokes(P[..., 2] * 26, P[..., 1] * 14, seed + 79)), ss(P[..., 0], .84, .92)), 0 * u
    if part == 'palp': C = mix(mix(SKIN, IVORY, .25), RUSSET, np.clip(.75 * strokes(u * 12, np.cos(v * 2 * np.pi) * 2.5 + 3 * inner, seed + 80) + .45 * ss(u, .72, .95), 0, 1)); g = o.get('glass'); return mix(C, np.full(3, float(g or 0.)), .22 * (g is not None) * ss(u, .8, .6)), 0 * u
    if part == 'horn': g = o.get('glass'); return mix(mix(mix(IVORY, WARM, np.clip(.35 + .4 * n, 0, 1)), RUSSET, .45 * strokes(u * 5, v * 8, seed + 86)), np.full(3, float(g or 0.)), .45 * (g is not None)), 0 * u
    if part == 'whip': return mix(IVORY, lin('#c9b0c4'), ss(u, .2, 1.)), .001 * np.sin(u * o['long'] * 90)
    if part == 'eye':      # a lilac ball under fine facets (its dark spot is the shader's), a purple line where the skin holds it
        q3 = unit(P - o['c']); ax = A(o['ax']); g = ss(u, o['edge'] - .012, o['edge'] + .012); C = mix(IVORY, SKIN, .5); C = mix(C, RUSSET, .7 * strokes(u * 16, v * 9, seed + 84)); C = mix(C, RIM, .9 * ss(np.sin(v * 2 * np.pi + .6) + .4 * n, .25, .5) * ss(u, .12, .2) * ss(u, o['edge'] - .10, o['edge'] - .16)); C = mix(C, INK, .85 * np.exp(-((u - o['edge'] + .035) / .030) ** 2)); return mix(C, facets(q3, ax, lin('#241a40'), lin('#64509a'), lin('#120a24'), lin('#c8b8e0')), g), 0 * u
    if part == 'limb':      # purple and white by turns, one tune from hip to toe
        a = np.sum(0 * P, -1) + lerp(*o['span'], u) + (.010 * noise(P * 10, 9) + .004 * noise(P * 30, 9)); d = np.min(np.stack([np.maximum(p - a, a - q) for p, q in BANDS]), 0); C = mix(IVORY, lin('#e2dcf0'), .4 * ss(noise(P * 9, 4), -.2, .8)); C = mix(C, HALO, .3 * np.exp(-((d - .012) / .010) ** 2)); S = mix(RIM, INK, .30 + .4 * ss(-d, .0, .05)); return mix(C, S, ss(-d, -.007, .007)), .002 * noise(P * 40, 8)
    if part in ('fan', 'telson'):
        C = mix(IVORY, PEACH, .45 * ss(u, .20, .5) * ss(u, .80, .6)); d = u - .76 - .03 * n; C = mix(C, HALO, .5 * np.exp(-((d + .03) / .03) ** 2)); C = mix(C, mix(RIM, MAUVE, ss(d, .06, .18)), ss(d, -.01, .01) * (1 - ss(u, .94, .97))); return C, .004 * np.sin(b * 22) * ss(u, .1, .3)
    if part == 'hair': return mix(IVORY, lin('#c9b0c4'), .4) * np.ones(P.shape), 0 * u
    C = mix(PEACH, IVORY, .3 + .6 * ss(u, .2, 1.)); return mix(C, np.full(3, float(o.get('glass') or 0.)), .5 * (o.get('glass') is not None)), .002 * np.sin(b * 20)      # swimmerets

def inside_hymenocera_picta(X, Z, s):
    """through its milky flanks: rosy muscle in slanting bundles in the tail, a brown liver and a plum stomach in the chest, gills low down. All of it faint and soft"""
    from scipy.ndimage import gaussian_filter as g
    P = np.stack([X, 0 * X, Z], -1); n = noise(P * 3, 41); m = noise(P * 8, 42); C = np.ones(X.shape + (3,)) * lin('#eac0b0'); w = np.zeros(X.shape)
    def lay(c, k, width): nonlocal C, w; t = ss(k, .0, .35); C = mix(C, c, t); w = np.where(k > 0, np.maximum(w * (1 - t), width * np.sqrt(np.clip(1 - (1 - np.clip(k, 0, 1)) ** 2, 0, 1))), w)
    ball = lambda a, c, r, q, tilt=0.: 1 - np.hypot((X - a + tilt * (Z - c)) / r, (Z - c) / q) + .10 * n + .05 * m
    band = np.sin(np.hypot(X + .55, Z - .95) * 4 + np.arctan2(Z - .95, X + .55) * 15 + .5 * n); lay(mix(lin('#eab8a8'), lin('#a8586c'), .9 * ss(band, -.1, -1.)), ball(-.60, 1.66, .52, .56) * 1.6, .32); lay(lin('#8a4030'), ball(.42, 1.62, .27, .26, -.4) * 1.3, .32); lay(lin('#5a2444'), ball(.66, 1.98, .17, .18) * 1.3, .24)
    comb = np.sin(X * 60 + 6 * Z + 1.5 * n); lay(mix(lin('#9c5450'), lin('#ecc0b0'), ss(comb, -.9, .9)), ball(.34, 1.27, .30, .14) * 1.4, .38); px = X.shape[1] / (X[0, -1] - X[0, 0]); return np.clip(np.stack([g(C[..., i], .012 * px) for i in range(3)], -1), 0, 1), g(w, .014 * px)


BRICK, RUST, EMBER, BONE, BUTTER, NIGHT, PLUM = (lin(h) for h in ('#b03a28', '#7a2220', '#cf6038', '#efdccd', '#e4d092', '#231427', '#54264a'))
def even(d, P, reach=9):
    """a depth that was measured on a plan, from above or from the front, as it is along the skin itself: on a wall that falls away from the plan a line would grow broad and fray"""
    from scipy.ndimage import gaussian_filter, maximum_filter
    if d.ndim != 2 or min(d.shape) < 3 * reach: return d
    g = np.hypot(*(np.gradient(d, axis=i) / (np.linalg.norm(np.gradient(P, axis=i), axis=-1) + 1e-6) for i in (0, 1))); return d / np.clip(gaussian_filter(maximum_filter(g, reach), reach / 2), .30, 1.)
def lybia_tessellata(part, P, u, v, o):
    """the boxer crab: red and cream fields with a bone white seam and black lanes between, plum legs ringed in black and set with white beads, two pale anemones. Read off photographs 463734589 (face) and 285107638 (back)"""
    s, seed = o['shrimp'], o['seed']; n = noise(P * 5, seed + 20); m = noise(P * 13, seed + 21); f = noise(P * 42, seed + 22); a = np.cos((v - .25) * 2 * np.pi)
    g = o.get('glass'); clear_ = lambda: np.full(P.shape, float(g if g is not None else .5))
    def shell(C, k=1.): return C * (1 + (.05 * n + .05 * m + .04 * f) * k)[..., None]
    if part == 'hull':
        Q = s.bare(u, v); d, who, front, low = s.fields(Q); x, y, z = Q[..., 0], np.abs(Q[..., 1]), Q[..., 2]; is_ = lambda *q: np.isin(who, [s.names.index(i) for i in q]); d = even(d, P) - .0095 + .0050 * front + .0022 * m + .0040 * n
        red, he = enamel(P, seed, lin('#6c2015'), lin('#93301e'), lin('#ab4226'), lin('#b8542f'), 64.); red = mix(red, lin('#6a1a14'), .55 * ss(d, .055, .014)); red = mix(red, lin('#cf6a38'), .42 * ss(d, .045, .10) * ss(z - .5 * x, .70, .98)); red = mix(red, BONE, .16 * stars(P, 26, seed + 3, .13)); red = mix(red, lin('#d98a5a'), .08 * stars(P, 124, seed + 4, .34)); red = mix(red, lin('#5a1610'), .16 * stars(P, 128, seed + 6, .30)); he = he * .35
        pale = mix(BONE, BUTTER, np.clip(.45 + .7 * n, 0, 1)); pale = mix(pale, lin('#b98a6a'), .38 * ss(n - .4 * m, -.1, -.7)); pale = mix(pale, EMBER, .34 * stars(P, 30, seed + 5, .24) * ss(d, .012, .05)); pale = mix(pale, lin('#a87c74'), .30 * ss(d, .045, .014)); cell, own = mosaic(P, 44, seed + 66); pale = pale * (.90 - .10 * ss(cell, .30, .0) - .10 * (own - .5))[..., None]; C = np.where(is_('crown', 'wedge', 'side', 'hind', 'fore', 'stern')[..., None], red, pale)
        # the two large fields behind: cream, blushing to red toward the middle and the hem, each with a dark eye in a white ring
        b = is_('back'); e = np.hypot((x + .150 + .006 * n) / .027, (y - .150 + .005 * m) / .020); C = mix(C, red, b * .95 * ss(x - .40 * (y - .10) + .024 * n + .008 * m, -.200, -.266)); C = mix(C, BONE * 1.03, .85 * b * ss(e + .4 * n, 2.3, 1.5)); C = mix(C, mix(lin('#3a120e'), lin('#8f4a36'), ss(e + .9 * (x + .150) / .027, .75, .05)), .92 * b * ss(e + .1 * f, 1.08, .80))
        # the face, as it looks at one: orange windows under the eyes with a fine pale grain, their hems cream; a cream pane that blushes toward the mouth; the brow a clear white apron, the mouth's surround ivory, rusty in its corners
        b = is_('cheek', 'wing', 'flange'); hot, hh = enamel(P, seed + 5, lin('#74200f'), lin('#a63418'), lin('#c04a22'), lin('#b8431e'), 72.); hh = hh * .30; hot = mix(hot, lin('#eeb088'), .10 * stars(P, 124, seed + 9, .36)); hot = mix(hot, lin('#6e2412'), .16 * stars(P, 124, seed + 10, .30)); hot = mix(hot, lin('#e8a070'), .26 * stars(P, 52, seed + 9, .06)); hot = mix(hot, lin('#5e160c'), .55 * ss(d, .055, .018)); hot = mix(hot, lin('#d47a38'), .62 * is_('flange') + .42 * is_('wing') * ss(z + .5 * n * .2, .92, .72) + .10 * is_('wing')); hot = mix(hot, lin('#f0cfa0'), .55 * is_('flange') * ss(z, .52, .42)); C = np.where(b[..., None], hot, C); he = np.where(b, hh, he)
        b = is_('socket') & (x > .30); C = np.where(b[..., None], mix(lin('#4a1a14'), lin('#8a3a20'), np.clip(.5 + .5 * m, 0, 1)), C)
        # the face between the windows is ONE warm skin, brow and mouth field together: honey tan in its middle, milk white where it climbs to the dark lanes; the brow's two lobes with a pit between, a few soft folds under them
        b = is_('mask', 'pane', 'jaw'); mask = is_('mask'); W = mix(lin('#dcab7c'), lin('#e6cba6'), np.clip(.5 + .8 * n + .3 * m, 0, 1)); W = mix(W, lin('#e4ceb0'), .66 * mask * ss(z + .02 * m, .80, .93)); W = mix(W, lin('#d6a274'), .16 * ss(n + .6 * m, -.4, 1.) * mask * ss(np.abs(y - .10), .11, .02) * ss(z, .99, .90)); W = mix(W, lin('#cc8248'), .50 * ss(z + .3 * y, .72, .52)); W = mix(W, lin('#d8703c'), .46 * np.exp(-((y - .185) / .045) ** 2 - ((z - .640 + .02 * n) / .055) ** 2)); W = mix(W, lin('#fbf3e8'), .95 * ss(d, .060 * ss(z + .07 * m, .58, .74) + .0095, .008) * ss(y, .15, .19) * ss(z, .53, .62)); W = mix(W, lin('#e3c3a4'), .7 * ss(np.abs(z - .775 - .01 * n), .050, .020) * ss(y, .19, .12))
        W = mix(W, lin('#cf9a68'), .36 * np.exp(-((y - .072 - .01 * n) / .046) ** 2 - ((z - .888) / .040) ** 2)); W = mix(W, lin('#9c5a34'), .62 * np.exp(-((y + .004 * n) / (.0065 + .020 * ss(z, .90, .84))) ** 2) * ss(z, .800, .835)); W = mix(W, lin('#ecdcc4'), .5 * ss(y + .02 * m, .150, .185) * ss(z, .83, .88)); W = mix(W, lin('#a2683e'), .45 * ss(np.sin((z + .5 * y ** 2) * 150 + 3 * n), .6, 1.) * ss(np.abs(z - .770), .035, .015) * ss(y + .03 * n, .15, .09)); W = mix(W, lin('#7a3a20'), .22 * np.exp(-((z - .803 - .05 * y ** 1.5 + .004 * n) / .0035) ** 2) * ss(y, .05, .17))
        if 'brow' in s.r['hull']: bz = s.r['hull']['brow'][1]; W = mix(W, lin('#8f5a36'), .46 * np.exp(-((z - bz + .010 + .012 * n * ss(y, .16, .05)) / .0085) ** 2) * ss(y, .205, .165)); W = mix(W, lin('#b9865e'), .55 * ss(z, bz - .055, bz - .020) * ss(z, bz + .004, bz - .006) * ss(y, .195, .13)); W = mix(W, lin('#fbf0e0'), .45 * np.exp(-((z - bz - .016) / .012) ** 2) * ss(y, .21, .17))      # the shade under the brow, its hem in the light
        W = W * lin('#eee0d0'); W = mix(W, lin('#b57a4c'), .30 * mask * ss(noise(P * 22, seed + 88) + .5 * m, .10, .75)); W = mix(W, lin('#f3e6d2'), .30 * mask * ss(-noise(P * 22, seed + 88) - .5 * m, .20, .8)); W = mix(W, lin('#a8683a'), .12 * stars(P, 120, seed + 71, .34) * ss(d, .012, .03)); W = mix(W, lin('#fbeedd'), .12 * stars(P, 116, seed + 72, .30))
        y0, z0 = y, z      # (the mouth's own measure: the photograph's, drawn in to its plates)
        # round the mouth's doors: a soft brown shade at their hem; between them two tan pieces with dark red seams
        def seg(p, q, w0, w1): p, q = A(p), A(q); e = q - p; t = np.clip(((y - p[0]) * e[0] + (z - p[1]) * e[1]) / (e @ e), 0, 1); return ss(np.hypot(y - p[0] - t * e[0], z - p[1] - t * e[1]) - lerp(w0, w1, t), .0028, -.0010)
        def far_seg(p, q): p, q = A(p), A(q); e = q - p; t = np.clip(((y - p[0]) * e[0] + (z - p[1]) * e[1]) / (e @ e), 0, 1); return np.hypot(y - p[0] - t * e[0], z - p[1] - t * e[1])
        deep_ = np.full(y.shape, 9.)
        for q in [k for k in s.r['mouth'] if 'plate' in k]:
            q = A(q['plate']); q = q + (q.mean(0) - q) * .085; q = np.append(q, q[:1], 0); near = np.maximum.reduce([seg(p0, p1, .006, .006) for p0, p1 in zip(q[:-1], q[1:])]); W = mix(W, lin('#6a2c16'), .72 * near); deep_ = np.minimum(deep_, np.min(np.stack([far_seg(p0, p1) for p0, p1 in zip(q[:-1], q[1:])]), 0))
        y, z = y / .90, .735 - (.747 - z) / .85
        gap_ = ss(y, .162, .147) * ss(np.abs(z - .535 - .1 * (.05 - y)), .075, .055); W = mix(W, lin('#c07a44'), .55 * gap_ * ss(y, .055, .12)); W = mix(W, lin('#dcae7c'), .5 * gap_ * ss(y, .055, .02)); pit = ss(y, .158, .13) * ss(z, .735, .715) * ss(z, .47, .50); W = mix(W, lin('#8a4a26'), .60 * pit * np.exp(-(deep_ / .022) ** 1.5)); W = mix(W, lin('#54180e'), .70 * pit * np.exp(-(deep_ / .008) ** 2)); dark = np.maximum.reduce([seg((.158, .540), (.040, .590), .0060, .0030), seg((.162, .533), (.030, .474), .0085, .0070), seg((.160, .532), (.192, .562), .0080, .0022), seg((.030, .474), (0, .458), .0065, .0075), seg((0, .600), (0, .45), .0020, .0035), seg((.030, .655), (.036, .600), .004, .010)]); W = mix(W, lin('#4a100c'), .95 * dark); br = np.maximum(.55 * seg((0, .450), (.215, .315), .012, .017), .92 * seg((.004, .450), (.215, .315), .0046, .0022)) * (1 - .75 * ss(y, .10, .19)); W = mix(W, lin('#f0dab8'), .6 * ss(y - 1.55 * (.450 - z), -.012, -.05) * ss(z, .45, .42)); out_ = ss(y - 1.55 * (.450 - z), .006, .040) * ss(z, .462, .430) * ss(y, .06, .12); W = mix(W, mix(lin('#a85a2c'), lin('#d09a66'), np.clip(.5 + .9 * m, 0, 1)), .75 * out_); W = mix(W, lin('#a2461e'), np.minimum(br, .55)); W = mix(W, lin('#54160e'), ss(br, .50, .90))
        y, z = y0, z0; C = np.where(b[..., None], W, C); one = b & (y < .150 + .02 * n); d = np.where(one, np.maximum(d, .06), d)
        seam = .0215 + .0050 * noise(P * 4, seed + 51) + .0012 * f; wide = np.where(front, 0., .0055); win = is_('cheek', 'wing', 'flange') & front; hem = np.where(win, .0105 + .0060 * ss(noise(P * 5, seed + 59) + 2.2 * (y - .36), -.2, .5), seam); C = mix(C, np.where(win[..., None], mix(lin('#f0cfa8'), BONE, ss(y + .05 * n, .33, .43)), BONE * 1.03), np.where(win, .82 + .12 * ss(y, .33, .43), .97) * ss(d, hem, hem - .0045)); C = mix(C, BRICK, .35 * np.exp(-((d - .0068 - wide) / .0016) ** 2)); C = mix(C, lin('#7a2414'), .55 * ss(d, .0105, .0065) * front); C = mix(C, mix(lin('#1c0a10'), lin('#240b0c'), front * 1.), ss(d, .0068 + wide + .0022 * n, .0036 + wide + .0016 * n)); C = mix(C, PLUM, .35 * ss(d, -.004, -.02) * ss(m, -.2, .6) * ~front); e_ = A(s.r['eye']['at']); ec, eM, eg = s.egg_; far_ = np.linalg.norm(((P * [1, 0, 1] + np.abs(P) * [0, 1, 0]) - ec) @ eM / (eg + .004), axis=-1); sock = ss(far_ + .05 * n, 1.40, 1.33) * (x > .25); C = mix(C, lin('#2e0e0c'), sock); C = mix(C, mix(lin('#cfa488'), lin('#eadbc8'), np.clip(.5 + .8 * m, 0, 1)), ss(x + .02 * m, .345, .375) * ss(y, .205, .185) * ss(z + .012 * m, .905, .955)); under = mix(lin('#bf9068'), lin('#d9b896'), np.clip(.5 + .8 * n, 0, 1)); C = np.where((low | (z < .36) & ~is_('pane', 'jaw'))[..., None], mix(NIGHT, under, ss(np.where(low, np.minimum(s.r['hull'].get('low_z', .70) - z, np.where((y > .3) & (x < s.r['hull'].get('fore', .06) + .01), s.r['hull'].get('fore', .06) - .016 + .004 * n - x, 1.)), 1.), -.002, .004)), C); slot = ss(np.hypot((y - .019) / .009, (z - .660) / .024), 1.1, .7) * (x > .3); C = mix(C, lin('#3a100a'), .92 * slot); quiet = 1 - ss(far_, 2.0, 1.52) * (x > .24); g1, g2 = noise(P * 150, seed + 81), noise(P * 235, seed + 82); C = C * (1 + .035 * g1 + .06 * g2)[..., None]; gr = stars(P, 105, seed + 84, .36) * ss(d, .004, .014); peb = np.maximum(stars(P, 58, seed + 85, .30 + .16 * ss(d, .07, .015)), .7 * stars(P, 90, seed + 86, .40)) * ss(d, .010, .024) * ~b * (z > .60); C = C * (1 + .16 * peb)[..., None]; C = mix(C, BONE, .15 * gr); return glaze(shell(C, .6), .95 * quiet - .30 * np.clip(g1 + .5 * g2, 0, 1) - .45 * ss(noise(P * 16, seed + 57), -.1, .6) * ss(d, .0, .02) - .75 * ss(d, .004, -.004)), quiet * (.0065 * ss(d, .0, .016) + .0002 * g1 + .0004 * g2 + .0008 * gr + .0015 * peb + he * ss(d, .0, .02) * ~b + .0008 * f + .0007 * stars(P, 70, seed + 58, .34) * ss(d, .004, .02) * ~b - .0003 * ss(np.abs(noise(P * 24, seed + 77)), .05, .0) * ss(d, .004, .02) * ~b)
    if part == 'eye':      # a short gold capsule lying across, outlined in near black: a cream bar along its top, a dark band under the bar that runs through the pupil and widens into a smoky outer end, gold below; the pupil small, round and black in a thin pale ring. The bars are cut straight, so they never close to an almond and never read as lids
        q = (P - o['c']) @ o['M'] / o['egg']; al, up, fw = q[..., 0], q[..., 1], q[..., 2]; w = up + .05 * n; r = np.hypot(al * o['egg'][0], up * o['egg'][1]) / o['egg'][1] + 9. * (fw < 0); cell, own = mosaic(P, 120, seed + 90)
        C = mix(lin('#a8641c'), lin('#e6bd68'), ss(np.abs(up + .56 + .06 * m), .34, .10)); C = mix(C, lin('#8a3c10'), .55 * ss(r, .80, 1.02)); C = mix(C, lin('#7a3010'), .16 * ss(np.abs(np.sin(np.arctan2(up, al) * 23 + 3 * n)), .55, .95) * ss(r, .45, .6) * ss(r, 1., .8)); C = mix(C, lin('#e9cf9c'), ss(fw, .05, -.25)); C = C * (.93 + .12 * own)[..., None]
        band = ss(up + .04 * m, -.10, .06) * ss(al, -.98, -.55); smoke = ss(al + .05 * m - .35 * np.clip(-up, 0, 1), .56, .82); C = mix(C, mix(lin('#6b2c12'), lin('#1c0c0a'), ss(al, -.2, .7)), np.maximum(.74 * band * ss(np.abs(up - .16), .36, .20), .94 * smoke) * ss(fw, -.10, .05))
        bar = ss(up, .60, .64) * ss(al + .03 * m, .62, .54); C = mix(C, lin('#2c0d0a'), .95 * ss(np.abs(up - .59), .050, .025) * ss(al, .7, .6) * ss(fw, 0, .1)); C = mix(C, mix(lin('#e6c88e'), lin('#f4e6c4'), ss(up, .64, .88)) * (.95 + .08 * own)[..., None], bar * ss(fw, -.20, -.05))
        C = mix(C, lin('#8a2f16'), .9 * ss(np.abs(np.abs(up) - .30 - .1 * m), .16, .10) * ss(fw, -.12, -.30)); C = mix(C, lin('#180a09'), .95 * ss(np.abs(fw - .10 + .03 * m), .16, .10) * np.maximum(ss(up, .2, -.1), ss(al, .3, .5)))
        C = mix(C, lin('#3a1408'), .55 * ss(r, .72, .50)); C = mix(C, lin('#e8cf9c'), .55 * ss(np.abs(r - .505), .030, .010) * ss(up - .5 * al, .52, .30)); C = mix(C, lin('#050406'), np.maximum(ss(r, .500, .440), ss(u, .06, .03))); return C, 0 * u
    if part == 'limb':      # glass, lilac below and warm above, with a darker thread of muscle in it; black rings at the joints and between, and beads of white that lie in the skin
        j = o['j']; way_ = lerp(*o['span'], u); C = mix(lin('#704a68'), lin('#aa7890'), np.clip(.5 + .9 * n, 0, 1)); C = mix(C, lin('#c0623c'), .26 * np.clip(ss(way_ + .10 * n, .50, .95) + .5 * ss(a + .8 * n, .2, 1.) * ss(way_, .2, .5), 0, 1)); fib = noise(np.stack([a * 5, u * 2.5, 0 * u + j], -1), 44); film = .20 + .18 * ss(m, -.2, .7) + .07 * ss(fib, .0, .6); C = mix(C, PLUM, .20 * ss(fib, .0, .6)); C = mix(C, PLUM, .30 * ss(a, -.2, -1.)); C = mix(C, lin('#6e3f6c'), .38 * ss(way_, .55, .05) * ss(m + .6 * n, -.6, .4) * (o.get('key') != 'claw')); arm = o.get('key') == 'claw'; calm = ss(way_, .30, 1.) * (not arm) * (j >= 0); C = mix(C, lin('#b06a5a'), .42 * ss(way_, .45, .0) * (not arm)); back = {'leg3': .55, 'leg4': 1.}.get(o.get('key'), 0.); on = (not arm) * (j >= 0); C = mix(C, mix(np.broadcast_to(lin('#8f7b92'), C.shape), lin('#bfa8b6'), np.clip(.5 + .8 * n + .3 * a, 0, 1)), .62 * on); C = mix(C, lin('#8b829c'), .75 * calm); C = mix(C, lin('#6a6684'), .55 * back * on); film = np.maximum(film, .60 * np.maximum(calm, np.maximum(back, .75)) * on); C = mix(C, mix(lin('#cb9a74'), lin('#efdec6'), np.clip(.48 + .8 * m + .5 * a, 0, 1)), arm * .84 * ss(way_, 1.05, .88)); film = np.maximum(film, arm * .74 * ss(way_, 1.05, .88)); at = {-1: (), 0: (.70,), 1: (), 2: (.30,), 3: ()}[j] if arm else {-1: (), 0: (.30, .62, .93), 1: (.62,), 2: (.12, .47, .80), 3: (.30,)}[j]; own_ = np.random.default_rng([ord(q) for q in str(o.get('key', ''))] + [j + 2]); at = tuple(q + own_.normal(0, .035) for q in at); fat_ = own_.uniform(.65, 1.5, len(at) + 1); band = 0 * u; wide_ = 0 * u; long = max(o['span'][1] - o['span'][0], .05) * o['long']
        for q, wd in zip(at, fat_): wide_ = np.maximum(wide_, np.exp(-((u - q - .035 * m) * long / .024) ** 2)); band = np.maximum(band, ss(np.abs(u - q - .035 * m - .007 * f - (.03 if arm else .045) * a * (q < .9)) * long, (.0190 if arm else .0155 - .0050 * way_) * wd, .0060 * wd)); C = mix(C, PLUM, .55 * ss((q - u) * long, .10, .02) * (u < q)); film = film + .25 * ss((q - u) * long, .10, .02) * (u < q)
        where = ss(noise(P * 5, seed + 55), -.75, -.35) * (j >= 0) * (1 - .8 * (j == 3) * ss(u, .3, .6)) * ss(band, .5, .0) * (.55 if arm else (1 - .35 * ss(way_, .45, .95)) * (1 - .6 * back)); bead = np.maximum(.95 * ss(stars(P, 31, seed + 31, .30 * (1 - .30 * way_ * (not arm)) * (.55 + .75 * ss(noise(P * 11, seed + 54), -.5, .5))), .25, .65), .9 * stars(P, 52, seed + 32, .31 * ss(noise(P * 7, seed + 56), -.7, .1))) * where; halo = ss(stars(P, 31, seed + 31, .41), .05, .9) * where
        joint_ = np.maximum(ss(u, .86, .98), ss(u, .10, .0)) * on * (1 - .6 * back) * (1 - .5 * calm); C = mix(C, lin('#c4683a'), .45 * joint_); C = mix(C, lin('#b0502e'), .60 * ss(wide_, .1, .9) * (1 - .65 * np.maximum(calm, back))); C = mix(C, mix(np.broadcast_to(lin('#330d10'), C.shape), lin('#5f4258'), .80 * np.maximum(calm, .8 * back)), ss(band, .15, .95)); C = mix(C, PLUM, .4 * halo * (bead < .3)); C = mix(C, mix(np.broadcast_to(lin('#eceaf2'), C.shape), lin('#b7a9bf'), .75 * np.maximum(calm, .7 * back)), np.clip(bead, 0, 1)); film = np.maximum(np.maximum(film, (.97 - .55 * calm) * ss(band, .30, .7)), .96 * bead)
        if j == 3 and arm: C = mix(C, lin('#d8622c'), .85 * ss(u, .30, .62)); film = np.maximum(film, .85 * ss(u, .2, .5))
        if j == 3: C = mix(C, lin('#c98a5a') if arm else lin('#94685c'), .6 * ss(u, .50, .75) * (not arm)); C = mix(C, NIGHT, (.9 if arm else .55) * ss(u, .80, .94)); film = np.maximum(film, .62 * ss(u, .70, .95))
        if j == -1 and arm: C = mix(mix(lin('#b98a64'), lin('#d3b190'), np.clip(.5 + .8 * n, 0, 1)), C, .85 * ss(u, .80, .97)); C = mix(C, lin('#5a1c12'), .75 * ss(np.abs(u - .955 + .01 * m), .035, .012)); film = 0 * u + 1.
        elif j == -1: C = mix(C, NIGHT, .5 * ss(u, .8, .95)); film = film + .3
        return mix(clear_(), shell(C, .6), np.clip(film, 0, 1)), 0.0012 * bead - .0016 * ss(band, .3, .8) + .0007 * f + .0006 * stars(P, 74, seed + 87, .36) * (bead < .2)
    if part == 'knee': arm = o.get('key') == 'claw'; return mix(clear_(), mix(lin('#a8643c' if arm else '#6a4048'), lin('#c89a74' if arm else '#8c6870'), np.clip(.5 + .8 * m, 0, 1)), .62), .0004 * f
    if part == 'palp':      # a crab's mouth: flat plates that close over each other like doors, tan with a pale edge and a dark red hem; the small folded pieces between them are rust
        top = ss(np.abs(np.cos(v * 2 * np.pi)) + .02 * m, .80, .90); door = o.get('n', 'door') == 'door'; C = mix(lin('#cfa27c'), lin('#e4c8ac'), np.clip(.5 + .7 * n + .3 * m, 0, 1)); C = mix(C, lin('#d2905e'), .5 * stars(P, 48, seed + 14, .17))
        if not door and not o.get('plate'): return glaze(mix(mix(lin('#b4501c'), lin('#d8894a'), np.clip(.4 + .5 * m + .6 * u, 0, 1)), lin('#5a1c0e'), .7 * ss(np.abs(np.cos(v * 2 * np.pi)), .75, .98)), .7), .0010 * m
        if o.get('plate'):      # as the photograph has them: the face's own tan, so that they read by their outline; a milky hem below, a fine rust line at the very rim
            q = o['flat'](P); y, z = np.abs(q[..., 1]), q[..., 2]; h = np.clip(u / .62, 0, 1); C = mix(lin('#cf9f72'), lin('#e2c29a'), np.clip(.5 + .8 * n + .3 * m, 0, 1)); C = mix(C, lin('#9c5c30'), .14 * stars(P, 120, seed + 73, .34)); C = mix(C, lin('#fbeedd'), .12 * stars(P, 116, seed + 74, .30)); C = mix(C, lin('#c98a54'), .50 * ss(z - (.68 if o['j'] else .50), -.02, .05)); low_ = ss(-(np.sin(v * 2 * np.pi)), -.2, .5); C = mix(C, lin('#f3dcc0'), .30 * ss(h, .70, .95) * (.35 + .65 * low_)); C = mix(C, lin('#7a3418'), .85 * ss(u, .600, .640) * ss(u, .97, .90)); g1, g2 = noise(P * 150, seed + 81), noise(P * 235, seed + 82); C = C * (1 + .035 * g1 + .06 * g2)[..., None]; C = mix(C, BONE, .22 * stars(P, 105, seed + 84, .36)); C = C if door else mix(C, lin('#c8702e'), .42); peb = np.maximum(stars(P, 62, seed + 85, .34), .7 * stars(P, 96, seed + 86, .40)) * ss(u, .60, .45); C = C * (1 + .12 * peb)[..., None]; C = mix(C, lin('#b86a38'), .34 * ss(np.abs(y - .012), .030, .004) * ss(h, 1.1, .5)); return glaze(C * .94, .40 + .4 * ss(f, -.3, .4) - .3 * np.clip(g1, 0, 1)), (.0008 * m + .0002 * g1 + .0003 * g2 + .0013 * peb) * ss(u, .02, .15)
        ends = np.maximum(ss(u, .13, .08), ss(u, .87, .92)); C = mix(C, lin('#f2e2d0'), .8 * np.maximum(ss(np.abs(np.cos(v * 2 * np.pi)), .50, .74), np.maximum(ss(u, .24, .13), ss(u, .76, .87)))); C = mix(C, lin('#5e1c12'), .9 * np.maximum(top, ends)); return glaze(C, .45 + .4 * ss(f, -.3, .4)), .0010 * m - .0025 * top
    if part == 'breast':      # the underside: a tan shield under the mouth and one plate for every pair of legs, dark red seams between, paler and yellower toward the belly
        x, y, z = P[..., 0], np.abs(P[..., 1]), P[..., 2] + .545 - s.r['breast'].get('chin', .545); C = mix(lin('#b98a64'), lin('#d3b190'), np.clip(.5 + .8 * n + .3 * m, 0, 1)); C = mix(C, lin('#a4603a'), .35 * ss(n - m, .1, .8)); line = np.abs(y - .020 - 1.25 * np.clip(.545 - z, 0, 1)) / 1.5 + 9. * ((x < .22) | (y > .185)); line = np.minimum(line, np.abs(z - .388 - .25 * y ** 2) + 9. * ((x < .22) | (y > .19))); line = np.minimum(line, y + 9. * ((x < .22) | (z > .388))); C = mix(C, lin('#f1dcb8'), .7 * ss(x, .22, .26) * ss(y - .020 - 1.25 * np.clip(.545 - z, 0, 1), .0, -.03) * ss(z, .385, .40)); C = mix(C, lin('#b06a38'), .55 * ss(x, .22, .26) * ss(y - .020 - 1.25 * np.clip(.545 - z, 0, 1), .0, .03) * ss(z, .385, .40))
        for a_ in (.17, .02, -.14): line = np.minimum(line, np.abs(x - a_ + .25 * (y - .10)) + 9. * ((y < .085) | (z > .47)))
        line = np.minimum(line, np.abs(y - .085) + 9. * ((x > .24) | (z > .47))); k = line + .002 * m; C = mix(C, lin('#a04a22'), .55 * ss(k, .022, .006)); C = mix(C, lin('#4a100c'), .92 * ss(k, .0085, .0050)); return shell(C, .6), -.0025 * ss(k, .010, .003) + .0004 * f
    if part == 'polyp':      # clear flesh with folds inside, a breath of gold deep in it, whiter at its foot where the claw pinches
        st = .5 + .5 * np.sin(v * 2 * np.pi * 12 + 1.5 * n); C = mix(lin('#c2cad6'), lin('#eeeff2'), .55 * st); C = mix(C, BONE, .6 * ss(u, .22, .05)); return mix(clear_(), C, np.clip(.34 + .16 * st + .12 * ss(m, .0, .6) + .50 * ss(u, .46, .30) + .20 * ss(u, .80, .98), 0, 1)), .0015 * st
    if part == 'finger':      # a petal of milky jelly, bluish where it is thin, whiter where it leaves the disc, its hollow showing as a paler core; its bright rim is the light's work (fish/shell_hair.gdshader)
        core_ = ss(np.abs(np.cos(v * 2 * np.pi)) + .25 * m, .35, .75) * ss(u, .02, .2) * ss(u, .97, .75); C = mix(lin('#9fb6bc'), lin('#cfd6d8'), ss(u, .55, .9)); C = mix(C, lin('#80858f'), .72 * ss(u, .42, .06)); C = mix(C, lin('#dadce1'), .42 * core_); C = mix(C, lin('#eef0f2'), .5 * ss(u + .04 * m, .84, .99)); sp = stars(P, 38, seed + 8, .12) * ss(u, .95, .6); film = np.clip(.10 + .30 * ss(u, .30, .0) + .10 * core_ + .10 * ss(m, .0, .7) + .50 * ss(u, .80, .98) + .3 * sp, 0, 1); return mix(clear_(), C, film), .0008 * core_ + .001 * sp
    if part == 'hair': return mix(clear_(), lin('#e6dcc6'), .62), 0 * u
    if part == 'feeler': return mix(lin('#8fa3b0'), lin('#c4d2d8'), np.clip(.5 + .5 * m + .4 * ss(np.abs(np.cos(v * 2 * np.pi)), .8, 1.), 0, 1)), 0 * u
    if part == 'whip': return mix(lin('#4a1210'), lin('#8a3020'), .5 * ss(np.sin(u * 40), .3, .8)), 0 * u
    return mix(BONE, EMBER, np.clip(.4 + .4 * n, 0, 1)), 0 * u


# ---- the banded coral shrimp: glass white, with broad bands of red the whole animal shares; blue where the hips begin
PEARL, MILK, CRIMSON, OXBLOOD, SCARLET, BLUE, LILAC = (lin(h) for h in ('#a8a7b6', '#9c95a8', '#8a0a18', '#3c0412', '#b82c18', '#1c2f9a', '#9080b4'))
def _bands(t, at, w=.0):
    """how deep t lies inside the nearest of the bands [(from, to), ..], below 0 outside"""
    return np.max(np.stack([np.minimum(t - a, b - t) for a, b in at]), 0) + w
def stenopus_hispidus(part, P, u, v, o):
    """everything is clear or milk white; red crosses head, tail and the great claws in bands, dark in the middle, scarlet where they fray into single stars. Read off photographs 289977284, 255848236, 731248601"""
    n = noise(P * 3.2, 81); m = noise(P * 9, 82); f = noise(P * 34, 83); b = across(v); q = np.abs(b); inner = v > .5; seed = o['seed']; g = o.get('glass'); clear_ = lambda k=0.: np.full(P.shape, float(g if g is not None else .55)); long = max(o['span'][1] - o['span'][0], .05) if 'span' in o else 0.
    def milk(k):      # the shell's own white: little mirrors, thicker here and thinner there; k = how much of it lies here
        cell, own = mosaic(P, 40, seed + 60); vein = np.exp(-(noise(P * A([5., 8., 8.]), seed + 86) / .055) ** 2); W = PEARL * (1 - .12 * ss(cell, .35, .0) - .12 * own - .07 * ss(m, .1, .8))[..., None]; W = mix(W, LILAC, np.clip(.30 * ss(n, .0, .7) + .26 * vein, 0, 1)); W = mix(W, CREAM * .8, .22 * ss(noise(P * 2.2, seed + 87), .1, .6)); k = np.asarray(k) * (1 - .22 * ss(m, .15, .7) - .16 * vein); return mix(clear_(), W, np.clip(k, 0, 1))      # (thinner along its threads and in clouds: there one looks into it)
    def banded(C, d, scale=1.):      # d = depth in a band (units); its edge breaks up into stars
        d = d + (.022 * noise(P * 11, seed + 84) + .012 * noise(P * 34, seed + 85)) * scale; R, h = enamel(P, seed, OXBLOOD, CRIMSON, lin('#a4141a'), SCARLET, 42., None); R = mix(R, OXBLOOD, .88 * ss(d, .025 * scale, .09 * scale) * ss(n + .4 * m, -.65, .3)); R = mix(R, SCARLET, .55 * ss(d, .026 * scale, .0)); loose = np.maximum(.95 * stars(P, 40, seed + 5, .42 * ss(d, -.07 * scale, .0)), .85 * stars(P, 70, seed + 6, .46 * ss(d, -.045 * scale, .0))); C = mix(C, SCARLET, .25 * ss(d, -.04 * scale, .0)); K = np.clip(.98 * ss(d, -.006, .008) + .8 * loose, 0, 1); return mix(C, R, K), h * K
    if part in ('carapace', 'ring', 'core', 'brow'):      # one tune from brow to tail: k = 0 at the hind edge of the back shell, forward positive
        x = P[..., 0]; s = o.get('shrimp'); i = o.get('i', -1); k = lerp(*o['at'], u) if part == 'ring' else -x
        d = _bands(x, [(.70, 1.3)]) - .16 * ss(q, .55, 1.) if part != 'ring' else _bands(k, [(1.55, 3.05), (4.55, 5.75)]) * .30 - .05 * ss(q, .7, 1.); white = ss(x + .04 * n, .40, .52) if part != 'ring' else ss(k, 3.0, 3.2); film = .05 + .10 * ss(m, .1, .7) + .70 * white * ss(q, 1.02, .72) * (.80 + .20 * ss(n, -.5, .3)); C = milk(film); C = mix(C, lin('#d9c06a'), .30 * ss(np.abs(x - .30), .22, .05) * ss(q, .25, .6) * (part == 'carapace')); C, h = banded(C, d)
        C = mix(C, BLUE, .85 * ss(P[..., 2] + .05 * n, .84, .70) * ss(np.abs(x - .22), .40, .22) * (part == 'carapace')); hem = np.exp(-((1 - q) / .028) ** 2); C = mix(C, PEARL, .5 * hem * (d < 0)); C = mix(C, CREAM, .35 * stars(P, 30, seed + 9, .10) * (d < -.02))
        if part == 'ring': rim_ = np.exp(-((1 - u) / .024) ** 2); C = mix(C, mix(C, PEARL, .55), .45 * rim_); C = C * (1 - .40 * np.exp(-((1 - u - .050) / .016) ** 2))[..., None]; under = np.where(u > o['lap'][0], np.exp(-np.maximum(u - o['lap'][0], 0) / .055), 1.) + np.where(u < o['lap'][1], np.exp(-np.maximum(o['lap'][1] - u, 0) / .055), 1.); C = C * mix(np.ones(3), A([.46, .33, .36]), np.clip(under, 0, 1) * .7); h = h + .0045 * rim_
        return np.where(inner[..., None], C * .6, C) if part in ('carapace', 'ring') else C, h * (~inner if part in ('carapace', 'ring') else 1) + .0006 * f
    if part == 'rostrum': C = milk(.75); return banded(C, .10 * ss(u, .42, .30) - .02)
    if part in ('fan', 'telson'):      # red at the root, then white, a clear hem
        C = milk(.80 * ss(np.maximum(u, .93 * q ** .5 * ss(u, .2, .4)), .975, .93)); C, h = banded(C, .30 * (np.where(u < .5, .24 - u, -(np.abs(u - .72) - .07)) if part == 'fan' else .16 - np.abs(u - .30 + .25 * q))); ray = np.sin(b * 28 + 2 * n) * ss(u, .10, .35); return C * (1 - .16 * ss(ray, -.4, -1.))[..., None], h * .6 + .003 * ray
    if part == 'eye': q3 = unit(P - o['c']); ax = A(o['ax']); g_ = ss(u, o['edge'] - .012, o['edge'] + .012); C, h = banded(milk(.8), .05 - np.abs(u - .35) * .3, .4); C = mix(C, OXBLOOD, .8 * np.exp(-((u - o['edge'] + .02) / .018) ** 2)); return mix(C, facets(q3, ax, lin('#120e16'), lin('#463c42'), lin('#08060c'), lin('#a49a9e')), g_), 0 * u
    if part == 'whip': w = u * o['long']; r = np.sin(w * 100); C = mix(clear_(), PEARL, .74 + .26 * ss(r, -.7, -.2)); return mix(C, lin('#d2805c'), .55 * ss(u, .06, .01)), .0016 * r
    if part == 'limb':
        t = np.cos((v - .25) * 2 * np.pi); j = np.exp(-((1 - u) / .045) ** 2) + np.exp(-(u / .035) ** 2)
        if o['key'] == 'claw':      # the great arms: a clear orange root, then white with a red band across every piece, white fingers with a scarlet root
            C = milk(.94 if o['j'] > 0 else .25 + .7 * ss(u, .45, .7)); C = mix(C, lin('#c9702c'), .35 * (o['j'] == 0) * ss(u, .6, .2)); at = {-1: [(-9., -8.)], 0: [(.66, .93)], 1: [(.30, .74)], 2: [(-.2, .12), (.42, .80)], 3: [(.04, .30)]}[o['j']]; L = {0: .95, 1: .87, 2: .85, 3: .5}.get(o['j'], 1.); C, h = banded(C, _bands(u, at) * L); C = mix(C, BLUE, .8 * (o['j'] == -1)); return C, h + .002 * f
        C = milk(.08 + .16 * ss(n, -.2, .6)); C = mix(C, LILAC, .16 * ss(t, .2, -.8)); C = mix(C, PEARL, .45 * np.clip(j, 0, 1)); C = mix(C, BLUE, .85 * (o['j'] == -1) * ss(u, .1, .4)); C = mix(C, lin('#c9702c'), .30 * (o['j'] == 0) * ss(u, .75, .1)); C = mix(C, CRIMSON, .5 * stars(P, 30, seed + 12, .12)); return C, .0006 * f
    if part in ('feeler', 'horn', 'scale', 'palp'): C = milk(.18 + .22 * ss(n, -.3, .5)); C = mix(C, lin('#d2805c'), .30 * ss(np.exp(-((1 - u) / .10) ** 2), .1, .9)); C = mix(C, CRIMSON, .6 * stars(P, 26, seed + 13, .16)); return C, .0008 * f
    if part == 'hair': return mix(clear_(), PEARL, .7), 0 * u
    return milk(.40 + .3 * ss(u, .5, 1.)), .0016 * np.sin(b * 14)      # swimmerets
def inside_stenopus_hispidus(X, Z, s):
    """through its glass shell: a yellow and red liver in the chest, a dark stomach behind the brow, pale gills, rosy muscle in slanting bundles down the tail, the gut's dark line over it"""
    from scipy.ndimage import gaussian_filter as g
    P = np.stack([X, 0 * X, Z], -1); n = noise(P * 3, 91); m = noise(P * 8, 92); C = np.ones(X.shape + (3,)) * lin('#b59a90'); w = np.zeros(X.shape); tail = ss(X, .06, -.06)
    def lay(c, k, width): nonlocal C, w; t = ss(k, .0, .35); C = mix(C, c, t); w = np.where(k > 0, np.maximum(w * (1 - t), width * np.sqrt(np.clip(1 - (1 - np.clip(k, 0, 1)) ** 2, 0, 1))), w)
    ball = lambda a, c, r, q, tilt=0.: 1 - np.hypot((X - a + tilt * (Z - c)) / r, (Z - c) / q) + .16 * n + .10 * m
    band = np.sin((X + .55 * np.abs(Z - 1.0) + .02 * n) * 34); lay(mix(lin('#bb8f88'), lin('#6e4450'), .85 * ss(band, -.1, -1.)), np.clip((Z - np.interp(X, [-1.6, -.8, 0.], [.72, .74, .76])) / .10, 0, 1) * tail, .27); lay(lin('#3a2030'), (1 - np.abs(Z - np.interp(X, [-1.6, -1.3, -.8, -.4, .1], [.88, 1.02, 1.22, 1.24, 1.18]) + .012 * m) / .022) * tail * 1.4, .05)
    lay(mix(lin('#c8a23a'), lin('#b0522a'), ss(X + .3 * n, .30, .05)), ball(.32, 1.02, .28, .17, .3) * 1.5, .30); lay(lin('#2c1010'), ball(.62, 1.10, .12, .12) * 1.4, .24)
    w0 = np.arctan2(X - .30, Z - .36); r0 = np.hypot(X - .30, Z - .36); comb = np.sin(w0 * 40 + 6 * (r0 - .4) + 1.2 * n); k = np.clip(1.25 * (1 - ((r0 - .42) / .10) ** 2), 0, 1) * ss(np.abs(w0), .70, .30); lay(mix(lin('#a08a98'), lin('#ece2e4'), ss(comb, -.8, .9)), k * (.45 + .55 * ss(comb, -.9, .2)), .30)
    px = X.shape[1] / (X[0, -1] - X[0, 0]); return np.clip(np.stack([g(C[..., i], .010 * px) for i in range(3)], -1), 0, 1), g(w, .012 * px)


# ---- the clear cleaner shrimp: a body of glass that is seen by its marks alone. Every mark is where photograph 171934243 has it (side view, pixels, as the record's outline), laid on to the drawn shell and mirrored a little off;
# its edge is grown: it wanders with the animal's noise and breaks up into single pigment cells. r = rust, w = a small white mirror, c = crimson; then half length, half width in pixels, slant in degrees
RUST, EMBER, CARMINE, DARKRED, MIRROR, FROST = (lin(h) for h in ('#7a2c10', '#9c4214', '#6c0a12', '#340408', '#f1f3f5', '#b9c6d8'))
GLASSMARKS = """r480,480,13,11,0 r532,524,16,13,20 r450,503,12,10,40 r457,558,12,10,0 r417,522,17,13,60 r502,500,11,9,0 r600,522,18,11,10 r546,570,20,11,-25 r516,610,16,13,0 r598,628,19,14,80 r464,618,11,9,0 r492,630,10,9,0 r414,576,11,9,0 r612,573,20,11,20
 w538,497,10,9,0 w488,581,14,12,0 w561,612,14,15,0 w571,568,9,9,0 w516,449,10,12,0 w625,546,12,11,0 w430,490,9,8,0 w441,522,8,7,0 w563,472,9,6,20 w410,550,10,8,0 w600,541,8,7,0 w590,690,13,12,0 r560,662,13,10,0
 r668,584,18,15,0 r718,551,22,12,-15 r718,601,15,12,-20 r801,545,19,16,40 r678,521,16,10,0 r822,594,10,9,0 r796,497,30,9,-18 r650,645,14,11,0 r738,519,14,9,0 r762,578,12,10,0
 w768,533,15,12,0 w662,510,13,6,0 w757,494,13,6,-15 w729,517,9,8,0 w808,641,11,10,0 w765,614,12,13,0 w676,653,16,12,-20 w702,628,8,8,0
 r648,676,20,17,0 r690,684,16,11,0 r738,691,18,13,20 r800,694,20,14,-20 r833,661,20,17,0 w675,705,12,8,0 w770,707,10,9,0 w716,662,9,8,0
 c952,476,34,25,-42 w916,458,32,13,-32 c914,560,72,14,-62 c932,584,60,13,-60 r892,700,26,14,-55 w922,714,11,12,0 c955,745,24,17,20
 c1022,626,21,18,40 c994,662,28,11,55 w996,771,27,23,20 c1066,744,25,20,50 c1052,836,45,17,58 w1140,917,26,21,20 c1186,915,30,24,80 c1160,952,26,16,40"""
def _marks(s):
    """the marks as places on the skin: (kind, middle, along, across, half length, half width), for both sides"""
    if hasattr(s, 'marks'): return s.marks
    u, b = np.meshgrid(np.linspace(0, 1, 60), np.linspace(0, 1, 90), indexing='ij'); S = np.concatenate([q(u, b).reshape(-1, 3) for q in s.plates]); g = np.random.default_rng(s.seed + 5); L = []
    for w in GLASSMARKS.split():
        x, y, a, c, t = map(float, w[1:].split(',')); p = s.at([x, y]); i = np.argmin(np.hypot(S[:, 0] - p[0], S[:, 2] - p[1])); e = s.at([x + np.cos(np.deg2rad(t)), y + np.sin(np.deg2rad(t))]) - p; e = unit(A([e[0], 0, e[1]]))
        for sd in (1, -1):
            j = i if sd * S[i, 1] >= 0 else i; q = S[j] * [1, sd * np.sign(S[j, 1] or 1), 1]; ridge = abs(q[1]) < .05
            if ridge and sd < 0: continue
            k = np.exp(g.normal(0, .30 if a < 25 else .06)) if w[0] == 'r' else 1. if sd > 0 else np.exp(g.normal(0, .16)); q = q + (0 if sd > 0 or a > 30 else g.normal(0, .018, 3)); L.append((w[0], q, e, a / s.k * k, c / s.k * k))
    s.marks = L; return L
def urocaridella_antonbruunii(part, P, u, v, o):
    n = noise(P * 3.2, 101); m = noise(P * 9, 102); f = noise(P * 34, 103); b = across(v); q = np.abs(b); inner = v > .5; seed = o['seed']; g = o.get('glass'); clear_ = lambda: np.full(P.shape, float(g if g is not None else .55)); z = 0 * u
    def glass(k=.04, c=FROST): return mix(clear_(), c, np.clip(k * (1 + .8 * n), 0, 1))
    def mirror(): cell, own = mosaic(P, 46, seed + 60); return MIRROR * (1 - .10 * ss(cell, .35, .0) - .10 * own)[..., None]
    def pigment(kind, d):      # d = how deep inside its mark: dark and dense in the middle, glowing where it thins out
        cell, own = mosaic(P, 52, seed + 40); deep, mid, light = {'r': (lin('#5c1a08'), RUST, EMBER), 'c': (DARKRED, CARMINE, lin('#92201a'))}[kind]; C = mix(mid, deep, ss(d, .15, .75) * (.55 + .3 * n)); C = mix(C, light, .85 * ss(d, .30, .0)); return C * (1 - .16 * ss(cell, .3, .0))[..., None]
    def wear(C, h, kind, d, soft=.045):
        if kind == 'w': k = ss(d + .10 * m, -.02, .05); C = mix(C, mirror(), k); return C, h * (1 - k) + .006 * np.sqrt(np.clip(d, 0, 1)) * k
        d = d + .20 * noise(P * 13, seed + 84) + .10 * noise(P * 34, seed + 85); loose = np.maximum(stars(P, 40, seed + 5, .42 * ss(d, -.55, .0)), stars(P, 72, seed + 6, .44 * ss(d, -.35, .0))) * .85; C = mix(C, EMBER if kind == 'r' else CARMINE, .26 * ss(d, -.40, .05)); cell, own = mosaic(P, 58, seed + 41); k = ss(d + .62 * (own - .5), -.04, .14) * lerp(.80, .97, ss(d, .0, .5)) * lerp(.72, 1., ss(cell + 1.6 * ss(d, .1, .6), .02, .30)); return mix(C, pigment(kind, np.clip(d + .25 * (own - .5), 0, 1)), np.clip(np.maximum(k, loose), 0, 1)), h      # (its edge is not cut: it frays into the single pigment cells it is made of, each of them wide open or shut)
    if part in ('carapace', 'ring', 'core', 'brow'):
        head = ss(P[..., 0], .15, .95) * (part != 'ring'); C = glass(.012 + .20 * head * ss(m, -.6, .7), mix(lin('#c4d2e8'), lin('#e2ac94'), .85 * head)); h = .0005 * f; C = mix(C, MIRROR, .95 * np.maximum(stars(P, 30, seed + 9, .13), stars(P, 13, seed + 10, .30 - .10 * (part == 'ring'))))
        if part == 'core': return C, h
        M = _marks(o['shrimp']); X = P.reshape(-1, 3); lo, hi = X.min(0), X.max(0)
        for kind in 'rcw':
            d = np.full(len(X), -9., np.float32)
            for K, p, e, a, c in M:
                if K != kind or (p + a + .1 < lo).any() or (p - a - .1 > hi).any(): continue
                i = np.nonzero((np.abs(X - p) < a + .1).all(-1))[0]; D = X[i] - p; t = D @ e; d[i] = np.maximum(d[i], (1 - np.sqrt((t / a) ** 2 + (D ** 2).sum(-1) / c ** 2 - (t / c) ** 2 + 1e-9)) * min(a, c) / .055)
            C, h = wear(C, h, kind, d.reshape(P.shape[:-1]))
        hem = np.exp(-((1 - q) / .026) ** 2); C = mix(C, lin('#dfe8f2'), .55 * hem)
        rim_ = np.exp(-((1 - u) / .013) ** 2); C = mix(C, lin('#dfe8f2'), np.clip(.90 * rim_ + .20 * np.exp(-((1 - u) / .06) ** 2), 0, 1) * (part in ('ring', 'carapace')))      # every plate ends in a bright lip over the next one
        if part == 'ring': h = h + .0045 * rim_
        return (C, h * ~inner) if part in ('carapace', 'ring') else (C, h)
    if part == 'organ':
        w = o['what']; pic = {'gut': (lin('#6e3010'), .98), 'liver': (lin('#d08a62'), .50), 'stomach': (lin('#5a2418'), .85), 'heart': (lin('#e8c4bc'), .60), 'muscle': (lin('#c9d3e4'), .13)}[w]; c = pic[0] * (1 + .25 * m)[..., None]
        if w == 'liver': c = mix(c, lin('#a8662e'), .7 * ss(np.sin(P[..., 0] * 46 + 5 * n) * .5 + .5 * m, .1, .7) * ss(P[..., 2], 2.56, 2.44)); c = mix(c, lin('#c9b04a'), .4 * ss(n, .1, .6))
        if w == 'gut': return mix(clear_(), mix(c, lin('#3a1808'), .6 * ss(np.sin(u * 95 + 4 * n) + m, .2, .9)), .60 + .38 * ss(np.sin(u * 95 + 4 * n) + 1.2 * m, -.3, .8)), z      # (what it ate lies in it in lumps)
        if w == 'muscle':
            seam = np.sin((P[..., 0] * .80 + .55 * (P[..., 2] - 2.4) + .03 * n) * 30);
            J = A([s_[1] for s_ in (o['shrimp'].B['a%d' % i] for i in range(1, 7))] + [o['shrimp'].B['tail'][1]])[:, [0, 2]]; gap = 0 * u
            for i in range(7): way = unit(J[min(i + 1, 6)] - J[max(i - 1, 0)]); gap = np.maximum(gap, np.exp(-((((P[..., [0, 2]] - J[i]) @ way) + .02 * n) / .028) ** 2) * (np.linalg.norm(P[..., [0, 2]] - J[i], axis=-1) < .5))
            k = (.20 + .24 * ss(seam, .45, 1.) + .08 * ss(np.sin(P[..., 2] * 70 + 6 * m), .3, 1.)) * (1 - .85 * gap); return mix(clear_(), mix(c, lin('#e8bca8'), .6 * ss(n, -.2, .6)), k * (1 + .4 * m)), z      # one milky block a ring, a clear gap at each joint; slanting seams and long threads in it
        return mix(clear_(), c, pic[1] * (1 + .2 * n)), z
    def bands(t, W, R=None, kind='c', C=None, h=None, w=.10):      # rings along a limb: white mirrors W, red between them or only in R
        C = glass(.10) if C is None else C; h = .0004 * f if h is None else h
        if R is not None: C, h = wear(C, h, kind, _bands(t, R) / .018)
        else:      # stained glass: the red lies in it like smoke in streaks, and leaves a clear breath beside every white mirror
            far = -_bands(t + .006 * m, W) if W else .1 + 0 * t; long_ = noise(np.stack([t * 5, np.cos(v * 2 * np.pi) * .9, np.sin(v * 2 * np.pi) * .9 + seed], -1), seed + 31); C = mix(C, pigment(kind, np.clip(.60 + .5 * long_, 0, 1)), np.clip((.86 if kind == 'r' else .74) + .26 * long_ + .10 * n, .50, .98) * ss(far + .004 * m, .004, .020))
        if not W: return C, h
        ring = [np.minimum(t + .006 * m - a, e - t - .006 * m) / .020 - (1.3 * ss(np.cos(2 * np.pi * v + 2.1 * i), -.1, .6) if i % 2 and e - a < .06 else 0) for i, (a, e) in enumerate(W)]; return wear(C, h, 'w', np.max(np.stack(ring), 0))      # (every other small one is a dab on one side, not a ring: a barber's pole they are not)
    if part == 'rostrum':      # a clear blade; along its middle a red rib with white mirrors, the tip white
        d = 1 - np.abs(b + .10) / lerp(.30, .75, ss(u, .25, .65)); C, h = wear(glass(.10), z, 'c', d * 1.4 * ss(u, .02, .10) + .3 * ss(u, .5, .7)); return wear(C, h, 'w', np.minimum(_bands(u + .01 * m, [(.13, .17), (.23, .275), (.36, .42), (.53, .60), (.70, .78), (.89, 1.1)]) / .018, 1.6 * (.9 - np.abs(b + .05))))
    if part in ('fan', 'telson'):
        if o.get('root'): return wear(glass(.1), z, 'c', .8 + z)
        ray = np.sin(b * 28 + 2 * n) * ss(u, .10, .35); C = mix(glass(.06), FROST, .16 * ss(ray, .2, 1.)); side_ = b * o.get('sd', 1); out = o.get('outer')
        C, h = wear(C, z, 'c', np.maximum((.15 - u + .06 * n) / .06, (1 - np.hypot((u - .74) / .13, (side_ - (.35 if out else 0)) / (.50 if out else .42))) * 2.0)); C, h = wear(C, h, 'w', (1 - np.hypot((u - .46) / .15, (side_ - (.40 if out else 0)) / (.46 if out else .36))) * 2.2); hem = ss(np.maximum(u, .93 * q ** .5 * ss(u, .2, .4)), .94, .985); return mix(C, glass(.12), .7 * hem), h * .6 + .003 * ray
    if part == 'eye':
        q3 = unit(P - o['c']); ax = A(o['ax']); g_ = ss(u, o['edge'] - .012, o['edge'] + .012); C, h = wear(glass(.25), z, 'r', .16 - np.abs(u - .16) * 3); C, h = wear(C, h, 'w', (.055 - np.abs(u - .34)) / .03); return mix(C, facets(q3, ax, lin('#33220e'), lin('#94703a'), lin('#160e04'), lin('#d0be94')), g_), h * (1 - g_)
    if part == 'whip': w = u * o['long']; r = np.sin(w * 60); C = mix(clear_(), lin('#8a3a22'), .80 - .25 * ss(u, .5, 1.)); C = mix(C, MIRROR, .92 * ss(np.sin(w * 26 + 2.2 * noise(np.stack([w * 3, 0 * w, 0 * w], -1), 104)), .62, .86)); return C, .0014 * r
    if part == 'limb':
        key, j = o['key'], o['j']; s = lerp(*o['span'], u); t = np.cos((v - .25) * 2 * np.pi)
        W = {'pick': [(.03, .05), (.12, .17), (.235, .255), (.31, .35), (.455, .575), (.885, 1.2)], 'claw': [(.05, .08), (.17, .23), (.30, .325), (.42, .47), (.61, .69), (.90, 1.2)], 'jaw': [(.10, .20), (.36, .48), (.66, .80)], 'leg1': [(.05, .085), (.19, .215), (.34, .40), (.555, .58), (.64, .69)], 'leg2': [(.07, .11), (.26, .285), (.37, .42), (.60, .625)], 'leg3': [(.06, .085), (.17, .215), (.33, .35), (.48, .54), (.72, .74)]}.get(key, [(.3, .4)])
        if j == -1: return bands(u, [(.70, .84)], R=[(.40, .58)], kind='r')      # (hips and shoulders are clear: a row of red beads they are not)
        C, h = bands(s, W, kind='c' if key in ('pick', 'claw') and s.mean() > .55 else 'r')
        if key[:3] == 'leg': thin_ = .42 * ss(s, .45, .75) + .10; C = mix(C, glass(.12), thin_ * ss(np.abs(_bands(s, W)), .0, .01) * .8); C = mix(C, MIRROR, .7 * stars(P, 36, seed + 14, .22) * ss(s, .55, .7))      # its lower half is dusted with fine mirrors
        return mix(C, C * .7, .5 * ss(t, .1, -.9)), h
    if part in ('feeler', 'horn'): return bands(u, [(.10, .24), (.62, .78)], kind='c' if part == 'feeler' else 'r')
    if part == 'scale': C, h = wear(glass(.05), z, 'r', (.13 - np.abs(b * o.get('sd', 1) + .62)) / .06 * ss(u, .1, .2)); C, h = wear(C, h, 'w', 1.4 - 1.9 * np.hypot((u - .30) / .08, (b * o.get('sd', 1) + .60) / .22)); return mix(C, FROST, .20 * ss(q, .85, 1.)), h + .0016 * np.sin(b * 16)
    if part == 'palp': return bands(u, [(.30, .48), (.74, .86)], kind='r')
    if part == 'hair': return mix(clear_(), lin('#c8a89c'), .45), z
    C, h = wear(glass(.07), z, 'r', (.20 - np.abs(b)) / .12 * ss(u, .02, .1) * ss(u, .62, .30) - .15); return C, h + .0014 * np.sin(b * 14)      # swimmerets
def inside_urocaridella_antonbruunii(X, Z, s):
    """little: a rosy haze where the stomach and the pale liver lie behind the eyes, the gut's fine line, muscle so clear that only its slanting seams show"""
    from scipy.ndimage import gaussian_filter as g
    P = np.stack([X, 0 * X, Z], -1); n = noise(P * 3, 111); m = noise(P * 8, 112); C = np.ones(X.shape + (3,)) * lin('#b8c0cc'); w = np.zeros(X.shape); tail = ss(X, .06, -.10)
    def lay(c, k, width): nonlocal C, w; t = ss(k, .0, .35); C = mix(C, c, t); w = np.where(k > 0, np.maximum(w * (1 - t), width * np.sqrt(np.clip(1 - (1 - np.clip(k, 0, 1)) ** 2, 0, 1))), w)
    ball = lambda a, c, r, q, tilt=0.: 1 - np.hypot((X - a + tilt * (Z - c)) / r, (Z - c) / q) + .16 * n + .10 * m
    seam = ss(np.sin((X * .8 + .5 * (Z - 2.4) + .02 * n) * 40), .86, 1.); lay(lin('#cfd6e2'), (.35 * seam) * tail, .05)
    lay(lin('#d8b8a4'), ball(.55, 2.62, .34, .26, -.3) * .9, .20); lay(lin('#a8783e'), ball(.36, 2.52, .20, .13, .2) * 1.3, .17); lay(lin('#3a1a14'), ball(.74, 2.78, .09, .09) * 1.4, .14); lay(lin('#e6cfc8'), ball(.12, 2.62, .10, .08) * 1.6, .10)
    c = np.interp(X, [-1.9, -1.55, -1.30, -1.05, -.6, -.2, .15], [1.45, 1.95, 2.45, 2.72, 2.66, 2.58, 2.58]); lay(lin('#5a3222'), (1 - np.abs(Z - c + .010 * m) / .022) * tail * 1.3, .035)
    px = X.shape[1] / (X[0, -1] - X[0, 0]); return np.clip(np.stack([g(C[..., i], .010 * px) for i in range(3)], -1), 0, 1), g(w, .012 * px)


# ---- the porcelain crab of the anemones: white like china, cream in the hollows, with drops of deep red that begin as fine dots at every root and grow wide and few where the shell is broad
CHINA, IVY, STRAW, BLOOD, CHERRY, ROSEWHITE = (lin(h) for h in ('#b6acaa', '#948aa0', '#cda874', '#5e0612', '#a31426', '#c09896'))
def neopetrolisthes_maculatus(part, P, u, v, o):
    """read off photographs 235188295 and 243652515 (from above), 255452780 (side), 766185639 (face), 263061009 (open fans)"""
    s, seed = o['shrimp'], o['seed']; n = noise(P * 4, seed + 20); m = noise(P * 11, seed + 21); f = noise(P * 40, seed + 22); g = o.get('glass'); a = np.cos((v - .25) * 2 * np.pi); b = across(v); q = np.abs(b)
    dull = np.ones(P.shape[:-1])
    def china(cream=0., low=0.):      # white shell that has lived: a pavement one hardly sees, fine pits with a grey floor, straw and rust where it is old, lilac in its own shade
        nonlocal dull
        cell, own = mosaic(P, 38, seed + 60); C = mix(CHINA, STRAW, np.clip(.06 + .50 * ss(n + .6 * m, .0, .8) + cream, 0, 1)); C = mix(C, IVY, np.clip(.34 * ss(n, .1, -.6) + low, 0, 1)); pit = np.maximum(stars(P, 44, seed + 61, .17), .8 * stars(P, 27, seed + 62, .13)); old = ss(noise(P * 7, seed + 63) + .4 * f, .18, .60); C = mix(C, lin('#9c7a52'), .26 * old); flow = noise(np.stack([P[..., 0] * 5 + 2 * n, P[..., 1] * 5, P[..., 2] * 40], -1), seed + 64); C = C * (1 - .08 * ss(cell, .28, .0) - .12 * (own - .5) - .30 * pit + .06 * flow)[..., None]; dull = np.clip(.92 - .55 * old - .5 * pit - .30 * ss(m, .0, .6), 0, 1); return C, .0003 * flow - .0014 * pit - .0006 * old
    def drops(C, h, seeds, k=1.):      # each a pool of pigment: dark in its middle, clear cherry where it runs out, a breath of rose round it
        d, R, who = grown_spots(P, seeds, .016, .022, 9., seed + 3, .006); own = np.random.default_rng(seed + 91).random(len(seeds))[who]; d = d + .0016 * f + .003 * m; red, he = enamel(P, seed, lin('#4a0410'), lin('#7e0a1c'), lin('#a8182c'), CHERRY, 46.); red = mix(red, BLOOD, .75 * ss(d / R, .15, .8)); red = mix(red, lin('#b8243a'), .60 * ss(d, .012, .0)); C = mix(C, ROSEWHITE, .55 * k * ss(d, -.030, -.002)); C = mix(C, lin('#b04a50'), .8 * stars(P, 48, seed + 65, .30 * ss(d, -.020, .0))); on = ss(d + .0022 * noise(P * 70, seed + 66), -.0030, .0030); C = mix(C, red * (.85 + .3 * own)[..., None] * (1 - .35 * np.exp(-((d - .002) / .003) ** 2))[..., None], .96 * k * on); return C, h + .25 * he * on - .0012 * ss(d, -.002, .006)      # (sunk into the shell, not laid on it: a darker line where it begins)
    def dust(C, amount):      # the fine dots every spot begins as
        d = np.maximum(stars(P, 17, seed + 31, .34 * np.clip(amount, 0, 1) ** .5), stars(P, 30, seed + 32, .30 * np.clip(amount, 0, 1))); return mix(mix(C, ROSEWHITE, .40 * np.clip(amount, 0, 1)), mix(lin('#86101f'), BLOOD, .5 + .5 * n), .96 * np.clip(d * 1.2, 0, 1))
    if part == 'hull':
        Q = s.bare(u, v); x, y, z = Q[..., 0], np.abs(Q[..., 1]), Q[..., 2]; low = s.fields(Q)[3]; H = s.r['hull']; hem = H['belt'] + H['lip'][0] + H['lip'][2] * (Q[..., 1] / H['half']) ** 2; up = z - hem
        def size(P, u, v): X = s.bare(u, v); k = np.hypot(X[..., 0] / .52, X[..., 1] / .5); hm = H['belt'] + H['lip'][0] + H['lip'][2] * (X[..., 1] / H['half']) ** 2; return np.where((X[..., 2] - hm > .035) & (X[..., 0] < .40), lerp(.052, .021, ss(k, .45, .98)) * (.75 + .5 * ss(noise(P * 3, seed + 5), -.4, .5)), 0.)
        C, h = china(.22 * ss(x, .25, .42) + .10 * ss(up, .06, .01), .15 * ss(z, .50, .30)); wr = np.sin((up + .012 * n) * 330) * ss(y, .30, .46) * ss(up, .16, .10) * ss(up, .01, .03); C, h = drops(C, h, sown(s.shell, size, seed + 7, (0., 1.), 1.22)) if up.max() > 0 else (C, h); h = h + .0007 * wr; C = C * (1 - .05 * ss(wr, .2, -.9))[..., None]
        face = low & (x > .24); C = np.where(low[..., None], dust(C, .55 * ss(x, .10, .36) * ss(z, .26, .36)), C); C = mix(C, STRAW * .8, .5 * ss(x, .34, .44) * low * ss(y, .16, .04)); line = np.exp(-((up + .004) / .006) ** 2); C = C * (1 - .45 * line)[..., None]; C = mix(C, STRAW, .35 * np.exp(-((up - .012) / .008) ** 2)); return glaze(C, dull), h
    if part == 'shield':
        name = o['name']; edge = np.minimum(1 - q, np.minimum(u, 1 - u) * 2.2); up = v <= .5; C, h = china(.18 * ss(edge, .16, .02), .10 * ss(b, -.3, -1.))
        if up.mean() > .2 and name != 'clawe':
            mid = {'clawb': (.50, .02, .36, .66), 'clawc': (.33, .10, .26, .60)}.get(name, (.5, 0, .3, .6)); reach = lambda u, b: np.hypot((u - mid[0]) / mid[2], (b - mid[1]) / mid[3])
            C2, h2 = drops(C, h, sown(o['skin'], lambda P, u, v: np.where(reach(u, across(v)) < 1., lerp(.036, .022, ss(reach(u, across(v)), .3, 1.)), 0.), seed + 11 + len(name), (0., .5), 1.18)); C, h = np.where(up[..., None], C2, C), np.where(up, h2, h); C = mix(C, dust(C, .8 * ss(u, .22, .04)), 1. * (name == 'clawb'))
        C = mix(C, lin('#b98a4e'), .30 * ss(u, .86, 1.)); fold = np.sin(u * 46 + 2.2 * n) * ss(q, .55, .82) * ss(q, 1., .93) * up; brink = np.exp(-((q - .80) / .035) ** 2) * up; C = C * (1 - .07 * ss(fold, .2, -.9) - .10 * brink)[..., None]; C = mix(C, lin('#b08a5a'), .40 * ss(q + .06 * n, .84, .97)); C = mix(C, ROSEWHITE, .5 * ss(u, .14, .02)); return glaze(C, dull * (1 - .3 * ss(q, .8, .95))), h + .0022 * fold - .0050 * brink      # the rim is pleated, and a furrow sets it off
    if part == 'limb':
        j, key = o['j'], o['key']; C, h = china(.14 * ss(np.maximum(np.exp(-(u / .06) ** 2), np.exp(-((1 - u) / .06) ** 2)), .3, 1.), .22 * ss(a, -.2, -1.)); claw = key == 'claw'; C = dust(C, {-1: 1., 0: .95 * ss(u, .95, .62) if not claw else .95, 1: .15 * ss(u, .5, .1), 2: 0., 3: 0.}[j]); C = C * (1 - .30 * np.exp(-((u - .05) / .03) ** 2))[..., None]
        C = mix(C, ROSEWHITE * .92, .55 * ss(u, .82, .97) * (j < 3)); C = mix(C, lin('#b08a5a'), .35 * ss(a, .3, 1.) * ss(m, -.2, .5))
        if j == 3: C = mix(C, lin('#a8743c'), .75 * ss(u, .62, .90)); C = mix(C, lin('#3a2014'), .8 * ss(u, .90, .98))
        return glaze(C, dull), h + .0005 * f
    if part == 'knee': C, h = china(.3, .1); return glaze(mix(C, lin('#b0787a'), .55), .5), h + .0012 * np.sin(u * 40)
    if part == 'eye':
        q3 = unit(P - o['c']); ax = A(o['ax']); g_ = ss(u, o['edge'] - .02, o['edge'] + .02); C = dust(china(.2)[0], .6); C = mix(C, lin('#3a1a1c'), .8 * np.exp(-((u - o['edge'] + .02) / .018) ** 2)); return mix(C, facets(q3, ax, lin('#2a2c30'), lin('#6a7472'), lin('#141618'), lin('#b9bdb4')), g_), 0 * u
    if part == 'net': C, h = china(.38 + .2 * ss(m, .0, .6), .10); C = mix(C, lin('#b87a30'), .35 * np.exp(-((1 - u) / .10) ** 2)); return C, h
    if part == 'hair': return mix(np.full(P.shape, float(g if g is not None else .5)), lin('#c9b684'), .60), 0 * u
    if part == 'whip': w = u * o['long']; r_ = np.sin(w * 90); C = mix(np.full(P.shape, float(g if g is not None else .5)), mix(lin('#7a6a68'), lin('#b8aaa0'), ss(r_, -.5, .5)), .78); return C, .0012 * r_
    if part in ('feeler', 'horn'): C, h = china(.2, .2); return dust(C, .55), h
    if part == 'palp': C, h = china(.35); return dust(C, .5 * ss(u, .7, .2)), h
    return china(.1)
