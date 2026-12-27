"""star.py 0.1.0: a sea star on its back, food for the harlequin pair (engine/godot/fish/sea_star.gd). Same kit, same files as shrimp.py: one closed skin for the whole star, small tubes for its feet.
usage: star.py fromia_monilis OUT [--shape]"""
from kit import *
from shrimp import main
from coats import stars
RED, BRICK, CREAM, SAND, PEACH, FOOT, DARK = (lin(h) for h in ('#b8321c', '#8c2416', '#ecd3a8', '#d9a878', '#dc8a58', '#f3e2bd', '#5e2018'))
STEP = 2 * np.pi / 5
class Star:
    SOLIDS = {'root': ['root', 'arm1a', 'arm2a', 'arm3a', 'arm4a', 'arm5a', 'arm1b', 'arm2b', 'arm3b', 'arm4b', 'arm5b']}; BOX = []
    def __init__(s, r, seed): s.r, s.rng, s.S, s.B = r, np.random.default_rng(seed), [], {}; s.arms = A(r['arms'], float); s.outline()
    wide = lambda s, x: s.r['wide'] * (1 - np.clip(x, 0, 1) ** 1.35) ** .60
    def outline(s):
        """how far the rim lies from the middle, by the angle off an arm's own line (0 .. half a step), and the angle by true length along that rim"""
        w = np.linspace(0, STEP / 2, 1500); lo, hi = np.zeros(1500), np.ones(1500)
        for _ in range(40): m = (lo + hi) / 2; inn = m * np.tan(w) <= s.wide(m); lo, hi = np.where(inn, m, lo), np.where(inn, hi, m)
        R = lo / np.cos(w); from scipy.ndimage import gaussian_filter1d
        R = lerp(R, gaussian_filter1d(R, 110, mode='mirror'), ss(w, .12, STEP / 2)); s.w, s.R = w, R; L = np.concatenate([[0], np.cumsum(np.hypot(np.diff(R * np.cos(w)), np.diff(R * np.sin(w))))]); s.L = L / L[-1]
    def coords(s, u, v):
        """u: middle of the upper face, over the rim (.5), to the middle of the back. -> arm, along it, off its line (signed), how near its edge 0..1, out 0..1, rim length"""
        k = np.mod(v, 1.) * 5; i = np.floor(k).astype(int) % 5; f = (k - np.floor(k)) * 2 - 1; q = np.abs(f); w = np.interp(q, s.L, s.w); out = 1 - np.abs(2 * u - 1); out = np.sin(out * np.pi / 2) * .5 + out * .5
        bead = np.abs(np.sin(q * s.r['rim_plates'] * np.pi)) ** .6; R = np.interp(w, s.w, s.R) * (1 + .016 * (bead - .6) * ss(q, 0, .04)); x, y = out * R * np.cos(w), out * R * np.sin(w); return i, x, y * np.sign(f), np.clip(y / np.maximum(s.wide(x), 1e-3), 0, 1), out, q
    def lift(s, i, x, y, z):
        """a flat arm in its own frame -> the living star: turned its own way, bent aside, its tip curled up"""
        a = np.deg2rad(s.arms[i, 0]); near = ss(np.abs(y), s.r['wide'] * 1.1, 0); y2 = y + s.arms[i, 2] * x ** 2 * 1.6; c = s.arms[i, 1]; b = c * np.clip(x - .22, 0, 1) ** 1.7 * .70; x2 = x - .33 * b * b - .30 * c * z * np.clip(x - .22, 0, 1)
        z2 = z + b; return np.stack([x2 * np.cos(a) - y2 * np.sin(a), x2 * np.sin(a) + y2 * np.cos(a), z2 + s.r['thick'] + .02], -1)
    def skin(s, u, v):
        i, x, y, q, out, _ = s.coords(u, v); T = s.r['thick'] * (1 - .72 * np.clip(x, 0, 1) ** .9); end = np.sqrt(np.clip(1 - out ** 14, 0, 1)); m = ss(x, .05, .15) * ss(x, 1., .9); g = np.exp(-(y / .036) ** 2) * m
        top = T * .46 * np.sqrt(np.clip(1 - q ** 5, 0, 1)) + .018 * np.exp(-((np.abs(y) - .072) / .022) ** 2) * m - .062 * g - .07 * np.exp(-(out * .42 / .05) ** 2); low = -T * np.clip(1 - q ** 3.6, 0, 1) ** .5; return s.lift(i, x, y, np.where(u < .5, top, low) * end)
    def make(s):
        r = s.r; s.B['root'] = (None, A([0, 0, 0.]))
        for i in range(5):
            for n, x, par in (('a', .30, 'root'), ('b', .62, 'arm%da' % (i + 1))): s.B['arm%d%s' % (i + 1, n)] = (par, s.lift(A([i]), A([x]), A([0.]), A([0.]))[0])
        def bone(u, v): i, x = s.coords(u, v)[:2]; nm = np.array(['arm%d' % (k + 1) for k in range(5)], object)[i]; a, b = ss(x, .20, .42), ss(x, .52, .74); return [('root', 1 - a), (nm + 'a', a * (1 - b)), (nm + 'b', a * b)]
        s.S.append(Surface('skin', s.skin, 62, 330, bone, s.coat, thin=lambda u, v, P: .10 + .25 * ss(s.coords(u, v)[4], .85, 1.), least=(9, 60)))
        n = r['feet']; L, r0 = r['foot']
        for i in range(5):
            for sd in (-1, 1):
                for k in range(n):
                    x = .13 + .74 * (k + .25 * (sd > 0) + s.rng.normal(0, .08)) / (n - 1); far = 1 - .45 * x; h = s.rng.normal(0, .3, 2); I = A([i]); p0 = s.lift(I, A([x]), A([sd * .020]), A([-.012]))[0]; up = unit(s.lift(I, A([x]), A([sd * .020]), A([.03]))[0] - p0); side = unit(s.lift(I, A([x]), A([sd * .05]), A([-.012]))[0] - p0); fw = np.cross(side, up)
                    ln = L * far * (1 + s.rng.normal(0, .18)); a = p0 + up * ln * .5 + side * ln * .22; b = p0 + up * ln * (.92 - .2 * abs(h[0])) + side * ln * (.55 + .3 * h[0]) + fw * ln * .8 * h[1]; own = 'foot%d' % (k % 3); name = own if i == 0 and sd == -1 and k < 3 else 'foot%d_%d_%d' % (i, sd, k)
                    s.S.append(Surface(name, tube([p0, a, b], [(0, r0 * 1.15 * far), (.55, r0 * .85 * far), (.80, r0 * .72 * far), (.90, r0 * 1.35 * far), (1, r0 * 1.3 * far)], ends=(.05, .07)), 12, 8, 'arm%d%s' % (i + 1, 'b' if x > .62 else 'a') if x > .3 else 'root', s.foot, thin=lambda u, v, P: .45 + .3 * u, share=None if name == own else own, dens=1.2, least=(5, 4)))
        s.info = {}; return s
    def foot(s, P, u, v): n = noise(P * 30, 5); C = mix(FOOT, PEACH, .35 * ss(u, .5, 0) + .10 * ss(n, 0, .8)); return mix(C, CREAM, .6 * ss(u, .84, .92)), .0008 * np.sin(u * 60)
    def coat(s, P, u, v):
        i, x, y, q, out, e = s.coords(u, v); up = u < .5; n = noise(P * 4, 3); m = noise(P * 13, 4); f = noise(P * 45, 6); ay = np.abs(y)
        # the upper (mouth) side: small plates in rows beside the groove, pale; the rim's big plates, cream with red between; toward the tips the red of the back comes round
        pl = cells(x * 26, y * 26, 3); row = np.abs(np.sin(x * 26 * np.pi / 1.15)); C = mix(PEACH, SAND, ss(pl, .1, .7)); C = mix(C, CREAM, .55 * ss(pl, .45, .95) * (1 - .5 * ss(n, -.2, .6))); C = mix(C, RED, .75 * ss(x + .06 * n, .66, .92)); h = .010 * ss(pl, .05, .6)
        lip = ss(ay, .118, .098) * ss(ay, .040, .052) * ss(x, .06, .12); C = mix(C, mix(PEACH, CREAM, .25 + .75 * ss(row, .35, .8)), lip); h = lerp(h, .012 * ss(row, .2, .8), lip); gr = ss(ay, .046, .026) * ss(x, .04, .1); C = mix(C, mix(DARK, PEACH, .30), .85 * gr); C = mix(C, DARK, .9 * ss(out * .42, .065, .03))
        # its back: red, with raised cream plates like beads
        p2 = cells(P[..., 0] * 13, P[..., 1] * 13, 8); B = mix(RED, BRICK, ss(n, -.3, .6)); B = mix(B, CREAM, .9 * ss(p2, .42, .60)); C = np.where(up[..., None], C, B); h = np.where(up, h, .016 * ss(p2, .3, .7))
        bead = np.abs(np.sin(e * s.r['rim_plates'] * np.pi)); rim = ss(q, .78, .86) * ss(out, .60, .80); odd = (np.floor(e * s.r['rim_plates']) % 3 == 1) * 1.; D = mix(mix(CREAM, RED, .85 * np.clip(odd + ss(e, .20, .02), 0, 1)), BRICK, ss(bead, .55, .20)); D = mix(D, CREAM, .25 * ss(f, .2, .8)); C = mix(C, D, rim); h = lerp(h, .022 * ss(bead, .1, .8), rim)
        C = mix(C, BRICK, .30 * ss(m, .15, .7) * (1 - rim)); C = mix(C, RED, .35 * stars(P, 30, 5, .22) * (1 - gr)); return C, h + .0012 * f
if __name__ == '__main__': main(Star)
