"""Stage 7b, EYE LOOK (numpy + node): the eye's maps. The eye is two small shells (cage/eye.py: the iris with its pupil, the cornea);
what it looks like is written here, in six maps on the eye's own disc (u toward the snout, v up, the same on both sides):

  eye_base.png     iris pigment and pupil from the old Eyes work's iris designer, run unchanged through node (iris_designer.js: radial
                   fibres, crypts, collarette band, flecks, pupil ruff, dark limbal rim); past the iris's edge the eyeball (record paint.eye.ball)
  eye_orm.png      R occlusion under the skin's edge, G roughness (iris: the shine set's platelet spread; the lens: a soft sheen; the gap
                   round the lens: none), B metal = the designer's mirror share x the shine set's reflectance (the argentea: a mirror, not
                   paint)
  eye_normal.png   the iris's relief from its own pigment (ridges pale, furrows dark) and, in the pupil, the lens as a ball standing through it
  cornea_base.png  RGBA: the cornea as a clear film (alpha = how much of the light it mirrors, white) that turns into the skin at its
                   edge (the limbus: the skin's own colour there, thinning inward over the iris root and outward over the skin)
  cornea_orm.png   G roughness (the film's highlight is one soft patch, not a point), B metal (film 1, limbus tissue 0)
  cornea_normal.png  the film faces as the eyeball does (FILM_BALL: the catchlight lies at the pupil's edge, not out on the limbus), and
                   the limbus as the skin under it does (per spoke: no ring of its own shading where skin turns into eye)

Everything is core glTF 2.0 (base colour, alpha blend, metallic-roughness, normal, occlusion): Godot's importer reads no clear coat,
transmission, ior, specular or iridescence extension, and the rubric's viewer has no environment map. What needs a shader of its own
(the band's drift to blue with the view, platelet glints) rides as data: eye_look.json 'shine' = eye_shine.js params(look), written to
the materials' extras by the exporter.

Prior work ported: Eyes v11c/v12 (plans/handover/eyes.md; plans/blueprints/merge/leveroff_21nov/S5_eyes/parts/iris_designer.js md5
29d327e0..., eye_shine.js md5 e0027a2e..., both copied unchanged). Not ported: the viewer's shine shader (water window, glint flakes, hue
drift), the old 37,440-triangle eye, per-fish iris variation (indiv), eye joints.
"""
import json
import os
import shutil
import subprocess
import tempfile
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))

EYE_STYLE = 1.0        # DEFAULT: the designer's stylised layer over a look, 0..1 (old cage/style_pin.json: art bible style 15 = 1; Gary 12 Nov "Full, by need"); look.stylise scales it per record
TAPS = 2               # DEFAULT: designer samples per texel side (the old eye's EYEFINE 2 took 4 taps a vertex)
FIBRE_DEPTH = 0.004    # DEFAULT (x eye radius): relief of the iris stroma between its palest ridge and darkest furrow, for the normal map
# the pupil. The eye's one bright highlight has to lie on a solid surface: a viewer with an 8 bit frame (three.js, the rubric's) cuts
# a blended film's highlight down to the film's alpha, so the film alone can never show more than a tenth of a lamp. The lens's front
# in the pupil carries it: black, facing as the wet front of the eye does.
LENS_ROUGH = 0.28      # DEFAULT: the lens front's roughness: a lamp is one soft patch an eighth of the eye's radius wide, the pupil black round
                       # it (the old lens's sheen was a soft patch: lensopt/smear_before_after.jpg; Gary: "a dark disc with one crisp catchlight").
                       # 0.12 on a 10 sided ball (up to 0.6.x) drew a point per lamp; 0.4 lights the whole pupil grey
LENS_FLANK = 0.72      # DEFAULT (x the lens's radius in the pupil): inside it the front faces as the eyeball's sphere (FILM_BALL), from
                       # there to its edge it turns down as the lens's own ball does: the edge catches a lamp as a thin arc (the lens reads as a ball)
GAP_ROUGH = 1.0        # DEFAULT: the pupil outside the lens (the aphakic gap) mirrors nothing: it reads as depth
GAP_METAL = 1.0        # DEFAULT: the gap is a hole. With a black base colour a metal mirrors nothing head on (F0 = its base colour),
                       # where a dielectric still mirrors 4 % of every lamp: at roughness 1 a grey veil (the gap read 0.012 linear, lighter
                       # than the lens beside it, under the rubric's three lamps)
# the cornea. Under water a cornea mirrors 0.02 % of the light (paper No. 19 "Glass, Eyes and Fins"): no catchlight at all. The wet
# highlight is art direction (rubric v1 E-d; Gary 27 Nov "art direction trumps realism"), so it is named numbers, not physics.
FILM = 0.18            # DEFAULT: share of the light the clear cornea mirrors = its alpha (the rest passes: the iris under it loses that much)
FILM_ROUGH = 0.35      # DEFAULT: the film's roughness: a soft sheen over the window, so it reads as a clear layer in front of the iris
                       # (an 8 bit frame clamps a tighter patch flat at the film's alpha). 0.02 (up to 0.6.x) drew a sub-pixel point per
                       # lamp, "3 CG point highlights" (ceiling scores 4 Dec); 0.5 laid a grey veil over the whole pupil (0.017 linear
                       # over a lens front of 0.009: the pupil read lighter than the frame's dark ground)
FILM_BALL = 1.0        # DEFAULT (x globe radius): the sphere the wet front of the eye faces as, film and lens front alike, so a lamp's
                       # patch on the one lies on its patch on the other. The cornea's mesh is a flatter window (cage/eye.py CORNEA_SAG)
LIMBUS_IN = 0.14       # DEFAULT (x rim radius): how far inside the rim the skin has thinned to nothing over the eye
LIMBUS_COVER = 0.85    # DEFAULT: the limbus's cover of what lies under it, at the rim
LIMBUS_ROUGH = 0.45    # DEFAULT: the limbus's roughness where the body's own maps are not there to read it from
RIM_SHADE = 0.5        # DEFAULT: occlusion of the iris root under the skin's edge (0 = none)
SKIN_TILT_MAX = 40.0   # the skin's facing under the limbus is read no further than this from the eye's axis (deg)
BALL_BLEND = (0.99, 1.07)   # the iris turns into the eyeball over these radii, x the iris's edge (old eyes.js paintD)


def tex_size(res):
    """eye maps, pixels a side: half the body map's, 128 to 512 (an eye is about 1/40 of the body's length: at the body's 1024 map the
    eye still has six times its texel density, for the 0.5 m close-up)."""
    return int(np.clip(2 ** int(round(np.log2(max(res, 2) / 2.0))), 128, 512))


def _sst(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0); return t * t * (3 - 2 * t)


def _lin(c): return np.asarray(c, float) ** 2.2
def _srgb8(c): return (np.clip(c, 0, 1) ** (1 / 2.2) * 255 + 0.5).astype(np.uint8)


def designer(n, look, pupil, style=EYE_STYLE, taps=TAPS, span=1.0):
    """run iris_designer.js on an n x n grid whose edge lies at `span` iris radii. Returns (planes, meta): planes (8, n, n) = pigment
    r, g, b (sRGB), pupil, r, shine mirror, spark, film; meta = dict(shine=eye_shine params, look, riO). None when node is not installed."""
    node = shutil.which('node')
    if node is None: return None, None
    td = tempfile.mkdtemp(prefix='eye_look_')
    try:
        jf, of = os.path.join(td, 'job.json'), os.path.join(td, 'out.bin')
        with open(jf, 'w') as f:
            json.dump(dict(n=int(n), span=float(span), taps=int(taps), look=look, pupil=pupil, style=float(style), indiv=dict(k=1, ox=0, oy=0, ps=1)), f)
        r = subprocess.run([node, os.path.join(HERE, 'iris_bridge.js'), jf, of], capture_output=True, text=True, timeout=600)
        if r.returncode != 0: raise RuntimeError('iris designer failed: ' + r.stderr[-2000:])
        return np.fromfile(of, np.float32).reshape(8, n, n).astype(float), json.load(open(of + '.json'))
    finally:
        shutil.rmtree(td, ignore_errors=True)


def grid(n):
    """the eye's disc on an n x n map: x toward the snout (+u), y up (+v; row 0 is the top), radius 1 at the map's edge."""
    q = (np.arange(n) + 0.5) / n * 2 - 1; x, y = np.meshgrid(q, -q)
    return x, y, np.hypot(x, y), np.arctan2(y, x)


def iris_maps(EY, uv, n):
    """(base, normal, orm) as float arrays in 0..1 (base linear RGB), and the info row. EY = the adapted record's eye block; uv =
    cage eye['uv'] (radii on the map: iris_edge, pupil, lens, lens_ball)."""
    x, y, s, _ = grid(n); look = dict(EY.get('look') or {}); look.setdefault('silver', EY.get('silver', 0.42))
    pup = dict(shape=look.get('shape', 'round'), slit=look.get('slit', 1), pupil=float(uv['pupil'] / uv['iris_edge']))
    for k in ('notch', 'oval'):
        if look.get(k) is not None: pup[k] = look[k]
    planes, meta = designer(n, look, pup, span=1.0 / uv['iris_edge'])
    ball = _lin(EY.get('ball', [0.17, 0.16, 0.15])); d = s / uv['iris_edge']
    if planes is None:      # no node: a plain disc in the record's colours, named as such (check EY3 fails on it)
        col = np.where((s < uv['pupil'])[..., None], 0.004, _lin(EY['iris'])[None, None] * (1 - 0.6 * _sst(0.84, 1.0, d))[..., None])
        mirror = np.zeros_like(s); pupil = (s < uv['pupil']).astype(float); info = dict(designer='SKIPPED: node not found', shine=None, look=look)
    else:
        col = _lin(np.clip(np.moveaxis(planes[:3], 0, -1), 0, 1)); pupil = planes[3]; mirror = planes[5]
        info = dict(designer='eye_look/iris_designer.js (Eyes v11 EYESHINE)', shine=meta['shine'], look=meta['look'])
    out = _sst(BALL_BLEND[0], BALL_BLEND[1], d)                               # past the iris's edge: the eyeball
    col = col * (1 - out[..., None]) + ball[None, None] * out[..., None]
    sh = info['shine'] or dict(rough=0.5, reflect=0.85)
    rl = min(uv['lens'], uv['pupil'])                                         # the lens where it stands through the pupil's plane: all of the pupil, where the lens is the wider (a small window on a large globe)
    tx = 2.0 / n; lens = (1 - _sst(rl - 1.5 * tx, rl + 1.5 * tx, s)) * (pupil if planes is not None else 1.0)
    metal = np.clip(mirror * sh['reflect'], 0, 1) * (1 - pupil) * (1 - out) + GAP_METAL * pupil * (1 - lens)
    rough = sh['rough'] * (1 - pupil) + pupil * (GAP_ROUGH + (LENS_ROUGH - GAP_ROUGH) * lens)
    ao = 1 - RIM_SHADE * _sst(uv['iris_edge'], 1.0, s)
    # relief: the stroma's own structure (ridges pale, furrows dark) as heights; the lens a ball of its own radius through the pupil
    lum = col @ np.array([0.2126, 0.7152, 0.0722]); iris_w = (1 - pupil) * (1 - out)
    hgt = np.sqrt(np.clip(lum, 0, None)); hi = max(float(np.percentile(hgt[iris_w > 0.5], 99)) if (iris_w > 0.5).any() else 1.0, 1e-6)
    hgt = np.clip(hgt / hi, 0, 1) * iris_w
    k = FIBRE_DEPTH * n / 2.0                                                # height in eye radii over texels of 2 / n eye radii (to 3 %)
    gr, gc = np.gradient(hgt); nx, ny = -gc * k, gr * k                       # d/du = d/dcol, d/dv = -d/drow (glTF normal maps: +y up)
    # the lens front's facing: the eyeball's sphere over its middle, the lens's own ball round its edge (tilt away from the axis)
    tb = np.arcsin(np.clip(s / uv['rim_iris'] * uv['globe'] / FILM_BALL, 0, 0.95)); tl = np.arcsin(np.clip(s / uv['lens_ball'], 0, 0.999))
    tilt = tb + (tl - tb) * _sst(LENS_FLANK * uv['lens'], uv['lens'], s) * (uv['lens'] < uv['pupil']); sn = np.sin(tilt) / np.maximum(s, 1e-9)    # no flank to see where the lens fills the pupil
    nrm = np.dstack([nx, ny, np.ones_like(nx)]); nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    nrm = nrm * (1 - lens[..., None]) + np.dstack([sn * x, sn * y, np.cos(tilt)]) * lens[..., None]; nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    return col, nrm * 0.5 + 0.5, np.dstack([ao, rough, metal]), info


def _spokes(a, ph, val):
    """val (per spoke, at angles ph in rising order) smoothed over five spokes and read at the angles a."""
    val = np.asarray(val, float); val = val[:, None] if val.ndim == 1 else val
    sm = np.array([np.convolve(np.r_[val[-2:, k], val[:, k], val[:2, k]], np.full(5, 0.2), 'valid') for k in range(val.shape[1])]).T
    return np.dstack([np.interp(a, ph, sm[:, k], period=2 * np.pi) for k in range(val.shape[1])])


def rim_skin(C, out):
    """the skin round the first eye's rim, per spoke of the eye patch: dict(ph, col, rm) = its own colour (linear rgb), roughness and
    metal (from the body's maps at the rim and the patch ring outside it; absent when the body maps are not there) and
    dict(sph, tilt) = its facing (deg from the eye's axis, away from the eye)."""
    from ..cage.eye import frame, rim_loop
    V = np.load(os.path.join(out, 'cage.npz'))['V']; e = C['eyes'][0]; rings = C['openings']['eye_rings'][0]; tuck = set(rings[-1])
    lp = rim_loop(V, rings[-2], rings[-3], np.array(e['c']), np.array(e['n']))
    S = dict(sph=lp['ph'], tilt=np.clip(np.degrees(np.arctan(-lp['slope'])), -SKIN_TILT_MAX, SKIN_TILT_MAX))
    p, po = os.path.join(out, 'body_base.png'), os.path.join(out, 'body_orm.png')
    if not (os.path.exists(p) and os.path.exists(po)): return S
    img = np.asarray(Image.open(p).convert('RGB')).astype(float) / 255; H, W = img.shape[:2]
    orm = np.asarray(Image.open(po).convert('RGB').resize((W, H))).astype(float) / 255
    vuv = {}
    for f, t, fu in zip(C['faces'], C['ftag'], C['uv']):
        if t != 'eye' or tuck & set(f): continue
        for v, q in zip(f, fu): vuv.setdefault(v, q)
    e1, e2, _ = frame(e['n']); c = np.array(e['c']); ph, col, rm = [], [], []
    for a, b in zip(rings[-2], rings[-3]):
        if a not in vuv or b not in vuv: continue
        ij = [(min(int((1 - q[1]) * H), H - 1), min(int(q[0] * W), W - 1)) for q in (vuv[a], vuv[b])]
        d = V[a] - c; ph.append(float(np.arctan2(d @ e2, d @ e1)))
        col.append(_lin(np.mean([img[k] for k in ij], 0))); rm.append(np.mean([orm[k][1:] for k in ij], 0))
    if len(ph) >= 3: o = np.argsort(ph); S.update(ph=np.array(ph)[o], col=np.array(col)[o], rm=np.array(rm)[o])
    return S


def cornea_maps(uv, n, skin=None, film=None, film_rough=None):
    """(rgba, orm, normal): the film over the window, the limbus over the rim. skin = rim_skin() or None (a neutral grey limbus
    that faces as the eye's axis does)."""
    x, y, s, a = grid(n); rim = uv['rim']; skin = skin or {}
    film = FILM if film is None else film; film_rough = FILM_ROUGH if film_rough is None else film_rough
    tis = _spokes(a, skin['ph'], skin['col']) if 'col' in skin else np.full(s.shape + (3,), 0.2)
    trm = _spokes(a, skin['ph'], skin['rm']) if 'rm' in skin else np.dstack([np.full(s.shape, LIMBUS_ROUGH), np.zeros(s.shape)])
    edge = 1 - _sst(rim + 0.35 * (1 - rim), max(1.0 - 4.0 / n, rim + 0.5 * (1 - rim)), s)     # everything is clear at the shell's edge, on the skin (two texels inside it, whatever the map's size)
    f = film * (1 - _sst(rim, rim + 0.5 * (1 - rim), s))                      # the film ends at the rim
    w = _sst(rim * (1 - LIMBUS_IN), rim, s)                                   # the skin thins inward over the eye
    t = LIMBUS_COVER * w * edge
    al = f + t - f * t; m = np.where(al > 1e-6, f / np.maximum(al, 1e-6), 1.0)
    rgb = m[..., None] + tis * (1 - m[..., None])
    rough = film_rough * m + trm[..., 0] * (1 - m); metal = m + trm[..., 1] * (1 - m)     # the limbus is skin: the skin's own roughness and metal
    # facing, against the shell's own normals (the cornea cap's sphere, cage/eye.py shell_meshes): the film as the eyeball, the limbus as the skin
    q = s / rim; base = np.arcsin(np.clip(q * uv.get('cap', 0.55), 0, 0.95)); ball = np.arcsin(np.clip(q * uv.get('globe', 0.8) / FILM_BALL, 0, 0.95))
    sk = np.radians(_spokes(a, skin['sph'], skin['tilt'])[..., 0]) if 'tilt' in skin else np.zeros_like(s)
    d = ball * (1 - w) + sk * w - base; sn = np.sin(d) / np.maximum(s, 1e-9)
    return np.dstack([rgb, al]), np.dstack([np.ones_like(s), rough, metal]), np.dstack([sn * x, sn * y, np.cos(d)]) * 0.5 + 0.5


def bake(out, res, C=None, log=None):
    """write the six eye maps and eye_look.json into the build folder (from cage.json: record eye block, eye shells' map radii)."""
    C = C or json.load(open(os.path.join(out, 'cage.json'))); n = tex_size(res); uv = C['eyes'][0]['uv']; nc = n      # the limbus is a few texels wide: the cornea's maps are as fine as the iris's
    base, nrm, orm, info = iris_maps(C['eye'], uv, n)
    crgba, corm, cnrm = cornea_maps(uv, nc, rim_skin(C, out))
    u8 = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(_srgb8(base)).save(os.path.join(out, 'eye_base.png'))
    Image.fromarray(u8(nrm)).save(os.path.join(out, 'eye_normal.png'))
    Image.fromarray(u8(orm)).save(os.path.join(out, 'eye_orm.png'))
    Image.fromarray(np.dstack([_srgb8(crgba[..., :3]), u8(crgba[..., 3])])).save(os.path.join(out, 'cornea_base.png'))
    Image.fromarray(u8(corm)).save(os.path.join(out, 'cornea_orm.png'))
    Image.fromarray(u8(cnrm)).save(os.path.join(out, 'cornea_normal.png'))
    info.update(tex=n, cornea_tex=nc, style=EYE_STYLE, film=FILM, film_rough=FILM_ROUGH, film_ball=FILM_BALL, lens_rough=LENS_ROUGH, uv=uv)
    json.dump(info, open(os.path.join(out, 'eye_look.json'), 'w'), indent=1)
    if log is not None and info['designer'].startswith('SKIPPED'): log.append(dict(input='paint.eye.look (iris designer)', source='SKIPPED', value='node not found: plain iris disc'))
    return info


if __name__ == '__main__':
    import sys
    print(json.dumps({k: v for k, v in bake(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 1024).items() if k != 'shine'}, indent=1)[:1500])
