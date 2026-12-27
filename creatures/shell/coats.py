"""coats.py 0.1.0: what each shrimp wears. One function a species: (part, points, u, v, info) -> (colour, relief height). The maker calls it for every piece; b = -1 .. 1 across a plate, 0 on the ridge of the back.
Marks are drawn as edges that wander with a noise the whole animal shares, and every colour lies in layers: ground, deeper flesh behind it, pigment stars, line at the edge."""
import numpy as np
from kit import A, cells, grown_spots, lerp, maze, lin, mix, noise, ss, unit
from scipy.interpolate import PchipInterpolator

def across(v): return np.where(v > .5, 3 - 4 * v, 4 * v - 1)
def stars(P, f, seed, r=.22):
    """pigment stars: the small dots a shrimp opens and shuts, each its own size, crowding here and thin there. 0..1"""
    q = P * f; i = np.floor(q); best = np.zeros(P.shape[:-1])
    for d in np.ndindex(2, 2, 2):
        j = i + A(d); h = np.sin(j @ A([[127.1, 269.5, 113.5], [311.7, 183.3, 271.9], [74.7, 246.1, 124.6]]) + seed) * 43758.5; h = h - np.floor(h); size = r * (.45 + .9 * h[..., 0]) + 1e-4; best = np.maximum(best, ss(np.linalg.norm(q - j - .5 * (h - .5), axis=-1) / size, 1., .55))
    return best

RED, DEEP, ORANGE, WINE = (lin(h) for h in ('#98081c', '#6a0418', '#b52a1c', '#4a0418'))
WHITE, CREAM = lin('#dddbe4'), lin('#f0d9b8')
AMBER, HONEY, GLOW, OLIVE, SHADE = (lin(h) for h in ('#b9742c', '#cf9a50', '#a34a16', '#8a7a30', '#43201a'))

def lysmata_amboinensis(part, P, u, v, o):
    n = noise(P * 3.2, 11); m = noise(P * 9, 12); f = noise(P * 34, 13); b = across(v); q = np.abs(b); inner = v > .5; seed = o['seed']
    def amber(P):
        if o.get('glass') is None: return flesh(P)
        st = stars(P, 26, seed, .20) * ss(noise(P * 2.2, 17), -.35, .5); C = np.full(P.shape, float(o['glass'])); C = mix(C, HONEY, .10 + .05 * ss(n, -.4, .6)); return mix(C, RED, .60 * st), .0008 * f      # a clear plate: a breath of colour, a few stars; the flesh lies behind it (inside_...)
    def flesh(P):      # glassy sides: honey over orange flesh, muscle bundles and gut shining through, few red stars
        x, z = P[..., 0], P[..., 2]; C = mix(AMBER, HONEY, np.clip(.5 + .8 * n, 0, 1)); C = mix(C, GLOW, .70 * ss(z, 1.42, 1.02) * ss(x, -.1, .25)); C = mix(C, OLIVE, .38 * ss(x, .02, -.18) * ss(x, -1.0, -.6) * ss(z, 1.30, 1.0)); organ = np.exp(-((x - .40 + .60 * (z - 1.40)) / .17) ** 2 - ((z - 1.44) / .20) ** 2) * (.8 + .5 * m); C = mix(C, SHADE, np.clip(-.05 + .85 * organ, 0, .85))
        roe = cells(x * 15 + z * 2, z * 15 + P[..., 1] * 6) * ss(x, -.12, -.3) * ss(x, -1.15, -.75) * ss(z, 1.24, 1.02); C = mix(C, mix(OLIVE, HONEY, .55), .42 * ss(roe, .15, .7)); C = mix(C, SHADE, .16 * ss(roe, .12, .0) * ss(z, 1.24, 1.02) * ss(x, -.12, -.3) * ss(x, -1.15, -.75))      # eggs under the tail, seen through its flaps
        fib = np.sin((x * 1.0 + z * .85) * 44 + 3.2 * n) * ss(x, .0, -.12); gill = np.sin(x * 62 + 2.5 * n + z * 6) * ss(x, .06, .16) * ss(x, .72, .5) * ss(z, 1.45, 1.2); C = mix(C, CREAM, .12 * ss(fib, -.2, 1.)); C = mix(C, SHADE, .30 * ss(gill, -.4, 1.)); C = C * (1 + .07 * m + .04 * f)[..., None]
        st = stars(P, 26, seed, .17) * ss(noise(P * 2.2, 17), -.35, .5); return mix(C, RED, .55 * st), .0010 * fib + .0014 * gill + .0008 * f
    def red(P, k=None):
        C = mix(RED, DEEP, .60 * ss(n + .15 * m, -.05, .9)); C = mix(C, ORANGE, .22 * ss(noise(P * 2.0, 19), .05, .8)); C = mix(C, WINE, .12 * stars(P, 60, seed + 3, .26)); return C * (1 + .06 * f)[..., None]
    def band(C, h, low, white, P):
        """the back: white on the ridge, red down to `low`, over what C is"""
        w = .024 * n + .009 * m + .002 * f; R = red(P); d = low + 1.2 * w - q; R = mix(R, WINE, .45 * np.exp(-((d - .012) / .014) ** 2)); lace = np.maximum(.9 * stars(P, 46, seed + 5, .40 * ss(d, -.095, -.005)), .8 * stars(P, 80, seed + 6, .46 * ss(d, -.055, .004))); C = mix(C, ORANGE, .45 * ss(d, -.085, .0)); K = np.clip(.97 * ss(d, -.016, .016) + .5 * lace, 0, 1); C = mix(C, R, K); d = white + .7 * w + .010 * np.abs(m) - q; C = mix(C, WINE, .55 * np.exp(-((d + .010) / .011) ** 2)); W_ = WHITE * (1 - .06 * ss(f, .1, .9) - .05 * ss(m, .1, .8))[..., None]; k = ss(d, -.013, .012); W_ = mix(W_, lin('#e3b7b4'), .55 * np.exp(-((d - .006) / .012) ** 2)); W_ = mix(W_, RED, 0 * d); return mix(C, W_, k), h * (1 - .7 * K) + .0012 * K * m
    if part == 'carapace':
        x = P[..., 0]; C, h = amber(P); low = PchipInterpolator([0, .35, .7, .95, 1.1], [.385, .385, .375, .365, .35])(np.clip(x, 0, 1.1)); C, h = band(C, h, low, .058 + .012 * ss(x, .95, .4), P); C = mix(C, CREAM, .30 * np.exp(-((1 - q) / .03) ** 2)); return np.where(inner[..., None], C * .55, C), h * ~inner
    if part == 'ring':
        i = o['i']; k = lerp(*o['at'], u); C, h = amber(P); low = PchipInterpolator([-.3, 0, 1, 2, 3, 4, 5, 5.6, 6.3], [.375, .375, .385, .44, .50, .59, .80, 1.15, 1.2])(np.clip(k, -.3, 6.3)); white = .064 - .0 * k; T_ = ss(np.abs(k - 5.50 - .10 * q), .24, .10) * .36 * (i == 5); white = np.where(k > 5.72, -.1, np.maximum(white, T_ - .05)) if i == 5 else white + 0 * k; C, h = band(C, h, low, white, P)
        rim = np.exp(-((1 - u) / .030) ** 2) * (i > 0); C = mix(C, mix(C, CREAM, .5), .45 * rim * ss(q, low - .02, low + .05) + .14 * rim); C = C * (1 - .30 * np.exp(-((1 - u - .062) / .020) ** 2))[..., None]; under = np.where(u > o['lap'][0], np.exp(-np.maximum(u - o['lap'][0], 0) / .055), 1.) + np.where(u < o['lap'][1], np.exp(-np.maximum(o['lap'][1] - u, 0) / .055), 1.); C = C * mix(np.ones(3), A([.44, .32, .32]), np.clip(under, 0, 1) * .8); hem = np.exp(-((1 - q) / .035) ** 2) * (i < 5); C = mix(C, CREAM, .40 * hem); h = h + .0035 * rim; return np.where(inner[..., None], C * .55, C), h * ~inner
    if part == 'brow': C, h = amber(P); return mix(C, red(P), .8), h
    if part == 'core': C, h = amber(P); C = mix(C, HONEY, .45); return C, h
    if part == 'rostrum': d = (.62 - .2 * u) - np.where(b < 0, -b * 1.5, 0 * b) + .06 * m; C = mix(red(P), mix(AMBER, RED, .4), .3 * ss(-b, .5, 1.)); C = mix(C, WHITE, ss(np.where(b > .55, .3, b) + .55, .0, .12) * ss(b, .98, .80)); return C, .001 * f
    if part == 'telson': C = red(P); d = .60 * np.sin(np.pi * np.clip(u * .85 + .10, 0, 1)) * ss(u, .16, .42) - q + .05 * n; C = mix(C, WINE, .4 * np.exp(-((d + .04) / .05) ** 2)); C = mix(C, WHITE, ss(d, -.02, .03)); return C, .003 * np.sin(b * 9) * ss(u, .1, .3)
    if part == 'fan':
        C = red(P)
        if o.get('root'): return C, .001 * f
        ray = np.sin(b * 34 + 2 * n) * ss(u, .12, .4); C = C * (1 - .09 * ss(ray, .2, 1.))[..., None]; w = .035 * n + .02 * m; hem = ss(u + .10 * q ** 2 + .4 * w, .925, .955)
        if o['outer']: spot = [((u - .93) / .115) ** 2 + ((q * np.sign(b) * o.get('sd', 1) + .15) / .62) ** 2, ((u - .27) / .13) ** 2 + ((np.sign(b) * q * o.get('sd', 1) - .85) / .42) ** 2]
        else: spot = [((u - .96) / .07) ** 2 + ((b) / .5) ** 2]
        for s in spot: d = 1 - np.sqrt(s) + 3 * w; C = mix(C, WINE, .5 * np.exp(-((d + .09) / .09) ** 2)); C = mix(C, WHITE, ss(d, -.05, .07))
        C = mix(C, mix(CREAM, WHITE, .5), .75 * hem); return C, .0022 * ray
    if part == 'eye':
        q3 = unit(P - o['c']); g = ss(u, o['edge'] - .02, o['edge'] + .02); C = mix(mix(CREAM, RED, ss(u + .1 * n, .34, .12)), WHITE, .6 * ss(np.sin(v * 2 * np.pi * 1.0 + .6), .5, .8)); k = q3 @ unit(A([.74, .64 * o['sd'], .16])); fac = np.abs(np.sin(q3[..., 0] * 46)) ** 12 + np.abs(np.sin(q3[..., 2] * 46)) ** 12
        B_ = mix(lin('#b98a4e'), lin('#7a4a22'), ss(k, -.5, .40)); B_ = mix(B_, lin('#e0a24a'), .0 * k); B_ = mix(B_, lin('#e3a13c'), .8 * ss(k, .60, .68)); B_ = mix(B_, lin('#050407'), ss(k, .74, .78)); B_ = mix(B_, lin('#2a1a10'), .35 * np.clip(fac, 0, 1) * ss(k, .6, .4)); hi = q3 @ unit(A([.70, .45 * o['sd'], .52])); B_ = mix(B_, lin('#dfeaf5'), .85 * ss(hi, .962, .978)); return mix(C, B_, g), .0006 * f * (1 - g)
    if part in ('feeler', 'horn', 'scale', 'palp'):
        C, h = amber(P); C = mix(C, GLOW, .42); C = mix(C, CREAM, .35 * ss(m, -.1, .7)); a = np.cos((v - .25) * 2 * np.pi)      # a = 1 on top
        if part == 'feeler': C = red(P); d = a - .80 + .10 * n; C = mix(C, WINE, .5 * np.exp(-((d + .08) / .08) ** 2)); C = mix(C, WHITE, ss(d, -.03, .05)); C = C * (1 - .35 * np.exp(-((1 - u) / .06) ** 2))[..., None]
        if part == 'scale': C = mix(C, red(P), .30 * ss(u, .1, .5) * ss(q, .6, .2)); d = np.minimum(np.abs(q - .80), 1) ; C = mix(C, WHITE, .95 * ss(np.abs(b * o.get('sd', 1) + .30), .30, .22) * ss(u, .05, .15) * ss(u, .97, .88)); h = h + .002 * np.sin(b * 16)
        if part == 'horn': C = mix(C, RED, .18 * ss(n, 0, .6)); C = mix(C, CREAM, .3 * ss(a, .75, .95))
        if part == 'palp': C = mix(C, CREAM, .30 * ss(np.abs(np.sin(v * 2 * np.pi)), .30, .05)); C = mix(C, HONEY, .4); h = h + .0006 * np.sin(u * 40)
        return C, h
    if part == 'whip':      # white rods of a thousand rings, red where they begin
        C = WHITE * (.95 + .05 * np.sin(u * o['long'] * 120))[..., None]; C = mix(red(P), C, np.clip(ss(u + .008 * n, .030, .11) + .75 * ss(np.sin(u * o['long'] * 60), .2, .8) * ss(u, .02, .05), 0, 1)); C = mix(C, mix(WHITE, HONEY, .5), .5 * ss(u, .7, 1.)); return C, .0012 * np.sin(u * o['long'] * 120)
    if part == 'limb':
        C, h = amber(P); s = lerp(*o['span'], u); C = mix(C, GLOW, .22 + .22 * ss(s, .3, 1.)); j = np.exp(-((1 - u) / .06) ** 2) + np.exp(-(u / .05) ** 2); C = mix(C, mix(ORANGE, GLOW, .5), .45 * np.clip(j, 0, 1)); C = mix(C, CREAM, .22 * ss(np.cos((v - .25) * 2 * np.pi), .7, 1.))
        if o['key'] == 'jaw' and o['j'] >= 1: k = ss(np.cos((v - .25) * 2 * np.pi) + .12 * n, -.35, -.15) * ss(s, .33, .37); C = mix(C, WHITE, k)
        if o['key'] == 'pick' and o['j'] in (1, 2): C = mix(C, WHITE, .80 * ss(np.cos((v - .25) * 2 * np.pi) + .12 * n, .1, .3))
        if o['key'] == 'claw' and o['j'] == 3: C = mix(C, mix(ORANGE, WHITE, .5), .6 * ss(u, .5, .9))
        if o.get('beads'): r = np.sin(u * np.pi * 22); C = C * (1 - .12 * ss(r, .6, 1.))[..., None]; h = h + .002 * r
        return C, h
    if part == 'brush': return mix(HONEY, WHITE, .7) * np.ones(P.shape), 0 * u
    C, h = amber(P); return mix(C, CREAM, .30 + .25 * ss(u, .3, 1.)), h      # swimmerets


def inside_lysmata_amboinensis(X, Z, s):
    """what one sees through its clear flanks: (colour, half width) over the side view. Muscle fills the tail in slanting bundles, roe hangs under it; in the chest the brown liver, the dark stomach, a pale heart, and the gills in combs along each side"""
    P = np.stack([X, 0 * X, Z], -1); n = noise(P * 3, 31); m = noise(P * 8, 32); C = np.ones(X.shape + (3,)) * HONEY; w = np.zeros(X.shape)
    def lay(c, k, width):      # a soft body: k = 1 in its middle, 0 at its rim
        nonlocal C, w
        t = ss(k, .0, .35); C = mix(C, c, t); w = np.where(k > 0, np.maximum(w * (1 - t), width * np.sqrt(np.clip(1 - (1 - np.clip(k, 0, 1)) ** 2, 0, 1))), w)
    x = np.clip(X, -1.7, 1.); low = np.interp(X, [-1.6, -1.2, -.7, -.1, .1], [1.05, 1.02, .93, .92, .95]); tail = ss(X, .06, -.06)
    band = np.sin((X + .55 * np.abs(Z - 1.32) + .02 * n) * 30); lay(mix(lin('#e4a873'), lin('#ad5f34'), .8 * ss(band, -.2, -1.)) * (1 + .12 * m)[..., None], np.clip((Z - low - .16 + .02 * n) / .12, 0, 1) * tail, .30)
    egg = cells(X * 17, Z * 17); lay(mix(lin('#4c4a1a'), lin('#b0a24a'), ss(egg, .05, .55)), np.clip((low + .20 + .03 * n - Z) / .10, 0, 1) * np.clip((Z - low - .015) / .05, 0, 1) * ss(X, -.02, -.14) * ss(X, -1.02, -.80), .26)
    ball = lambda a, c, r, q, tilt=0.: 1 - np.hypot((X - a + tilt * (Z - c)) / r, (Z - c) / q) + .10 * n + .05 * m
    lay(lin('#6a2a10') * (1 + .25 * m)[..., None], ball(.40, 1.34, .32, .22, .5) * 1.3, .36); lay(lin('#2c0f0c'), ball(.69, 1.42, .14, .15) * 1.3, .22); lay(lin('#e6b79a'), ball(.09, 1.47, .10, .10) * 1.8, .13)
    comb = np.sin(X * 74 + 9 * (Z - 1.1) * (X - .3) + 9 * (Z - 1.1) ** 2 + 1.6 * n); k = np.clip((1.20 - .9 * (X - .34) ** 2 - Z + .03 * m) / .16, 0, 1) * np.clip((Z - 1.00) / .06, 0, 1) * ss(X, .03, .09) * ss(X, .72, .58); lay(mix(lin('#9c5030'), lin('#e6b283'), ss(comb, -.9, .9)), k * (.55 + .45 * ss(comb, -.9, .2)), .37)
    from scipy.ndimage import gaussian_filter as g; px = X.shape[1] / (X[0, -1] - X[0, 0]); return np.clip(np.stack([g(C[..., i], .010 * px) for i in range(3)], -1), 0, 1), g(w, .012 * px)      # soft bodies: no hard line lies inside


# ---- the harlequin shrimp, purple variety: pearl white, peach where no spot is near; spots with a purple rim melting inward to rose; each ringed by a thin line of straw
IVORY, WARM, PEACH, HALO, RIM, INK, HEART, MAUVE, ROSE, COOL, NET = (lin(h) for h in ('#d8d0de', '#ead6cc', '#e0a298', '#dcc07a', '#641a76', '#2a0834', '#842660', '#ac5a9c', '#e2a2b2', '#c2bfe8', '#a05a5a'))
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
        C = mix(C, HALO, (.05 + .6 * ed ** 1.5) * np.exp(-((f + .010 + .006 * ed) / (.007 + .009 * ed)) ** 2)); C = mix(C, IVORY, .5 * np.exp(-((f + .045) / .018) ** 2)); r = np.maximum(f, 0) / np.maximum(R, .05); wob = .16 * n + .30 * (own[..., 0] - .5)
        dark = mix(RIM, HEART, .85 * ss(r + wob, .12, .60)); dark = mix(dark, MAUVE, .40 * ss(r + wob, .45, 1.)); pearl = mix(RIM, MAUVE, ss(r + wob, .08, .32)); pearl = mix(pearl, ROSE, ss(r + wob, .24, .58)); pearl = mix(pearl, IVORY, (.35 + .4 * own[..., 1]) * ss(r + wob, .45, .95)); S = mix(dark, pearl, glow)
        S = mix(S, INK, (.55 + .4 * ed) * np.exp(-((f - .006) / (.008 + .010 * ed)) ** 2)); S = S * (1 + .03 * fine[..., None]); return mix(C, S, ss(f, -.0035, .0035)), -.0030 * ss(f, -.02, .01) + .0006 * fine * (f < 0) + .0010 * n, f
    def lace(across_, along, k, tip=IVORY):      # winding lines on clear skin
        w = maze(np.where(inner, 1 - v, v) * 4 * across_, u * along + inner * 7); k = k * (1 - .75 * ss(np.abs(b), .55, .98)); C = mix(mix(IVORY, PEACH, .25), mix(MAUVE, NET, .35), np.clip(.44 * ss(w, .15, .9) * k, 0, 1)); return mix(C, tip, 1 - k), .0016 * w * k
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
        C, h, f = coat(P, _KEEP[k], .070, .40); bare = f < -.02; ro = np.maximum(np.abs(b), np.abs(2 * u - 1)); thr = noise(np.stack([u * 2.2, b * 19, 0 * u], -1), 71); C = mix(C, PEACH, .34 * ss(noise(P * 3.1, 61), 0, .8) * bare); C = mix(C, mix(PEACH, MAUVE, .35), .20 * ss(thr, .15, .7) * ss(u, .1, .3) * bare); C = mix(C, PEACH, .24 * ss(ro, .75, .3) * bare); C = mix(C, COOL, .45 * ss(ro, .72, .98) * bare)
        w = ss(u, .20, .06); net = cells(u * 13, b * 7); C = mix(C, mix(IVORY, NET, .35 * ss(net, .3, .7)), .8 * w); C = mix(C, IVORY, .75 * np.exp(-((1 - np.abs(b)) / .045) ** 2) * (f < 0)); return np.where(inner[..., None], mix(C, IVORY, .35) * .86, C), h + .0012 * thr + .004 * w * net
    if part == 'pad':      # pearl, a peach ring like an eye on the outer face, faint cells
        v = np.mod(v + .25, 1.); q = 10.; net = cells(P[..., 0] * q + P[..., 1] * q * .7, P[..., 2] * q + P[..., 1] * q * .7); d = np.hypot(u - .5, (np.mod(v, .5) - .25) * 2.2); mark = np.exp(-((d - .21) / .07) ** 2) * (o['j'] >= 2) + .25 * np.exp(-(d / .3) ** 2); C = mix(IVORY, PEACH, np.clip(.06 * ss(net, .15, .6) + .60 * mark, 0, 1)); C = mix(C, NET, np.clip(.06 * ss(net, .10, .7) + .14 * mark, 0, 1) * (o['j'] > 0)); C = mix(C, MAUVE, (.55 * np.exp(-(d / .10) ** 2) + .30 * np.exp(-((d - .25) / .03) ** 2)) * (o['j'] >= 2)); C = mix(C, MAUVE, .40 * ss(u, .16, .04) * (o['j'] > 0)); rm = np.minimum(np.mod(v, .5), .5 - np.mod(v, .5)) * 4; return mix(C, IVORY * 1.04, .8 * ss(rm, .45, .10)), 0 * net
    if part == 'scale': return lace(4.2, 24, ss(u, 1.02, .82))
    if part == 'flap': return lace(3.8, 25, ss(u, .95, .55), lin('#e8e4f4'))
    if part == 'feeler': return lace(1., 8, .45 + 0 * u)
    if part == 'rostrum': C, h = lace(1.2, 12, .75 * ss(u, 1., .5) * ss(u, .1, .3)); return mix(C, MAUVE, .5 * ss(u, .7, 1.)), h
    if part == 'brow': return mix(IVORY, PEACH, np.clip(.4 + .3 * n, 0, 1)), 0 * u
    if part == 'core': C = mix(lin('#4a2348'), lin('#c98f88'), np.clip(.30 + .3 * n + .5 * ss(P[..., 0], .5, .9), 0, 1)); w = maze(P[..., 1] * 15, P[..., 2] * 15); return mix(C, mix(mix(IVORY, PEACH, .45), MAUVE, .22 * ss(w, .2, .9)), ss(P[..., 0], .84, .92)), 0 * u
    if part == 'palp': w = maze(P[..., 1] * 15, P[..., 2] * 15); return mix(mix(IVORY, PEACH, .30), MAUVE, .16 * ss(w, .2, .9) + .55 * ss(u, .72, .95)), .001 * w
    if part == 'horn': return mix(IVORY, PEACH, np.clip(.35 + .4 * n, 0, 1)), 0 * u
    if part == 'whip': return mix(IVORY, lin('#c9b0c4'), ss(u, .2, 1.)), .001 * np.sin(u * o['long'] * 90)
    if part == 'eye':
        q3 = unit(P - o['c']); g = ss(u, o['edge'] - .02, o['edge'] + .02); C = mix(IVORY, PEACH, .30 * ss(cells(v * 6, u * 9), .3, .7)); C = mix(C, RIM, .8 * np.exp(-((u - o['edge'] + .10) / .035) ** 2)); k = q3 @ unit(A([.88, .46 * o['sd'], .06])); B_ = mix(lin('#cfc6ea'), lin('#8f7ac4'), ss(k, -.4, .5)); B_ = mix(B_, lin('#4a2a86'), .85 * ss(k, .50, .57)); B_ = mix(B_, lin('#e0a83c'), ss(k, .60, .66)); B_ = mix(B_, lin('#0a0614'), ss(k, .72, .76)); hi = q3 @ unit(A([.80, .30 * o['sd'], .46])); return mix(C, mix(B_, lin('#f2f4ff'), .9 * ss(hi, .955, .972)), g), 0 * u
    if part == 'limb':      # purple and white by turns, one tune from hip to toe
        a = np.sum(0 * P, -1) + lerp(*o['span'], u) + (.010 * noise(P * 10, 9) + .004 * noise(P * 30, 9)); d = np.min(np.stack([np.maximum(p - a, a - q) for p, q in BANDS]), 0); C = mix(IVORY, lin('#e2dcf0'), .4 * ss(noise(P * 9, 4), -.2, .8)); C = mix(C, HALO, .3 * np.exp(-((d - .012) / .010) ** 2)); S = mix(RIM, INK, .30 + .4 * ss(-d, .0, .05)); return mix(C, S, ss(-d, -.007, .007)), .002 * noise(P * 40, 8)
    if part in ('fan', 'telson'):
        C = mix(IVORY, PEACH, .45 * ss(u, .20, .5) * ss(u, .80, .6)); d = u - .76 - .03 * n; C = mix(C, HALO, .5 * np.exp(-((d + .03) / .03) ** 2)); C = mix(C, mix(RIM, MAUVE, ss(d, .06, .18)), ss(d, -.01, .01) * (1 - ss(u, .94, .97))); return C, .004 * np.sin(b * 22) * ss(u, .1, .3)
    return mix(PEACH, IVORY, .3 + .6 * ss(u, .2, 1.)), .002 * np.sin(b * 20)      # swimmerets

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
    def shell(C, k=1.): return C * (1 + (.05 * n + .05 * m + .04 * f) * k)[..., None]
    if part == 'hull':
        Q = s.bare(u, v); d, who, front, low = s.fields(Q); x, y, z = Q[..., 0], np.abs(Q[..., 1]), Q[..., 2]; is_ = lambda *q: np.isin(who, [s.names.index(i) for i in q]); d = d + .0085 + .0022 * m + .0040 * n
        red = mix(BRICK, EMBER, np.clip(.20 + .6 * n, 0, 1)); red = mix(red, RUST, .70 * ss(d, .050, .012)); red = mix(red, EMBER, .50 * ss(d, .05, .11)); net = cells(P[..., 0] * 26, P[..., 1] * 26 + P[..., 2] * 20); red = mix(red, RUST, .28 * ss(net, .22, .0)); red = mix(red, RUST, .55 * ss(noise(P * 9, seed + 52), .05, .6) * ss(d, .02, .06)); red = mix(red, lin('#c8704a'), .45 * ss(noise(P * 7, seed + 53), .15, .7)); red = mix(red, RUST, .45 * stars(P, 40, seed, .30)); red = mix(red, BONE, .10 * stars(P, 21, seed + 3, .16))
        pale = mix(BONE, BUTTER, np.clip(.45 + .7 * n, 0, 1)); pale = mix(pale, lin('#b98a6a'), .38 * ss(n - .4 * m, -.1, -.7)); pale = mix(pale, EMBER, .34 * stars(P, 30, seed + 5, .24) * ss(d, .012, .05)); pale = mix(pale, lin('#a87c74'), .30 * ss(d, .045, .014)); C = np.where(is_('crown', 'wedge', 'side', 'hind', 'cheek', 'socket', 'wing', 'flange', 'fore')[..., None], red, pale)
        # the two large fields behind: cream, blushing to red toward the middle and the hem, each with a dark eye in a white ring
        b = is_('back'); e = np.hypot((x + .165) / .034, (y - .205 - .10 * (x + .165)) / .020); C = mix(C, red, b * .95 * ss(x + .35 * y, -.17, -.27) * ss(x, -.455, -.42)); C = mix(C, BONE, b * ss(e, 2.5, 1.9)); C = mix(C, NIGHT, b * ss(e, 1.15, .9))
        # the cheek: a red pane with a slit and a drop, both ringed in white
        b = is_('cheek'); t = .35; p, q = y - .315, z - .762; e = np.hypot((p * np.cos(t) - q * np.sin(t)) / .013, (p * np.sin(t) + q * np.cos(t)) / .030); e2 = np.hypot((z - .832 + .25 * (y - .32)) / .010, (y - .315) / .045); C = mix(C, BONE, b * np.maximum(ss(e, 2.1, 1.6), ss(e2, 2.0, 1.5))); C = mix(C, NIGHT, b * np.maximum(ss(e, 1.15, .9), ss(e2, 1.1, .9)))
        b = is_('socket'); C = mix(C, BONE, b * ss(np.abs(np.mod((z - .87 + .3 * (y - .3)) / .042, 1) - .5), .20, .26))
        C = mix(C, BONE, is_('wing') * ss(z - .5 * (y - .44), .775, .745)); C = mix(C, BONE, is_('flange') * ss(y - .6 * (z - .62), .325, .345)); C = mix(C, BUTTER, is_('rim') * .45)
        # the mask: white, rosy at its edges, an orange brow with an arch, the black line over the mouth
        b = is_('mask'); W = mix(BONE, lin('#f6eef0'), .6 * ss(y, .16, .05)); W = mix(W, lin('#d98f86'), .45 * ss(n + .3 * m, .1, .7) * ss(z, .74, .86)); W = mix(W, EMBER, .75 * ss(z + .3 * y, .845, .872)); W = mix(W, lin('#b9848c'), .35 * stars(P, 38, seed + 9, .24)); W = mix(W, RUST, .8 * ss(y + .004 * m, .0055, .0030) * ss(z, .800, .815))
        l = np.abs(z - .752 - .7 * y ** 2) / (.0075 * np.sqrt(np.clip(1 - (y / .095) ** 2, 1e-4, 1))); W = mix(W, lin('#e0a0a0'), .7 * np.exp(-((z - .728) / .014) ** 2) * ss(y, .10, .07)); W = mix(W, NIGHT, ss(l, 1.15, .85)); C = np.where(b[..., None], W, C)
        seam = .0150 + .0050 * noise(P * 4, seed + 51) + .0012 * f; C = mix(C, BONE * 1.03, .95 * ss(d, seam, seam - .0045)); C = mix(C, BRICK, .35 * np.exp(-((d - .0068) / .0016) ** 2)); C = mix(C, NIGHT, ss(d, .0060, .0030)); C = mix(C, PLUM, .35 * ss(d, -.004, -.02) * ss(m, -.2, .6)); under = mix(BONE, lin('#c99a94'), np.clip(.35 + .4 * n, 0, 1)); C = np.where((low | (z < .56))[..., None], mix(NIGHT, under, ss(np.where(low, .70 - z, 1.), .004, .014)), C); return shell(C), .0040 * ss(d, .0, .010) + .0010 * f - .0016 * stars(P, 52, seed, .30) * ~b
    if part == 'eye':
        q3 = unit(P - o['c']); g = ss(u, o['edge'] - .02, o['edge'] + .02); C = mix(BONE, BUTTER, .5); w = np.sin(u * 30 + 1.2 * np.sin(v * 2 * np.pi)); C = mix(C, BRICK, ss(w, .05, .35)); C = mix(C, NIGHT, .8 * np.exp(-((u - o['edge'] + .03) / .02) ** 2)); k = q3 @ unit(A([.86, .46 * o['sd'], .10]))
        B_ = mix(lin('#d9623a'), lin('#8c2a1c'), ss(k, -.5, .45)); B_ = mix(B_, BONE, .7 * ss(np.abs(np.sin(q3[..., 2] * 7 + .6)), .22, .10) * ss(k, .52, .40)); B_ = mix(B_, lin('#f0bd4a'), ss(k, .58, .64)); B_ = mix(B_, lin('#08050a'), ss(k, .71, .75)); hi = q3 @ unit(A([.78, .30 * o['sd'], .48])); return mix(C, mix(B_, lin('#f2f4ff'), .9 * ss(hi, .955, .972)), g), .0006 * f * (1 - g)
    if part == 'limb':
        j = o['j']; C = mix(lin('#8d6478'), lin('#bd98a8'), np.clip(.5 + .9 * n, 0, 1)); C = mix(C, EMBER, .60 * ss(a + .9 * n, .1, 1.)); fib = noise(np.stack([a * 6, u * 2, 0 * u + j], -1), 44); C = mix(C, PLUM, .22 * ss(fib, .0, .6)); C = mix(C, PLUM, .45 * ss(a, -.3, -1.)); at = {-1: (), 0: (.30, .66, .97), 1: (.50, .97), 2: (.30, .64, .96), 3: (.24, .52)}[j]; band = 0 * u; long = max(o['span'][1] - o['span'][0], .05) * o['long']
        for q in at: band = np.maximum(band, ss(np.abs(u - q - .035 * m - .020 * f - .03 * a * (q < .9)) * long, .030 - .008 * (q < .9), .020 - .008 * (q < .9))); C = mix(C, PLUM, .55 * ss((q - u) * long, .10, .02) * (u < q))
        bead = (.9 * stars(P, 13, seed + 31, .26 * (.55 + .75 * ss(noise(P * 11, seed + 54), -.5, .5))) * ss(noise(P * 5, seed + 55), -.75, -.35)) * ss(band, .5, .0) * (j >= 0) * (1 - .8 * (j == 3) * ss(u, .3, .6)); C = mix(C, BONE, .30 * ss(band, .02, .5)); C = mix(C, NIGHT, .97 * ss(band, .35, .8)); C = mix(mix(C, PLUM, .5 * ss(stars(P, 13, seed + 31, .36), .1, .9) * (bead < .3) * ss(noise(P * 5, seed + 55), -.75, -.35)), lin('#f3eefa'), .95 * bead)
        if j == 3: C = mix(C, mix(BONE, EMBER, .35), .7 * ss(u, .50, .75)); C = mix(C, NIGHT, .9 * ss(u, .78, .92))
        if j == -1: C = mix(C, NIGHT, .5 * ss(u, .8, .95))
        return shell(C), 0.0016 * bead - .0012 * stars(P, 46, seed, .3) - .0022 * ss(band, .3, .8) + .0006 * f
    if part == 'palp': rim = ss(np.abs(np.sin(v * 2 * np.pi)), .5, .1); C = mix(lin('#8d6470'), lin('#ecdcd8'), np.clip(.10 + 1.0 * rim + .8 * ss(u, .55, .9) + .3 * n, 0, 1)); C = mix(C, NIGHT, .8 * np.maximum(np.exp(-(u / .10) ** 2), .8 * ss(np.abs(np.sin(v * 2 * np.pi)), .14, .05) * (u < .8))); return C, .0010 * m
    if part == 'polyp': C = mix(lin('#e9e6e0'), lin('#c9c9a8'), ss(u, .75, 1.)); st = .5 + .5 * np.sin(v * 2 * np.pi * 12); C = mix(C, lin('#cfa9a4'), .30 * st * ss(u, .5, .2)); return (C if o.get('glass') is None else mix(np.full(P.shape, float(o['glass'])), C, .55 + .25 * st)), .002 * st
    if part == 'finger': C = mix(lin('#a6a2a4'), lin('#a3aba0'), ss(u, .05, .40)); C = mix(C, lin('#ece9dc'), .55 * ss(np.sin(v * 2 * np.pi * 5 + 2 * n), .2, .9) * ss(u, .1, .3)); C = mix(C, lin('#f4f3ee'), .92 * ss(u + .10 * m, .60, .92)); sp = stars(P, 30, seed + 8, .24) * ss(u, .8, .5); C = mix(C, lin('#f6f4ff'), .6 * sp); film = np.clip(.10 + .16 * ss(np.sin(v * 2 * np.pi * 5 + 2 * n), .2, .9) + .66 * ss(u + .08 * m, .62, .97) + .5 * sp, 0, 1); return (C if o.get('glass') is None else mix(np.full(P.shape, float(o['glass'])), C, film)), .003 * sp
    if part == 'feeler': return mix(lin('#c9a6b8'), BONE, ss(np.sin(u * 14 + 1), -.2, .4)), 0 * u
    if part == 'whip': return mix(NIGHT, EMBER, .5 * ss(np.sin(u * 40), .3, .8)), 0 * u
    return mix(BONE, EMBER, np.clip(.4 + .4 * n, 0, 1)), 0 * u
