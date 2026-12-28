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

RED, DEEP, ORANGE, WINE = (lin(h) for h in ('#9c0818', '#5c0212', '#cc4a1c', '#36020e'))
LIGHTRED = lin('#bc1a1c')
WHITE, CREAM = lin('#d6d8e0'), lin('#ecd2a8')
AMBER, HONEY, GLOW, OLIVE, SHADE = (lin(h) for h in ('#c98a34', '#e2b45c', '#b8541a', '#8a7a30', '#43201a'))

def lysmata_amboinensis(part, P, u, v, o):
    """the cleaner shrimp. Everything that is not red or white is clear golden flesh: glass 0 or 1 = the same skin over black and over white, what differs is clear"""
    n = noise(P * 3.2, 11); m = noise(P * 9, 12); f = noise(P * 34, 13); b = across(v); q = np.abs(b); inner = v > .5; seed = o['seed']; top = np.cos((v - .25) * 2 * np.pi)      # top = 1 on the upper side of a limb
    def clear(P, haze=.10, dots=.65):      # a breath of gold, pigment stars in two sizes, a glint of the silver ones
        g = o.get('glass'); C = np.full(P.shape, float(g)) if g is not None else np.broadcast_to(HONEY, P.shape); crowd = ss(noise(P * 2.2, 17), -.5, .6); C = mix(C, HONEY, haze * (1 + .6 * n)) if g is None else mix(C, HONEY, .16 * haze * (1 + .6 * n)); C = mix(C, ORANGE, .55 * dots * stars(P, 44, seed + 8, .15) * crowd); C = mix(C, RED, dots * 1.2 * stars(P, 24, seed, .17) * crowd); return mix(C, CREAM, .5 * dots * stars(P, 30, seed + 9, .10)), .0008 * f
    def red(P, low=None): return enamel(P, seed, DEEP, RED, LIGHTRED, ORANGE, 44., low)
    def white(P, edge):      # laid on in small mirrors: bright, a little blue where they thin out, rosy at the rim
        cell, own = mosaic(P, 44, seed + 60); C = WHITE * (1 - .10 * ss(cell, .35, .0) - .07 * own - .05 * ss(m, .1, .8))[..., None]; C = mix(C, lin('#b9cfe6'), .30 * ss(edge, .030, .012)); return mix(C, lin('#f0a49c'), .55 * ss(edge, .013, .002))
    def band(C, h, low, wide, P, along):
        """the back: a white line on the ridge, red down to `low` where it frays along the muscle fibres into single stars"""
        fray = .030 * noise(np.stack([along * 15, 0 * q + .3, np.sign(b)], -1), seed + 31) + .016 * noise(np.stack([along * 44, q * 3, np.sign(b)], -1), seed + 32) + .010 * m; d = low + .9 * fray - q; R, hr = red(P, ss(d, .16, .0)); R = mix(R, LIGHTRED, .40 * ss(d, .10, .26) * ss(q, .05, .20)); R = R * (1 + .10 * noise(np.stack([along * 70, q * 5, 0 * q], -1), seed + 33))[..., None]; loose = np.maximum(.95 * stars(P, 40, seed + 5, .40 * ss(d, -.085, -.005)), .85 * stars(P, 72, seed + 6, .46 * ss(d, -.055, .0)))
        C = mix(C, ORANGE, .38 * ss(d, -.060, .0)); K = np.clip(.98 * ss(d, -.008, .008) + .7 * loose, 0, 1); C = mix(C, R, K); e = wide + .010 * noise(np.stack([along * 12, np.sign(b), 0 * q], -1), seed + 34) + .006 * m - q; C = mix(C, WINE, .60 * np.exp(-((e + .010) / .009) ** 2)); k = ss(e, -.007, .006); return mix(C, white(P, e), k), h * (1 - .7 * K) + hr * K * (1 - k) + .0030 * k
    if part == 'carapace':
        x = P[..., 0]; C, h = clear(P); low = PchipInterpolator([0, .35, .7, .95, 1.1], [.385, .385, .375, .365, .35])(np.clip(x, 0, 1.1)); C, h = band(C, h, low, .044 + .022 * ss(x, .5, .02) + .012 * ss(x, .7, 1.), P, x); hem = np.exp(-((1 - q) / .022) ** 2); C = mix(C, CREAM, .45 * hem); return np.where(inner[..., None], C * .55, C), (h + .003 * hem) * ~inner
    if part == 'ring':
        i = o['i']; k = lerp(*o['at'], u); C, h = clear(P); low = PchipInterpolator([-.3, 0, 1, 2, 3, 4, 5, 5.6, 6.3], [.375, .375, .385, .44, .50, .59, .80, 1.15, 1.2])(np.clip(k, -.3, 6.3)); wide = .046 + .030 * ss(u, .15, .85) - .030 * ss(u, .95, 1.); T_ = ss(np.abs(k - 5.50 - .10 * q), .24, .10) * .36 * (i == 5); wide = np.where(k > 5.72, -.1, np.maximum(wide, T_ - .05)) if i == 5 else wide; C, h = band(C, h, low, wide, P, k)
        bundle = noise(np.stack([k * 9 + q * 7, q * 1.5, 0 * q + i], -1), seed + 35); C = mix(C, CREAM, .16 * ss(bundle, .1, .6) * ss(q, low, low + .10))      # muscle bundles seen on the slant
        rim_ = np.exp(-((1 - u) / .024) ** 2) * (i > 0); C = mix(C, mix(C, CREAM, .6), .55 * rim_ * ss(q, low - .02, low + .05) + .22 * rim_); C = C * (1 - .42 * np.exp(-((1 - u - .050) / .016) ** 2) * (i > 0))[..., None]; under = np.where(u > o['lap'][0], np.exp(-np.maximum(u - o['lap'][0], 0) / .055), 1.) + np.where(u < o['lap'][1], np.exp(-np.maximum(o['lap'][1] - u, 0) / .055), 1.); C = C * mix(np.ones(3), A([.44, .30, .30]), np.clip(under, 0, 1) * .8); hem = np.exp(-((1 - q) / .030) ** 2) * (i < 5); C = mix(C, CREAM, .5 * hem); h = h + .0045 * rim_ + .003 * hem; return np.where(inner[..., None], C * .55, C), h * ~inner
    if part == 'brow': R, h = red(P); return R, h
    if part == 'core': return clear(P, .22)
    if part == 'rostrum':      # a red blade, its ridge white, its teeth clear
        R, h = red(P, ss(b, .2, -.8)); C = mix(clear(P, .3)[0], R, ss(b + .05 * m, -.80, -.62) * ss(b + .05 * m, .97, .88)); e = b - .30 + .06 * m; return mix(C, white(P, .05 * e), ss(e, -.05, .05) * ss(b, .96, .84)), h
    if part == 'telson': R, h = red(P, ss(q, .5, 1.) * .7); d = .60 * np.sin(np.pi * np.clip(u * .85 + .10, 0, 1)) * ss(u, .16, .42) - q + .05 * n; C = mix(R, WINE, .55 * np.exp(-((d + .05) / .05) ** 2)); C = mix(C, white(P, .10 * d), ss(d, -.02, .03)); C = mix(C, clear(P, .3)[0], .8 * ss(np.maximum(q, u), .93, .985)); return C, h + .003 * np.sin(b * 9) * ss(u, .1, .3)
    if part == 'fan':      # red blades with white ends and a clear hem the fringe grows from; ribs stand up
        R, h = red(P, .6 * ss(u, .30, .05))
        if o.get('root'): return R, h
        ray = np.sin(b * 30 + 2 * n + 1.2 * np.sin(u * 5)) * ss(u, .10, .35); C = mix(R, LIGHTRED, .30 * ss(ray, .3, 1.)); C = C * (1 - .22 * ss(ray, -.4, -1.))[..., None]; w = .035 * n + .02 * m; sgn = np.sign(b) * o.get('sd', 1)
        if o['outer']: spot = [((u - .90) / .115) ** 2 + ((q * sgn + .15) / .62) ** 2, ((u - .27) / .13) ** 2 + ((sgn * q - .85) / .42) ** 2]
        else: spot = [((u - .93) / .07) ** 2 + (b / .5) ** 2]
        for s in spot: d = 1 - np.sqrt(s) + 3 * w; C = mix(C, WINE, .6 * np.exp(-((d + .10) / .08) ** 2)); C = mix(C, white(P, .08 * d), ss(d, -.04, .05))
        return mix(C, clear(P, .35, .3)[0], .85 * ss(np.maximum(u + .03 * q ** 2, .02 + .93 * q ** .5 * ss(u, .2, .4)) + .3 * w, .945, .975)), h * .6 + .0035 * ray
    if part == 'eye':      # a golden ball netted with darker facets (the dark spot is the shader's), held in a cup of white and gold
        q3 = unit(P - o['c']); ax = A(o['ax']); g = ss(u, o['edge'] - .012, o['edge'] + .012); C = mix(clear(P, .5)[0], white(P, 0 * u + .1), ss(np.sin(v * 4 * np.pi + .8) + .5 * m, -.25, .1) * ss(u, .15, .35)); C = mix(C, RED, .75 * ss(np.sin(v * 4 * np.pi + .8) + .5 * m, -.45, -.75) * ss(u, .1, .3)); C = mix(C, SHADE, .75 * np.exp(-((u - o['edge'] + .02) / .018) ** 2))
        return mix(C, facets(q3, ax, lin('#2c1e12'), lin('#7a5c30'), lin('#140a06'), lin('#b8a878')), g), .0006 * f * (1 - g)
    if part == 'feeler': R, h = red(P); d = top - .74 + .12 * n; C = mix(R, WINE, .6 * np.exp(-((d + .09) / .08) ** 2)); C = mix(C, white(P, .05 * d), ss(d, -.03, .04)); return C * (1 - .45 * np.exp(-((1 - u) / .05) ** 2))[..., None], h
    if part == 'scale': C, h = clear(P, .16, .4); e = .24 - np.abs(b * o.get('sd', 1) + .30) + .04 * m; C = mix(C, white(P, .1 * e), ss(e, -.02, .03) * ss(u, .05, .12) * ss(u, .96, .88)); C = mix(C, ORANGE, .5 * ss(np.abs(q - .97), .05, .0) * (b * o.get('sd', 1) < 0)); return C, h + .002 * np.sin(b * 16)
    if part == 'horn': C, h = clear(P, .22); C = mix(C, GLOW, .20 * ss(np.abs(np.sin(v * 2 * np.pi)), .5, .9)); return mix(C, ORANGE, .45 * np.exp(-((1 - u) / .07) ** 2)), h
    if part == 'palp': C, h = clear(P, .18); return mix(C, white(P, 0 * u + .1), .75 * ss(np.abs(np.sin(v * 2 * np.pi)) + .1 * m, .16, .06) * ss(u, .1, .3)), h
    if part == 'whip':      # a thousand short rings, each white with a clear golden joint; red where the front ones begin
        w = u * o['long']; r = np.sin(w * 100); C = mix(clear(P, .5, 0)[0], WHITE, (.72 + .28 * ss(r, -.7, -.2)) * ss(u, .0, .02)); C = mix(C, HONEY, .55 * ss(u, .55, 1.)); C = mix(C, red(P)[0], ss(u + .006 * n, .040, .022) + .85 * ss(np.sin(w * 26 + 1.), .35, .6) * ss(u, .11, .03)); return C, .0016 * r
    if part == 'limb':      # clear golden tubes: a pale cord of muscle inside, orange at the joints
        C, h = clear(P, .13, .5); j = np.exp(-((1 - u) / .045) ** 2) + np.exp(-(u / .035) ** 2); C = mix(C, GLOW, .10 * ss(np.abs(top), .5, .1)); C = mix(C, RED, .42 * np.clip(j, 0, 1)); C = mix(C, SHADE, .22 * ss(top, .1, -.8)); s = lerp(*o['span'], u); C = mix(C, WINE, .16 * ss(noise(np.stack([s * 9, 0 * s, 0 * s], -1), 19), -.1, .4))
        if o['key'] == 'jaw' and o['j'] >= 1: C = mix(C, white(P, 0 * u + .1), ss(top + .14 * n + .10 * m, -.42, -.30) * ss(s + .02 * m, .33, .36))
        if o['key'] == 'pick' and o['j'] in (1, 2): C = mix(C, white(P, 0 * u + .1), .92 * ss(top + .16 * n + .10 * m, .12, .24))
        if o['key'] == 'claw' and o['j'] == 3: C = mix(C, mix(ORANGE, WHITE, .5), .7 * ss(u, .5, .9))
        if o.get('beads'): r = np.sin(u * np.pi * 22); C = C * (1 - .18 * ss(r, .5, 1.))[..., None]; h = h + .003 * r
        return C, h
    if part == 'hair': return mix(clear(P, .3, 0)[0], CREAM, .55), 0 * u
    C, h = clear(P, .20, .8); return mix(C, CREAM, .35 * ss(q, .75, .95) + .2 * ss(u, .5, 1.)), h + .0016 * np.sin(b * 14) * ss(u, .1, .3)      # swimmerets


def inside_lysmata_amboinensis(X, Z, s):
    """what one sees through its clear flanks: (colour, half width) over the side view. Muscle fills the tail in slanting bundles, roe hangs under it; in the chest the brown liver, the dark stomach, a pale heart, and the gills in combs along each side"""
    P = np.stack([X, 0 * X, Z], -1); n = noise(P * 3, 31); m = noise(P * 8, 32); C = np.ones(X.shape + (3,)) * HONEY; w = np.zeros(X.shape)
    def lay(c, k, width):      # a soft body: k = 1 in its middle, 0 at its rim
        nonlocal C, w
        t = ss(k, .0, .35); C = mix(C, c, t); w = np.where(k > 0, np.maximum(w * (1 - t), width * np.sqrt(np.clip(1 - (1 - np.clip(k, 0, 1)) ** 2, 0, 1))), w)
    x = np.clip(X, -1.7, 1.); low = np.interp(X, [-1.6, -1.2, -.7, -.1, .1], [1.05, 1.02, .93, .92, .95]); tail = ss(X, .06, -.06)
    band = np.sin((X + .55 * np.abs(Z - 1.32) + .02 * n) * 34); lay(mix(lin('#e2a060'), lin('#a04c22'), .85 * ss(band, -.1, -1.)) * (1 + .12 * m)[..., None], np.clip((Z - low - .16 + .02 * n) / .12, 0, 1) * tail, .30)
    egg = cells(X * 21, Z * 21); lay(mix(lin('#3c4418'), lin('#a9a840'), ss(egg, .05, .55)), np.clip((low + .20 + .03 * n - Z) / .10, 0, 1) * np.clip((Z - low - .015) / .05, 0, 1) * ss(X, -.02, -.14) * ss(X, -1.02, -.80), .26)
    gut = 1 - np.abs(Z - np.interp(X, [-1.6, -1., -.4, .1], [1.20, 1.42, 1.60, 1.52]) + .012 * m) / .026; lay(lin('#4a2010'), gut * tail * 1.4, .05)
    ball = lambda a, c, r, q, tilt=0.: 1 - np.hypot((X - a + tilt * (Z - c)) / r, (Z - c) / q) + .16 * n + .10 * m
    lobe = np.sin(np.arctan2(Z - 1.30, X - .60) * 13 + 2.2 * n) * .5 + .5; lay(mix(lin('#4a1a0a'), lin('#a4501c'), np.clip(.75 * lobe + .3 * m, 0, 1)), ball(.43, 1.33, .30, .20, .5) * 1.5, .42); lay(lin('#240c0a'), ball(.70, 1.44, .13, .14) * 1.4, .32); lay(lin('#e8b48c'), ball(.10, 1.48, .10, .09) * 1.8, .13)
    w0 = np.arctan2(X - .34, Z - .62); r0 = np.hypot(X - .34, Z - .62); comb = np.sin(w0 * 38 + 6 * (r0 - .5) + 1.2 * n); k = np.clip(1.25 * (1 - ((r0 - .47) / .13) ** 2), 0, 1) * ss(np.abs(w0), .66, .30); lay(mix(lin('#8e4420'), lin('#eab27c'), ss(comb, -.8, .9)), k * (.45 + .55 * ss(comb, -.9, .2)), .37)
    from scipy.ndimage import gaussian_filter as g; px = X.shape[1] / (X[0, -1] - X[0, 0]); return np.clip(np.stack([g(C[..., i], .010 * px) for i in range(3)], -1), 0, 1), g(w, .012 * px)      # soft bodies: no hard line lies inside


# ---- the harlequin shrimp, purple variety: pearl white, peach where no spot is near; spots with a purple rim melting inward to rose; each ringed by a thin line of straw
IVORY, WARM, PEACH, HALO, RIM, INK, HEART, MAUVE, ROSE, COOL, NET, RUSSET, SKIN, OCHRE = (lin(h) for h in ('#c0b6c6', '#dcc3b8', '#d8938a', '#dcc07a', '#641a76', '#2a0834', '#842660', '#ac5a9c', '#e2a2b2', '#c2bfe8', '#a05a5a', '#5a1c30', '#d3a596', '#b8743c'))
BANDS = [(-.1, .20), (.33, .48), (.62, .76), (.83, .975)]
def _spots(s):
    """where they start: read off side photographs 44194805 and 481023626, a little different on either side"""
    r = np.random.default_rng(s.seed); J = lambda d: r.normal(0, d); out = []; c, q = s.plates[0], s.plates[1:]
    def on(fn, u, b, rad, ax=(1, 0, 0), st=1., both=True):
        for sd in ((-1, 1) if both else (1,)): out.append((fn(A(np.clip(u + J(.02), 0, 1)), A(b * sd + J(.010))), 1.34 * rad * (1 + J(.12)), A(ax, float) * [1, -sd, 1], st))
    on(c, .24, .22, .125, (.4, .2, 1), 1.5); on(c, .30, .60, .20, (.1, .1, 1), 1.2); on(c, .90, .46, .12, (.6, 0, -1), 1.9); on(c, .60, .30, .085, (.3, .4, -1), 1.5); on(c, .62, .74, .12, (.4, 0, 1), 1.2); on(c, .58, 0, .10, (1, 0, .4), 1.5, False)
    on(q[0], .60, 0, .17, (0, 1, 0), 1.7, False); on(q[1], .32, .50, .165, (-1, .2, -.7), 1.7); on(q[1], .62, .24, .110, (-.3, .2, 1), 1.5); on(q[1], .45, .86, .135, (1, 0, -.4), 1.5); on(q[2], .55, 0, .13, (1, 0, 0), 1.3, False); on(q[2], .60, .46, .140, (0, .2, 1), 1.05); on(q[2], .70, .80, .065, (1, 0, 1), 1.5)
    on(q[3], .60, .30, .095, (-.4, 0, 1), 1.6); on(q[3], .60, .72, .125, (-.3, 0, -1), 1.4); on(q[4], .55, 0, .10, (0, 1, 0), 1.6, False); on(q[5], .45, .32, .115, (-1, 0, .2), 1.6); on(q[2], .25, .98, .07); return out
def _shield_spots(o, seed):
    r = np.random.default_rng(seed + (5 if o['sd'] > 0 else 9)); pt = lambda t, b: o['flat'](A(t + r.normal(0, .012)), A(b + r.normal(0, .03))); d, h = o['d'], o['hi']
    return [(p, 1.42 * k, a, t) for p, k, a, t in ((pt(.52, .66), .29, h, 1.35), (pt(.26, .05), .085, d, 1.), (pt(.42, -.62), .19, h, 1.3), (pt(.64, -.72), .10, h, 1.2), (pt(.88, .10), .21, h, 1.4), (pt(.80, -.80), .12, d, 1.3), (pt(.14, -.60), .08, d, 1.), (pt(.20, .80), .085, d, 1.4))]
_KEEP = {}
def hymenocera_picta(part, P, u, v, o):
    seed = o['seed']; b = across(v); inner = v > .5; n = noise(P * 7, seed + 20); fine = noise(P * 38, seed + 21); m = noise(P * 2.1, seed + 23); s = o.get('shrimp')
    def coat(P, seeds, gap, glow):
        f, R, who = grown_spots(P, seeds, gap, .075, 2.0, seed); own = np.random.default_rng(seed + 90).random((len(seeds), 3))[who]; f = f + .0012 * fine; C = mix(IVORY, WARM, .7 * ss(m, -.4, .7)); C = mix(C, PEACH, .40 * ss(-f, .040, .12) * (.75 + .25 * n)); C = mix(C, ROSE, .22 * ss(-f, .09, .17)); ed = .5 + .5 * noise(P * 3.3, seed + 25)
        C = mix(C, HALO, (.22 + .6 * ed ** 1.5) * np.exp(-((f + .010 + .006 * ed) / (.007 + .009 * ed)) ** 2)); C = mix(C, IVORY, .5 * np.exp(-((f + .045) / .018) ** 2)); r = np.maximum(f, 0) / np.maximum(R, .05); wob = .16 * n + .30 * (own[..., 0] - .5)
        dark = mix(RIM, HEART, .85 * ss(r + wob, .12, .60)); dark = mix(dark, MAUVE, .40 * ss(r + wob, .45, 1.)); pearl = mix(RIM, MAUVE, ss(r + wob, .14, .40)); pearl = mix(pearl, ROSE, ss(r + wob, .32, .66)); pearl = mix(pearl, IVORY, (.35 + .4 * own[..., 1]) * ss(r + wob, .45, .95)); S = mix(dark, pearl, glow)
        S = mix(S, INK, (.55 + .4 * ed) * np.exp(-((f - .006) / (.008 + .010 * ed)) ** 2)); cell, tone = mosaic(P, 40, seed + 44); S = S * (1 + .20 * (tone - .5) + .05 * fine)[..., None]; S = mix(S, MAUVE, .12 * ss(cell, .30, .02) * (1 - glow)); C = C * (1 - .055 * ss(cell, .30, .0) - .05 * (tone - .5))[..., None]; C = mix(C, MAUVE, .30 * stars(P, 34, seed + 45, .13) * ss(noise(P * 2.5, seed + 46), -.2, .6))
        return mix(C, S, ss(f, -.0035, .0035)), -.0030 * ss(f, -.02, .01) + .0006 * fine * (f < 0) + .0010 * n + .0005 * ss(cell, 0., .5), f
    def lace(across_, along, k, tip=IVORY):      # winding lines on clear skin
        p_ = np.stack([np.where(inner, 1 - v, v) * 4 * across_ * (1.25 - .55 * u) * .9, u * along * .16 + inner * 7, 0 * u + .5], -1); w = np.maximum(np.exp(-(noise(p_, seed + 71) / .10) ** 2), .8 * np.exp(-(noise(p_ * 1.9, seed + 72) / .12) ** 2)) * (.45 + .55 * ss(noise(P * 6, seed + 73), -.5, .4)); k = k * (1 - .75 * ss(np.abs(b), .55, .98)); C = mix(mix(IVORY, PEACH, .25), mix(MAUVE, NET, .35), np.clip(.44 * ss(w, .15, .9) * k, 0, 1)); g = o.get('glass'); return mix(mix(C, tip, 1 - k), np.full(3, float(g)), .55 * ss(w, .55, .10) * ss(np.abs(b), .97, .85)) if g is not None else mix(C, tip, 1 - k), .0005 * w * k
    def quill(rows, across_, k, gate=0.):      # skin one half sees through, russet strokes in rows over it, thinner toward a white rim
        w = strokes(u * rows, b * across_ * .5 + 9 * inner, seed + 71, gate) * k * ss(np.abs(b), .99, .80); C = mix(IVORY, SKIN, np.clip(.85 * k * ss(np.abs(b), 1., .55) + .15 * n, 0, 1)); C = mix(C, RUSSET, .85 * np.clip(w, 0, 1)); g = o.get('glass'); return (mix(C, np.full(3, float(g)), .42 * (1 - np.clip(1.6 * w, 0, 1)) * ss(np.abs(b), .97, .80)) if g is not None else C), .0006 * w
    if part in ('carapace', 'ring'):
        if seed not in _KEEP: _KEEP[seed] = _spots(s)
        C, h, f = coat(P, _KEEP[seed], .070, .16); q = np.abs(b); bare = (f < -.02) * ~inner; C = mix(C, COOL, .50 * ss(q, .62, 1.) * bare); C = mix(C, IVORY, .8 * np.exp(-((1 - q) / .05) ** 2) * (f < 0)); lip = np.exp(-(np.minimum(u, 1 - u) / .035) ** 2) * ~inner; C = mix(C, HALO, .25 * lip * (f < 0))
        thr = noise(np.stack([u * 13, b * 1.6, 0 * u], -1), 73); C = mix(C, mix(PEACH, MAUVE, .35), .20 * ss(thr, .1, .7) * ss(q, .35, .8) * bare)
        if part == 'ring': lap = o['lap']; under = np.where(u > lap[0], np.exp(-np.maximum(u - lap[0], 0) / .05), 1.) + np.where(u < lap[1], np.exp(-np.maximum(lap[1] - u, 0) / .05), 1.); C = C * mix(np.ones(3), A([.46, .33, .42]), np.clip(under, 0, 1) * .8); C = mix(C, IVORY * 1.05, .5 * np.exp(-((1 - u) / .028) ** 2) * (o['i'] > 0))
        if o.get('glass') is not None: film = .97 - .74 * ss(q, .14, .55) * ss(-f, .0, .03) * (1 - .35 * ss(m, .1, .8)); film = np.maximum(film, .9 * np.exp(-((1 - q) / .04) ** 2)); C = mix(np.full(P.shape, float(o['glass'])), C, film)      # a milky pane: thick on the back and under each spot, thin on the flanks
        return np.where(inner[..., None], mix(C, lin('#d9b6b0'), .6) * .6, C), h * ~inner
    if part == 'shield':
        k = ('c', seed, o['sd']); 
        if k not in _KEEP: _KEEP[k] = _shield_spots(o, seed)
        C, h, f = coat(P, _KEEP[k], .070, .34); bare = f < -.02; ro = np.maximum(np.abs(b), np.abs(2 * u - 1)); thr = noise(np.stack([u * 2.2, b * 19, 0 * u], -1), 71); C = mix(C, PEACH, .50 * ss(noise(P * 3.1, 61), -.1, .6) * bare); C = mix(C, mix(OCHRE, RUSSET, .5), .45 * stars(P, 22, seed + 82, .24) * ss(noise(P * 2.4, seed + 83), .0, .5) * bare); C = mix(C, mix(PEACH, MAUVE, .35), .20 * ss(thr, .15, .7) * ss(u, .1, .3) * bare); C = mix(C, PEACH, .24 * ss(ro, .75, .3) * bare); C = mix(C, COOL, .45 * ss(ro, .72, .98) * bare)
        w = ss(u, .20, .06); net = cells(u * 13, b * 7); C = mix(C, mix(IVORY, NET, .35 * ss(net, .3, .7)), .8 * w); C = mix(C, IVORY, .75 * np.exp(-((1 - np.abs(b)) / .045) ** 2) * (f < 0)); return glaze(np.where(inner[..., None], mix(C, IVORY, .35) * .86, C), .80 - .5 * ss(noise(P * 5, seed + 81) + .4 * fine, -.1, .6) - .3 * w), h + .0012 * thr + .004 * w * net + .010 * noise(P * 4.2, seed + 77) * ~inner
    if part == 'pad':      # cushions: ivory, an ochre ring round a rosy boss on the outer face, freckles of the same
        v = np.mod(v + .25, 1.); on = o['j'] > 0; big = o['j'] >= 2; d = np.hypot(u - .52, (np.mod(v, .5) - .25) * 2.2) + .025 * n; C = mix(IVORY, SKIN, np.clip(.38 + .4 * n + .4 * m, 0, .8)); C = mix(C, mix(OCHRE, RUSSET, .30), .72 * np.exp(-((d - .19) / (.045 + .02 * n)) ** 2) * big); C = mix(C, MAUVE, .60 * np.exp(-(d / .10) ** 2) * big); fr = np.maximum(stars(P, 9, seed + 74, .40), .9 * stars(P, 17, seed + 75, .34)) * ss(d, .22, .30) * ss(noise(P * 3.2, seed + 76), -.55, .0); C = mix(C, mix(OCHRE, RUSSET, .45), .70 * fr * on); C = mix(C, MAUVE, .40 * ss(u, .16, .04) * on); g = o.get('glass'); return mix(C, np.full(3, float(g or 0.)), (g is not None) * .16 * (1 - np.clip(fr, 0, 1)) * on), .0040 * noise(P * 6, seed + 73) * on + .0015 * fr
    if part == 'scale': return quill(26, 5.2, ss(u, 1.03, .90))
    if part == 'flap': return quill(21, 4.6, ss(u, 1.15, .45), .22 * ss(u, .3, .8))
    if part == 'feeler': return quill(9, 5, .9 + 0 * u)
    if part == 'rostrum': C, h = quill(16, 3, ss(u, 1., .6) * ss(u, .05, .3)); return mix(C, MAUVE, .5 * ss(u, .7, 1.)), h
    if part == 'brow': return mix(mix(SKIN, RUSSET, .20), RUSSET, .7 * strokes(P[..., 0] * 26, P[..., 1] * 15, seed + 78)), 0 * u
    if part == 'core': C = mix(lin('#4a2348'), lin('#c98f88'), np.clip(.30 + .3 * n + .5 * ss(P[..., 0], .5, .9), 0, 1)); return mix(C, mix(mix(SKIN, RUSSET, .30 + .12 * n), RUSSET, .75 * strokes(P[..., 2] * 26, P[..., 1] * 14, seed + 79)), ss(P[..., 0], .84, .92)), 0 * u
    if part == 'palp': C = mix(mix(SKIN, IVORY, .25), RUSSET, np.clip(.75 * strokes(u * 12, np.cos(v * 2 * np.pi) * 2.5 + 3 * inner, seed + 80) + .45 * ss(u, .72, .95), 0, 1)); g = o.get('glass'); return mix(C, np.full(3, float(g or 0.)), .22 * (g is not None) * ss(u, .8, .6)), 0 * u
    if part == 'horn': g = o.get('glass'); return mix(mix(IVORY, PEACH, np.clip(.35 + .4 * n, 0, 1)), np.full(3, float(g or 0.)), .45 * (g is not None)), 0 * u
    if part == 'whip': return mix(IVORY, lin('#c9b0c4'), ss(u, .2, 1.)), .001 * np.sin(u * o['long'] * 90)
    if part == 'eye':      # a lilac ball under fine facets (its dark spot is the shader's), a purple line where the skin holds it
        q3 = unit(P - o['c']); ax = A(o['ax']); g = ss(u, o['edge'] - .012, o['edge'] + .012); C = mix(IVORY, SKIN, .5); C = mix(C, RUSSET, .7 * strokes(u * 16, v * 9, seed + 84)); C = mix(C, RIM, .9 * ss(np.sin(v * 2 * np.pi + .6) + .4 * n, .25, .5) * ss(u, .12, .2) * ss(u, o['edge'] - .10, o['edge'] - .16)); C = mix(C, INK, .85 * np.exp(-((u - o['edge'] + .035) / .030) ** 2)); return mix(C, facets(q3, ax, lin('#1c1430'), lin('#54427a'), lin('#0c0618'), lin('#b4a4c4')), g), 0 * u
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
def lybia_tessellata(part, P, u, v, o):
    """the boxer crab: red and cream fields with a bone white seam and black lanes between, plum legs ringed in black and set with white beads, two pale anemones. Read off photographs 463734589 (face) and 285107638 (back)"""
    s, seed = o['shrimp'], o['seed']; n = noise(P * 5, seed + 20); m = noise(P * 13, seed + 21); f = noise(P * 42, seed + 22); a = np.cos((v - .25) * 2 * np.pi)
    g = o.get('glass'); clear_ = lambda: np.full(P.shape, float(g if g is not None else .5))
    def shell(C, k=1.): return C * (1 + (.05 * n + .05 * m + .04 * f) * k)[..., None]
    if part == 'hull':
        Q = s.bare(u, v); d, who, front, low = s.fields(Q); x, y, z = Q[..., 0], np.abs(Q[..., 1]), Q[..., 2]; is_ = lambda *q: np.isin(who, [s.names.index(i) for i in q]); d = d + .0085 + .0022 * m + .0040 * n
        red, he = enamel(P, seed, lin('#5e1712'), lin('#98291a'), lin('#c2502a'), EMBER, 44.); red = mix(red, lin('#6a1a14'), .55 * ss(d, .055, .014)); red = mix(red, lin('#cf6a38'), .42 * ss(d, .045, .10) * ss(z - .5 * x, .70, .98)); red = mix(red, BONE, .16 * stars(P, 26, seed + 3, .13))
        pale = mix(BONE, BUTTER, np.clip(.45 + .7 * n, 0, 1)); pale = mix(pale, lin('#b98a6a'), .38 * ss(n - .4 * m, -.1, -.7)); pale = mix(pale, EMBER, .34 * stars(P, 30, seed + 5, .24) * ss(d, .012, .05)); pale = mix(pale, lin('#a87c74'), .30 * ss(d, .045, .014)); cell, own = mosaic(P, 44, seed + 66); pale = pale * (.90 - .10 * ss(cell, .30, .0) - .10 * (own - .5))[..., None]; C = np.where(is_('crown', 'wedge', 'side', 'hind', 'cheek', 'socket', 'wing', 'flange', 'fore')[..., None], red, pale)
        # the two large fields behind: cream, blushing to red toward the middle and the hem, each with a dark eye in a white ring
        b = is_('back'); e = np.hypot((x + .165) / .034, (y - .205 - .10 * (x + .165)) / .020); C = mix(C, red, b * .95 * ss(x + .35 * y, -.17, -.27) * ss(x, -.455, -.42)); C = mix(C, BONE, b * ss(e, 2.5, 1.9)); C = mix(C, NIGHT, b * ss(e, 1.15, .9))
        # the cheek: a red pane with a slit and a drop, both ringed in white
        b = is_('cheek'); t = .35; p, q = y - .315, z - .762; e = np.hypot((p * np.cos(t) - q * np.sin(t)) / .013, (p * np.sin(t) + q * np.cos(t)) / .030); e2 = np.hypot((z - .832 + .25 * (y - .32)) / .010, (y - .315) / .045); C = mix(C, BONE, b * np.maximum(ss(e, 2.1, 1.6), ss(e2, 2.0, 1.5))); C = mix(C, NIGHT, b * np.maximum(ss(e, 1.15, .9), ss(e2, 1.1, .9)))
        b = is_('socket'); C = mix(C, BONE, b * ss(np.abs(np.mod((z - .87 + .3 * (y - .3)) / .042, 1) - .5), .20, .26))
        C = mix(C, BONE, is_('wing') * ss(z - .5 * (y - .44), .775, .745)); C = mix(C, BONE, is_('flange') * ss(y - .6 * (z - .62), .325, .345)); C = mix(C, BUTTER, is_('rim') * .45)
        # the mask: white, rosy at its edges, an orange brow with an arch, the black line over the mouth
        b = is_('mask'); W = mix(BONE, lin('#f6eef0'), .6 * ss(y, .16, .05)); W = mix(W, lin('#d98f86'), .45 * ss(n + .3 * m, .1, .7) * ss(z, .74, .86)); W = mix(W, EMBER, .75 * ss(z + .3 * y, .845, .872)); W = mix(W, lin('#b9848c'), .35 * stars(P, 38, seed + 9, .24)); W = mix(W, RUST, .8 * ss(y + .004 * m, .0055, .0030) * ss(z, .800, .815)); W = mix(W, PLUM, .42 * ss(n - .4 * m + 2.2 * (y - .10), .0, .5) + .30 * np.exp(-((z - .795 - .006 * n) / .006) ** 2))
        W = mix(W, lin('#c98a80'), .55 * np.exp(-((z - .765) / .022) ** 2) * ss(y, .17, .08)); W = mix(W, NIGHT, ss(z + .10 * y - .004 * n, .752, .738) * ss(y + .006 * n, .166, .150) * ss(z, .46, .50));      # the hollow the doors of the mouth close: dark, so they show their own outline
        C = np.where(b[..., None], W, C)
        seam = .0150 + .0050 * noise(P * 4, seed + 51) + .0012 * f; C = mix(C, BONE * 1.03, .95 * ss(d, seam, seam - .0045)); C = mix(C, BRICK, .35 * np.exp(-((d - .0068) / .0016) ** 2)); C = mix(C, NIGHT, ss(d, .0060, .0030)); C = mix(C, PLUM, .35 * ss(d, -.004, -.02) * ss(m, -.2, .6)); under = mix(BONE, lin('#c99a94'), np.clip(.35 + .4 * n, 0, 1)); C = np.where((low | (z < .56))[..., None], mix(NIGHT, under, ss(np.where(low, .70 - z, 1.), .004, .014)), C); return glaze(shell(C, .6), .95 - .45 * ss(noise(P * 16, seed + 57), -.1, .6) * ss(d, .0, .02) - .35 * ss(d, .004, -.004)), .0040 * ss(d, .0, .010) + he * ss(d, .0, .02) * ~b + .0005 * f - .0012 * stars(P, 30, seed + 58, .18)
    if part == 'eye':
        q3 = unit(P - o['c']); g_ = ss(u, o['edge'] - .02, o['edge'] + .02); C = mix(BONE, BUTTER, .5); w = np.sin(u * 30 + 1.2 * np.sin(v * 2 * np.pi)); C = mix(C, BRICK, ss(w, .05, .35)); C = mix(C, NIGHT, .8 * np.exp(-((u - o['edge'] + .03) / .02) ** 2))
        ax = A(o['ax']); B_ = facets(q3, ax, lin('#2a1812'), lin('#6a4632'), lin('#140a08'), lin('#8a6248')); lat = q3[..., 2] + .10 * q3[..., 1] * o['sd']; bar = ss(np.abs(np.mod(lat * 2.6 + .28, 1) - .5), .17, .11); B_ = mix(B_, lin('#3a120e'), .85 * bar * ss(q3 @ ax, .985, .93)); return mix(C, B_, g_), .0006 * f * (1 - g_)
    if part == 'limb':      # glass, lilac below and warm above, with a darker thread of muscle in it; black rings at the joints and between, and beads of white that lie in the skin
        j = o['j']; C = mix(lin('#8a6a86'), lin('#b98aa0'), np.clip(.5 + .9 * n, 0, 1)); C = mix(C, lin('#c85c34'), .75 * ss(a + .8 * n, -.1, .9)); fib = noise(np.stack([a * 5, u * 2.5, 0 * u + j], -1), 44); film = .34 + .20 * ss(m, -.2, .7) + .14 * ss(fib, .0, .6); C = mix(C, PLUM, .45 * ss(fib, .0, .6)); C = mix(C, PLUM, .35 * ss(a, -.2, -1.)); at = {-1: (), 0: (.30, .66, .97), 1: (.50, .97), 2: (.30, .64, .96), 3: (.24, .52)}[j]; band = 0 * u; long = max(o['span'][1] - o['span'][0], .05) * o['long']
        for q in at: band = np.maximum(band, ss(np.abs(u - q - .035 * m - .020 * f - .03 * a * (q < .9)) * long, .028 - .008 * (q < .9), .018 - .008 * (q < .9))); C = mix(C, PLUM, .55 * ss((q - u) * long, .10, .02) * (u < q)); film = film + .25 * ss((q - u) * long, .10, .02) * (u < q)
        where = ss(noise(P * 5, seed + 55), -.75, -.35) * (j >= 0) * (1 - .8 * (j == 3) * ss(u, .3, .6)) * ss(band, .5, .0); bead = np.maximum(.95 * stars(P, 13, seed + 31, .27 * (.55 + .75 * ss(noise(P * 11, seed + 54), -.5, .5))), .9 * stars(P, 27, seed + 32, .20 * ss(noise(P * 7, seed + 56), -.2, .4))) * where; halo = ss(stars(P, 13, seed + 31, .40), .05, .9) * where
        C = mix(C, BONE, .30 * ss(band, .02, .5) * (band < .5)); C = mix(C, lin('#170c1c'), ss(band, .35, .8)); C = mix(C, PLUM, .4 * halo * (bead < .3)); C = mix(C, lin('#d9d6ea'), np.clip(bead, 0, 1)); film = np.maximum(np.maximum(film, .97 * ss(band, .30, .7)), .96 * bead)
        if j == 3: C = mix(C, lin('#c98a5a'), .6 * ss(u, .50, .75)); C = mix(C, NIGHT, .9 * ss(u, .80, .94)); film = np.maximum(film, .8 * ss(u, .75, .95))
        if j == -1: C = mix(C, NIGHT, .5 * ss(u, .8, .95)); film = film + .3
        return mix(clear_(), shell(C, .6), np.clip(film, 0, 1)), 0.0012 * bead - .0016 * ss(band, .3, .8) + .0004 * f
    if part == 'knee': return mix(clear_(), mix(lin('#d8a48c'), PLUM, .35 * ss(m, -.2, .7)), .45), .0010 * np.sin(u * 40)
    if part == 'palp':      # a crab's mouth: plates that close over each other like doors, each with a dark hem, a pale field and rusty dots
        rim = ss(np.abs(np.cos(v * 2 * np.pi)), .80, .97) * ss(u, .02, .10) * ss(u, 1., .92); kind_ = o.get('n', 'door'); C = mix(lin('#8a5f5a'), lin('#c4ab9e'), np.clip(.50 + .7 * n + .45 * m, 0, 1)); C = mix(C, lin('#c26a48'), .55 * ss(n - .3 * m, .15, .75) * (kind_ == 'door')); C = mix(C, lin('#7c2a1c'), .8 * stars(P, 26, seed + 14, .20) * ss(m, -.5, .2)); C = mix(C, NIGHT, .85 * np.maximum(rim, np.maximum(np.exp(-(u / .07) ** 2), np.exp(-((1 - u) / .06) ** 2)) * (kind_ == 'door'))); return glaze(C, .55 + .4 * ss(f, -.3, .4)), .0010 * m - .0030 * rim
    if part == 'polyp': st = .5 + .5 * np.sin(v * 2 * np.pi * 14 + n); C = mix(lin('#c3cad0'), lin('#94886a'), .75 * ss(u, .70, 1.) + .35 * ss(n, .0, .5)); C = mix(C, lin('#d8a89c'), .30 * st * ss(u, .5, .2)); return mix(clear_(), C, .40 + .22 * st + .18 * ss(m, .0, .6)), .0015 * st
    if part == 'finger':      # glass: a thin milk in the skin, thicker toward the point, with white stripes of stinging cells
        st = ss(np.sin(v * 2 * np.pi * 4 + 2 * n), .3, .95); C = mix(lin('#a4b2b8'), lin('#dde2e0'), ss(u + .08 * m, .35, .95)); C = mix(C, lin('#e6e4d4'), .4 * st); sp = stars(P, 34, seed + 8, .20) * ss(u, .85, .5); film = np.clip(.10 + .14 * st + .34 * ss(u + .08 * m, .50, .97) + .45 * sp, 0, 1); return mix(clear_(), C, film), .001 * sp
    if part == 'hair': return mix(clear_(), lin('#cbb98a'), .62), 0 * u
    if part == 'feeler': return mix(lin('#a8889a'), lin('#d2c4bc'), ss(np.sin(u * 14 + 1), -.2, .4)), 0 * u
    if part == 'whip': return mix(NIGHT, EMBER, .5 * ss(np.sin(u * 40), .3, .8)), 0 * u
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
