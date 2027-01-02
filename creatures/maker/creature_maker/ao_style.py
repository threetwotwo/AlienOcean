"""Style candidates for the project's A/B look comparison (plans/look/STYLE_AB.md): env AO_STYLE=nemo|abzu, read HERE and nowhere
else in the maker. Unset (or empty) = today's maker output, byte for byte: no profile, no code path below runs.

A style changes only the coat, material and fin-material recipe, never the form, cage, rig or swim:
  nemo  Finding Nemo stylised-real. The round-6 grown coat with its pattern drawn at large scale; scales read as shading (no
        micro relief: every scale is under 2 px at the game cameras); silver countershade from a dark blue-green back (the
        record's back tinted by its own iridophore blue) to a mirror flank and belly that actually mirror the water (metal and
        base colour of measured fish silver, flank roughness ~0.25, belly brightest); fins as thin translucent membranes tinted by
        the record's fin colours (lifted out of the photos' near-black, rays barely darker, strong backlight). Maps at 512 px/m (H1:
        fish seen within 2 m).
  abzu  Abzu painterly. Three flat colour zones (back, flank, belly) from the record's measured colours, the bold grown pattern only
        (large marks), countershaded, no scale relief or micro detail, no specular but the eye's; fins as soft solid shapes in a flat
        fin colour (no rays, no spine notches). Maps at 64 px/m (H1).
The build writes the style it used into cage.json ('ao_style'), so the export (blender/export_glb.py) follows the build, not the
environment of a later run.
"""
import os
import numpy as np

ENV = 'AO_STYLE'

# Every number here is a style choice (DEFAULT), documented with what it is for; the record's measured values stay the source of
# every colour, the style only says how they are drawn.
PROFILES = {
    'nemo': dict(
        name='nemo',
        relief=0.0,            # share of the scale relief, lateral line and scale-pocket pigment kept (micro detail: sub-2 px at game cameras)
        near_skin=dict(relief=1.1, pocket=1.0, tone=0.14, line=0.14, cheek=0.7, cheek_size=0.6, grain=1.0, lean=(4.0, 3.0), own=1.0, face=0.45),   # (face: how loudly each scale of a head wears its own paint and lean, 1 as on the flank; coat/skin.face_scales) ... and at arm's length, where a scale is 10-20 px: its relief (share), pigment in its pocket, own tone, the lateral line (shares of the colour)
        # the living skin over every coat (coat/skin.py, 23 Dec, Gary "coat work is still very weak"): how far a mark gives way in the
        # middle of the scales at its border, and where it runs out over many scales (share: coat/skin.py lace), how much paler (L*) and less coloured (share) the middle of a scale is inside a mark (net); lightness back to belly and slow drift (CIE L*), chroma (share) and hue (degrees; x irid on a silver fish: its colour is
        # structural and turns with the plates) that go with them; how much purer a
        # mark is along its middle and the skin beside it deeper (L*)
        skin=dict(lace=(0.45, 0.9), net=(16.0, 0.3), back=7.0, drift=3.5, chroma=0.16, hue=14.0, irid=2.4, core=7.0, halo=5.0, blood=1.1, bruise=1.0, vein=2.2, flesh=1.3, plate=1.1),   # (blood .. plate: the layers under and in the pigment, skin.layers; 1 = as read off photos; the vessels stronger, for water softens them)
        irid_scale_var=0.0,    # per-scale variance of the iridophore wash (a scale is ~1 px at the girl camera): an even wash
        back_tint=0.1,         # (no palette back) back colour leans this share to the record's iridophore blue at the back's own luminance
        line_shift=0.0,        # countershade line at the record's own height. Round 2d moved it DOWN (-0.12: from the school camera's side-and-
                               # below view a thin back left a silver-white fish); in the engine (A12, 18 Dec, Fable gap 2 "fish = water") that
                               # left the mirror on 23 % of a school fish's pixels, and the mirror zone is the only part that reads over the
                               # water (+17 L*; the dark back sits 5-7 L* under it). Since A5 the engine darkens the back itself (cs_back_dark).
        soft_max=0.7,          # countershade soft width at most this (the record's 1.0 fades back into belly over the whole side). 22 Dec: 0.3 -> 0.7
                               # with a sheen where the back turns into the mirror (palette sheen x sheen: the blue reflectors lie densest there,
                               # record irid): the two flat halves of 0.3 read as a painted toy at arm's length
        sheen=0.6,
        zones=None,            # no flat zones: a smooth countershade
        regions=True,          # head regions kept (cheek, gill cover)
        # round 2 (Gary 14:48Z "they must not look like the same game"): the style's OWN palette (STYLE_AB: each style owns its
        # palette), hues from the record's own cues (iridophore blue-green back, the bluefin's blue fins, dark specks), pushed to a
        # Pixar reef's saturation. sRGB. (Round 2 made the mirror's F0 a blue silver against the cream sand; superseded below.)
        # style A refine (12 Dec): the mirror is near-neutral cool silver (measured fish silver is broadband): the engine's silver now
        # reflects the water itself (fish/creature_school.gdshader silver), which brings the blue-green; a blue F0 on top doubled it.
        # fin: the bluefin's blue lifted and less saturated (a thin film tinted blue; (30,112,232) drew loud cobalt paddles)
        # 22 Dec (Gary: "good fish is a core pillar"): only the mirror is the style's. One blue back and one blue fin laid on every silver fish hid
        # what tells them apart (the bluefin came out slate with big polka dots; real ones: brassy back with light-blue spangles and small dark
        # specks, electric-blue fins, a yellow side fin). `silver`: the record's own back, fins and marks, developed: hue kept, chroma x sat
        # (at most c), lightness kept inside L; the sheen where back turns to mirror is the record's iridophore hue, the same way.
        palette=dict(mirror=(196, 212, 226), mark_dark=(14, 20, 38)),      # (mark_dark: only for specks whose record gives no colour)
        silver=dict(one_hue=30.0, one_c=8.0, back=dict(sat=2.6, c=24.0, L=(46.0, 58.0)), fin=dict(sat=2.6, c=54.0, L=(42.0, 74.0)), sheen=dict(sat=1.6, c=20.0, L=(60.0, 68.0)), mark=dict(sat=3.4, c=46.0, L=(0.0, 72.0))),
        # the eye, drawn as Pixar draws a fish's (22 Dec: "a big clear eye and one catchlight"; the record's own read as a grey washer on the
        # snapper and as a small stare on the trevally at 0.5 m). The record keeps its hues; the style sets their values:
        #   iris: the pigment's luminance on the ring's middle; sat: x its saturation (floor for a grey one: sat_min, below it it leans `lean` of the way to the silver's own tint); strand: the depth of the strands that run
        #   from the pupil outward (ln, one spread), grain: the platelets' over them (power); inner: a bright ring
        #   (L, share of the iris's width) at the pupil's edge, in the record's silver / second iris colour: the reflecting tissue shows there on
        #   a live fish; outer: the outermost third falls to this share (the limbus's own dark band); lit: the half away from the light is
        #   brighter by this (light through the lens falls there), the brow's half darker; pupil: x the record's, inside pupil_max of the eye;
        #   catch: one crisp highlight (cover, radius, softness of its edge; eye radii) at the pupil's upper edge
        #   dome: how far the near eye's clear dome stands over the rim (eye radii); iris_share: the iris ends at this share of the rim (living
        #   ones 0.65 to 0.8, eight close photos, 27 Dec; a record's own: paint.eye.look.share; 0.86 since 28 Dec: at 0.80 a bluefin trevally lost its big amber eye, blind judge 37), and past it lies a soft ring in the skin's own colour, wider over the iris, seen through the clear layer
        eye=dict(iris=0.34, sat=1.15, sat_min=0.35, lean=0.7, strand=0.22, grain=0.35, inner=(0.62, 0.16), outer=0.42, lit=0.45, pupil=1.1, pupil_max=0.62, catch=(0.96, 0.15, 0.05), catch_at=(0.4, 118.0),
                 rim=(0.86, 1.0, 0.5), dome=0.38, iris_share=0.86,
                 uneven=1.0, near=0.9, saddle=0.6, ring_top=0.25, foil=1.5),      # as living irises: how uneven round the eye, how much brighter beside the pupil's ring, how dark over the top, what is left of the ring there; foil: x the record's mirror share = the silver sheet the engine lights under the stain
        # a fish that is not a mirror keeps its OWN colours (22 Dec: the palette and the speck rules above are the silver fish's; laid on the
        # yellow, blue-striped snapper they drew a blue tuna with one blot for its four stripes). Its record's photo colours are developed as a
        # print is: exposed until its own pale belly is white (luminance `white`, at most x gain_max; a fish with no pale belly x `dark`), then
        # the chroma x sat (a near-grey keeps `cast` of the tint it has: that is the water's, not the skin's). A strong pigment (chroma vivid_c) goes `vivid` of the way to the lightness its hue is purest at (yellow is bright, blue is
        # deep: a dark yellow is olive), and a fin within one_hue degrees of the back's hue is the same pigment, so it takes the back's hue (the
        # photos' thin fins pick up the green water behind them). Its marks keep their measured size, place and lightness, with the chroma x mark_sat (at most mark_c, CIE Lab),
        # and stripes and bars get a clean, soft edge (line_soft: soften);
        # spots too small to draw are grown larger and further apart until one is spot_px texels. Its fins are its own pigment: dense unless its
        # record says see-through, and the skin runs out on to them over skin_out of their rays (maps.join_coat).
        # pale_a: the garden's sun and film turn every grey 3 to 4 a* toward pink (measured 26 Dec on the white of clownfish, sergeant major and snapper; 3.5 greener in the paint took 1.5 of it off), so white skin is painted greener.
        own=dict(white=0.82, card=0.8, gain_max=2.3, dark=1.3, belly_c=12.0, belly_L=40.0, sat=1.3, L_max=93.0, vivid=0.75, vivid_c=(12.0, 38.0), one_hue=25.0, film_green=38.0, cast=0.4, line_soft=(0.002, 1.2), mark_sat=1.7, mark_c=50.0, cream=(7.0, 82.0, 0.95), pale_a=-6.0, see_mix=0.1, spot_px=3.5, fin=dict(see_dense=0.3, web=0.75), metal=dict(back=0.04, flank=0.04, belly=0.12)),
        teeth=dict(count=1.0, wid=1.5, len=1.1, ivory='#efe9da'),   # a tooth of its record is 1-2 pixels wide at arm's length: a dark comb. Each stout enough to be drawn as a tooth, and as many as then fit the row (cage/teeth.py PITCH); ivory: its colour (the records' one estimate, #c9bfa3, drew them darker than the mouth they stand in: olive pegs)
        eye_scale=1.12,        # the record eye's diameter x this (Pixar's slightly enlarged eye): the builder's own eye knob (record_style)
        # 22 Dec: the dark specks x 2.6 (6 mm on a 52 cm fish, 3 texels) and no longer x 11 (5 cm apart, 1 cm wide: polka dots at arm's length, on a
        # fish known by its fine freckles); far away the mip-maps melt them into the back. Coloured light marks (the bluefin's blue spangles) stay.
        # grown marks by kind: the dark specks at a scale that reads at game distance, fewer; the pale splatter (invisible on a mirror)
        # dropped; no budget halo.
        # Round A2 (blind Fable A1: "hard black decal dots"): the specks are melanophores IN the skin, over the reflectors, not black
        # paint on it. pigment: each speck is a filter over the coat it lies on (coat x T in luminance, its hue leaning `tint` to the
        # record's measured fleck hue), and it masks that share of the mirror (metal x T_metal), so on the mirror flank the speck reads
        # at about the record's measured contrast or lower (record flecks L* 33 on skin 61, dL 28 where the flecks are resolved; 14 in
        # the pooled read): the engine's mirror takes its f0 from the coat colour, so the mirror falls by T x T_metal (0.66 x 0.66 = 0.44,
        # dL ~22 on an L* 76 flank), the diffuse by T. A1's palette black (14,20,38) drew L* 7 on the mirror (dL ~70) and masked the whole
        # mirror under it. soften_SL: the speck's edge, a skin-space Gaussian low-pass of its coverage (sigma 0.0035 SL = 1.8 mm, with the
        # atlas's own resample about 6 mm 10-90 % edge: >= 1 px at 3 m), so it has a soft falloff instead of a stamped rim. size x8 (built
        # ~10 mm, ~2.5 texels at 256 px/m: >= 2 px at 3 m) from x6.5 (built 7.8 mm, 2 texels: a sub-2 px dot at the school's distance
        # flickers between texels and pixels).
        # 25 Dec, fish close up beside living ones (bluefin trevallies, iNaturalist, measured only): the specks are black, small and sharp there; at T 0.3 they were grey blots.
        # T 0.1, soften 0.0008; far away the mip-maps still melt them into the back. How large they are is the record's cover and spacing, not `size` (coat/grow_rd.js: d = spacing x sqrt(cover / 0.907)).
        marks=dict(dark=dict(size=1.5, spacing=1.6, keep=True, pigment=dict(T=0.1, metal=0.9, tint=0.2), soften_SL=0.0008, soften_gain=1.3),
                   light=dict(size=1.0, spacing=1.0, chroma_min=8.0, soften_SL=0.0025, soften_gain=1.3), min_px=0.0, seat=True, budget=False),
        # fish silver (guanine stacks) reflects most of the water: a mirror, not grey paint. Style A refine: the belly a mirror too
        # (0.85; the engine's silver draws the metal share as a dielectric + the water's reflection, so the belly reads the bright
        # water above it from below, cool, instead of a pale diffuse that took the sand's bounce)
        metal=dict(back=0.15, flank=0.95, belly=0.85),
        rough=dict(back=0.3, flank=0.17, belly=0.24),     # glossy: a crisp sun highlight on the back and flank
        mirror_rgb_min=0.86,   # base colour (F0) of the mirror zone at least this (linear): measured fish silver reflects 70-95 %
        mirror_tint=0.5,       # (no palette mirror) the mirror leans this share to the record's iridophore hue at its own luminance
        fin=dict(Y_min=0.16, rays=True, ray_dark=0.2, grad=0.12, streak=0.4, joint=0.1, relief=0.036, see=0.4, notch=None, sheath=False, skin_out=0.16, rough=0.3, backlight=0.8, band=dict(lift=0.08, line=0.15, deep=0.25, pale=0.2, through=0.6)),      # (band: a soft fin's rays are flat and bright, the skin between them a hairline, fins.hairlines. line 0.42 and deep 0.8 until 26 Dec: maroon furrows, a pleated card beside two living clownfish, whose fins are one even glow with hair-fine rays in it)
        # texel density: one texel a screen pixel with the fish 1.5 m from the game's camera (386 px/m at 540 lines), and a third over it so
        # a texel lost to the atlas's stretch still covers a pixel. At 256 the body map was 160 px, 0.65 texels a pixel: a soft face (22 Dec)
        px_per_m=512.0, fin_px_per_m=512.0,
    ),
    'abzu': dict(
        name='abzu',
        relief=0.0,
        irid_scale_var=0.0,
        back_tint=0.85,
        line_shift=0.18,
        soft_max=None,
        # three flat zones in section height with HARD joins (a painted countershade); the back stops above the band
        zones=dict(back_hs=0.42, belly_hs=-0.42, soft=0.035, flank_mix=0.5),
        zone_tint=0.5,
        regions=False,         # no head colour regions: the zones run over the head
        # round 2: the style's OWN palette (STYLE_AB B: cyan/teal/indigo field + jewel accents), one saturated accent (cobalt, the
        # bluefin's own electric blue) for the band and every fin. Lifted, low-contrast values (B: L* ~40 back, ~68 flank, ~88 belly). sRGB.
        palette=dict(back=(16, 98, 138), flank=(92, 166, 228), belly=(172, 220, 242), fin=(22, 108, 240), accent=(20, 84, 222)),
        # one bold band along the record's lateral line course (scales.ll_frac, the line the scutes run on): grown from the skin's own
        # lateral line, not placed. width in skin height share (0 dorsal .. 1 ventral), from x0 SL to the tail stalk
        band=dict(width=0.13, soft=0.012, x0=0.24, x1=0.97),
        # the band is the one pattern: the grown spots and splatter (2-4 texels at H1 even at x10: mush) are dropped
        marks=dict(dark=dict(keep=False), light=dict(keep=False), min_px=2.0, seat=False, budget=False),
        metal=dict(back=0.0, flank=0.0, belly=0.0),      # H7: specular off except the eye
        rough=dict(back=0.9, flank=0.9, belly=0.9),
        mirror_rgb_min=None,
        fin=dict(Y_min=0.12, rays=False, ray_dark=0.0, grad=0.0, joint=0.0, relief=0.0, see=0.0, notch=0.0, sheath=False, rough=0.9, backlight=0.35),
        # H1 64 px/m relaxed to 192 for the body: the band is a shape that needs a map (at 64 it is 3 texels and blurs out; at 128 its
        # edge stair-steps on the near fish)
        px_per_m=192.0, fin_px_per_m=128.0,    # the fin atlas keeps 128 so its alpha outline (a shape) stays a soft edge, not a blur
    ),
}


def name(arg=None):
    """the style asked for: an explicit name (CLI --ao-style) wins, else env AO_STYLE; '' / unset / 'off' / 'none' -> None."""
    v = (arg if arg is not None else os.environ.get(ENV, '')).strip().lower()
    if v in ('', 'off', 'none', 'today'): return None
    if v not in PROFILES: raise SystemExit(f'{ENV}={v!r}: unknown style (nemo, abzu, or unset)')
    return v


def profile(arg=None):
    n = name(arg)
    return None if n is None else dict(PROFILES[n])


def lum(c):
    return float(np.asarray(c, float) @ np.array([0.2126, 0.7152, 0.0722]))


def exposure(PA, O):
    """the gain that makes the fish's own pale belly white (see PROFILES own); a belly with a colour of its own is no white card."""
    b = lab(PA['belly'])
    if b[0] < O['belly_L']: return O['dark']      # (a black fish's belly is black, not white in poor light: the flashlight fish)
    return float(np.clip(O['white'] / max(lum(PA['belly']), 1e-6), 1.0, O['gain_max'])) if np.hypot(b[1], b[2]) < O['belly_c'] else O['dark']


PIGMENT_L = (45, 50, 50, 45, 45, 55, 65, 70, 75, 80, 85, 80, 75, 70, 65, 60, 55, 55, 55, 55, 50, 55, 55, 55, 50, 45, 50, 45, 40, 35, 35, 30, 35, 40, 45, 50)
# PUBLISHED: the lightness (CIE L*) at which the purest real surface colour of each hue lies, every 10 degrees from 0 (Pointer 1980, "The gamut of real surface colours", 4,089 measured
# samples; read here as the mean of its table's three purest entries a hue, http://www.cis.rit.edu/research/mcsl2/online/PointerData.xls). A screen's own purest green, cyan and blue are
# lamps, far lighter (88, 90, 75): led toward those, a moon wrasse's green flank came out as a neon lime no skin has (24 Dec). Yellow, orange and red lie where the screen's do.


def cusp(h, _memo={}):
    """(lightness, chroma) of the purest colour of a CIE Lab hue (degrees) that a skin can have and sRGB can show."""
    if not _memo:
        t = np.linspace(0, 1, 60, endpoint=False); o = np.zeros_like(t); e = np.ones_like(t)
        ring = np.concatenate([np.stack(v, -1) for v in ((e, t, o), (1 - t, e, o), (o, e, t), (o, 1 - t, e), (t, o, e), (e, o, 1 - t))])
        _memo['L'] = np.array([lab(c) for c in ring])
    R = _memo['L']; d = np.abs((np.degrees(np.arctan2(R[:, 2], R[:, 1])) - h + 180) % 360 - 180); k = int(d.argmin()); L, C = float(R[k, 0]), float(np.hypot(R[k, 1], R[k, 2]))
    Lp = float(np.interp(h % 360, np.arange(0, 361, 10), PIGMENT_L + PIGMENT_L[:1]))
    w = float(np.clip((L - Lp - PIGMENT_NEAR[0]) / (PIGMENT_NEAR[1] - PIGMENT_NEAR[0]), 0, 1))
    if w:      # (darker than the screen's own: the most colour sRGB holds at that lightness)
        L += w * (Lp - L); r = np.radians(h); c = np.linspace(0, 150, 301); q = np.array([lab_rgb(np.array([L, v * np.cos(r), v * np.sin(r)]), clip=False) for v in c]); C = float(c[((q > -1e-3) & (q < 1.001)).all(1)].max())
    return L, C


PIGMENT_NEAR = 10.0, 18.0      # DEFAULT (L*): nearer than the first the two agree and the screen's stays (the warm hues, red to yellow); from the second on the pigment's holds alone


VIVID_L = (25.0, 45.0)     # DEFAULT: a coat darker than this is black pigment over the colour, not a colour in poor light: it stays dark (the dark grouper came out orange, 22 Dec)


GREY_TO = 1.0      # DEFAULT: over this share of vivid_c's lower chroma above it a tinted grey turns into a pigment (develop)


def develop(c, gain, sat, L_max=100.0, c_max=None, vivid=0.0, vivid_c=(12.0, 38.0), hue=None, cast=1.0, top=None):
    """a photo's colour (linear) exposed by gain, its chroma x sat (at most c_max), taken `vivid` of the way to its hue's purest colour as far as
    it is a strong pigment and no dark one (VIVID_L); hue: (degrees, reach) of the pigment it shares. -> linear RGB list"""
    L0 = lab(np.asarray(c, float)); L = lab(np.asarray(c, float) * gain); C = float(np.hypot(L[1], L[2])); h = float(np.degrees(np.arctan2(L[2], L[1])))
    w = np.clip((np.hypot(L0[1], L0[2]) - vivid_c[0]) / (vivid_c[1] - vivid_c[0]), 0, 1) * np.clip((L[0] - VIVID_L[0]) / (VIVID_L[1] - VIVID_L[0]), 0, 1)
    if hue and w > 0 and abs((h - hue[0] + 180) % 360 - 180) < hue[1]: h = hue[0]
    C = C * sat if c_max is None else max(min(C * sat, c_max), C)
    k = np.clip((np.hypot(L0[1], L0[2]) - vivid_c[0]) / (GREY_TO * vivid_c[0]), 0, 1); C = C * (k + (1 - k) * cast / sat)      # (a grey keeps `cast` of its tint; from there to a pigment's full sat it goes by degrees. It was one step: a sergeant major's blue silver face at chroma 14 came out teal, at 11 grey, 26 Dec)
    if vivid: Lc, Cc = cusp(h); L[0] += vivid * w * (Lc - L[0]); C += vivid * w * max(0.9 * Cc - C, 0)
    r = np.radians(h); L_ = min(L[0], L_max)
    if top: C = shown(L_, C, r, top)
    q = lab_rgb(np.array([L_, C * np.cos(r), C * np.sin(r)]), clip=not top)
    return np.round(np.clip(q, 0, top) if top else q, 5).tolist()


def shown(L, C, r, top=1.0):
    """the chroma of (L, C, hue r in radians) as far as a screen can show it, white at `top`: cut off channel by channel, a pale sky blue came out cyan (25 Dec)."""
    c = np.linspace(C, 0, 41); q = np.array([lab_rgb(np.array([L, v * np.cos(r), v * np.sin(r)]), clip=False) for v in c])
    ok = ((q > -2e-3) & (q < top + 2e-3)).all(1); return float(c[ok.argmax()]) if ok.any() else 0.0


PALER = 16.0      # DEFAULT (L*): a mark this much paler than the back has the ground's whole exposure


def seen_paints(PA):
    """record paint.as_seen: the coat's and the fins' colours, given as the picture is to show them, become the paints the garden's light turns into them (in place)"""
    from .garden_light import through
    turned = lambda q: dict(q, rgb=through(q['rgb'])); each = lambda f, v: {k: f(q) for k, q in (v or {}).items()}
    for k in ('back', 'flank', 'belly', 'fin'):
        if PA.get(k) is not None: PA[k] = through(PA[k])
    for k in ('fins', 'fins_tip', 'fins_ray'): PA[k] = each(through, PA.get(k))
    for k in ('regions', 'fins_root', 'fins_heart'): PA[k] = each(turned, PA.get(k))
    for k in ('fins_rims', 'fins_lead'): PA[k] = each(lambda v: [turned(q) for q in v], PA.get(k))
    PA['fins_foot'] = each(lambda v: dict(v, bands=[turned(q) for q in v.get('bands') or []]), PA.get('fins_foot'))
    if PA.get('scales'): PA['scales'] = turned(PA['scales'])
    PA['fins_own_hue'] = list(PA.get('fins') or {}); PA['mirror_gain'] = 1.0      # (each fin as written: fin_colour; no second gain on a mirror's plates: maps)


def seen_mark(L):
    """the same for a grown mark: its colour, its middle's (heart) and its rim's (ring_lab), in place"""
    from .garden_light import paint
    way = lambda q: [round(float(v), 2) for v in paint(q)]
    if L.get('lab') is not None: L['lab'] = way(L['lab'])
    if L.get('ring_lab'): L['ring_lab'] = way(L['ring_lab'])
    if L.get('heart'): L['heart'] = dict(L['heart'], lab=way(L['heart']['lab']))
    if L.get('living'):      # (what shows where its pigment runs thin)
        from .coat.pigment import UNDER, _words
        q = _words(L); L['living'] = dict(q, under=[way(u) for u in q.get('under', UNDER)])


def own_colours(rec, P):
    """a fish that is no mirror under a style with `own`: its record's colours developed in place, its marks its own. -> rec"""
    from .record import cells_rgb
    PA = rec['paint']; O = P['own']; g = exposure(PA, O); black = lab(PA['belly'])[0] < O['belly_L']; b0 = lab(PA['back'])
    hue = (float(np.degrees(np.arctan2(b0[2], b0[1]))), O['one_hue']) if np.hypot(b0[1], b0[2]) > O['vivid_c'][0] else None
    # card: the developed picture is as bright as white paper; skin is not (a pale fish belly gives back about two thirds of the light), and at paper
    # white a yellow back burned out in noon sun (22 Dec garden key frame). The whole coat goes down by the same share, so its colours keep their steps.
    card = lambda c: np.round(O['card'] * np.asarray(c, float), 5).tolist()
    turn = np.radians(float((rec.get('style') or {}).get('hue_deg') or 0.0)); w_turn = lambda L: np.clip((np.hypot(L[1], L[2]) - 10) / 20, 0, 1)      # record.style hue_deg: a star's pigment turned a few degrees (the snapper's lemon to gold); pale skin stays
    def warm(c):
        L = lab(np.asarray(c, float)); t = turn * w_turn(L); return np.clip(lab_rgb(np.array([L[0], L[1] * np.cos(t) - L[2] * np.sin(t), L[1] * np.sin(t) + L[2] * np.cos(t)])), 0, None).round(5).tolist() if t else c
    warmth = O['cream'][0] * float((rec.get('style') or {}).get('cream', 1.0))      # record.style cream (share, default 1): a silver-white species keeps its cool white (a sergeant major's flank, measured [86, -1, 1] and as cool as [75, -2, -8] in the shade, came out ivory)
    def cream(c):      # pale skin of no hue of its own is a warm white (chroma, hue): a photo taken under water has the water's grey-blue in it, and laid in blue water again it read as "grey-blue and lifeless" (garden judges, 23 Dec)
        L = lab(np.asarray(c, float)); w = float(np.clip((L[0] - 62) / 14, 0, 1) * np.clip((16 - np.hypot(L[1], L[2])) / 8, 0, 1)); t = np.radians(O['cream'][1])
        # (the card is for a back the noon sun falls on; white skin is a belly, lit from below by the sand: it stays nearly as white as developed)
        return lab_rgb(np.array([L[0], (1 - w) * L[1] + w * (warmth * np.cos(t) + O.get('pale_a', 0.0)), (1 - w) * L[2] + w * warmth * np.sin(t)])) * (1 + w * (O['cream'][2] / O['card'] - 1)) if w else c
    def own_film(c):
        L = lab(np.asarray(c, float)); C = np.hypot(L[1], L[2]); w = float(np.clip((26 - C) / 8, 0, 1)) if hue else 0.0; t = np.radians(hue[0]) if hue else 0.0
        return lab_rgb(np.array([L[0], (1 - w) * L[1] + w * C * np.cos(t), (1 - w) * L[2] + w * C * np.sin(t)])) if w else c
    pure = O['vivid'] * float((rec.get('style') or {}).get('pure', 1.0))      # record.style pure (share, default 1): how far a strong pigment goes to its hue's purest colour; a species that is pale all its life (a convict surgeonfish, [83, -7, 25] on the back) came out a lemon
    dev = lambda c, h=hue: card(cream((warm if h else list)(develop(c, g, O['sat'], O['L_max'], None, pure, O['vivid_c'], h, O['cast']))))
    # record paint.as_seen: its colours are what the game's picture is to show, read off living fish in daylight. Nothing is developed; each is laid as the paint the garden's light and film turn into it.
    # (Colours were tuned by eye against the picture until 26 Dec, in a studio that wore the wrong film: yellows set for it glared in the level, and a grey snout came out teal.)
    as_seen = bool(PA.get('as_seen'))
    if as_seen: seen_paints(PA)
    for k in ('back', 'flank', 'belly', 'fin'):
        if PA.get(k) is not None and not as_seen: PA[k] = dev(PA[k])
    # a see-through fin was photographed with the dim water behind it: its film itself is paler, a quarter of the way to the belly's white (half made the snapper's yellow side fin a cream card, and a quarter still read "pale, washed into the body": see_mix)
    see = PA.get('fins_see') or {}; solid = {k for k, v in (PA.get('fins_film') or {}).items() if v >= SOLID}; own_hue_ = set(PA.get('fins_own_hue') or ()); fin_h = lambda k: None if k in own_hue_ else hue      # (record paint.fins.<fin>.own_hue: a pigment of its own, not the back's: a bluestripe snapper's lemon fins stand 15 to 40 a* greener than its golden flank on living ones, and drawn to the flank's hue they came out mustard)
    own_depth = lambda c, h=hue: card(cream(develop(c, 1 + (g - 1) * float(np.clip((lab(np.asarray(c, float))[0] - VIVID_L[0]) / (VIVID_L[1] - VIVID_L[0]), 0, 1)), O['sat'], O['L_max'], None, pure, O['vivid_c'], h, O['cast'])))      # (a black fin is black, as a black bar is)
    if not as_seen: PA['fins'] = {k: own_depth(c, fin_h(k)) if k in solid else dev(c, fin_h(k)) if not see.get(k) else np.round((1 - O['see_mix']) * np.array(dev(c, fin_h(k))) + O['see_mix'] * np.array(PA["belly"]), 5).tolist() for k, c in (PA.get('fins') or {}).items()}
    # (a weak hue at a fin's edge is the water seen through its thin film, not a pigment: it is the fish's own)
    # ... and so is a green edge on a yellow fish: the film is the same yellow with the green water behind it (the snapper's fins came out lime, 23 Dec)
    film = (hue[0], O['film_green']) if hue and 55 < hue[0] < 105 else None
    if not as_seen: PA['fins_tip'] = {k: own_depth(c, fin_h(k)) if k in solid else dev(c, None) if k in own_hue_ else dev(own_film(c), film) for k, c in (PA.get('fins_tip') or {}).items()}
    if not as_seen: PA['regions'] = {k: dict(R, rgb=dev(R['rgb'])) for k, R in (PA.get('regions') or {}).items()}
    keep = []
    for L in PA.get('grown') or []:
        L = dict(L); c = lab_rgb(L['lab']) if L.get('lab') else cells_rgb(L['cells'])
        sat_ = 1 + (O['mark_sat'] - 1) * float(np.clip((lab(np.asarray(c, float))[0] - VIVID_L[0]) / (VIVID_L[1] - VIVID_L[0]), 0, 1))      # (a black bar is black: what tint a photo shows on it is the water's or the flash's. A sergeant major's bars came out ultramarine, 25 Dec)
        # a mark paler than the back it lies on was seen in the same light as the back, and is brought up with it: a bluestripe snapper's stripes are 16 L* paler than its yellow
        # ([74, -4, -20] on [58, -4, 45]) and came out 11 darker, for the yellow alone was exposed twice as bright (25 Dec). A mark darker than its ground keeps its own depth: black stays black.
        g_ = 1 + (g - 1) * float(np.clip((lab(np.asarray(c, float))[0] - b0[0]) / PALER, 0, 1))
        mark = lambda q: [round(float(v), 2) for v in lab(np.array(card(develop(q, g_, sat_, O['L_max'], c_max=O['mark_c'], top=1 / O['card']))))]
        if as_seen: L['lab'] = L.get('lab') or lab(np.asarray(c, float)); seen_mark(L)
        else: L['lab'] = mark(c)
        if L.get('heart') and not as_seen: L['heart'] = dict(L['heart'], lab=mark(lab_rgb(L['heart']['lab'])))      # (a mark whose middle has a colour of its own: coat/grown.hearted)
        if L.get('class') in ('lines', 'bars'): L['_soften_SL'], L['_soften_gain'] = O['line_soft'] if not L.get('fade_SL') else (float(L['fade_SL']), 1.0)      # (record fade_SL: a mark that runs out into the coat, as the wine red of a wrasse's tail root)
        if L.get('class') == 'spots':
            k = max(O['spot_px'] / (float(L['size_SL']) * rec['SL_mm'] / 1000.0 * P['px_per_m']), 1.0)
            for q in ('size_SL', 'spacing_SL', 'ring_SL', 'blur_SL'):
                if q in L: L[q] = float(L[q]) * k
        keep.append(L)
    PA['grown'] = keep
    P.update(palette={}, silver=None, fin=dict(P['fin'], **O['fin']), metal=O['metal'], own_gain=round(g, 3))
    if black: P.update(mirror_rgb_min=None, fin=dict(P['fin'], Y_min=0.0))      # (no mirror under it to brighten, no dim photo to lift its fins out of)
    rec['ao_style'] = P['name']; rec['ao_coat'] = 'pigment'      # (the engine's mirror light is not for this coat: export material extras)
    return rec


REGION_C, REGION_L = 10.0, 16.0      # DEFAULTS (Lab chroma, lightness steps)


def style_teeth(T, P):
    """a record's teeth as the style draws them (its own multipliers times the style's)"""
    return dict(T, **{k: float(T.get(k, 1) or 1) * P.get(p, 1.0) for k, p in (('countK', 'count'), ('widK', 'wid'), ('lenK', 'len'))})


def apply_record(rec, P):
    """the style's record-level changes (rec['paint'] in place): grown mark size and seating, countershade line. -> rec"""
    if P is None: return rec
    PA = rec['paint']
    if P.get('teeth') and (rec.get('dentition') or {}).get('teeth'):
        rec['dentition'] = dict(rec['dentition'], teeth=style_teeth(rec['dentition']['teeth'], P['teeth']))
        if P['teeth'].get('ivory') and rec.get('mouth_paint'):
            from .record import hex_rgb, srgb_to_lin
            rec['mouth_paint'] = dict(rec['mouth_paint'], teeth=srgb_to_lin(hex_rgb(P['teeth']['ivory'])).tolist())
    # a bone's colour is a mark only where it parts from the skin round it. Grey on grey (a tint under REGION_C, no lighter or darker than the belly) is the photo's
    # light, not pigment: developed with the coat it became a green plate with a corner of its own on the trevally's cheek (23 Dec)
    if PA.get('regions') and PA.get('belly') is not None:
        bl_ = lab(np.asarray(PA['belly'], float)); weak = lambda L: np.hypot(L[1], L[2]) < REGION_C and abs(L[0] - bl_[0]) < REGION_L and np.hypot(bl_[1], bl_[2]) < REGION_C
        PA['regions'] = {k: R for k, R in PA['regions'].items() if not weak(lab(np.clip(np.asarray(R['rgb'], float) * float(PA.get('mirror_gain', 1.0)), 0, 1)))}
    PA['line'] = float(PA['line']) + P['line_shift']
    if P.get('soft_max'): PA['soft'] = min(float(PA['soft']), P['soft_max'])
    if P.get('own') and not PA.get('silvery'): return own_colours(rec, P)
    as_seen = bool(PA.get('as_seen'))      # (record paint.as_seen: own_colours; a silver fish's too)
    if as_seen: seen_paints(PA)
    if as_seen and sum(np.hypot(*lab(c)[1:]) >= 8 for c in (PA.get('fins') or {}).values()) * 2 >= len(PA.get('fins') or {}): rec['ao_fins'] = 'pigment'
    if P.get('silver') and PA.get('fins') and not as_seen:
        # fins of nearly one hue are one pigment, read through more or less water and fin: they take the hue and chroma of the clearest (chroma x
        # lightness: a dark read's hue is mostly noise)
        F = {k: lab(c) for k, c in PA['fins'].items()}; C = {k: float(np.hypot(v[1], v[2])) for k, v in F.items()}; hue = lambda v: np.degrees(np.arctan2(v[2], v[1])); O = P['silver']; clear = dict(PA.get('fins_see') or {}, **{k: True for k in PA.get('fins_own_hue') or ()})
        for k, v in F.items():
            if C[k] < O['one_c'] or clear.get(k): continue
            top = max((q for q in F if C[q] >= O['one_c'] and abs((hue(v) - hue(F[q]) + 180) % 360 - 180) < O['one_hue']), key=lambda q: C[q] * F[q][0]); PA['fins'][k] = lab_rgb([v[0], F[top][1], F[top][2]]).tolist()
        # ... and the flank's light spangles of nearly that hue are the same cells, read off lit skin and not off a thin dark fin: the fins take their hue
        # (the bluefin's read violet beside its electric-blue spangles, 23 Dec)
        SP = [np.asarray(L['lab'], float) for L in PA.get('grown') or [] if L.get('lab') and not mark_dark(L) and np.hypot(*L['lab'][1:]) >= O['one_c']]
        for k, v in F.items():
            v = lab(PA['fins'][k]); near = [q for q in SP if abs((hue(v) - hue(q) + 180) % 360 - 180) < 1.5 * O['one_hue']]
            if C[k] < O['one_c'] or not near or k in (PA.get('fins_own_hue') or ()): continue
            t = np.radians(hue(near[0])); c = np.hypot(v[1], v[2]); PA['fins'][k] = lab_rgb([v[0], c * np.cos(t), c * np.sin(t)]).tolist()
        if 2 * sum(C[k] >= O['one_c'] and (k in (PA.get('fins_own_hue') or ()) or not clear.get(k)) for k in F) >= len(F): rec['ao_fins'] = 'pigment'      # (the engine draws coloured fins as pigment, not as a silver fish's clear film: export material extras)
    M = P['marks']; keep = []
    sl_m = rec['SL_mm'] / 1000.0
    for L in PA.get('grown') or []:
        L = dict(L)
        kind = 'dark' if mark_dark(L) else 'light'; K = M.get(kind, {})
        if not K.get('keep', True) or (K.get('chroma_min') and not (L.get('lab') and np.hypot(*L['lab'][1:]) >= K['chroma_min'])): continue
        if as_seen: seen_mark(L)
        elif P.get('silver') and kind == 'light' and not L.get('own_hue'): L['lab'] = [round(float(v), 2) for v in own_hue(L['lab'], P['silver']['mark'])]
        L['size_SL'] = float(L.get('size_SL', 0.01)) * K.get('size', 1.0); L['spacing_SL'] = float(L.get('spacing_SL', 0.03)) * K.get('spacing', 1.0)
        if 'blur_SL' in L: L['blur_SL'] = float(L['blur_SL']) * K.get('size', 1.0)
        if not M.get('seat', True): L.pop('seat', None)
        if M.get('budget') is False: L['budget'] = False
        if K.get('pigment'): L['_pigment'] = dict(K['pigment'], **({'T': 1 - float(L['dense'])} if L.get('dense') is not None else {}))         # '_' keys stay out of the solver's job and cache key (record marks[].dense: how much of the light its pigment takes, where it is not the black of a speck: a jack's olive scutes)
        if L.get('class') in ('lines', 'bars') and L.get('fade_SL'): L['_soften_SL'], L['_soften_gain'] = float(L['fade_SL']), 1.0      # (as on any other fish, own_colours: until 27 Dec a silver one's marks all ended over the style's own width, and a trevally's gold sheen lay on it as a plate with an edge)
        elif K.get('soften_SL') and not L.get('flecks'): L['_soften_SL'] = float(K['soften_SL']); L['_soften_gain'] = float(K.get('soften_gain', 1.0))
        c = K.get('colour') or ('mark_dark' if kind == 'dark' else None)
        if c and (P.get('palette') or {}).get(c) and not ((P.get('silver') or as_seen) and L.get('lab')): L['lab'] = [round(float(v), 2) for v in lab(srgb_lin(P['palette'][c]))]
        if M['min_px'] and L['size_SL'] * sl_m * P['px_per_m'] < M['min_px']: continue      # too small to be a bold mark at H1
        keep.append(L)
    PA['grown'] = keep
    rec['ao_style'] = P['name']
    return rec


def record_style(P, style=None, push=None):
    """the builder's art-direction knobs (record.stylize: eye, mouth, girth) with the style's own folded in: nemo's eye_scale rides
    the shared 'eye' knob (eye and orbit diameter on the adapted record, written to cage.json 'style', so the checks rebuild the
    same fish: applied to the record after adapt, the checks' form kept the record eye and read the enlarged eye's patch off it,
    EY7 0.21-0.24 % SL, EY1 1.10-1.12). push: the record's own (record.style.shape, shape.of): where a fish has its living shape, its push
    and the style's bigger eye together stay inside shape.LIMIT (the trevally's two had come to 21 %, 24 Dec). -> style dict or None"""
    st = dict(style or {})
    if P and P.get('eye_scale'):
        k = P['eye_scale']
        if push: from .shape import LIMIT; k = max(1.0, min(k, (1 + LIMIT['eye']) / float(push.get('eye', 1.0))))
        st['eye'] = float(st.get('eye', 1.0)) * k
    return st or None


def srgb_lin(c):
    """an sRGB triple (0-255) -> linear RGB"""
    c = np.asarray(c, float) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def pal(P, key):
    """the style palette's colour (linear) or None"""
    c = (P.get('palette') or {}).get(key)
    return None if c is None else srgb_lin(c)


def own_hue(L, K):
    """a record colour (Lab) as the style draws it: its hue, its chroma x K.sat (at most K.c), its lightness inside K.L."""
    L = np.asarray(L, float); C = float(np.hypot(L[1], L[2])); k = min(C * K['sat'], K['c']) / max(C, 1e-6); return np.array([np.clip(L[0], *K['L']), L[1] * k, L[2] * k])


def mark_dark(L):
    """a grown layer's marks are dark (melanophores) or light (reflectors, pale splatter): its measured L* (lab) or its cells."""
    if L.get('lab'): return float(L['lab'][0]) < 45
    return float((L.get('cells') or {}).get('M', 0) or 0) >= 0.5


def back_colour(PA, P):
    """the record's back leaned to its own iridophore blue (record paint.irid.ic) at the back's luminance (or the style palette's back)."""
    if pal(P, 'back') is not None: return pal(P, 'back')
    b = np.asarray(PA['back'], float)
    ic = np.asarray((PA.get('irid') or {}).get('ic', b), float)
    icl = ic * lum(b) / max(lum(ic), 1e-6)
    b = b * (1 - P['back_tint']) + icl * P['back_tint']
    return lab_rgb(own_hue(lab(b), P['silver']['back'])) if P.get('silver') else b


def ground(PA, P, hs, wb):
    """the coat ground for a style: (colour rows, back weight, belly weight). nemo: back over a mirror flank and belly through the
    countershade line; abzu: three flat zones."""
    sst = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / max(b - a, 1e-9), 0, 1))
    back = back_colour(PA, P); belly = np.asarray(PA['belly'], float)
    if PA.get('as_seen'): return np.asarray(PA['back'], float) * wb[:, None] + belly * (1 - wb)[:, None], wb, (1 - sst(-0.75, -0.3, hs)) * (1 - wb)
    Z = P.get('zones')
    if Z:
        if P.get('zone_tint') and (PA.get('irid') or {}).get('ic'):
            ic = np.asarray(PA['irid']['ic'], float); zt = P['zone_tint']
            belly = np.clip(belly * (1 - zt) + ic * lum(belly) / max(lum(ic), 1e-6) * zt, 0, 1)
        flank = back * (1 - Z['flank_mix']) + belly * Z['flank_mix']
        if pal(P, 'flank') is not None: flank = pal(P, 'flank')
        if pal(P, 'belly') is not None: belly = pal(P, 'belly')
        w_b = sst(Z['back_hs'] - Z['soft'] / 2, Z['back_hs'] + Z['soft'] / 2, hs)
        w_l = 1 - sst(Z['belly_hs'] - Z['soft'] / 2, Z['belly_hs'] + Z['soft'] / 2, hs)
        col = back * w_b[:, None] + belly * w_l[:, None] + flank * (1 - w_b - w_l)[:, None]
        return col, w_b, w_l
    mir = belly.copy() if pal(P, 'mirror') is None else pal(P, 'mirror')
    if pal(P, 'mirror') is None and P.get('mirror_rgb_min') and mir.max() < P['mirror_rgb_min']: mir = mir * P['mirror_rgb_min'] / max(mir.max(), 1e-6)
    if pal(P, 'mirror') is None and P.get('mirror_tint') and (PA.get('irid') or {}).get('ic'):
        ic = np.asarray(PA['irid']['ic'], float); mt = P['mirror_tint']
        mir = np.clip(mir * (1 - mt) + ic * lum(mir) / max(lum(ic), 1e-6) * mt, 0, 1)
    w_l = 1 - sst(-0.75, -0.3, hs)      # the belly: the lower third of the section
    col = back * wb[:, None] + mir * (1 - wb)[:, None]; sh = pal(P, 'sheen')
    if sh is None and P.get('silver') and (PA.get('irid') or {}).get('ic') is not None: sh = lab_rgb(own_hue(lab(PA['irid']['ic']), P['silver']['sheen']))
    if sh is not None: k = (P['sheen'] * (4 * wb * (1 - wb)) ** 2)[:, None]; col = col * (1 - k) + sh * k
    return col, wb, w_l * (1 - wb)


def band(P, col, fh, x, ll_frac):
    """(abzu) one bold band along the record's lateral line course (the maker's lateral line height: ll_frac, falling 60 % toward the
    tail stalk), in the palette's accent. fh: skin height share 0 dorsal .. 1 ventral; x: SL. -> col"""
    B = P.get('band')
    if not B: return col
    sst = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / max(b - a, 1e-9), 0, 1))
    c = ll_frac * (1 + 0.6 * np.clip((x - 0.55) / 0.4, 0, 1))
    d = np.abs(fh - c); w = 1 - sst(B['width'] / 2 - B['soft'], B['width'] / 2 + B['soft'], d)
    w = w * sst(B['x0'], B['x0'] + 0.04, x) * (1 - sst(B['x1'] - 0.04, B['x1'], x))
    return col * (1 - w[:, None]) + pal(P, 'accent')[None, :] * w[:, None]


def material(P, w_b, w_l, PW):
    """metal and roughness rows: back / flank / belly by their weights, skin over bone a little duller."""
    w_f = np.clip(1 - w_b - w_l, 0, 1)
    m = P['metal']; r = P['rough']
    metal = (m['back'] * w_b + m['flank'] * w_f + m['belly'] * w_l) * (1 - 0.2 * np.clip(PW, 0, 1))
    rough = r['back'] * w_b + r['flank'] * w_f + r['belly'] * w_l + 0.1 * np.clip(PW, 0, 1)
    return metal, rough


def soften(layers, G, nb, P):
    """(style marks: record layer '_soften_SL') each such layer's grown coverage low-passed over the skin points (a Gaussian of that
    sigma in SL, coat/grown.lowpass): the mark's edge falls off softly into the coat instead of a stamped rim; x '_soften_gain'
    (clipped at 1) gives the low-passed mark back its full core and widens it (the blur alone lowers a small mark's peak). G in place."""
    from .coat.grown import lowpass
    for L, g in zip(layers, G):
        s = L.get('_soften_SL')
        if not s: continue
        c = np.clip(g['core'][:nb], 0, 1)
        g['core'] = np.r_[np.clip(lowpass(P, c, s) * float(L.get('_soften_gain', 1.0)), 0, 1), g['core'][nb:]]


def pigment_metal(metal, layers, G, nb):
    """(style marks: record layer '_pigment') the melanophores lie over the reflectors: under a mark the mirror (metal) keeps
    T_metal of itself, by the mark's coverage. -> metal rows"""
    m = np.asarray(metal, float).copy()
    for L, g in zip(layers, G):
        pg = L.get('_pigment')
        if not pg: continue
        a = np.clip(g['core'][:nb], 0, 1)
        m = m * (1 - a * (1 - float(pg.get('metal', 1.0))))
    return m


_M = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]]); _WP = np.array([0.95047, 1.0, 1.08883])


def lab(c):
    X = _M @ np.asarray(c, float) / _WP; f = np.where(X > 0.008856, np.cbrt(np.maximum(X, 0)), 7.787 * X + 16 / 116)
    return np.array([116 * f[1] - 16, 500 * (f[0] - f[1]), 200 * (f[1] - f[2])])


def lab_rgb(L, clip=True):
    fy = (L[0] + 16) / 116; f = np.array([fy + L[1] / 500, fy, fy - L[2] / 200])
    X = np.where(f ** 3 > 0.008856, f ** 3, (f - 16 / 116) / 7.787) * _WP
    c = np.linalg.solve(_M, X); return np.clip(c, 0, 1) if clip else c


SOLID = 0.9      # DEFAULT: a fin that hides this share of what lies behind it is pigment through and through


def fin_colour(c, P, solid=False, own=False):
    """a fin's record colour lifted to the style's least luminance, its measured hue and chroma (Lab a, b) kept: the photos'
    measured fin colours are exposure-dark (the trevally's spiny dorsal L* 15), which drew black triangles in the school. (Scaling
    the linear colour up would scale its chroma with it: a near-black blue turns a loud violet.) solid: a reader calls the fin a solid
    pigment (record paint.fins.<fin>.film SOLID or more): its dark is the fish's, not the photo's, and stays (a moorish idol's black tail came out grey glass, 25 Dec)
    own: a pigment read beside the flank in the same photo (record paint.fins.<fin>.own_hue): it is taken as written. A silver fish's fins are held to a chroma of 54, and a bluefin trevally's
    cobalt tail, 75 to 90 on living ones, came out a pale sky blue"""
    if pal(P, 'fin') is not None: return pal(P, 'fin')      # round 2: the style's one fin colour
    if own: return np.asarray(c, float)
    if P.get('silver'): return lab_rgb(own_hue(lab(c), P['silver']['fin']))
    c = np.asarray(c, float); ym = P['fin']['Y_min']
    if solid or lum(c) >= ym: return c
    L = lab(c); L[0] = 116 * np.cbrt(ym) - 16
    return lab_rgb(L)


# ------------------------------------------------------------------ export side (pure numpy / PIL; called by blender/export_glb.py)
def from_cage(C):
    n = C.get('ao_style')
    return None if not n else dict(PROFILES[n])


def fill_empty(A, valid):
    """every texel outside `valid` takes its nearest valid texel's value (so a filtered or mip-mapped read at a chart's edge never
    mixes in black)."""
    from scipy.ndimage import distance_transform_edt
    if valid.all() or not valid.any(): return A
    _, (iy, ix) = distance_transform_edt(~valid, return_indices=True)
    return A[iy, ix]


def scaled(im, size, valid=None):
    """an image resized to (w, h) with a Lanczos filter after its empty texels are filled; `valid` (bool, image rows) marks the texels
    that carry data (default: alpha > 0 for RGBA, all texels otherwise). Colour and alpha are filtered apart: PIL premultiplies an
    RGBA resize, which turns the filled colour under alpha 0 black again, and the engine's mips then darken every fin edge."""
    from PIL import Image
    A = np.asarray(im.convert('RGBA' if im.mode == 'RGBA' else 'RGB'))
    if valid is None: valid = A[..., 3] > 0 if A.shape[-1] == 4 else np.ones(A.shape[:2], bool)
    o = Image.fromarray(fill_empty(A[..., :3], valid)).resize(size, Image.LANCZOS)
    if A.shape[-1] == 4: o.putalpha(Image.fromarray(A[..., 3]).resize(size, Image.LANCZOS))
    return o


def resample(path, size, valid=None, out=None):
    """scaled() on an image file. Writes `out` (default: in place)."""
    from PIL import Image
    scaled(Image.open(path), size, valid).save(out or path)
    return size


def size_for(px_now, px_per_m_now, target, mult=16, lo=32):
    """the image size giving `target` px/m where `px_now` gives `px_per_m_now` (rounded to a multiple of mult, at least lo)."""
    s = px_now * target / max(px_per_m_now, 1e-9)
    return int(max(lo, mult * round(s / mult)))


def body_px_per_m(out, sl_m, res_now):
    """the flank's texel density (px/m) of the body atlas at res_now, from the build's coat stats (texels per SL^2 at the build res)."""
    import json
    cs = json.load(open(os.path.join(out, 'coat_stats.json')))
    t = cs['texels']['flank']; res_b = cs.get('res', res_now)
    return float(np.sqrt(t)) / sl_m * res_now / res_b


DRAWN_PX = 450.0     # the school's plain copy (fish.glb) is drawn up to this many pixels a fish; only above it comes the near one (engine school_node.gd near_px: keep the two the same)
DRAWN_FAR = 120.0 / DRAWN_PX     # the far copies take over under so many pixels a fish (engine school_node.gd lod_px.x: keep the two the same). By the style's number alone a 3 cm boxfish's far map had 18 texels from snout to tail, a clownfish's 46 (29 Dec)
DRAWN_FINS = 0.5     # DEFAULT: the fins' share of that: their rays are kept by RAY_TEXELS, and a free edge drawn in clear texels likes to be soft


def drawn_px_per_m(target, sl_m, share=1.0):
    """the texels a metre the plain copy needs: the style's own `target`, and never fewer than the pixels its longest drawing lays on it. The style's number was
    chosen for a big fish across a lagoon: on a 17 cm surgeonfish it left 87 texels from snout to tail, stretched over 450 pixels when it grazed half a metre away (26 Dec)."""
    return max(target, share * DRAWN_PX / sl_m)


RAY_TEXELS = 4.0     # DEFAULT: texels a fin ray's spacing keeps in the style's fin atlas (2 is the sampling limit: the ray is gone; 4 draws a ray
                     # and its membrane). Under it a fin was one flat tone however its rays were painted


def fin_px_per_m(C, FR):
    """the fin atlas's texel density (px/m) at FR px on the fin it serves worst. Every fin has the same rectangle whatever its size, so the
    density differs five-fold between fins; and it is read along the card's edges (their quarter), not by area: a falcate fin's narrow lobe
    crowds its columns together, which by area read as 4 times the density its broad base has (trevally anal: 48 px/m called 256)."""
    S = C['SL_mm'] / 1000.0; d = []
    for nm, f in C['fins'].items():
        if nm.endswith('_R'): continue
        V = np.asarray(f['V'], float) * S; UV = np.asarray(f['UV'], float) * FR
        E = np.array([(q[i], q[(i + 1) % len(q)]) for q in f['F'] for i in range(len(q))])
        L = np.linalg.norm(V[E[:, 0]] - V[E[:, 1]], axis=1); D = np.linalg.norm(UV[E[:, 0]] - UV[E[:, 1]], axis=1); ok = L > 1e-9
        o = np.argsort(D[ok] / L[ok]); w = np.cumsum(L[ok][o])
        if len(o): d.append(float((D[ok] / L[ok])[o][np.searchsorted(w, 0.25 * w[-1])]))
    return min(d) if d else FR


def fin_size(C, FR, P):
    """the style's fin atlas size (px): its texel density on every fin, and RAY_TEXELS to each ray's spacing where the style draws rays."""
    s = size_for(FR, fin_px_per_m(C, FR), drawn_px_per_m(P['fin_px_per_m'], C['SL_mm'] / 1000.0, DRAWN_FINS))
    if P['fin']['rays']:
        for f in C['fins'].values():
            u = np.asarray(f['UV'], float)[:, 0]
            if f.get('rays', 0) > 1: s = max(s, 16 * int(np.ceil(RAY_TEXELS * (f['rays'] - 1) / np.ptp(u) / 16)))
    return min(s, FR)
