"""Stage 7b, EYE LOOK (numpy + node): the eye's maps. The eye is two small shells (cage/eye.py: the iris with its pupil and the lens's
dome, the cornea); what it looks like is written here, in six maps on the eye's own disc (u toward the snout, v up, the same on both sides):

  eye_base.png     iris pigment from the old Eyes work's iris designer, run unchanged through node (iris_designer.js: radial fibres,
                   crypts, collarette band, flecks, pupil ruff, dark limbal rim) on the record's own iris colour; the pupil (record
                   paint.eye.pupil, as paint) with the lens's faint glow in it, its edge round at the record's radius; past the
                   iris's edge the eyeball (record paint.eye.ball)
  eye_orm.png      R occlusion under the skin's edge, G roughness: ONE smooth wet surface over pupil and iris (WET_ROUGH), B metal =
                   the designer's mirror share x the shine set's reflectance (the argentea: a mirror, not paint); the pupil 0
  eye_normal.png   the iris's relief from its own pigment (ridges pale, furrows dark); flat in the pupil, no cliff at its edge
  cornea_base.png  RGBA: clear over the window but for a soft faint glow (the fallback where no lamp stands at its mirror point), and
                   at the rim the limbus's shade (a crease in shadow, nearly black: over the skin's polygon and no wider, reaching
                   further in at the top), which ends round on the skin inside the shell's own straight edges
  cornea_orm.png   G roughness 1, B metal 0: the cornea mirrors no lamp (a blended film's highlight is cut to its alpha)
  cornea_normal.png  flat: the shell's own normals (the window's low cap) are the cornea's facing

The highlight is not drawn: the iris shell's normals are the eye's wet facing (cage/eye.py WET_DOME, WET_LEAN), smooth, and the scene's
own lamps make it there: soft-edged, and it moves with the view.

Everything is core glTF 2.0 (base colour, alpha blend, metallic-roughness, normal, occlusion): Godot's importer reads no clear coat,
transmission, ior, specular or iridescence extension, and the rubric's viewer has no environment map. What needs a shader of its own
(the band's drift to blue with the view, platelet glints, a mirrored water window) rides as data: eye_look.json 'shine' = eye_shine.js
params(look), written to the materials' extras by the exporter.

Prior work ported: Eyes v11c/v12 (plans/handover/eyes.md; plans/blueprints/merge/leveroff_21nov/S5_eyes/parts/iris_designer.js md5
29d327e0..., eye_shine.js md5 e0027a2e..., both copied unchanged). Not ported: the viewer's shine shader (water window, glint flakes, hue
drift), the old 37,440-triangle eye, per-fish iris variation (indiv), eye joints, the designer's per-seed pupil wobble (no jitter).
"""
import json
import os
import shutil
import subprocess
import tempfile
import numpy as np
from PIL import Image
from .. import ao_style
from . import iris_marks, outline
from ..record import EYE_PUPIL, hex_rgb

HERE = os.path.dirname(os.path.abspath(__file__))

EYE_STYLE = 1.0        # DEFAULT: the designer's stylised layer over a look, 0..1 (old cage/style_pin.json: art bible style 15 = 1; Gary 12 Nov "Full, by need"). Its colour gain is the look's own stylise (record.EYE_STYLISE)
TAPS = 2               # DEFAULT: designer samples per texel side (the old eye's EYEFINE 2 took 4 taps a vertex)
FIBRE_DEPTH = 0.004    # DEFAULT (x eye radius): relief of the iris stroma between its palest ridge and darkest furrow, for the normal map
# The eye is WET: one smooth surface over pupil and iris (the cornea's, carried by the opaque iris shell: cage/eye.py WET_DOME), so the
# scene's own lamps make the highlight: soft-edged, and it moves with the view. Only an opaque surface can: a blended film's highlight
# is cut to its alpha in an 8 bit frame (round 1: "two or three soft blobs"), and a drawn one is "a sticker that does not move with the
# view" (round 2, ceiling reads 4 Dec). The roughness that was the iris's (the shine set's platelet spread, 0.5) laid every lamp over
# the whole iris as a pale veil: "the outer iris goes milky and fibre contrast drops".
WET_ROUGH = 0.14       # DEFAULT: roughness of the wet surface, pupil and iris alike. A key lamp (1.9 in the rubric's viewer) whites out over a
                       # tenth of the eye's radius at its mirror point (a dielectric's 4 %) and falls off softly round it. At 0.22 the fall
                       # is a halo over half the eye ("a ball bearing"), under 0.08 the lamp is a hard dot (checks.EY5_WET_ROUGH)
# the pupil: the record's colour, and in it the lens: no disc of its own (round 1: "a charcoal-grey ball bearing", "a lens cap"), but
# a faint pale glow on the side away from the light, gone at the lens's edge: a clear ball lit from above gathers the light on its
# far side. Where the pupil is wider than the lens, the gap round the lens stays dark (aphakic).
PUPIL_PAINT = 0.4      # DEFAULT: the pupil as paint, share of the record's pupil colour. That colour is read on photos, as lit; a pupil is a
                       # hole and takes no light, but core glTF has only paint for it (a black metal would also swallow the wet highlight):
                       # under the rubric's lamps (key 1.9, fill 0.55, sky 0.55) paint comes out about 2.5 times its own colour
PUPIL_FIT = 0.95       # DEFAULT: the designer is asked for a round pupil this share of the record's: its own edge wobbles by up to 5 % (per seed),
                       # and the pupil is then drawn round at the record's radius over it (pupil_edge)
LENS_GLOW = 0.02       # DEFAULT (linear, the strongest channel): the glow at its brightest; the pupil's mean stays under checks.EY4_PUPIL_MAX
LENS_TINT = 0.5        # DEFAULT: the glow's colour: this share the pupil's own hue, the rest white (light through a clear ball)
LENS_SIDE = (-0.35, 0.75)   # DEFAULT (x lens radius, along the line away from the light): where the glow begins and is full
# The highlight. Under water a cornea mirrors 0.02 % of the light (paper No. 19 "Glass, Eyes and Fins"): the wet highlight is art
# direction (rubric v1 E-d; Gary 27 Nov "art direction trumps realism"). The lamps make it (above). Where no lamp stands at its mirror
# point there is still a soft glow, DRAWN on the cornea and lit as paint: no edge, two fifths of white at its middle: the fallback
# only. It is also all that a clear window can show of ITSELF in core glTF: a mark on the cornea, which stands 0.15 eye radii over
# the iris under it (no transmission, no refraction; a blended film's own highlight is cut to its alpha).
GLOW_AT = (0.42, 105.0)       # DEFAULT: the glow's middle: radius (x eye radius) and angle over the snout's direction (deg): up, at the pupil's
                              # edge, as the old shine's sun stood in its water window (eye_shine.js env.sun), and within a third of
                              # the eye's radius of where a lamp above and in front of the viewer makes its highlight on the wet
                              # facing when the eye is seen from within 10 deg of its axis (cage/eye.py WET_LEAN)
GLOW = (0.4, 0.17)            # DEFAULT: its cover at the middle, and the radius (x eye radius) at which it is down to 1/e of that. In the
                              # rubric's grazing shot (E2, 46 deg off the eye's axis) no lamp has its mirror point on the wet facing (they lie
                              # 33 to 52 deg off the axis; the facing reaches 30, and a window 0.15 eye radii high slopes 17 deg at its rim):
                              # there the glow is all that shows of the window ("no cornea standing proud in the grazing shot", ceiling read
                              # 5 Dec on main d6a2e5a). Round 3's (0.2, 0.2) came out there at 52 (trevally) and 55 (grouper) of 255 over a
                              # pupil at 11 and 13: a matte disc. At 0.4: 92 and 96 (E2 rendered with and without the cornea shells, round
                              # 4b). Where a lamp does answer (E1) it lies in the lamp's own bloom
# The limbus is a crease in shadow, not a band: where the skin turns into the eye the light does not reach. A shade on the cornea,
# nearly black (lit as paint, a mid tone reads as a rubber ring). The skin's edge is a polygon (the rim's vertices): the shade is at
# full cover exactly where that polygon lies on the map, between its innermost and outermost radius (cage eye uv rim_in..rim_out:
# as deep as its corners, 3 to 5 % of the radius), so the eye's outline is round both ways; it thins out at once over the skin, and
# on the eye it is the brow's shadow: it reaches further in at the top than below (light from above). Up to round 2 the limbus was
# one even band of the eyeball's colour at 94 % cover, 0.14 radii inside the rim to 0.10 outside: "an eyeliner ring, painted on,
# dark in grey" (ceiling read 4 Dec); round 1's was skin coloured: "a pale gasket ring with a double edge"; with less than full
# cover over the polygon its corners are the eye's outline ("a faceted ring", round 1).
LIMBUS_IN = (0.03, 0.15)     # DEFAULT (x rim radius): how far inside the skin's innermost edge the shadow on the eye begins: below, and at the top
LIMBUS_OUT = 0.04      # DEFAULT (x rim radius): how far outside the skin's outermost edge it has thinned to nothing
LIMBUS_COVER = 0.95    # DEFAULT: the shade's cover over the skin's edge
LIMBUS_LUM = 0.006     # DEFAULT (linear): the shade's brightness, in the eyeball's own hue (record paint.eye.ball)
RIM_SHADE = 0.5        # DEFAULT: occlusion of the iris root under the skin's edge (0 = none)
BALL_BLEND = (0.99, 1.07)   # the iris turns into the eyeball over these radii, x the iris's edge (old eyes.js paintD)


def tex_size(res):
    """iris maps, pixels a side: the body map's own size, 128 to 1024. An eye is about 1/40 of the body's length and the iris a ring
    a third of its radius wide: at 512 (up to 0.7.0 round 1) that ring was 85 texels across and the designer's granules 4 texels
    each, "blocky low-res flecks" in the 0.5 m close-up (ceiling read 4 Dec)."""
    return int(np.clip(2 ** int(round(np.log2(max(res, 2)))), 128, 1024))


def cornea_size(res):
    """cornea maps, pixels a side: half the iris maps' (a soft glow and a soft ring: nothing fine), 128 at least."""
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


def iris_maps(EY, uv, n, ST=None):
    """(base, normal, orm) as float arrays in 0..1 (base linear RGB), and the info row. EY = the adapted record's eye block; uv =
    cage eye['uv'] (radii on the map: iris_edge, pupil)."""
    if ST: uv = dict(uv, pupil=max(uv['pupil'], min(ST['pupil'] * uv['pupil'], ST['pupil_max'])))
    x, y, s, _ = grid(n); look = dict(EY.get('look') or {}); look.setdefault('silver', EY.get('silver', 0.42))
    pup = dict(shape=look.get('shape', 'round'), slit=look.get('slit', 1), pupil=float(uv['pupil'] / uv['iris_edge']))
    for k in ('notch', 'oval'):
        if look.get(k) is not None: pup[k] = look[k]
    if round_pupil(pup): pup['pupil'] *= PUPIL_FIT
    if look.get('hole'): look = dict(look, point=None)      # (an outline takes the point's place)
    own = outline.form(look.get('hole'), outline.PUPIL) if round_pupil(pup) else (1.0, 0.0, 0.0, 2.0); far_out = outline.farthest(own)      # (a pupil the designer draws, a W or a U, has its own)
    if ST and (own[0] != 1.0 or len(own) > 4): uv['pupil'] = min(uv['pupil'], 0.8 / far_out)      # (a long pupil leaves some iris at its ends)
    pup['pupil'] = min(pup['pupil'], float(uv['pupil'] / uv['iris_edge']) * PUPIL_FIT) * outline.nearest(own) if round_pupil(pup) else pup['pupil']; form_ = outline.share(np.arctan2(y, x), own)
    planes, meta = designer(n, look, pup, span=1.0 / uv['iris_edge'])
    ball = _lin(EY.get('ball', [0.17, 0.16, 0.15])); d = s / uv['iris_edge']
    hole = _lin(EY['pupil_rgb'] if EY.get('pupil_rgb') is not None else hex_rgb(EYE_PUPIL))
    if planes is None:      # no node: a plain disc in the record's colours, named as such (check EY4 fails on it)
        pupil = (s < uv['pupil'] * form_).astype(float); col = _lin(EY['iris'])[None, None] * (1 - 0.6 * _sst(0.84, 1.0, d))[..., None]
        mirror = np.zeros_like(s); info = dict(designer='SKIPPED: node not found', shine=None, look=look)
    else:
        col = _lin(np.clip(np.moveaxis(planes[:3], 0, -1), 0, 1)); pupil = pupil_edge(planes[3], x, y, pup, n, uv['pupil'], look.get('point'), form_); mirror = planes[5]
        info = dict(designer='eye_look/iris_designer.js (Eyes v11 EYESHINE)', shine=meta['shine'], look=meta['look'])
    info['hole'] = outline.engine(own); info['drawn'] = [float(v) for v in own]      # (as the engine takes it, and as it was drawn)
    if ST: info['foil'] = foil(EY, ST); info['point'] = look.get('point'); info['catch'] = look.get('catch')      # (the light's radius and softness, eye radii: one glint on every species read as one recipe, blind judge 25 Dec)
    if ST: col = styled_iris(col, EY, uv, x, y, s, ST, form_, outline.across(np.arctan2(y, x), own)); mirror = 0 * mirror      # (its mirror share is in its values: the engine lights it as paint, so it reads from every side)
    col = iris_marks.grown(col, float(uv['pupil']), own, look.get('marks'), str(EY.get('species') or '')); info['lip'] = float(look.get('lip') or 0.0); info['lip_to'] = look.get('lip_to')
    tint = LENS_TINT * hole / max(float(hole.max()), 1e-6) + (1 - LENS_TINT)
    dark = (0.6 if ST else 1.0) * PUPIL_PAINT * hole[None, None] + tint[None, None] * lens_glow(x, y, uv.get('lens_r', uv['pupil']))[..., None]
    if look.get('shine_back'): dark = dark + shine_back(look['shine_back'], x, y, s / np.maximum(uv['pupil'] * form_, 1e-6))
    pig = col @ np.array([0.2126, 0.7152, 0.0722])                            # the iris's own pigment, before pupil and eyeball are laid in
    col = col * (1 - pupil[..., None]) + dark * pupil[..., None]              # the pupil: the record's colour, and the lens's glow in it
    out = _sst(BALL_BLEND[0], BALL_BLEND[1], d)                               # past the iris's edge: the eyeball
    col = col * (1 - out[..., None]) + ball[None, None] * out[..., None]
    sh = info['shine'] or dict(rough=0.5, reflect=0.85)
    if ST:      # a style's catch lies on the opaque iris, not on the clear cornea: an engine without sorting draws a blended film as a dither, and a crisp
                # highlight in it came out as a handful of white dots (22 Dec, snapper at 0.4 m in the game). So does its limbus: the iris runs dark at its edge
        a, b, k = ST['rim']; k *= 1 - max(float((EY.get('look') or {}).get('edge', 0.0)) - ST['outer'], 0.0) / (1 - ST['outer']); rim = _sst(a, b, s)[..., None] * k; own = 0.10 * col + shade_colour(ball); col = col * (1 - rim) + own * rim
        # the catch light itself is NOT drawn here (22 Dec to 23 Dec it was: a sticker that stood still): the engine draws it on the dome, where the light and
        # the viewer put it. The far levels' atlas keeps a drawn one (eye_far.png: 1-6 px on the screen)
        c = glow(x * 1.03, y * 1.03, ST)[..., None]; info['far'] = col * (1 - c) + c
    metal = np.clip(mirror * sh['reflect'], 0, 1) * (1 - pupil) * (1 - out)   # the argentea's mirror share; the pupil a dielectric (4 %: the wet surface's own)
    rough = np.full_like(s, WET_ROUGH)                                        # one wet surface over pupil and iris
    ao = 1 - RIM_SHADE * _sst(uv['iris_edge'], 1.0, s)
    # relief: the stroma's own structure (ridges pale, furrows dark) as heights; none in the pupil
    iris_w = (1 - pupil) * (1 - out); info['pupil_out'] = round(float((s / pointed(x, y, look.get('point')) / form_)[pupil > 0.5].max()), 4) if (pupil > 0.5).any() else 0.0     # the drawn pupil's outermost radius on the map, its point aside
    hgt = np.sqrt(np.clip(pig, 0, None)); hi = max(float(np.percentile(hgt[iris_w > 0.5], 99)) if (iris_w > 0.5).any() else 1.0, 1e-6)
    hgt = np.clip(hgt / hi, 0, 1)
    k = FIBRE_DEPTH * n / 2.0                                                # height in eye radii over texels of 2 / n eye radii (to 3 %)
    # the slopes fade out at the pupil's edge and at the iris's: a height cut off there is a cliff, and a cliff a bright line round the pupil
    gr, gc = np.gradient(hgt); nx, ny = -gc * k * iris_w, gr * k * iris_w    # d/du = d/dcol, d/dv = -d/drow (glTF normal maps: +y up)
    nrm = np.dstack([nx, ny, np.ones_like(nx)]); nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    info['iris_rgb'] = [round(float(v), 4) for v in (col * iris_w[..., None]).sum((0, 1)) / max(float(iris_w.sum()), 1e-9)]     # the baked iris's mean colour (linear)
    return col, nrm * 0.5 + 0.5, np.dstack([ao, rough, metal]), info


def strands(x, y, k, seed=3):
    """the iris's stroma: strands that run from the pupil's ring to the iris's edge, each one whole, in loose bundles, a little wavy, no two
    alike. -> (fine, bundle), each about 0 with a spread of 1. x, y the disc, k 0 at the pupil and 1 at the iris's edge."""
    from scipy.ndimage import gaussian_filter, map_coordinates
    rng = np.random.default_rng(seed); nt, nk = 2048, 96; f = lambda st, sk: (lambda a: (a - a.mean()) / a.std())(gaussian_filter(rng.standard_normal((nt, nk)), (st, sk), mode=('wrap', 'nearest')))
    fine = 0.75 * f(4.0, 60) + 0.45 * f(1.8, 30); fine = 1.1 - 1.9 * np.abs(fine) ** 0.8; bun = f(17, 60); wave = f(90, 45)
    th = (np.arctan2(y, x) / (2 * np.pi) % 1.0) * nt; kk = np.clip(k, 0, 1) * (nk - 1); at = lambda a, t: map_coordinates(np.vstack([a, a[:8]]), [t % nt, kk], order=1)
    t = th + 7.0 * at(wave, th) * np.clip(k, 0, 1); return (lambda a: (a - fine.mean()) / fine.std())(at(fine, t)), at(bun, t)


IRIS_MID = 0.17        # DEFAULT (linear): an iris measured at this luminance or over it takes the style's full light and lean; under it so much less
STRANDS_LEFT = 0.4     # DEFAULT: the style's strands where the record's look names none: whole they read as drawn spokes (both blind judges, 25 Dec)


def foil(EY, ST):
    """the sheet of silver under a fish's iris, for the engine to light (creature_school.gdshader eye_foil): [r, g, b (linear), share]. A living iris is a mirror under a thin stain, not
    paint (bluestripe snappers, iNaturalist 25906811, 14126203). How much of it shows is the record's own mirror share (paint.eye.silver) x the style's `foil`, its tint the record's silver
    (look.silverC); look.foil states the share outright. An iris the record draws whole in the face's own colour (look.ring: a clownfish) has none."""
    look = EY.get('look') or {}; k = look.get('foil', 0.0 if 'ring' in look else ST.get('foil', 0.0) * look.get('silver', EY.get('silver', 0.42))); c = _lin(hex_rgb(look['silverC']) if look.get('silverC') else [0.86, 0.76, 0.52]); c = 0.9 * c / max(float(c.max()), 1e-6) + 0.1      # (a tint of silver, not a dye)
    return [round(float(v), 4) for v in 0.88 * c] + [round(float(np.clip(k, 0, 0.9)), 3)]


def around(x, y):
    """a slow unevenness round the eye (about -1 .. 1), the same on every run: no living iris is one even ring"""
    th = np.arctan2(y, x); return np.clip(0.55 * np.sin(2 * th + 0.7) + 0.4 * np.sin(3 * th + 2.1) + 0.3 * np.sin(5 * th + 4.0) + 0.2 * np.sin(9 * th + 1.3), -1, 1)


def styled_iris(col, EY, uv, x, y, s, ST, form_=1.0, across=1.0):
    """the iris in a style's values (ao_style PROFILES eye): the record's hues, the light laid on them, and in it the iris's own build: strands from the
    pupil's ring outward (`strands`), pale and warm on their crests, dark between, and the designer's platelets as a fine grain over them. (The platelets
    alone read as a flat ring of felt: 'fine radial fibres are missing', both blind judges 23 Dec.)
    How bright a fish's iris is, is its own too (24 Dec: a dark-eyed clownfish given every fish's pale ring stopped reading as a clownfish): the record's
    paint.eye.look may say `bright` (x the style's iris) and `ring` (x the style's bright ring at the pupil; then its width is look.inner, where stated, and its
    colour iris_ring as it is, with no silver mixed in), `edge` (the light left at the iris's outer edge: 1 = no dark ring) and `strands` (x the style's), `grain` (x the style's: 0 = as smooth as skin). A living clownfish's iris is the face's
    own orange up to the rim, so the eye reads as a black dot in a soft swelling; with every fish's dark edge and strands it was a doll's glass eye.
    Where the look says nothing, a dark iris stays dark and keeps its hue (IRIS_MID): a living snapper shows a black pupil in a thin gold ring, the rest of its
    iris a dark copper; lifted to every fish's brightness and leaned to its silver it was a wide beige disc (both blind judges, 25 Dec).
    Nor is it even round (ST uneven): living snappers (iNaturalist 147415269, 4598859, 1551463, 358535870) wear the gold widest and brightest under and behind the pupil, thin and broken over it; the
    copper glows next to the gold and darkens outward, and a dark saddle covers its top. One even ring round a black dot read as a button (three blind judges, 25 Dec)."""
    L = lambda c: np.asarray(c, float) @ np.array([0.2126, 0.7152, 0.0722]); look = EY.get('look') or {}; dark = float(np.clip(L(_lin(EY['iris'])) / IRIS_MID, 0.3, 1.0))
    def dye(c, floor=True):       # a hue at luminance 1, its saturation lifted
        c = _lin(c); c = c / max(L(c), 1e-6); g = 1 + (c - 1) * ST['sat']; hi = 1 - g.min() / max(g.max(), 1e-6)
        if floor and hi < ST['sat_min']:           # a grey iris leans to the record's second eye colour (its silver's tint)
            t = _lin(hex_rgb(look['silverC']) if look.get('silverC') else [0.62, 0.56, 0.44]); q = ST['lean'] * dark; g = (1 - q) * g + q * t / max(L(t), 1e-6)
        return np.clip(g, 0, None) / max(L(np.clip(g, 0, None)), 1e-6)
    main = dye(EY['iris']); ring = dye(hex_rgb(look['silverC']) if look.get('silverC') else look.get('iris2') and hex_rgb(look['iris2']) or EY['iris'], False); own = 'ring' in look; ring = ring if own else 0.5 * ring + 0.5
    bright, (r_l, r_w) = float(look.get('bright', dark ** 1.25)), ST['inner']
    if own: r_l, r_w = r_l * float(look['ring']), float(look.get('inner') or r_w)
    r_w *= float(look.get('line', 1.0))      # (how wide the bright line round the pupil is, x the style's: a hair on a jack, broad on a snapper)
    outer, strand = float(look.get('edge', ST['outer'])), ST['strand'] * float(look.get('strands', STRANDS_LEFT))
    k = np.clip((s - uv['pupil'] * form_) / np.maximum(uv['iris_edge'] - uv['pupil'] * form_, 1e-6), 0, 1); slow, up = around(x, y), y / np.maximum(s, 1e-6)
    alive = ST.get('uneven', 0.0) * (0.0 if own and 'bright' in look else 1.0) * min(float(look.get('uneven', 1.0)), 1.0)      # (an iris the record draws whole, a clownfish's, is even: living ones are)
    r_k = r_w * (1 + alive * np.clip(0.45 * slow - 0.45 * up, -0.65, 0.9)); w = (1 - _sst(0.5 * r_k, 1.5 * r_k, k * across)) * (1 - alive * (1 - ST.get('ring_top', 1.0)) * _sst(-0.1, 0.9, up + 0.25 * slow))
    fib = L(col); m = fib[(k > 0.15) & (k < 0.7)]; fib = np.clip(fib / max(float(m.mean()) if m.size else 1.0, 1e-6), 0.45, 1.8) ** (ST['grain'] * float(look.get('grain', 1.0)))
    fine, bun = strands(x, y, k); run = _sst(0.02, 0.2, k) * (1 - 0.6 * _sst(0.6, 1.0, k)); st = np.clip(strand * fine + 0.8 * strand * bun, -1.2, 1.2) * run; fib = fib * np.exp(st)
    th = np.radians(ST['catch_at'][1]); away = -(x * np.cos(th) + y * np.sin(th)) / np.maximum(s, 1e-6); lit = 1 + ST['lit'] * away
    val = (ST['iris'] * bright * (1 - w) + r_l * w) * lit * (1 - (1 - outer) * _sst(0.45, 1.0, k)) * (fib * (1 - 0.6 * w) + 0.6 * w)
    val = val * (1 + alive * (ST.get('near', 0.0) * np.exp(-k / 0.22) + 0.22 * slow) * (1 - w)) * (1 - alive * ST.get('saddle', 0.0) * _sst(0.1, 0.85, up + 0.12 * slow) * _sst(0.1, 0.55, k))      # it glows out from the ring, and a dark saddle lies over its top
    if look.get('band'):       # [how far from the pupil (0) to the iris's edge (1), its half width there, how dark]: a jack's iris is built in rings, not spokes: gold, a brown band, a duller gold (iNaturalist, six living bluefin trevallies)
        at, wide, deep = look['band']; val = val * (1 - deep * (1 + 0.25 * alive * slow) * np.exp(-((k - at - 0.05 * alive * slow) / wide) ** 2) * (1 - w))
    if look.get('bar'):        # [degrees over the snout's direction, its half width in eye radii, how dark]: the coat's dark bar runs on over the eye, and only the iris before and behind it shines: a convict surgeonfish, a butterflyfish (iNaturalist 770410950, 691297607)
        deg, half, deep = look['bar']; off = np.abs(x * np.sin(np.radians(deg)) - y * np.cos(np.radians(deg))); val = val * (1 - deep * (1 - _sst(0.8 * half, 1.2 * half, off)) * (1 - 0.3 * w))
    warm = np.clip(0.5 + st / (2 * max(ST['strand'], 1e-6) * 2), 0, 1)[..., None] * 0.35 * (1 - w[..., None]); body = main * (1 - warm) + ring * main ** 0.5 * warm      # a crest is paler and a little nearer the ring's own colour
    return np.clip(val[..., None] * (body * (1 - w[..., None]) + ring * w[..., None]), 0, 1)


POINT_W = 0.5           # DEFAULT (rad): how wide the point of a pupil is


def pointed(x, y, point):
    """how much further out a pupil's edge lies on each side: look.point = [share of its radius, degrees over the snout's direction]. A perch-like fish's pupil is not round: it runs out in a small point toward
    the snout, the gap beside the lens it looks forward through (living bluestripe snappers, iNaturalist 14126203: three of three). The engine's silver leaves the same room (creature_school.gdshader eye_point)."""
    if not point: return 1.0
    d = np.arctan2(y, x) - np.radians(point[1]); return 1 + point[0] * np.exp(-(np.arctan2(np.sin(d), np.cos(d)) / POINT_W) ** 2)


def pupil_edge(pupil, x, y, pup, n, r0=None, point=None, form_=1.0):
    """the pupil's cover with the record's own outline. The designer lays a per-seed wobble on a round pupil's edge (value noise of
    1 to 3.5 %, a 2.5 % oval by seed): at 0.5 m its flat stretches read as "a faceted edge with a straight chord" (ceiling read 4 Dec),
    and the builder carries no jitter. A round pupil is drawn round at the record's own radius r0 (the designer is asked for one
    PUPIL_FIT of it, so its wobble lies inside), or as the smallest outline that holds the designer's where that is larger (and for
    the record's oval, where it states one); a pupil with a shape of its own (slit, U, W, a stated notch) stays as the designer drew it."""
    if not round_pupil(pup): return pupil
    q = float(np.sqrt(pup.get('oval') or 1.0)); rho = np.hypot(x * q, y / q) * min(q, 1 / q); m = pupil > 0.05
    if not m.any(): return pupil
    R = float(rho[m].max()); w = 1.5 * 2.0 / n
    if r0 is not None and q == 1.0: R = max(R, float(r0))
    return 1 - _sst(R - w, R + w, rho / (pointed(x, y, point) * form_))


def round_pupil(pup): return pup.get('shape', 'round') == 'round' and pup.get('notch') is None


def lens_glow(x, y, rl):
    """the lens's glow in the pupil (linear, the strongest channel): a clear ball of map radius rl lit from where the highlight stands
    gathers the light on its far side; it thins to nothing at the ball's edge (no disc), and there is none on the light's side."""
    th = np.radians(GLOW_AT[1]); xl, yl = x / rl, y / rl
    return LENS_GLOW * np.clip(1 - xl * xl - yl * yl, 0, 1) * _sst(LENS_SIDE[0], LENS_SIDE[1], -(xl * np.cos(th) + yl * np.sin(th)))


SHINE = dict(much=1.0, wide=0.62, low=0.25)      # DEFAULT: x its colour at the middle; at which share of the way to the pupil's edge it is down to 1/e; how far under the middle it lies (a share of the pupil)
def shine_back(said, x, y, q):
    """what shines back out of the depth of a pupil (record paint.eye.look.shine_back {rgb, much, wide, low}): the mirror behind a fish's retina, seen in a cowfish's or a boxfish's pupil as deep blue or
    green that is brightest in the middle, broken into a fine cloud, and gone before the edge (12 of 20 living longhorn cowfish close up, iNaturalist, 30 Dec 2026). One flat blue read as a painted
    button. x, y the disc, q the way from the pupil's middle (0) to its edge (1) -> linear rgb to add."""
    from scipy.ndimage import gaussian_filter
    bad = {k for k in said if not k.startswith('_')} - {'rgb', *SHINE}
    if bad or 'rgb' not in said: raise ValueError(f'paint.eye.look.shine_back: rgb and {sorted(SHINE)}, not {sorted(said)}')
    k = {**SHINE, **said}; n = x.shape[0]; rng = np.random.default_rng(11); f = lambda w: (lambda a: a / a.std())(gaussian_filter(rng.standard_normal(x.shape), w * n / 2)); cloud = np.clip(1 + 0.30 * f(0.014) + 0.30 * f(0.05), 0.2, 1.9)
    r2 = np.square(q) + k['low'] ** 2 + 2 * q * k['low'] * y / np.maximum(np.hypot(x, y), 1e-6)      # (from a point `low` under the middle)
    return _lin(hex_rgb(k['rgb']))[None, None] * (k['much'] * cloud * np.exp(-r2 / k['wide'] ** 2) * (1 - _sst(0.72, 1.0, q)))[..., None]


def glow(x, y, ST=None):
    """cover of the drawn fallback glow on the cornea's disc; x, y in eye radii (the rim = 1). A style may ask for a crisp one (its catch)."""
    if ST: (c, r, e), (R, th) = ST['catch'], (ST['catch_at'][0], np.radians(ST['catch_at'][1])); return c * (1 - _sst(r - e, r + e, np.hypot(x - R * np.cos(th), y - R * np.sin(th))))
    R, th = GLOW_AT[0], np.radians(GLOW_AT[1])
    return GLOW[0] * np.exp(-(np.hypot(x - R * np.cos(th), y - R * np.sin(th)) / GLOW[1]) ** 2)


def shade_colour(ball):
    """the limbus's shade (linear rgb): the eyeball's hue at LIMBUS_LUM."""
    ball = np.asarray([0.02, 0.02, 0.018] if ball is None else ball, float)
    return ball * LIMBUS_LUM / max(float(ball @ np.array([0.2126, 0.7152, 0.0722])), 1e-6)


def limbus(s, a, uv, n):
    """the limbus's cover on the cornea's disc (s = radius, a = angle on the map): LIMBUS_COVER where the skin's edge lies (uv rim_in
    to rim_out, two texels to spare each way); inside it the shadow on the eye, which begins LIMBUS_IN further in (more at the top)
    and deepens toward the edge; outside it thinned to nothing over LIMBUS_OUT, before the shell's own straight edges (uv.edge_in)
    and two texels inside the map's edge."""
    rim = uv['rim']; r_in, r_out = uv.get('rim_in', rim * 0.96) - 2.0 / n, uv.get('rim_out', rim) + 2.0 / n
    top = (0.5 + 0.5 * np.sin(a)) ** 2; near = rim * (LIMBUS_IN[0] + (LIMBUS_IN[1] - LIMBUS_IN[0]) * top)
    far = max(min(rim * LIMBUS_OUT, min(uv.get('edge_in', 1.0), 1.0) - 2.0 / n - r_out), 1.0 / n)
    return LIMBUS_COVER * np.clip((s - (r_in - near)) / near, 0, 1) ** 2 * (1 - np.clip((s - r_out) / far, 0, 1)) ** 2


def cornea_maps(uv, n, ball=None, ST=None, brow=None):
    """(rgba, orm, normal): clear over the window but for the soft fallback glow; the limbus's shade over the skin's edge. ball = the
    eyeball's colour (linear rgb): the shade is its hue, nearly black. An eye under a brow has no such shade: there the export lays the
    skin of the orbit over the shell's edge (export_glb.py, near.orbit_skin) and that skin has its own; painted on the shell as well, a
    scrap of it stood out before the skin at the front of the eye, a line of black specks on the cheek (boxfish, cowfish, 29 Dec 2026)."""
    x, y, s, a = grid(n); rim = uv['rim']; dark = shade_colour(ball)
    hi = np.zeros_like(s) if ST else glow(x / rim, y / rim); sh = np.zeros_like(s) if brow else limbus(s, a, uv, n)
    al = hi + sh - hi * sh; m = np.where(al > 1e-6, hi * (1 - sh) / np.maximum(al, 1e-6), 0.0)     # the glow lies under the shade (it never reaches the rim)
    rgb = m[..., None] + dark[None, None] * (1 - m[..., None])
    return np.dstack([rgb, al]), np.dstack([np.ones_like(s), np.ones_like(s), np.zeros_like(s)]), np.dstack([np.zeros_like(s), np.zeros_like(s), np.ones_like(s)]) * 0.5 + 0.5


def bake(out, res, C=None, log=None):
    """write the six eye maps and eye_look.json into the build folder (from cage.json: record eye block, eye shells' map radii)."""
    C = C or json.load(open(os.path.join(out, 'cage.json'))); n = tex_size(res); nc = cornea_size(res)
    uv = dict(C['eyes'][0]['uv'], edge_in=min(e['uv'].get('edge_in', 1.0) for e in C['eyes']))        # one map for both eyes: the smaller shell's edge
    if all('rim_in' in e['uv'] for e in C['eyes']): uv.update(rim_in=min(e['uv']['rim_in'] for e in C['eyes']), rim_out=max(e['uv']['rim_out'] for e in C['eyes']))     # and both skin edges
    ST = (ao_style.from_cage(C) or {}).get('eye')      # the style's own values for the eye, None = the record's
    base, nrm, orm, info = iris_maps(dict(C['eye'], species=C.get('species')), uv, n, ST)
    crgba, corm, cnrm = cornea_maps(uv, nc, _lin(C['eye'].get('ball', [0.17, 0.16, 0.15])), ST, C['eye'].get('brow'))
    u8 = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(_srgb8(base)).save(os.path.join(out, 'eye_base.png'))
    fp, far = os.path.join(out, 'eye_far.png'), info.pop('far', None)
    if far is not None: Image.fromarray(_srgb8(far)).save(fp)
    elif os.path.exists(fp): os.remove(fp)
    Image.fromarray(u8(nrm)).save(os.path.join(out, 'eye_normal.png'))
    Image.fromarray(u8(orm)).save(os.path.join(out, 'eye_orm.png'))
    Image.fromarray(np.dstack([_srgb8(crgba[..., :3]), u8(crgba[..., 3])])).save(os.path.join(out, 'cornea_base.png'))
    Image.fromarray(u8(corm)).save(os.path.join(out, 'cornea_orm.png'))
    Image.fromarray(u8(cnrm)).save(os.path.join(out, 'cornea_normal.png'))
    info.update(tex=n, style_eye=ST, cornea_tex=nc, style=EYE_STYLE, wet=dict(rough=WET_ROUGH), glow=dict(at=GLOW_AT, cover=GLOW[0], radius=GLOW[1]),
                limbus=dict(inside=LIMBUS_IN, outside=LIMBUS_OUT, cover=0.0 if C['eye'].get('brow') else LIMBUS_COVER, lum=LIMBUS_LUM), lens=dict(glow=LENS_GLOW, tint=LENS_TINT, pupil_paint=PUPIL_PAINT), uv=uv,
                paint=C['eye'].get('paint_source'))
    json.dump(info, open(os.path.join(out, 'eye_look.json'), 'w'), indent=1)
    if log is not None and info['designer'].startswith('SKIPPED'): log.append(dict(input='paint.eye.look (iris designer)', source='SKIPPED', value='node not found: plain iris disc'))
    return info


if __name__ == '__main__':
    import sys
    print(json.dumps({k: v for k, v in bake(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 1024).items() if k != 'shine'}, indent=1)[:1500])
