"""nautilus.py 0.1.1: the chambered nautilus for the caves, a living fossil. Used through cave_life.py (OUT/nautilus/{body,body_LOD1,body_LOD2}.glb).
The shell is the spiral it really grows in: one outline of the opening, 3.2 times larger with every turn, wound tightly on itself, so each whorl hides the one before. Its lip has a
bay for the eye and one for the funnel; growth lines and the rust brown flames follow that lip. Old shell is striped, the newest part and so the under side is plain.
Frame here: x forward, y left, z up, coil axis = y, length 1 = across the shell. Parts for fish/parted.gdshader: 1-10 bundles of arms, 11 funnel, 12 and 13 eyes.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator as Pc
from giants import Mesh, glb, grid, hull, lin, png, ss, tangent_normal
A = np.array; unit = lambda v: v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12); mix = lambda c, d, k: c + (d - c) * np.asarray(k)[..., None]
R0, WHORL, FRONT, NOD = .64, 3.2, -.72, .42      # the opening's outer lip from the coil's axis; growth a turn; where that lip stands (rad from straight ahead, below); how far the head leans forward out of it
MID_ = A([-.035, 0, -.045])            # the coil's axis off the middle of the shell
F_, G_ = Pc([0, .10, .24, .42, .60, .76, .90, 1.], [1., .972, .875, .69, .46, .26, .105, .0]), Pc([0, .10, .24, .42, .60, .76, .90, 1.], [0., .135, .27, .365, .385, .335, .255, .20])
def rib(s): return .13 * np.exp(-(s / .16) ** 2) + .15 * np.exp(-((s - .52) / .13) ** 2) - .06 * np.exp(-((s - .26) / .10) ** 2)      # how far the lip stands back: the funnel's bay, the eye's bay
def shell(t, v, fine=True, k=1.):      # t rad back from the lip, v -1 right hub .. 0 outer edge .. 1 left hub
    s = np.abs(v); te = t + rib(s) * (1 - ss(t, 0, 1.4)); R = R0 * WHORL ** (-te / (2 * np.pi)) * k
    if fine: q = t + rib(s); R = R * (1 + .0005 * np.sin(q * 210 + 1.5 * np.sin(q * 9)) * ss(s, .0, .06) + .0006 * np.sin(q * 71))
    a = FRONT - te; f, g = F_(s), G_(s) * np.sign(v); return np.stack(np.broadcast_arrays(R * f * np.cos(a), R * g, R * f * np.sin(a)), -1) - MID_
def flow(P, seed, f): r = np.random.default_rng(seed); o = 0.; [o := o + np.sin(P @ (r.normal(size=3) * f) + r.uniform(0, 6.3)) for _ in range(6)]; return o / 2.4
def shell_colour(t, v):
    s = np.abs(v); P = shell(t, v, False); q = t + rib(s) * .8 + .10 * flow(P, 3, 9.) + .05 * flow(P, 4, 26.); w = .5 + .5 * np.cos(q * 13 + .9 * np.sin(q * 2.1) + 1.2 * ss(s, .35, .0) * flow(P, 5, 7.))
    age = ss(t + .55 * flow(P, 6, 5.), .95, 2.3); wide = .50 - .20 * ss(s, .05, .5) * (1 - ss(s, .5, .9)); band = ss(w, wide - .07, wide + .10) * age * ss(s + .03 * flow(P, 8, 30.), .02, .12) ; core = ss(w, .72, .95)
    c = mix(lin('#f6ecdb'), lin('#ead6b9'), .5 + .5 * flow(P, 7, 12.)); c = mix(c, mix(lin('#b5612c'), lin('#7c3418'), core), .94 * band); c = c * (1 - .10 * (.5 + .5 * np.sin((t + rib(s)) * 71)))[..., None]
    c = mix(c, lin('#efe3cf'), .8 * ss(s, .90, .97)); return mix(c, lin('#231512'), ss(t + .10 * flow(P, 9, 14.), 5.05, 5.55) * ss(.75 - s, 0, .25))      # the dark patch where the hood rests
# the head stands in the opening: f forward out of it, y left, h toward the hood
ER, ET = A([np.cos(FRONT - NOD), 0, np.sin(FRONT - NOD)]), A([-np.sin(FRONT - NOD), 0, np.cos(FRONT - NOD)]); O_ = A([np.cos(FRONT), 0, np.sin(FRONT)]) * R0 * .60 - MID_
def head(f, y, h): return O_ + np.asarray(f)[..., None] * ET + np.asarray(y)[..., None] * A([0, 1., 0]) - np.asarray(h)[..., None] * ER
def lump(th, ph, c, r, n=2.): sg = lambda x, e: np.sign(x) * np.abs(x) ** e; return head(c[0] + r[0] * np.cos(th), c[1] + r[1] * np.sin(th) * np.cos(ph), c[2] + r[2] * np.sin(th) * np.sin(ph))      # th 0 = foremost, ph 0 = left, pi / 2 = toward the hood
def hood(u, a, fine=True):      # a leathery shield over the head, blunt in front, running back over the shell's dark patch
    th = u * np.pi * .86; low = np.sin(a) < 0; P = lump(th, a, (-.015, 0, .050), (.235, .228, np.where(low, .050, .190)));
    if fine: P = P + unit(P - head(-.03, 0., .06)) * (.0035 * flow(P, 11, 60.) * ss(np.sin(a), -.2, .3))[..., None]
    return P
def hood_colour(P, a): k = ss(flow(P, 12, 62.) + .4 * flow(P, 13, 110.), .42, .80); return mix(mix(lin('#a4532b'), lin('#7c3a1e'), .5 + .5 * flow(P, 14, 10.)), lin('#ecc9a2'), .70 * k)
def flesh_colour(q): return mix(lin('#b06a42'), lin('#f0c9a2'), ss(q, .05, .55))      # an arm: rust at its sheath, pale outside it
def arms(n, seed=4):      # -> root, direction, droop, length, part
    r = np.random.default_rng(seed); o = []
    for i in range(n):
        ring = i % 3; a = (i + .5) / n * 2 * np.pi * 3.0 + ring * .4 + r.normal() * .08; k = (1., .72, .42)[ring]; y, h = .150 * k * np.cos(a), -.085 + .085 * k * np.sin(a); out = A([0, np.cos(a), .8 * np.sin(a)]) * k
        d = unit(A([1., 0, 0]) + out * r.uniform(.25, .70) + r.normal(size=3) * .07); L = r.uniform(.17, .28); part = 1 + int(((a / (2 * np.pi)) % 1) * 10) % 10; o.append((A([.075 - .05 * k ** 2, y, h]), d, r.normal(size=3) * .22 + out * r.uniform(-.40, .35) + A([-.05, 0, -.20]), L, part))
    return o
def arm(e, q, an, thick=1.):
    root, d, bend_, L, _ = e; q = np.asarray(q, float); c = root + (d * q[..., None] + bend_ * (q ** 2)[..., None]) * L; t = unit(d + 2 * bend_ * q[..., None]); u = unit(np.cross(t, A([0, .3, 1.]))); w = np.cross(u, t)
    r = (.0118 * (1 - .32 * q) + .0055 * np.exp(-(q / .14) ** 2)) * thick * np.sqrt(np.clip(1.004 - q ** 14, .004, 1)); x = c + (u * np.cos(an)[..., None] + w * np.sin(an)[..., None]) * r[..., None]; return head(x[..., 0], x[..., 1], x[..., 2])
def funnel(q, an, inner=False): c = A([-.05, 0, -.175]) + np.stack([q * .20, 0 * q, -.012 * q + .02 * q ** 2], -1); r = (.060 - .026 * q) * (.86 if inner else 1.); return head(c[..., 0], c[..., 1] + r * np.cos(an), c[..., 2] + r * .85 * np.sin(an))
EYE_AT, EYE_R = (.010, .205, -.030), .056
def eye(r, a, sd): th = r * 1.5; f, y, h = np.sin(th) * np.cos(a), np.cos(th) * .55, np.sin(th) * np.sin(a); return head(EYE_AT[0] + EYE_R * f, sd * (EYE_AT[1] - .030 + EYE_R * y), EYE_AT[2] + EYE_R * h)

W, H = 2048, 2048; RECT = {"shell": (0., 1., 0., .62), "hood": (0., .5, .625, .995), "flesh": (.505, .995, .625, .80), "eye": (.505, .995, .805, .995)}; TURN = 2 * np.pi + .45
def into(n, u, v): a, b, c, d = RECT[n]; p = .012; return np.stack(np.broadcast_arrays(a + (b - a) * (p + (1 - 2 * p) * u), c + (d - c) * (p + (1 - 2 * p) * v)), -1)
def paint():
    C = np.zeros((H, W, 3)) + .3; N = np.zeros((H, W, 3)); N[..., 2] = 1
    def region(n): a, b, c, d = RECT[n]; x0, x1, y0, y1 = (round(q) for q in (a * W, b * W, c * H, d * H)); u, v = np.meshgrid((np.arange(x0, x1) + .5) / W, (np.arange(y0, y1) + .5) / H); return (slice(y0, y1), slice(x0, x1)), (((u - a) / (b - a)) - .012) / .976, (((v - c) / (d - c)) - .012) / .976
    q, u, v = region('shell'); t, v = np.clip(u, 0, 1) * TURN, np.clip(v, 0, 1) * 2 - 1; C[q] = shell_colour(t, v); N[q] = tangent_normal(shell(t, v), shell(t, v, False), False, -1.)
    q, u, v = region('hood'); u, a = np.clip(u, .004, 1), v * 2 * np.pi; P = hood(u, a, False); C[q] = hood_colour(P, a); N[q] = tangent_normal(hood(u, a), P, False, 1.)
    q, u, v = region('flesh'); C[q] = flesh_colour(np.clip(v, 0, 1)) * (1 - .10 * (.5 + .5 * np.sin(np.clip(v, 0, 1) * 150)))[..., None]
    q, u, v = region('eye'); r, a = np.clip(v, 0, 1), u * 2 * np.pi; X, Y = r * np.cos(a), r * np.sin(a); c = mix(lin('#d9a477'), lin('#8a4a2b'), ss(r, .55, .95)); slit = np.minimum(np.hypot(X, Y) / .15, np.hypot(np.maximum(np.abs(X) - .0, 0) / .035, np.maximum(-Y, 0) * 0 + (Y > .05) * 9)); c = mix(lin('#0b0706'), c, ss(slit, .8, 1.15)); C[q] = c      # a pinhole with no lens, and the groove that keeps it clean
    return np.clip(C, 0, 1), N
def out_of(P, F, c): m = P[F].mean(1); n = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); return F if (n * (m - c)).sum() > 0 else F[:, ::-1]

HUB = .088
S_ = np.linspace(1, .4, 200)
def whorl_y(rho, te): R = R0 * WHORL ** (-te / (2 * np.pi)); return R * G_(np.interp(rho / R, F_(S_), S_))      # how high the whorl that was laid down te ago stands, rho off the axis
def plug(u, a, sd):      # the callus on the hub: the newest whorl stands a finger's breadth over the one before it, so its shell runs on past the lip and down onto the old one as a smooth ramp
    rho = u * HUB; te = (FRONT - a) % (2 * np.pi); old = whorl_y(rho, te); over = whorl_y(rho, te * (1 - ss(te, 2 * np.pi - 2.7, 2 * np.pi)))
    y = old + (over - old) * (1 - ss(rho, .45 * HUB, HUB)) + .005 * (1 - (rho / (.80 * HUB)) ** 2); return np.stack(np.broadcast_arrays(rho * np.cos(a), sd * y, rho * np.sin(a)), -1) - MID_
def inner_(n): return max(4, n // 6)      # rings of the living chamber's own wall, more than half a turn deep: seen from in front past the head, never the water behind it
def nautilus(out, sp):
    import os; os.makedirs(out, exist_ok=True); C, N_ = paint(); png(out + '/albedo.png', C, True); png(out + '/normal.png', N_ * .5 + .5, False); L = sp['length']; two = 2 * np.pi; lods = []; col = lambda r, part, wet=0.: np.stack(np.broadcast_arrays(r, part / 16, wet, 1.), -1).reshape(-1, 4)
    for q in sp['lod']:
        M = Mesh(); n, m = q['shell']; t, v = np.meshgrid(np.linspace(0, 1, n), np.linspace(-1, 1, m), indexing='ij'); v = np.sign(v) * np.abs(v) ** .92; P = shell(t * TURN, v, False); f = grid(n, m, False); i = f[len(f) // 4]; o = np.cross(P.reshape(-1, 3)[i[1]] - P.reshape(-1, 3)[i[0]], P.reshape(-1, 3)[i[2]] - P.reshape(-1, 3)[i[0]]); mid_ = P.reshape(-1, 3)[i[0]]
        f = f if o @ (mid_ + MID_) > 0 else f[:, ::-1]; M.add(P.reshape(-1, 3), f, into('shell', t, v * .5 + .5).reshape(-1, 2), col(0. * t, 0))
        k = inner_(n); ti, v = np.meshgrid(np.linspace(0, .55, k), np.linspace(-1, 1, m), indexing='ij'); P = shell(ti * TURN, v, False, .965); P[0] = shell(0. * ti[0], v[0], False, 1.); M.add(P.reshape(-1, 3), f[:0] if k < 2 else (grid(k, m, False)[:, ::-1] if (f == grid(n, m, False)).all() else grid(k, m, False)), into('shell', .03 + 0 * ti, .5 + .02 * v).reshape(-1, 2), col(0. * ti, 0))      # the lip's inner side
        def lump_(fn, name, n, m, c, uvf): u, a = np.meshgrid(np.linspace(.001, 1, n), np.linspace(0, two, m + 1), indexing='ij'); P = fn(u, a).reshape(-1, 3); M.add(P, out_of(P, grid(n, m + 1, False), c), uvf(u, a / two).reshape(-1, 2), col(0. * u, 0))
        n, m = q['hood']; lump_(lambda u, a: hood(u, a, False), 'hood', n, m, head(-.035, 0., .08), lambda u, v: into('hood', u, v)); lump_(lambda u, a: lump(u * 2.5, a, (-.045, 0, -.070), (.150, .205, .150)), 'head', n, m, head(-.045, 0., -.070), lambda u, v: into('flesh', v, .02 + .2 * u))
        lump_(lambda u, a: lump(u * 1.75, a, (-.130, 0, .015), (.150, .212, .205)), 'mantle', max(3, n // 2), m, head(-.15, 0., .01), lambda u, v: into('flesh', v, .02 + .1 * u))      # the mantle that fills the opening behind the head
        for sd in (1, -1): lump_(lambda u, a: plug(u, a, sd), 'plug', max(4, n // 2), m, A([0, 0, 0]) - MID_, lambda u, v: into('shell', .05 + 0 * u, .96 + 0 * u))
        cnt, n, m, thick = q['arms']
        for e in arms(cnt): u, a = np.meshgrid(np.linspace(0, 1, n) ** .85, np.linspace(0, two, m + 1), indexing='ij'); P = arm(e, u, a, thick).reshape(-1, 3); f = grid(n, m + 1, False); c = arm(e, u, a, 0.).reshape(-1, 3)[f].mean(1); g = np.cross(P[f[:, 1]] - P[f[:, 0]], P[f[:, 2]] - P[f[:, 0]]); f = f if (g * (P[f].mean(1) - c)).sum() > 0 else f[:, ::-1]; M.add(P, f, into('flesh', a / two, u).reshape(-1, 2), col(u, e[4]))
        n, m = q['funnel']; u, a = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, two, m + 1), indexing='ij')
        for inner in (False, True): P = funnel(u, a, inner).reshape(-1, 3); f = out_of(P, grid(n, m + 1, False), head(.05, 0., -.18)); M.add(P, f[:, ::-1] if inner else f, into('flesh', a / two, .5 + .4 * u - .45 * inner).reshape(-1, 2), col(u, 11))
        n, m = q['eye']; r, a = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, two, m + 1), indexing='ij')
        for part, sd in ((12, 1), (13, -1)): P = eye(r, a, sd).reshape(-1, 3); M.add(P, out_of(P, grid(n, m + 1, False), head(EYE_AT[0], sd * (EYE_AT[1] - .06), EYE_AT[2])), into('eye', a / two, r).reshape(-1, 2), col(0. * r, part, .25))
        lods.append(M.done(L))
    turn = lambda p: A([-p[1], p[2], -p[0]]); r4 = lambda v: [round(float(x), 4) for x in v]; J = {}; G = arms(sp['lod'][0]['arms'][0]); hx = lambda x: head(A(x[0]), A(x[1]), A(x[2]))
    for p in range(1, 11): g = [e for e in G if e[4] == p]; root = np.mean([e[0] for e in g], 0); d = unit(np.mean([e[1] for e in g], 0)); out_ = A([0, root[1], root[2] + .045]); J[p] = dict(name='arms%d' % p, root=r4(turn(hx(root)) * L), out=r4(turn(hx(d) - hx(A([0, 0, 0.])))), back=r4(turn(unit(hx(unit(out_)) - hx(A([0, 0, 0.]))))))      # out: along the bundle; back: away from the mouth, the way it spreads
    J[11] = dict(name='funnel', root=r4(turn(hx(A([-.05, 0, -.175]))) * L), out=r4(turn(ET)), back=r4(turn(-ER)))
    for p, sd in ((12, 1), (13, -1)): J[p] = dict(name='eye_l' if sd > 0 else 'eye_r', root=r4(turn(head(EYE_AT[0], sd * (EYE_AT[1] - .03), EYE_AT[2])) * L), out=[-float(sd), 0., 0.], back=[0., 0., 1.])
    V, F, U, c, _ = lods[0]; part = np.round(c[:, 1] * 16).astype(int); hs = []; n, m = sp['lod'][0]['shell']; X = V[:n * m].reshape(n, m, 3); t = np.linspace(0, TURN, n)
    for i in range(6): w = (t >= i * two / 6 - .05) & (t <= (i + 1) * two / 6 + .05); hs.append(dict(part=0, points=hull(X[w][:, ::2].reshape(-1, 3), 24)))
    hs.append(dict(part=0, points=hull(V[n * m + inner_(n) * m:][part[n * m + inner_(n) * m:] == 0], 24)))
    for p in range(1, 12): hs.append(dict(part=p, points=hull(V[part == p], 12)))
    pics = ['albedo.png', 'normal.png']
    for l, (V, F, U, c, nn) in enumerate(lods): glb('%s/body%s.glb' % (out, '_LOD%d' % l if l else ''), 'nautilus_LOD%d' % l, V, F, U, c, nn, {"alien_ocean": dict(species='nautilus', length_m=L, joints=J, **({} if l else dict(hulls=hs)))}, [os.path.join(out, p) for p in pics] if not l else ())
    for p in pics: os.replace(os.path.join(out, p), '/tmp/nautilus_' + p)
    print('nautilus triangles', [len(m[1]) for m in lods], 'hulls', len(hs))
SPEC = {"length": .20, "lod": [dict(shell=(90, 41), hood=(16, 28), arms=(54, 9, 5, 1.), funnel=(7, 14), eye=(7, 20)), dict(shell=(40, 19), hood=(8, 14), arms=(24, 5, 3, 1.3), funnel=(4, 8), eye=(4, 8)), dict(shell=(18, 9), hood=(5, 8), arms=(12, 3, 3, 1.8), funnel=(2, 5), eye=(2, 6))]}
