#!/usr/bin/env python3
"""cave_life.py 0.3.0: the cave's own animals for the game: the coelacanth, the star of the sunlit hall; the lantern sponge, the lamp of the dark hallway; the comb jelly.
Built the way creatures/giants/giants.py builds the whale: one closed surface per part over a (u, v) chart, so every detail level is the same shape read at a
coarser step, and the scales, skull plates and fin rays are read from the same formulas into one colour and one relief texture.
usage: cave_life.py OUT [species ...]   -> OUT/coelacanth/{body,body_LOD1,body_LOD2}.glb (textures and collision hulls inside the finest)
                                        -> OUT/lantern_sponge/{a,b,c}{,_LOD1,_LOD2}.glb (three grown shapes, no textures: look/lantern_sponge.gdshader draws them)
                                        -> OUT/comb_jelly/body{,_LOD1,_LOD2}.glb (no textures: fish/comb_jelly.gdshader)
                                        -> OUT/nautilus/body{,_LOD1,_LOD2}.glb (nautilus.py)
Frame: metres, head toward -z, y up. COLOR_0 = what the swim shader moves (fish/parted.gdshader): r = how far out along a fin (0 joint, 1 tip),
g = part number / 16 (PARTS), b = 1 on an eye. The joints are written into the file (extras alien_ocean.joints), so skin, hulls and test read the same ones.
Shape source: plans/look/dream_dec22/src/exotic.py (the cave key frame), after Latimeria chalumnae: fishbase.se/summary/2063, to 2 m, blue with pale blots.
"""
import os, sys
import numpy as np
from scipy.interpolate import PchipInterpolator as Pc
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'giants'))
from giants import Mesh, glb, grid, hull, lin, png, ss, tangent_normal
import nautilus

A = np.array
SPECIES = {"coelacanth": {"length": 1.6,      # snout to the root of the tail fin; 1.9 m with it. Rows and columns: body, lobed fin, ray fin, eye
                          "lod": [dict(body=(97, 36), lobe=(29, 8), ray=(23, 5), eye=(9, 24)), dict(body=(44, 18), lobe=(13, 5), ray=(11, 3), eye=(4, 8)), dict(body=(18, 10), lobe=(7, 3), ray=(5, 2), eye=(2, 5))]},
           # our own species (papers/sessile/lantern_sponge, after the glass sponge Euplectella): height of a grown one; strands of its glass lattice, rings, steps along a strand, steps round a ring; the far levels' skin
           "lantern_sponge": {"height": .60, "strands": 22, "rings": 15, "near": (18, 30), "skin": [(22, 26), (8, 12)]},
           # after Beroe and Bolinopsis: length, half the width of a comb row (share of it); levels = rings and sides of the body, steps down a row, rings and sides of the gut
           "comb_jelly": {"length": .18, "row": .017, "levels": [(34, 48, 40, 22, 9), (16, 24, 14, 8, 5), (8, 16, 6, 0, 0)]},
           "nautilus": nautilus.SPEC}
PARTS = {"body": 0, "pec_l": 1, "pec_r": 2, "pelvic_l": 3, "pelvic_r": 4, "dorsal2": 5, "anal": 6, "eye_l": 7, "eye_r": 8}
DEEP, MID, SHEEN, PALE, BELLY = lin('#1e4390'), lin('#3d80d8'), lin('#8cc6f6'), lin('#dfeefa'), lin('#86b8ea')
unit = lambda v: v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12)
mix = lambda c, d, k: c + (d - c) * np.asarray(k)[..., None]

def noise(P, seed):
    """smooth lattice noise in about -1 .. 1 at points P (..., 3), one unit = one cell"""
    i = np.floor(P).astype(np.int64); f = P - i; w = f * f * (3 - 2 * f); out = 0
    for c in range(8):
        o = A([c & 1, c >> 1 & 1, c >> 2 & 1]); q = i + o; h = (q[..., 0] * 73856093 ^ q[..., 1] * 19349663 ^ q[..., 2] * 83492791 ^ seed * 2654435761) & 0xffffffff
        h = ((h ^ h >> 13) * 1274126177) & 0xffffffff; h = ((h ^ h >> 16) & 0xffff) / 32767.5 - 1; out = out + h * np.prod(np.where(o == 1, w, 1 - w), -1)
    return out
def blots(P, seed, f=40., cut=.44):      # the pale blots: every coelacanth has its own set
    a = noise(P * A([f, f * 1.25, f * 1.25]), seed) + .30 * noise(P * f * 2.6, seed + 1); return ss(a, cut, cut + .10)
def shields(u, v):
    """round scales that overlap like roof tiles: of all scales over a point the one rooted furthest forward is on top. u toward the tail, v across, one unit = one scale.
    -> how high on its scale the point lies (0 under the scale before it, 1 at its free hind edge), and the shade just behind that edge"""
    R = .78; top = np.full(np.shape(u), 1e9); r_top = np.zeros(np.shape(u)); shade = np.full(np.shape(u), 1e9)
    for o in (0., .5):
        for i in (-1, 0, 1):
            for j in (0, 1): cu, cv = np.floor(u - o) + i + o, np.floor(v - o) + j + o; r = np.hypot(u - cu, v - cv); on = (r < R) & (cu < top); r_top = np.where(on, r, r_top); behind = np.where((r >= R) & (u > cu), r - R, 1e9); shade = np.minimum(shade, behind); top = np.where(on, cu, top)
    return np.clip(.5 + (u - top) / (2 * R), 0, 1), np.exp(-(shade / .10) ** 2)

# ---- body chart: t from snout to tail, a round (0 = its left, pi/2 = back). Length 1, x forward, y left, z up
XS = [0, .012, .04, .09, .16, .25, .36, .48, .60, .70, .79, .87, .94, .985, 1.]
TOP = Pc(XS, [.012, .034, .054, .080, .104, .124, .136, .133, .117, .100, .086, .068, .041, .016, .006]); BOT = Pc(XS, [-.022, -.044, -.062, -.082, -.101, -.119, -.130, -.122, -.105, -.088, -.073, -.057, -.035, -.014, -.006])
WID = Pc(XS, [.014, .035, .052, .066, .076, .080, .077, .067, .052, .039, .028, .018, .010, .005, .002]); EYE = (.088, .022, .030)      # along, up, radius
def _tiles():
    """where a point lies on the coat, in scales: along the body and round it from the middle of the side, both by true length, so no scale is stretched over the back"""
    t = np.linspace(0, 1, 200); a = np.linspace(-np.pi, np.pi, 721); h = (TOP(t) - BOT(t)) / 2; ex = 2 / 2.15; cell = .0225 * np.sqrt(h / .13); along = np.concatenate([[0], np.cumsum(np.diff(t) / (.5 * (cell[1:] + cell[:-1])))])
    y = WID(t)[:, None] * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** ex; z = h[:, None] * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** ex; s = np.concatenate([np.zeros((200, 1)), np.cumsum(np.hypot(np.diff(y), np.diff(z)), 1)], 1); s = np.abs(s - s[:, 360:361]); s = np.minimum(s, np.abs(s[:, 720:] - s)) * np.sign(np.sin(a)); return t, along, s / cell[:, None]
_TILES = _tiles()
def tiles(t, a):
    from scipy.ndimage import map_coordinates
    tt, along, s = _TILES; a = np.mod(a + np.pi, 2 * np.pi) / (2 * np.pi) * 720; return np.interp(t, tt, along), map_coordinates(s, [np.asarray(t) * 199, a], order=1)
def body(t, a, fine=True):
    """-> positions and the maps the paint reads. fine=False = the shape the mesh carries (gill cover, brow, lips, eye socket); fine adds scales, plates and grooves"""
    t, a = np.broadcast_arrays(t, a); top, bot, wid = TOP(t), BOT(t), WID(t); round_ = np.sqrt(np.clip(1 - (1 - np.clip(t / .022, 0, 1)) ** 2, 0, 1)) * np.sqrt(np.clip((1 - t) / .006, 0, 1)); ca, sa = np.cos(a), np.sin(a); cz = (top + bot) / 2; h = (top - bot) / 2; ex = 2 / 2.15
    y = wid * np.sign(ca) * np.abs(ca) ** ex * round_; zr = np.sign(sa) * np.abs(sa) ** ex; z = h * zr * round_ + cz; x = .5 - t; side = np.abs(ca); front = ss(t, .010, .024)
    gc = t - (.218 + .062 * (1 - zr ** 2) - .014 * zr); gp = ss(side, .12, .45); d = .0125 * ss(gc, -.085, -.006) * (1 - ss(gc, -.004, .010)) * gp      # the gill cover stands off the shoulder
    jaw = z - (-.012 - .34 * (t - .02) + 1.9 * np.clip(t - .085, 0, 1) ** 1.6); mouth = 1 - ss(t, .125, .155); d = d + front * (.0046 * np.exp(-((jaw - .0085) / .0060) ** 2) + .0050 * np.exp(-((jaw + .0085) / .0065) ** 2)) * mouth      # full lips over and under the line
    er = np.hypot(t - EYE[0], z - EYE[1]); es = ss(side, .3, .6); d = d + .0060 * np.exp(-((er - .036) / .009) ** 2) * es - .009 * (1 - ss(er, .018, .034)) * es; brow = np.exp(-((z - (.060 - .10 * (t - .088) - 3.5 * (t - .088) ** 2)) / .0075) ** 2) * ss(t, .03, .06) * (1 - ss(t, .13, .17)) * ss(side, .2, .5); d = d + .0095 * brow
    P0 = np.stack([x, y, z], -1); m = dict(zr=zr, er=er, brow=brow, side=side)
    if fine:
        scaled = ss(t, .245, .27) * (1 - ss(t, .93, .97)); hi, edge = shields(*tiles(t, a)); d = d + .0030 * scaled * (hi - .5)
        slit = np.exp(-((gc - .006) / .006) ** 2) * gp; line = np.exp(-(jaw / .0026) ** 2) * (1 - ss(t, .135, .155)) * front; d = d - .0040 * slit - .0060 * line
        for tx, zx, wx, ln in ((.165, .35, .004, .35), (.120, -.10, .0035, .30), (.200, -.15, .004, .45)): d = d - .0022 * np.exp(-((t - tx - .02 * (zr - zx) ** 2) / wx) ** 2) * (1 - ss(np.abs(zr - zx), ln, ln + .15)) * es      # cheek plates
        head = 1 - ss(t, .225, .255); seam = np.exp(-(noise(P0 * 34, 8) / .10) ** 2) * ss(noise(P0 * 15, 12), -.1, .4); lump = noise(P0 * 40, 9); d = d + head * (-.0012 * seam + .0016 * lump) * (1 - np.exp(-(er / .034) ** 4)); m.update(scaled=scaled, hi=hi, edge=edge, slit=slit, line=line, head=head, seam=seam, lump=lump)
    n = unit(np.stack([0 * y, y / (wid ** 2 + 1e-6), (z - cz) / (h ** 2 + 1e-6)], -1)); return P0 + n * (d * round_)[..., None], m
def body_colour(P, m):
    zr = m['zr']; C = mix(DEEP, MID, np.clip(.50 + .30 * noise(P * A([9, 14, 14]), 3) - .60 * ss(zr, .15, .95), 0, 1)); C = mix(C, SHEEN, .34 * m['scaled'] * m['hi'] ** 3); C = mix(C, BELLY, .50 * ss(-zr, .10, .95)); C = C * (1 - .45 * m['scaled'] * m['edge'])[..., None]
    C = mix(C, PALE, .86 * blots(P, 4) * (.55 + .45 * m['scaled']) * (1 - .5 * ss(-m['er'], -.055, -.028))); C = C * ((1 - .62 * m['line']) * (1 - .60 * m['slit']) * (1 - .22 * m['head'] * m['seam']))[..., None]; return np.clip(mix(C, SHEEN, np.clip(.24 * m['head'] * np.clip(m['lump'], 0, 1) + .45 * m['brow'], 0, 1)), 0, 1)

# ---- a lobed fin: a fleshy arm, scaled like the body, that runs out into a fan of rays all round its end. One closed surface: k along the outline (-1 front of the
#      root, 0 tip, 1 back of the root), s from the arm's middle line to the edge, f = +1 / -1 its two faces
def lobe(k, s, f, root, out, back, length, width, thick, curl, fine=True):
    k, s = np.broadcast_arrays(k, s); out = unit(A(out, float)); back = unit(A(back, float)); back = unit(back - out * (back @ out)); nor = unit(np.cross(out, back)); q = 1 - np.abs(k) ** 1.5; v = lambda c, w: np.asarray(c)[..., None] * w
    axis = A(root) + v(length * .52 * q, out) + v(curl * length * .4 * q ** 2, nor); half = width * (.30 - .10 * q + .05 * np.sin(np.pi * q)) * np.sqrt(np.clip(1 - q ** 5, 0, 1)); fan = ss(q, .20, .50); an = np.sign(k) * np.clip(np.abs(k) / .86, 0, 1) * 1.62; ln = length * (.25 + .27 * np.cos(an * .72) ** 1.2) * (1 - .45 * np.abs(an / 1.62) ** 5) * fan
    edge = np.sign(k) * half; tip = v(edge + np.sin(an) * ln, back) + v(np.cos(an) * ln, out) + v(curl * length * .35 * np.cos(an * .6) * fan, nor); d = s * np.linalg.norm(tip, axis=-1); lens = 1 - ss(d / (1.35 * half + .004), 0, 1); rays = .5 + .5 * np.cos(an / 1.62 * 21 * np.pi)
    h = thick * (1.05 - .80 * q) * np.sqrt(np.clip(1 - q ** 5, 0, 1)) * lens + .0024 * fan * (1 - .55 * s) * ((.35 + .65 * rays * (1 - lens)) if fine else .67); h = h * np.sqrt(np.clip(1 - s ** 8, 0, 1)) * np.sqrt(np.clip(1 - np.abs(k) ** 24, 0, 1)); P = axis + v(s, tip) + v(f * h, nor)
    return P, dict(q=q, d=d, half=half, lens=lens, rays=rays, r=np.clip(np.linalg.norm(P - A(root), axis=-1) / length, 0, 1))
Z = lambda t, c: float(c(t))
LOBES = {"pec_l": dict(root=(.215, .058, -.060), out=(-.35, .80, -.52), back=(-.75, -.25, -.45), length=.215, width=.115, thick=.016, curl=.12), "pelvic_l": dict(root=(.0, .026, -.098), out=(-.45, .42, -.80), back=(-.80, 0, -.35), length=.165, width=.095, thick=.013, curl=.10),
         "dorsal2": dict(root=(-.105, 0, Z(.605, TOP) - .012), out=(-.52, .02, .86), back=(-.86, 0, -.40), length=.185, width=.105, thick=.014, curl=0.), "anal": dict(root=(-.165, 0, Z(.665, BOT) + .012), out=(-.55, -.02, -.84), back=(-.84, 0, .42), length=.170, width=.098, thick=.013, curl=0.)}
for n in ("pec", "pelvic"): L_ = LOBES[n + "_l"]; LOBES[n + "_r"] = dict(L_, root=tuple(A(L_['root']) * [1, -1, 1]), out=tuple(A(L_['out']) * [1, -1, 1]), back=tuple(A(L_['back']) * [1, -1, 1]), curl=-L_['curl'])

# ---- ray fins: a base line sunk into the back or the tail, and a tip line. Closed at every edge
def ray_fin(u, s, f, kind, fine=True):
    u, s = np.broadcast_arrays(u, s); v = lambda *c: np.stack(np.broadcast_arrays(*c), -1)
    if kind == 'dorsal1': t = .355 + .085 * u; base = v(.5 - t, 0 * u, TOP(t) - .007); an = np.radians(98 + 48 * u); ln = .131 * (1 - .42 * u ** 1.6) * (.80 + .2 * np.sin(np.pi * np.clip(u * 1.2, 0, 1))) * (1 - .30 * (1 - ss(u, 0, .16)) ** 2 - .45 * ss(u, .72, 1.) ** 2); tip = v(np.cos(an) * ln, .010 * np.sin(3 * u), np.sin(an) * ln); n, th = 8, .0036      # eight stout spines
    elif kind == 'tail_mid': q = 2 * u - 1; base = v(-.478 + 0 * u, 0 * u, .012 * q); an = np.radians(180 - 24 * q); ln = .200 * (1 - .42 * q ** 2); tip = v(np.cos(an) * ln, .004 * q, np.sin(an) * ln); n, th = 12, .0024      # the small middle lobe
    else: g = 1 if kind == 'tail_up' else -1; t = .765 + .222 * u; base = v(.5 - t, 0 * u, (TOP(t) if g > 0 else BOT(t)) - g * .006); an = np.radians(112 + 58 * u); ln = (.062 + .092 * np.sin(np.pi * np.clip(.14 + .62 * u, 0, 1)) ** .9) * (1 - .5 * np.clip(1 - 2 * u, 0, 1) ** 9); tip = v(np.cos(an) * ln, .006 * np.sin(4 * u + g), g * np.sin(an) * ln); n, th = 24, .0026
    rays = .5 + .5 * np.cos(2 * np.pi * u * n); h = th * ((.35 + .65 * rays) if fine else .67) * (1 - .6 * s) * np.sqrt(np.clip(1 - s ** 10, 0, 1)) * np.sqrt(np.clip(1 - np.abs(2 * u - 1) ** 10, 0, 1)); P = base + tip * s[..., None]; P = P + A([0, 1., 0]) * (f * h)[..., None]; return P, dict(rays=rays)
RAYS = ('dorsal1', 'tail_up', 'tail_low', 'tail_mid')

# ---- eyes: domes that turn in their sockets; the reflecting layer behind the lens gives the pale green ring
def eye(r, a, sd):      # r 0 = middle of the pupil .. 1 = the rim, inside the socket
    c = A([.5 - EYE[0], sd * (Z(EYE[0], WID) * .90 - .0140), EYE[1]]); th = r * 1.75; return c + EYE[2] * np.stack(np.broadcast_arrays(np.sin(th) * np.cos(a), sd * np.cos(th), np.sin(th) * np.sin(a)), -1), c

# ---- the texture: body on top, two rows of fins and the eye below. (u0, u1, v0, v1) in 0..1
W, H = 2048, 2048; RECT = {"body": (0., 1., 0., .640), "pec": (0., .5, .645, .845), "pelvic": (.5, 1., .645, .845), "dorsal2": (0., .5, .850, .995 - .0), "ray": (.5, .875, .850, .995), "eye": (.88, 1., .875, .995)}
LOBE_RECT = {"pec_l": "pec", "pec_r": "pec", "pelvic_l": "pelvic", "pelvic_r": "pelvic", "dorsal2": "dorsal2", "anal": "dorsal2"}
def into(name, u, v): a, b, c, d = RECT[name]; p = 0. if name == 'body' else .012; return np.stack(np.broadcast_arrays(a + (b - a) * (p + (1 - 2 * p) * u), c + (d - c) * (p + (1 - 2 * p) * v)), -1)
def ray_uv(i, u, s): return into('ray', u, (i + .04 + .92 * s) / 4)
def paint():
    """colour and relief, each region from the fine chart over the mesh's own shape"""
    C = np.zeros((H, W, 3)) + MID * .4; N = np.zeros((H, W, 3)); N[..., 2] = 1
    def region(name, lo=0., hi=1.):
        a, b, c, d = RECT[name]; x0, x1, y0, y1 = round(a * W), round(b * W), round((c + (d - c) * lo) * H), round((c + (d - c) * hi) * H); p = 0. if name == 'body' else .012; u, v = np.meshgrid((np.arange(x0, x1) + .5) / W, (np.arange(y0, y1) + .5) / H); return (slice(y0, y1), slice(x0, x1)), ((u - a) / (b - a) - p) / (1 - 2 * p), ((v - c) / (d - c) - p) / (1 - 2 * p)
    q, u, v = region('body'); P, m = body(u, v * 2 * np.pi); C[q] = body_colour(P, m); N[q] = tangent_normal(P, body(u, v * 2 * np.pi, False)[0], True, -1.)
    for n in ('pec', 'pelvic', 'dorsal2'):
        q, u, v = region(n); g = LOBES[n if n == 'dorsal2' else n + '_l']; k, s = np.clip(u * 2 - 1, -1, 1), np.clip(v, 0, 1); P, m = lobe(k, s, 1, **g); hi, edge = shields(m['q'] * 7, np.sign(k) * m['d'] / .016); arm = m['lens'] ** .5; sp = blots(P, 7, 48., .50)
        c = mix(DEEP, MID, .35 + .6 * hi) * (1 - .40 * edge)[..., None]; w = (MID * .42 + DEEP * .36 + PALE * .05) * (.50 + .72 * m['rays'][..., None]) * (1.12 - .30 * s[..., None]); w = mix(w, c, ss(arm, .15, .55)); C[q] = mix(w, PALE, .6 * sp * (.35 + .65 * arm)); N[q] = tangent_normal(P, lobe(k, s, 1, **g, fine=False)[0], False, 1.)
    for i, n in enumerate(RAYS):
        q, u, v = region('ray', i / 4, (i + 1) / 4); u = np.clip(u, 0, 1); s = np.clip((v * 4 - i - .04) / .92, 0, 1); P, m = ray_fin(u, s, 1, n); w = (MID * .42 + DEEP * .36 + PALE * .05) * (.50 + .72 * m['rays'][..., None]) * (1.12 - .30 * s[..., None]); C[q] = mix(w, PALE, .22 * blots(P, 9, 48., .52)); N[q] = tangent_normal(P, ray_fin(u, s, 1, n, False)[0], False, 1.)
    q, u, v = region('eye'); r = np.clip(v, 0, 1) * 1.75; c = mix(np.broadcast_to(lin('#07141b'), r.shape + (3,)), lin('#b9dcae'), ss(r, .50, .56)); c = mix(c, lin('#5d9a86'), ss(r, .72, 1.05)); C[q] = mix(c, lin('#16304f'), ss(r, 1.08, 1.18)); return np.clip(C, 0, 1), N

def turned_out(P, F, f_ref):      # the sheet's winding, decided by which way it must face
    n = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]).sum(0); return F if n @ f_ref > 0 else F[:, ::-1]
def head_rows(n):      # rows along the body, close together on the head where the shape turns fast
    k = max(4, round(n * .52)); return np.concatenate([.27 * np.linspace(0, 1, k, endpoint=False) ** 1.25, .27 + .73 * np.linspace(0, 1, n - k)])

def coelacanth(out, sp):
    os.makedirs(out, exist_ok=True); C, N = paint(); png(out + '/albedo.png', C, True); png(out + '/normal.png', N * .5 + .5, False); L = sp['length']; lods = []; col = lambda r, part, wet=0.: np.stack(np.broadcast_arrays(r, PARTS[part] / 16, wet, 1.), -1).reshape(-1, 4)
    for q in sp['lod']:
        M = Mesh(); rims = []; n, m = q['body']; t, a = np.meshgrid(head_rows(n), np.linspace(0, 2 * np.pi, m + 1), indexing='ij'); P = body(t, a, False)[0]; f = grid(n, m + 1, False); up = np.cross(P[n // 2, m // 4 + 1] - P[n // 2, m // 4], P[n // 2 + 1, m // 4] - P[n // 2, m // 4])[2]; i = f[len(f) // 4]; M.add(P.reshape(-1, 3), f, into('body', t, a / (2 * np.pi)).reshape(-1, 2), col(0. * t, 'body'))
        n, m = q['lobe']; k, s = np.meshgrid(np.linspace(-1, 1, n), np.linspace(0, 1, m) ** .8, indexing='ij'); f = grid(n, m, False)
        for name, g in LOBES.items():
            nor = np.cross(unit(A(g['out'], float)), unit(A(g['back'], float)))
            for face in (1, -1): P, e = lobe(k, s, face, **g, fine=False); P = P.reshape(-1, 3); half = len(f) // 2; F = np.vstack([turned_out(P, h, nor * face) for h in (f[:half], f[half:])]); rims.append((M.k, n, m)); M.add(P, F, into(LOBE_RECT[name], k * .5 + .5, s).reshape(-1, 2), col(e['r'], name))
        n, m = q['ray']; u, s = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, m), indexing='ij'); f = grid(n, m, False)
        for i, name in enumerate(RAYS):
            for face in (1, -1): P = ray_fin(u, s, face, name, False)[0].reshape(-1, 3); rims.append((M.k, n, m)); M.add(P, turned_out(P, f, A([0, face, 0.])), ray_uv(i, u, s).reshape(-1, 2), col(0. * u, 'body'))
        n, m = q['eye']; r, a = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 2 * np.pi, m + 1), indexing='ij'); f = grid(n, m + 1, False)
        for name, sd in (('eye_l', 1), ('eye_r', -1)): P = eye(r, a, sd)[0].reshape(-1, 3); M.add(P, turned_out(P, f, A([0, sd, 0.])), into('eye', a / (2 * np.pi), r).reshape(-1, 2), col(0. * r, name, 1.))
        V, F, U, c, N = M.done(L)
        for k0, n, m in rims: i = k0 + np.arange(n) * m + m - 1; N[i] = N[i - 1]      # a fin's two faces meet at its edge: each keeps its own light there, or the edge shines as a white line
        lods.append((V, F, U, c, N))
    turn = lambda p: A([-p[1], p[2], -p[0]]); r4 = lambda v: [round(float(x), 4) for x in v]; joints = {}      # the point every part turns about, and which way a fin points and trails, in the game's frame
    for name, g in LOBES.items(): o = unit(A(g['out'], float)); b = A(g['back'], float); joints[PARTS[name]] = dict(name=name, root=r4(turn(g['root']) * L), out=r4(turn(o)), back=r4(turn(unit(b - o * (b @ o)))))
    for name, sd in (('eye_l', 1), ('eye_r', -1)): joints[PARTS[name]] = dict(name=name, root=r4(turn(eye(0., 0., sd)[1]) * L), out=[-float(sd), 0., 0.], back=[0., 0., 1.])
    V, col0 = lods[0][0], lods[0][3]; part = np.round(col0[:, 1] * 16).astype(int); u = V[:, 2] / L + .5; hs = []
    for lo, hi in ((0, .13), (.13, .30), (.30, .52), (.52, .76)): hs.append(dict(part=0, points=hull(V[(part == 0) & (u >= lo - .01) & (u <= hi + .01) & (np.abs(V[:, 1]) < .15 * L)])))
    hs.append(dict(part=0, points=hull(V[(part == 0) & (u > .74)]))); hs.append(dict(part=0, points=hull(V[(part == 0) & (V[:, 1] > .15 * L)])))      # the tail fan, the first back fin
    for name in LOBES: hs.append(dict(part=PARTS[name], points=hull(V[part == PARTS[name]])))
    pics = ['albedo.png', 'normal.png']
    for l, (V, F, U, c, n) in enumerate(lods): glb('%s/body%s.glb' % (out, '_LOD%d' % l if l else ''), 'coelacanth_LOD%d' % l, V, F, U, c, n, {"alien_ocean": dict(species='coelacanth', length_m=L, joints=joints, **({} if l else dict(hulls=hs)))}, [os.path.join(out, p) for p in pics] if not l else ())
    for p in pics: os.replace(os.path.join(out, p), os.path.join('/tmp', 'coelacanth_' + p)) if '--keep' in sys.argv else os.remove(os.path.join(out, p))
    print('coelacanth triangles', [len(m[1]) for m in lods], 'hulls', len(hs))

# ---- lantern sponge: a vase of glass threads wound both ways round, with a soft body of golden light inside. Height 1, z up, foot at 0
def lantern_shape(seed):
    r = np.random.default_rng(seed); k = r.uniform(.88, 1.12); prof = Pc([-.06, 0, .07, .18, .36, .58, .80, .93, 1.], A([.125, .100, .088, .112, .172, .218, .214, .192, .178]) * A([1, 1, 1, k, k, 1, 1, 1, 1])); lean = r.normal(size=2) * .15; ph = r.uniform(0, 6.28, 3)
    def at(z, an, k=1.):
        z, an = np.broadcast_arrays(z, an); q = prof(z) * (1 + .05 * np.sin(2 * an + ph[0] + 2 * z) + .03 * np.sin(3 * an + ph[1] - 5 * z) + .035 * np.sin(9 * z + ph[2])) * k; return np.stack([q * np.cos(an) + lean[0] * z * np.abs(z), q * np.sin(an) + lean[1] * z * np.abs(z), z], -1)
    return at, r
GLOW = lambda z: np.exp(-((z - .42) / .42) ** 2) + .10      # how bright the light inside is at height z: strongest below the middle, where its algae live
WIND = 3.2                                                # rad a thread turns from foot to lip
def tube(P, R, k):
    T = np.gradient(P, axis=0); T = unit(T); u = np.cross(T, [0, 0, 1.]); bad = np.linalg.norm(u, axis=1) < 1e-3; u[bad] = [1, 0, 0]; u = unit(u); v = np.cross(u, T); an = np.linspace(0, 2 * np.pi, k + 1); V = P[:, None] + u[:, None] * (np.cos(an)[None] * R[:, None])[..., None] + v[:, None] * (np.sin(an)[None] * R[:, None])[..., None]; return V.reshape(-1, 3), grid(len(P), k + 1, False)
def lantern_sponge(out, sp):
    """COLOR_0: r = 1 for the light inside, .5 for the far levels' skin (the shader draws the lattice on it), 0 for glass; g = how much light reaches it / 1.3; UV = round, height"""
    os.makedirs(out, exist_ok=True); H = sp['height']
    for name, seed in (('a', 1), ('b', 2), ('c', 6)):
        at, r = lantern_shape(seed); n, m = sp['near']; M = Mesh(); two = 2 * np.pi; lods = []
        def put(M, V, F, kind, z, an): z = np.clip(np.asarray(z, float), 0, 1).ravel(); g = GLOW(z) / 1.3; M.add(V.reshape(-1, 3), F, np.stack([np.broadcast_to(np.asarray(an, float) / two, V.shape[:-1]).ravel(), z], -1), np.stack([np.full(len(z), kind), g, 0 * z, 0 * z + 1], -1))
        z = np.linspace(-.05, 1, n)
        for i in range(sp['strands']):
            for sg in (1, -1): an = sg * z * WIND + i * two / sp['strands']; V, F = tube(at(z, an), .0042 + .004 * np.exp(-((z + .06) / .09) ** 2), 4); put(M, V, F, 0., np.repeat(z, 5), np.repeat(an, 5))
        a = np.linspace(0, two, m + 1)
        for q in np.linspace(.05, .95, sp['rings']): V, F = tube(at(np.full(m + 1, q), a), np.full(m + 1, .0036), 3); put(M, V, F, 0., np.full(len(V), q), np.repeat(a, 4))
        def lip(M, m, k): a = np.linspace(0, two, m + 1); V, F = tube(at(np.full(m + 1, 1.), a), np.full(m + 1, .013), k); put(M, V, F, 0., np.full(len(V), 1.), np.repeat(a, k + 1))
        lip(M, m, 6)
        for i in range(11):      # threads of spun glass that grip the rock
            a0 = i * two / 11 + r.normal() * .15; t = np.linspace(0, 1, 7); q = .090 + (.10 + .10 * r.random()) * t ** 1.4; V, F = tube(np.stack([q * np.cos(a0 + .3 * t), q * np.sin(a0 + .3 * t), .05 - .13 * t ** 1.2], -1), .0065 * (1 - .7 * t), 4); put(M, V, F, 0., np.zeros(len(V)), np.full(len(V), a0))
        def light(M, n, m): z, an = np.meshgrid(np.linspace(.03, .97, n), np.linspace(0, two, m + 1), indexing='ij'); u = (z - .03) / .94; k = .80 * np.sqrt(np.clip(1 - np.abs(2 * u - 1) ** 3.2, 0, 1)) * (1 + .10 * np.sin(3 * an + 4 * z)); put(M, at(z, an, k), grid(n, m + 1, False)[:, ::-1], 1., z, an)
        light(M, 14, 16); lods.append(M.done(H))
        for l, (n, m) in enumerate(sp['skin']):
            M = Mesh(); z, an = np.meshgrid(np.linspace(-.05, 1., n), np.linspace(0, two, m + 1), indexing='ij'); put(M, at(z, an), grid(n, m + 1, False)[:, ::-1], .5, z, an); lip(M, m, 4 if l == 0 else 3)
            z, an = np.meshgrid(np.linspace(1., .55, 4 if l == 0 else 2), np.linspace(0, two, m + 1), indexing='ij'); put(M, at(z, an, .93), grid(len(z), m + 1, False)[:, ::-1], 1., z, an); lods.append(M.done(H))      # the inner wall seen through the mouth
        V = lods[0][0]; q = V[(V[:, 1] > .0)]; hs = [dict(part=0, points=hull(q[(q[:, 1] >= lo * H) & (q[:, 1] <= hi * H)], 24)) for lo, hi in ((0., .32), (.28, 1.05))]
        for l, (V, F, U, c, N) in enumerate(lods): glb('%s/%s%s.glb' % (out, name, '_LOD%d' % l if l else ''), 'lantern_%s_LOD%d' % (name, l), V, F, U, c, N, {"alien_ocean": dict(species='lantern_sponge', height_m=H, **({} if l else dict(hulls=hs)))})
        print('lantern sponge', name, 'triangles', [len(m[1]) for m in lods])

def jelly_shape(t, a):      # half width at (0 = the top, where its sense organ sits .. 1 = the mouth, bearing), length 1: eight soft ribs, and two lobes toward the mouth
    R = .31 * np.sin(np.pi * np.clip(t, 1e-4, 1 - 1e-4) ** .86) ** .72 * (1 - .10 * t); return R * (1 + .10 * np.cos(8 * a) * np.sin(np.pi * t) + .10 * np.cos(2 * a) * ss(t, .4, 1.))
def comb_jelly(out, sp):
    """COLOR_0: r = 0 the clear body, .5 the gut, 1 a comb row; g = the row's number / 8; b = the row's strength (it fades in and out at its ends); UV = down from the top, round (body) or across (row, -1 .. 1)"""
    os.makedirs(out, exist_ok=True); H = sp['length']; two = 2 * np.pi; lods = []
    def at(t, a, k=1., o=0.): r = jelly_shape(t, a) * k + o; return np.stack(np.broadcast_arrays(r * np.cos(a), r * np.sin(a), .5 - t), -1)
    for n, m, k, w_, g_ in sp['levels']:      # rings, sides, steps down a row, gut rings, gut sides
        M = Mesh(); t, a = np.meshgrid(np.linspace(0, 1, n) - .06 * np.sin(two * np.linspace(0, 1, n)) / two, np.linspace(0, two, m + 1), indexing='ij'); one = np.ones(t.size)
        M.add(at(t, a).reshape(-1, 3), grid(n, m + 1, False), np.stack([t.ravel(), a.ravel() / two], -1), np.stack([0 * one, 0 * one, one, one], -1))
        if g_:
            q = np.linspace(0, 1, w_); V, F = tube(np.stack([.012 * np.sin(q * 5), .010 * np.cos(q * 4), .47 - .80 * q], -1), .030 * (.55 + .45 * np.sin(q * np.pi) ** .7) * (1 - .35 * q) + .030 * ss(q, .70, 1.), g_); q = np.repeat(q, g_ + 1); one = np.ones(len(q)); M.add(V, F, np.stack([q, 0 * q], -1), np.stack([.5 * one, 0 * one, one, one], -1))
        for j in range(8):
            t = np.linspace(.09, .87, k); s = np.array([-1., 0., 1.]) if k > 12 else np.array([-1., 1.]); a = j * np.pi / 4; e = np.sin(np.pi * (t - .09) / .78) ** .5; wide = sp['row'] * (.25 + .75 * e)
            r = jelly_shape(t, a)[:, None] + .004 * (1 - .5 * s[None] ** 2); V = np.stack([r * np.cos(a) - s[None] * wide[:, None] * np.sin(a), r * np.sin(a) + s[None] * wide[:, None] * np.cos(a), np.broadcast_to(.5 - t[:, None], r.shape)], -1)
            T, S = np.meshgrid(t, s, indexing='ij'); one = np.ones(T.size); M.add(V.reshape(-1, 3), grid(k, len(s), False), np.stack([T.ravel(), S.ravel()], -1), np.stack([one, one * j / 8, np.repeat(e, len(s)), one], -1))
        lods.append(M.done(H))
    V = lods[0][0]; h = [dict(part=0, points=hull(V * 1.02, 48))]
    for l, (V, F, U, c, N) in enumerate(lods): glb('%s/body%s.glb' % (out, '_LOD%d' % l if l else ''), 'comb_jelly_LOD%d' % l, V, F, U, c, N, {"alien_ocean": dict(species='comb_jelly', length_m=H, **({} if l else dict(hulls=h)))})
    print('comb jelly triangles', [len(m[1]) for m in lods])

if __name__ == '__main__':
    for n, fn in (('coelacanth', coelacanth), ('lantern_sponge', lantern_sponge), ('comb_jelly', comb_jelly), ('nautilus', nautilus.nautilus)):
        want = [a for a in sys.argv[2:] if not a.startswith('--')]
        if not want or n in want: fn(os.path.join(sys.argv[1], n), SPECIES[n])
