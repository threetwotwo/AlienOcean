"""Stage 7b, EYE LOOK (numpy + node): the eye's maps. The eye is two small shells (cage/eye.py: the iris with its pupil and the lens's
dome, the cornea); what it looks like is written here, in six maps on the eye's own disc (u toward the snout, v up, the same on both sides):

  eye_base.png     iris pigment from the old Eyes work's iris designer, run unchanged through node (iris_designer.js: radial fibres,
                   crypts, collarette band, flecks, pupil ruff, dark limbal rim) on the record's own iris colour; the pupil (record
                   paint.eye.pupil); past the iris's edge the eyeball (record paint.eye.ball)
  eye_orm.png      R occlusion under the skin's edge, G roughness (iris: the shine set's platelet spread; pupil: 1), B metal = the
                   designer's mirror share x the shine set's reflectance (the argentea: a mirror, not paint); pupil: 1 (a black metal
                   mirrors nothing: a hole)
  eye_normal.png   the iris's relief from its own pigment (ridges pale, furrows dark); flat in the pupil
  cornea_base.png  RGBA: clear over the window but for ONE highlight (a crisp white patch in a soft sheen, up and to the front), and at
                   the rim the limbus's shade (the eyeball's dark colour, soft both ways: the crease where skin turns into eye), which
                   ends round on the skin inside the shell's own straight edges
  cornea_orm.png   G roughness 1, B metal 0: the cornea mirrors no lamp (a mirror shows one patch per lamp)
  cornea_normal.png  flat: the shell's own normals (the window's low cap) are the cornea's facing

Everything is core glTF 2.0 (base colour, alpha blend, metallic-roughness, normal, occlusion): Godot's importer reads no clear coat,
transmission, ior, specular or iridescence extension, and the rubric's viewer has no environment map. What needs a shader of its own
(the band's drift to blue with the view, platelet glints, a mirrored water window) rides as data: eye_look.json 'shine' = eye_shine.js
params(look), written to the materials' extras by the exporter.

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
from ..record import EYE_PUPIL, hex_rgb

HERE = os.path.dirname(os.path.abspath(__file__))

EYE_STYLE = 1.0        # DEFAULT: the designer's stylised layer over a look, 0..1 (old cage/style_pin.json: art bible style 15 = 1; Gary 12 Nov "Full, by need"). Its colour gain is the look's own stylise (record.EYE_STYLISE)
TAPS = 2               # DEFAULT: designer samples per texel side (the old eye's EYEFINE 2 took 4 taps a vertex)
FIBRE_DEPTH = 0.004    # DEFAULT (x eye radius): relief of the iris stroma between its palest ridge and darkest furrow, for the normal map
# the pupil is a hole: black, deep, the same all over. Up to 0.7.0 round 1 the lens's front was a soft mirror in it (roughness 0.28, a
# ball in the normal map) inside a rough gap: under three lamps "a charcoal-grey ball bearing with a broad metallic sheen", "a hard
# concentric step: a lens cap" (ceiling read 4 Dec). The lens is there as shape (cage/eye.py: a black dome through the pupil).
PUPIL_ROUGH = 1.0      # DEFAULT: the pupil's roughness
PUPIL_METAL = 1.0      # DEFAULT: the pupil is metal: with a base colour near black a metal mirrors nothing (F0 = its base colour), where a
                       # dielectric still mirrors 4 % of every lamp (at roughness 1 a grey veil, 0.012 linear under the rubric's lamps)
# the cornea. Under water a cornea mirrors 0.02 % of the light (paper No. 19 "Glass, Eyes and Fins"): no catchlight at all. The wet
# highlight is art direction (rubric v1 E-d; Gary 27 Nov "art direction trumps realism"; "a dark disc with one crisp catchlight"), so it
# is named numbers, not physics. It is DRAWN on the cornea, lit as paint (not emissive: it dims with the scene): a mirror, film or lens,
# shows one patch per lamp, and an 8 bit frame cuts a blended film's patch down to its alpha ("two or three soft blobs, only on the
# pupil", ceiling read 4 Dec). Where: up and to the front, as the old shine's sun stood in its water window (eye_shine.js env.sun).
CATCH_AT = (0.42, 55.0)       # DEFAULT: the highlight's middle: radius (x eye radius) and angle over the snout's direction (deg). On the pupil, by its edge
CATCH_SIZE = (0.15, 0.075)    # DEFAULT (x eye radius): its half length round the eye and half width across: a short bent bar, as a window mirrored on a ball
CATCH_COVER = 0.95            # DEFAULT: its cover (alpha) of what lies under it
CATCH_EDGE = 0.012            # DEFAULT (x eye radius): its edge is this soft (never under 1.5 texels): crisp
SHEEN = (0.16, 0.42)          # DEFAULT: the soft sheen it lies in: cover at its middle, and how far from the highlight's middle it has gone (x eye
                              # radius): one wet highlight across pupil and iris, not a point on black
LIMBUS_IN = 0.14       # DEFAULT (x rim radius): how far inside the rim the limbus's shade begins
LIMBUS_FULL = 0.04     # DEFAULT (x rim radius): from this far inside the rim outward it is at full cover: every straight edge of the skin's rim
                       # (a step of cage.eye.RIM_STEP_MAX cuts 0.049 inside the round outline) lies under it, so the eye's outline is the
                       # shade's round one. Up to 0.7.0 round 1 the limbus was skin coloured, 85 % cover to the shell's straight edges: "an
                       # opaque pale-grey gasket ring with a double edge", "the ring outline is faceted" (ceiling read 4 Dec)
LIMBUS_OUT = 0.10      # DEFAULT (x rim radius): how far outside the rim, on the skin, the shade has thinned to nothing (never past the shell's
                       # straight edges): half gone at 0.05, a soft shadow in the crease and no drawn line
LIMBUS_COVER = 0.94    # DEFAULT: the shade's cover of what lies under it, at the rim
RIM_SHADE = 0.5        # DEFAULT: occlusion of the iris root under the skin's edge (0 = none)
BALL_BLEND = (0.99, 1.07)   # the iris turns into the eyeball over these radii, x the iris's edge (old eyes.js paintD)


def tex_size(res):
    """iris maps, pixels a side: the body map's own size, 128 to 1024. An eye is about 1/40 of the body's length and the iris a ring
    a third of its radius wide: at 512 (up to 0.7.0 round 1) that ring was 85 texels across and the designer's granules 4 texels
    each, "blocky low-res flecks" in the 0.5 m close-up (ceiling read 4 Dec)."""
    return int(np.clip(2 ** int(round(np.log2(max(res, 2)))), 128, 1024))


def cornea_size(res):
    """cornea maps, pixels a side: half the iris maps' (a highlight and a soft ring: nothing fine), 128 at least."""
    return max(tex_size(res) // 2, 128)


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
    cage eye['uv'] (radii on the map: iris_edge, pupil)."""
    x, y, s, _ = grid(n); look = dict(EY.get('look') or {}); look.setdefault('silver', EY.get('silver', 0.42))
    pup = dict(shape=look.get('shape', 'round'), slit=look.get('slit', 1), pupil=float(uv['pupil'] / uv['iris_edge']))
    for k in ('notch', 'oval'):
        if look.get(k) is not None: pup[k] = look[k]
    planes, meta = designer(n, look, pup, span=1.0 / uv['iris_edge'])
    ball = _lin(EY.get('ball', [0.17, 0.16, 0.15])); d = s / uv['iris_edge']
    hole = _lin(EY['pupil_rgb'] if EY.get('pupil_rgb') is not None else hex_rgb(EYE_PUPIL))
    if planes is None:      # no node: a plain disc in the record's colours, named as such (check EY4 fails on it)
        pupil = (s < uv['pupil']).astype(float); col = _lin(EY['iris'])[None, None] * (1 - 0.6 * _sst(0.84, 1.0, d))[..., None]
        mirror = np.zeros_like(s); info = dict(designer='SKIPPED: node not found', shine=None, look=look)
    else:
        col = _lin(np.clip(np.moveaxis(planes[:3], 0, -1), 0, 1)); pupil = planes[3]; mirror = planes[5]
        info = dict(designer='eye_look/iris_designer.js (Eyes v11 EYESHINE)', shine=meta['shine'], look=meta['look'])
    col = col * (1 - pupil[..., None]) + hole[None, None] * pupil[..., None]       # the pupil: one colour, the record's
    out = _sst(BALL_BLEND[0], BALL_BLEND[1], d)                               # past the iris's edge: the eyeball
    col = col * (1 - out[..., None]) + ball[None, None] * out[..., None]
    sh = info['shine'] or dict(rough=0.5, reflect=0.85)
    metal = np.clip(mirror * sh['reflect'], 0, 1) * (1 - pupil) * (1 - out) + PUPIL_METAL * pupil
    rough = sh['rough'] * (1 - pupil) + PUPIL_ROUGH * pupil
    ao = 1 - RIM_SHADE * _sst(uv['iris_edge'], 1.0, s)
    # relief: the stroma's own structure (ridges pale, furrows dark) as heights; none in the pupil
    lum = col @ np.array([0.2126, 0.7152, 0.0722]); iris_w = (1 - pupil) * (1 - out)
    hgt = np.sqrt(np.clip(lum, 0, None)); hi = max(float(np.percentile(hgt[iris_w > 0.5], 99)) if (iris_w > 0.5).any() else 1.0, 1e-6)
    hgt = np.clip(hgt / hi, 0, 1) * iris_w
    k = FIBRE_DEPTH * n / 2.0                                                # height in eye radii over texels of 2 / n eye radii (to 3 %)
    gr, gc = np.gradient(hgt); nx, ny = -gc * k * (1 - pupil), gr * k * (1 - pupil)      # d/du = d/dcol, d/dv = -d/drow (glTF normal maps: +y up)
    nrm = np.dstack([nx, ny, np.ones_like(nx)]); nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    info['iris_rgb'] = [round(float(v), 4) for v in (col * iris_w[..., None]).sum((0, 1)) / max(float(iris_w.sum()), 1e-9)]     # the baked iris's mean colour (linear)
    return col, nrm * 0.5 + 0.5, np.dstack([ao, rough, metal]), info


def catchlight(x, y, n):
    """(cover of the crisp highlight, cover of the sheen it lies in) on the cornea's disc; x, y in eye radii (the rim = 1)."""
    R, th = CATCH_AT[0], np.radians(CATCH_AT[1]); a = np.arctan2(y, x); rho = np.hypot(x, y)
    dt = R * ((a - th + np.pi) % (2 * np.pi) - np.pi) / CATCH_SIZE[0]; dr = (rho - R) / CATCH_SIZE[1]
    q = (np.abs(dt) ** 3 + np.abs(dr) ** 3) ** (1 / 3.0)                      # a bar with round corners, bent round the eye's middle
    w = max(CATCH_EDGE, 1.5 * 2.0 / n) / min(CATCH_SIZE)
    core = 1 - _sst(1 - w, 1 + w, q)
    far = np.hypot(x - R * np.cos(th), y - R * np.sin(th)) / SHEEN[1]
    return CATCH_COVER * core, SHEEN[0] * (1 - _sst(0.0, 1.0, far)) ** 2


def cornea_maps(uv, n, ball=None):
    """(rgba, orm, normal): clear over the window but for the one highlight, the limbus's shade over the rim. ball = the eyeball's
    colour (linear rgb), the shade's."""
    x, y, s, a = grid(n); rim = uv['rim']; ball = np.asarray([0.02, 0.02, 0.018] if ball is None else ball, float)
    core, sheen = catchlight(x / rim, y / rim, n * rim)
    hi = core + sheen - core * sheen
    # the limbus's shade: from inside the rim to full cover over every straight edge of the skin, then out on the skin, gone before
    # the shell's own straight edges (uv.edge_in) and two texels inside the map's edge: its outline is round both ways
    out = min(rim * (1 + LIMBUS_OUT), uv.get('edge_in', 1.0) - 2.0 / n, 1.0 - 2.0 / n)
    sh = LIMBUS_COVER * _sst(rim * (1 - LIMBUS_IN), rim * (1 - LIMBUS_FULL), s) * (1 - _sst(rim, max(out, rim + 1.0 / n), s))
    al = hi + sh - hi * sh; m = np.where(al > 1e-6, hi * (1 - sh) / np.maximum(al, 1e-6), 0.0)     # the highlight lies under the shade (it never reaches the rim)
    rgb = m[..., None] + ball[None, None] * (1 - m[..., None])
    return np.dstack([rgb, al]), np.dstack([np.ones_like(s), np.ones_like(s), np.zeros_like(s)]), np.dstack([np.zeros_like(s), np.zeros_like(s), np.ones_like(s)]) * 0.5 + 0.5


def bake(out, res, C=None, log=None):
    """write the six eye maps and eye_look.json into the build folder (from cage.json: record eye block, eye shells' map radii)."""
    C = C or json.load(open(os.path.join(out, 'cage.json'))); n = tex_size(res); nc = cornea_size(res)
    uv = dict(C['eyes'][0]['uv'], edge_in=min(e['uv'].get('edge_in', 1.0) for e in C['eyes']))        # one map for both eyes: the smaller shell's edge
    base, nrm, orm, info = iris_maps(C['eye'], uv, n)
    crgba, corm, cnrm = cornea_maps(uv, nc, _lin(C['eye'].get('ball', [0.17, 0.16, 0.15])))
    u8 = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(_srgb8(base)).save(os.path.join(out, 'eye_base.png'))
    Image.fromarray(u8(nrm)).save(os.path.join(out, 'eye_normal.png'))
    Image.fromarray(u8(orm)).save(os.path.join(out, 'eye_orm.png'))
    Image.fromarray(np.dstack([_srgb8(crgba[..., :3]), u8(crgba[..., 3])])).save(os.path.join(out, 'cornea_base.png'))
    Image.fromarray(u8(corm)).save(os.path.join(out, 'cornea_orm.png'))
    Image.fromarray(u8(cnrm)).save(os.path.join(out, 'cornea_normal.png'))
    info.update(tex=n, cornea_tex=nc, style=EYE_STYLE, catch=dict(at=CATCH_AT, size=CATCH_SIZE, cover=CATCH_COVER, sheen=SHEEN),
                limbus=dict(inside=LIMBUS_IN, outside=LIMBUS_OUT, cover=LIMBUS_COVER), pupil=dict(rough=PUPIL_ROUGH, metal=PUPIL_METAL), uv=uv,
                paint=C['eye'].get('paint_source'))
    json.dump(info, open(os.path.join(out, 'eye_look.json'), 'w'), indent=1)
    if log is not None and info['designer'].startswith('SKIPPED'): log.append(dict(input='paint.eye.look (iris designer)', source='SKIPPED', value='node not found: plain iris disc'))
    return info


if __name__ == '__main__':
    import sys
    print(json.dumps({k: v for k, v in bake(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 1024).items() if k != 'shine'}, indent=1)[:1500])
