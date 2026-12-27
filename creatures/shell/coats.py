"""coats.py 0.1.0: what each shrimp wears. One function a species: (part, points, u, v, info) -> (colour, relief height). The maker calls it for every piece; b = -1 .. 1 across a plate, 0 on the ridge of the back.
Marks are drawn as edges that wander with a noise the whole animal shares, and every colour lies in layers: ground, deeper flesh behind it, pigment stars, line at the edge."""
import numpy as np
from kit import A, cells, lerp, lin, mix, noise, ss, unit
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
    def amber(P):      # glassy sides: honey over orange flesh, muscle bundles and gut shining through, few red stars
        x, z = P[..., 0], P[..., 2]; C = mix(AMBER, HONEY, np.clip(.5 + .8 * n, 0, 1)); C = mix(C, GLOW, .70 * ss(z, 1.42, 1.02) * ss(x, -.1, .25)); C = mix(C, OLIVE, .38 * ss(x, .02, -.18) * ss(x, -1.0, -.6) * ss(z, 1.30, 1.0)); organ = np.exp(-((x - .40 + .60 * (z - 1.40)) / .17) ** 2 - ((z - 1.44) / .20) ** 2) * (.8 + .5 * m); C = mix(C, SHADE, np.clip(-.05 + .85 * organ, 0, .85))
        roe = cells(x * 15 + z * 2, z * 15 + P[..., 1] * 6) * ss(x, -.12, -.3) * ss(x, -1.15, -.75) * ss(z, 1.24, 1.02); C = mix(C, mix(OLIVE, HONEY, .55), .42 * ss(roe, .15, .7)); C = mix(C, SHADE, .16 * ss(roe, .12, .0) * ss(z, 1.24, 1.02) * ss(x, -.12, -.3) * ss(x, -1.15, -.75))      # eggs under the tail, seen through its flaps
        fib = np.sin((x * 1.0 + z * .85) * 44 + 3.2 * n) * ss(x, .0, -.12); gill = np.sin(x * 62 + 2.5 * n + z * 6) * ss(x, .06, .16) * ss(x, .72, .5) * ss(z, 1.45, 1.2); C = mix(C, CREAM, .12 * ss(fib, -.2, 1.)); C = mix(C, SHADE, .30 * ss(gill, -.4, 1.)); C = C * (1 + .07 * m + .04 * f)[..., None]
        st = stars(P, 26, seed, .17) * ss(noise(P * 2.2, 17), -.35, .5); return mix(C, RED, .55 * st), .0010 * fib + .0014 * gill + .0008 * f
    def red(P, k=None):
        C = mix(RED, DEEP, .60 * ss(n + .15 * m, -.05, .9)); C = mix(C, ORANGE, .22 * ss(noise(P * 2.0, 19), .05, .8)); C = mix(C, WINE, .12 * stars(P, 60, seed + 3, .26)); return C * (1 + .06 * f)[..., None]
    def band(C, h, low, white, P):
        """the back: white on the ridge, red down to `low`, over what C is"""
        w = .024 * n + .009 * m + .002 * f; R = red(P); d = low + 1.2 * w - q; R = mix(R, WINE, .45 * np.exp(-((d - .012) / .014) ** 2)); lace = .6 * stars(P, 74, seed + 6, .40 * ss(d, -.050, .004)); C = mix(C, ORANGE, .45 * ss(d, -.085, .0)); K = np.clip(.97 * ss(d, -.016, .016) + .5 * lace, 0, 1); C = mix(C, R, K); d = white + .7 * w + .010 * np.abs(m) - q; C = mix(C, WINE, .55 * np.exp(-((d + .010) / .011) ** 2)); W_ = WHITE * (1 - .06 * ss(f, .1, .9) - .05 * ss(m, .1, .8))[..., None]; k = ss(d, -.013, .012); W_ = mix(W_, lin('#e3b7b4'), .55 * np.exp(-((d - .006) / .012) ** 2)); W_ = mix(W_, RED, 0 * d); return mix(C, W_, k), h * (1 - .7 * K) + .0012 * K * m
    if part == 'carapace':
        x = P[..., 0]; C, h = amber(P); low = PchipInterpolator([0, .35, .7, .95, 1.1], [.385, .385, .375, .365, .35])(np.clip(x, 0, 1.1)); C, h = band(C, h, low, .058 + .012 * ss(x, .95, .4), P); C = mix(C, CREAM, .30 * np.exp(-((1 - q) / .03) ** 2)); return np.where(inner[..., None], C * .55, C), h * ~inner
    if part == 'ring':
        i = o['i']; k = lerp(*o['at'], u); C, h = amber(P); low = PchipInterpolator([-.3, 0, 1, 2, 3, 4, 5, 5.6, 6.3], [.375, .375, .385, .44, .50, .59, .80, 1.15, 1.2])(np.clip(k, -.3, 6.3)); white = .064 - .0 * k; T_ = ss(np.abs(k - 5.50 - .10 * q), .24, .10) * .36 * (i == 5); white = np.where(k > 5.72, -.1, np.maximum(white, T_ - .05)) if i == 5 else white + 0 * k; C, h = band(C, h, low, white, P)
        rim = np.exp(-((1 - u) / .030) ** 2) * (i > 0); C = mix(C, mix(C, CREAM, .5), .45 * rim * ss(q, low - .02, low + .05) + .06 * rim); C = C * (1 - .30 * np.exp(-((1 - u - .062) / .020) ** 2))[..., None]; under = np.where(u > o['lap'][0], np.exp(-np.maximum(u - o['lap'][0], 0) / .055), 1.) + np.where(u < o['lap'][1], np.exp(-np.maximum(o['lap'][1] - u, 0) / .055), 1.); C = C * mix(np.ones(3), A([.55, .42, .42]), np.clip(under, 0, 1) * .8); hem = np.exp(-((1 - q) / .035) ** 2) * (i < 5); C = mix(C, CREAM, .40 * hem); h = h + .0035 * rim; return np.where(inner[..., None], C * .55, C), h * ~inner
    if part == 'brow': C, h = amber(P); return mix(C, red(P), .8), h
    if part == 'core': C, h = amber(P); C = mix(C, GLOW, .35); return C * .88, h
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
        q3 = unit(P - o['c']); g = ss(u, o['edge'] - .02, o['edge'] + .02); C = mix(mix(CREAM, RED, .25 + .3 * n), WHITE, .5 * ss(np.sin(v * 2 * np.pi * 1.0 + .6), .5, .8)); k = q3 @ unit(A([.74, .64 * o['sd'], .16])); fac = np.abs(np.sin(q3[..., 0] * 46)) ** 12 + np.abs(np.sin(q3[..., 2] * 46)) ** 12
        B_ = mix(lin('#b98a4e'), lin('#7a4a22'), ss(k, -.5, .40)); B_ = mix(B_, lin('#e0a24a'), .0 * k); B_ = mix(B_, lin('#e3a13c'), .8 * ss(k, .60, .68)); B_ = mix(B_, lin('#050407'), ss(k, .74, .78)); B_ = mix(B_, lin('#2a1a10'), .35 * np.clip(fac, 0, 1) * ss(k, .6, .4)); hi = q3 @ unit(A([.70, .45 * o['sd'], .52])); B_ = mix(B_, lin('#dfeaf5'), .85 * ss(hi, .962, .978)); return mix(C, B_, g), .0006 * f * (1 - g)
    if part in ('feeler', 'horn', 'scale', 'palp'):
        C, h = amber(P); C = mix(C, GLOW, .42); C = mix(C, CREAM, .35 * ss(m, -.1, .7)); a = np.cos((v - .25) * 2 * np.pi)      # a = 1 on top
        if part == 'feeler': C = red(P); d = a - .80 + .10 * n; C = mix(C, WINE, .5 * np.exp(-((d + .08) / .08) ** 2)); C = mix(C, WHITE, ss(d, -.03, .05)); C = C * (1 - .35 * np.exp(-((1 - u) / .06) ** 2))[..., None]
        if part == 'scale': C = mix(C, red(P), .30 * ss(u, .1, .5) * ss(q, .6, .2)); d = np.minimum(np.abs(q - .80), 1) ; C = mix(C, WHITE, .9 * ss(d, .16, .08) * ss(u, .05, .15)); h = h + .002 * np.sin(b * 16)
        if part == 'horn': C = mix(C, RED, .18 * ss(n, 0, .6)); C = mix(C, CREAM, .3 * ss(a, .75, .95))
        if part == 'palp': C = mix(C, CREAM, .12 + .4 * ss(np.abs(np.sin(v * 2 * np.pi)), .35, .05)); C = mix(C, mix(ORANGE, GLOW, .5), .4 * ss(u, .6, 1.)); h = h + .0006 * np.sin(u * 40)
        return C, h
    if part == 'whip':      # white rods of a thousand rings, red where they begin
        C = WHITE * (.95 + .05 * np.sin(u * o['long'] * 120))[..., None]; C = mix(red(P), C, np.clip(ss(u + .008 * n, .030, .11) + .75 * ss(np.sin(u * o['long'] * 60), .2, .8) * ss(u, .02, .05), 0, 1)); C = mix(C, mix(WHITE, HONEY, .5), .5 * ss(u, .7, 1.)); return C, .0012 * np.sin(u * o['long'] * 120)
    if part == 'limb':
        C, h = amber(P); s = lerp(*o['span'], u); C = mix(C, GLOW, .30 + .25 * ss(s, .3, 1.)); j = np.exp(-((1 - u) / .06) ** 2) + np.exp(-(u / .05) ** 2); C = mix(C, mix(ORANGE, GLOW, .5), .45 * np.clip(j, 0, 1)); C = mix(C, CREAM, .22 * ss(np.cos((v - .25) * 2 * np.pi), .7, 1.))
        if o['key'] == 'jaw' and o['j'] >= 1: k = ss(np.cos((v - .25) * 2 * np.pi) + .12 * n, -.35, -.15) * ss(s, .33, .37); C = mix(C, WHITE, k)
        if o['key'] == 'pick' and o['j'] in (1, 2): C = mix(C, WHITE, .80 * ss(np.cos((v - .25) * 2 * np.pi) + .12 * n, .1, .3))
        if o['key'] == 'claw' and o['j'] == 3: C = mix(C, mix(ORANGE, WHITE, .5), .6 * ss(u, .5, .9))
        if o.get('beads'): r = np.sin(u * np.pi * 22); C = C * (1 - .12 * ss(r, .6, 1.))[..., None]; h = h + .002 * r
        return C, h
    if part == 'brush': return mix(HONEY, WHITE, .7) * np.ones(P.shape), 0 * u
    C, h = amber(P); return mix(C, HONEY, .4), h      # swimmerets
