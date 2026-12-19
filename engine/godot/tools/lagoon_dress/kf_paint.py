"""kf_paint.py 0.1.0 (Dress the lagoon thread, 27 Nov 2026): the key frame material family, evaluated per vertex into COLOR_0.

PORT of world/textures/keyframe/kf_family.py (Style/Textures, 15-21 Nov; archive/ue_era world bundle): the same palette (art bible
v1.8, sRGB hex -> linear), the same saturation unlock (CRUST_SAT 2.2, CORAL_SAT 1.35, table x1.7), the same zones (Up, Turf, Under,
Tip from pointiness) and the same one-gradient rules (rock: lit olive-gold top over a wall that grades by height above the sand to a
blue-grey foot, wall gain 0.75, 18 cm sand film; mounds: pale warm crown -> side -> dark underside; branching: paler tips by height;
table: paler rim). What is NOT ported, and why: the AO hollow zone (Godot's SSAO/GI does occlusion at run time), the 0.25-0.9 m near
detail maps and displacement (a look/ shader job for the engine thread), the 0.6/0.8 m noise breakups (noise is not detail; the
mesh's own grown form carries the edge). Colour in the asset, so the shared water-lit look/seabed_surface shader stays generic.

paint(kind, V, N, E, vc=None, z0=0.0) -> (n, 4) linear RGBA. V/N: vertex positions/normals in the piece frame (Z up, metres, sand at
z0); E: (m, 2) edges; vc: the maker's own vertex colour (colony maker pattern), used as a value ratio as kf_family did.
"""
import json, os
import numpy as np

PAL = dict(rock='#797265', crev='#5f5a50', turf='#7b8164', crust='#a98a8e', sand='#f0e1c0', table='#e7985e')   # sand: key frame warm sand (Gary card 28 Nov; style guide 5.5), was the retired #cdcac4
CRUST_SAT, CORAL_SAT = 2.2, 1.35
# Art direction for the Godot water (Fable critique r2, 27 Nov): under Godot's blue water light the kf_family top (olive-gold, sat 1.1)
# reads lime and the wall sits at the fog's value. Gary 27 Nov: art direction trumps realism. One family, value from light:
TOP_CHROMA = 0.5    # x the top zone's saturation (sage, not lime)
WALL_DARK = 0.90    # x the wall values (edge survives the haze; r6 Fable: 0.82 read 10 % too dark against the key frame)
WALL_CHROMA = 0.80  # x the wall saturation (r6 Fable: walls 20 % too chromatic under the blue light)
TABLE_SAT = 1.2     # x CORAL_SAT for the table (kf_family 1.7; r6 Fable: still orange with yellow tips under Godot light, key frame reads even salmon-peach)
TABLE_TIP = '#f2a99c'   # the table coral's rim: paler salmon-pink (r6 Fable: #f3b08c still read yellow at the rim)
LAGOON = '/mnt/project-files/life/colony_maker/'
# STYLE CANDIDATES (plans/look/STYLE_AB.md, Gary 12 Dec 13:08Z: the two-style comparison is the project's priority). AO_STYLE=nemo|abzu
# paints the candidate; unset = today's paint, byte-identical. Gary picked A = nemo (12 Dec 20:12Z "Refine style A"); abzu dropped.
STYLE = os.environ.get('AO_STYLE', '')
if STYLE == 'nemo':
    TOP_CHROMA, WALL_CHROMA = 0.80, 1.05   # warmer, richer (Pixar reef: saturation rich in the foreground; the water cools it with distance)
    # coherence R10b 12 Dec: walls were the darkest class (rock median L* 33-36 vs coral 43-57; shadow sides L* 22 vs v7c floor 32;
    # aquarium 'unpainted blue-grey clay') -> walls inside the corals' value band, a sage-grey foot (blue-grey went navy, C2 db -6)
    WALL_DARK = 1.15
WALL_FOOT = '#949a8c' if STYLE == 'nemo' else '#8d9ba2'
CORAL_KINDS = {
    'table':    dict(under=0.38, tips='rim', groove=0.30, colours='coral_table_crown'),
    'staghorn': dict(under=0.70, tips='height', groove=0.25, colours='coral_staghorn_thicket'),
    'finger':   dict(under=0.70, tips='height', groove=0.25, colours=None),
    'boulder':  dict(under=0.55, tips='crown', groove=0.20, colours='coral_boulder_head'),
    'brain':    dict(under=0.55, tips='crown', groove=0.45, colours=None, vc=1.4),
    # v8 kinds (V8_BRIEF.md species palette; colony.js v71 cathedral_spire / wall_plates; piece kf_<kind word>_..): colour from the brief
    'cathedral': dict(under=0.60, tips='height', groove=0.25, colours=None, hex='#aeb6d6'),   # 3 cathedral: pale blue-lilac
    'wall':      dict(under=0.45, tips='rim', groove=0.30, colours=None, hex='#7d64a3'),      # 9 plates: violet (steep faces, light 0.2-0.5)
    'fan':       dict(under=0.50, tips='height', groove=0.20, colours=None, hex='#5e4590'),   # 10 fan: deep violet (v73 open lattice; translucency = shader, not paint)
    'sponge':    dict(under=0.55, tips='height', groove=0.25, colours=None, hex='#6a63a8', tip='#46407a'),   # barrel sponge (colony.js v75 colours)
    'fan_hero':  dict(under=0.50, tips='height', groove=0.20, colours=None, hex='#d9714a', tip='#f6ab7c'),   # colony.js v79 fan_hero: the warm accent at the gate (piece kf_fan_hero_*)
    'halimeda':  dict(under=0.60, tips='height', groove=0.20, colours=None, hex='#91a675', tip='#c9d6aa'),   # colony.js v82 halimeda: sage-olive, toward seagrass/turf
    'whip':      dict(under=0.60, tips='height', groove=0.20, colours=None, hex='#d6e4d2', tip='#eef6ea'),   # colony.js v83 wall_whip (piece kf_wall_whip_*): pale sand-mint
    'cup':       dict(under=0.55, tips='height', groove=0.25, colours=None, hex='#f0bf98', tip='#fff1dc'),   # cup_coral cluster (colony.js v78: pale peach, cream mouths; reads in the shade under benches)
}
# v8 r4 palette candidate (lead Fable v8 r4, colony.js v75 colours: one warm accent = the orange crown table only). Opt-in so the
# baseline pieces repaint unchanged: AO_CORAL_PAL=v75 -> export pieces under _v75 names (gap plan candidates rule).
CORAL_PAL = {'v75': {'finger': ('#7fa8a4', '#b8d4cf'), 'staghorn': ('#d8cdb4', '#a9c3dc'), 'thicket': ('#d6ccb2', '#a7c0d8'),
                     'sponge': ('#6a63a8', '#46407a'), 'wall': ('#8e6a8c', '#c9a9c4')}}
CORAL_PAL['v76'] = dict(CORAL_PAL['v75'], brain=('#5f9a86', '#9cc6ae'))   # colony.js v76: brain teal-green (lead v8 r4)
CORAL_PAL['v77'] = dict(CORAL_PAL['v76'], brain=('#3f9c96', '#86cfc4'), finger=('#5fb2b4', '#9fdcdc'))   # colony.js v77 (lead r5: true teal brain, clearer finger)
CORAL_PAL['v78'] = dict(CORAL_PAL['v77'], cup=('#f0bf98', '#fff1dc'), sponge=('#b0a4d8', '#8e82c0'))   # colony.js v78 (lead r5: under-bench tier reads in shadow)
CORAL_PAL['v79'] = dict(CORAL_PAL['v78'], fan=('#6c86b8', '#a9c2e2'), fan_hero=('#d9714a', '#f6ab7c'), wall=('#896f87', '#c4aec1'))   # colony.js v79 (lead v8 r6)
CORAL_PAL['v80'] = dict(CORAL_PAL['v79'], fan_hero=('#ec5a22', '#ff9a5a'))   # colony.js v80: full-saturation orange hero fan
SHEET_HEX = {'fan': '#8fa6d0', 'fan_hero': '#ee9a6e'}   # v79 fan membranes (colony.js colours.sheet)
RIM_HEX = {}   # v80: the membrane's darker outer ring (colony.js colours.rim, carried in its COLOR_0)
CORAL_PAL['v81'] = dict(CORAL_PAL['v80'])   # colony.js v81: hero fan orange to its rim
CORAL_PAL['v82'] = dict(CORAL_PAL['v81'], halimeda=('#91a675', '#c9d6aa'))   # colony.js v82 (lead r7b)
CORAL_PAL['v83'] = dict(CORAL_PAL['v82'], whip=('#d6e4d2', '#eef6ea'), sponge=('#c6bce6', '#a89cd2'), brain=('#e2d6bc', '#f0e8d4'))   # colony.js v83 (lead r7c)
CORAL_PAL['v84'] = dict(CORAL_PAL['v83'], wall=('#9a9ecc', '#a9aed6'), cathedral=('#8ea4a4', '#aec0ba'), brain=('#d6b394', '#e8cfb2'))   # colony.js v84 (lead r7g): low-contrast lilac-blue plates (no tier bands), darker cream-teal spires, sand-peach brain
CORAL_PAL['v86'] = dict(CORAL_PAL['v84'], cathedral=('#5e8c90', '#a8b2dc'))   # colony.js v86 (lead crown pair): knuckled spires, dark teal base -> lavender-blue crown
CORAL_PAL['v88'] = dict(CORAL_PAL['v86'], sponge=('#aaa2c4', '#928ab0'))   # colony.js v88 (lead: sponge read as a decal): value near rock + one step
CORAL_PAL['v89'] = dict(CORAL_PAL['v88'])   # colony.js v89: staghorn/finger buried key (no base disc), colours as v88
CORAL_PAL['v93'] = dict(CORAL_PAL['v89'], staghorn=('#c8bca2', '#ece4d0'))   # colony.js v93 staghorn_thicket (piece kf_staghorn_thicket_*, kind word 'staghorn'): sand base -> pale tips
CORAL_PAL['v94'] = dict(CORAL_PAL['v93'])   # colony.js v94 staghorn family (thicket/table/clump/rubble)
CORAL_PAL['v95'] = dict(CORAL_PAL['v94'])   # colony.js v95: lighter holdfast foot + less pale staghorn tissue (colour only)
CORAL_PAL['v97'] = dict(CORAL_PAL['v95'])   # colony.js v97: staghorn_crown, brain_dome (v96), finger -25 % sat
CORAL_PAL['v98'] = dict(CORAL_PAL['v97'])   # colony.js v98: finger half v77 saturation, crown alts apart (colour only)
CORAL_PAL['v99'] = dict(CORAL_PAL['v98'])   # colony.js v99: brain_dome ids 8 sage / 1 lavender-grey (shape + colony colour; paint = v98, VC_DIRECT brain)
CORAL_PAL['v100'] = dict(CORAL_PAL['v99'])   # colony.js v100: staghorn_thicket = v93 skeleton re-tinted seafoam (key frame lead r7bb), tapered, encrusting foot (VC_DIRECT staghorn)
CORAL_PAL['v101'] = dict(CORAL_PAL['v100'])   # colony.js v101: thicket hue 15 deg toward yellow-green, wider foot (lead r7be)
CORAL_PAL['v102'] = dict(CORAL_PAL['v100'])   # colony.js v102: thicket web collar + thinner mid tips; thicket_2 = staghorn_antler skeleton (lead r7bi)
CORAL_PAL['v103'] = dict(CORAL_PAL['v100'])   # colony.js v103: thicker 3-order antler, tapered clubs, wide warm-grey collar (lead r7bk)
CORAL_PAL['v104'] = dict(CORAL_PAL['v100'])   # colony.js v104: table gold colour morph (aquarium focal accent), colony colours direct for table
CORAL_PAL['v105'] = dict(CORAL_PAL['v100'])   # colony.js v105: fans graded ribs at mid, no membrane, cool colours (fan_hero morph cool); staghorn mint + 1.7x gauge (game v8 pair). Colony colours direct for fan, fan_hero, staghorn
CORAL_PAL['v106'] = dict(CORAL_PAL['v100'])   # colony.js v106: dusty violet fans, fan_hero morph rose, staghorn cream tips + tapered gauge (lead gc105). Colony colours direct as v105
CORAL_PAL['v107'] = dict(CORAL_PAL['v100'])   # colony.js v107: dense knuckle-tipped staghorn (midPrune), richer rose hero fan (lead gc106). Colony colours direct as v105
CORAL_PAL['v108'] = dict(CORAL_PAL['v100'])   # colony.js v108: staghorn 1.5x girth, tip twig clusters, cool lower limbs (lead gc107). Colony colours direct as v105
CORAL_PAL['v109'] = dict(CORAL_PAL['v100'])   # colony.js v109: staghorn v107 branching +30 % trunk, stem count per colony, lighter tips (lead gc108). Colony colours direct as v105
CORAL_PAL['v110'] = dict(CORAL_PAL['v100'])   # hero table accent kf_table_c4_v110 (lead gsunw 19 Dec): with AO_TABLE_TOP=hold3 the plate's fixed orange comes from TABLE_HOLD (below)
CORAL_PAL['v111'] = dict(CORAL_PAL['v100'])   # hero table accent kf_table_c4_v111 (lead gc110: v110 split, 'flat poster slab'; ceiling plate in frame h 29-30 s .35 v .71 = pale peach): hold3 top/rim from TABLE_HOLD v111; kf_finger_4_v111 = colony.js v109 teal finger (record colours direct; gc110: the branch coral in front of the plate read yellow-olive)
CORAL_PAL['v112'] = dict(CORAL_PAL['v100'])   # hero table kf_table_c4_v112 (lead: v111 pale peach landed cream h73 s.16 in frame; water pulls low-chroma albedo hard; albedo hue 12-14 sat ~.8 val ~.92 interpolated for frame h30 s.40 v.70): TABLE_HOLD v112
TABLE_HOLD = {'v110': ('#ee3c06', '#f86a2c'), 'v111': ('#ee8a64', '#fbbe9a'), 'v112': ('#f2572c', '#fa9164')}.get(os.environ.get('AO_CORAL_PAL', ''), ('#f85f00', '#fe8e36'))   # hold3 top / rim orange. v110: under the neutral sun (warm sun on sand only) #f85f00 read hue 46 / sat .47 in frame vs the accent's ~29 / .54: the albedo moves ~10 deg toward red at the gamut edge
VC_DIRECT = {'v94': ('staghorn',), 'v95': ('staghorn',), 'v97': ('staghorn', 'brain', 'finger'), 'v98': ('staghorn', 'brain', 'finger'), 'v99': ('staghorn', 'brain', 'finger'), 'v100': ('staghorn', 'brain', 'finger'), 'v101': ('staghorn', 'brain', 'finger'), 'v102': ('staghorn', 'brain', 'finger'), 'v103': ('staghorn', 'brain', 'finger'), 'v104': ('staghorn', 'brain', 'finger', 'table'), 'v105': ('staghorn', 'brain', 'finger', 'table', 'fan', 'fan_hero'), 'v106': ('staghorn', 'brain', 'finger', 'table', 'fan', 'fan_hero'), 'v107': ('staghorn', 'brain', 'finger', 'table', 'fan', 'fan_hero'), 'v108': ('staghorn', 'brain', 'finger', 'table', 'fan', 'fan_hero'), 'v109': ('staghorn', 'brain', 'finger', 'table', 'fan', 'fan_hero'), 'v111': ('staghorn', 'brain', 'finger', 'fan', 'fan_hero')}.get(os.environ.get('AO_CORAL_PAL', ''), ())   # v94: the colony's own COLOR_0 IS the paint (part 6 holdfast = dead-limestone foot, 34 % lavender alt by seed, rubble limestone): kf_paint's kind gradient would turn the foot back into tissue
PAL_GROOVE = {'v84': {'cathedral': '#5e7474', 'brain': '#7e6046'}, 'v86': {'brain': '#7e6046'}, 'v88': {'brain': '#7e6046'}, 'v89': {'brain': '#7e6046'}, 'v93': {'brain': '#7e6046', 'staghorn': '#9a8e76'}, 'v94': {'brain': '#7e6046'}, 'v95': {'brain': '#7e6046'}, 'v97': {}, 'v98': {}, 'v99': {}}.get(os.environ.get('AO_CORAL_PAL', ''), {})
PAL_HGRAD = {'v86': ('cathedral',), 'v88': ('cathedral',), 'v89': ('cathedral',), 'v93': ('cathedral',), 'v94': ('cathedral',), 'v95': ('cathedral',), 'v97': ('cathedral',), 'v98': ('cathedral',), 'v99': ('cathedral',)}.get(os.environ.get('AO_CORAL_PAL', ''), ())   # v86: base -> crown blend over the whole height (colony.js height gradient), no tip band   # colony.js v84 colours.groove (the shade colour in recesses)
if os.environ.get('AO_CORAL_PAL', '') in ('v81', 'v82', 'v83', 'v84', 'v86', 'v88', 'v89', 'v93', 'v94', 'v95', 'v97', 'v98', 'v99'):
    SHEET_HEX = {'fan': '#8fa6d0', 'fan_hero': '#f57a42'}; RIM_HEX = {'fan': '#4a5f8c', 'fan_hero': '#e4682c'}
if os.environ.get('AO_CORAL_PAL', '') == 'v80':
    SHEET_HEX = {'fan': '#8fa6d0', 'fan_hero': '#f57a42'}; RIM_HEX = {'fan': '#4a5f8c', 'fan_hero': '#b23e14'}
PAL_VC = {k: {'brain': 1.0} for k in ('v77', 'v78', 'v79', 'v80', 'v81', 'v82', 'v83', 'v84', 'v86', 'v88', 'v89', 'v93', 'v94', 'v95', 'v97', 'v98', 'v99')}.get(os.environ.get('AO_CORAL_PAL', ''), {})   # v77: the brain's groove pattern at 1.0, not 1.4 (lead r5: x1.4 read as speckle; v77 grooves are bolder in the mesh)
CORAL_PAL = CORAL_PAL.get(os.environ.get('AO_CORAL_PAL', ''), {})

def lin(h, k=1.0):
    h = h.lstrip('#'); c = np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    return k * np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
def srgb_to_lin(c): return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
def sat(c, k):
    y = c @ np.array([0.2126, 0.7152, 0.0722]) if c.ndim > 1 else float(c @ np.array([0.2126, 0.7152, 0.0722]))
    return np.maximum(0.0, (y[..., None] if c.ndim > 1 else y) + (c - (y[..., None] if c.ndim > 1 else y)) * k)
def mixl(a, b, t): return a + (b - a) * t
def smooth(x, a, b, invert=False):
    t = np.clip((x - a) / (b - a), 0, 1); s = t * t * (3 - 2 * t); return 1 - s if invert else s
def mix(t, a, b):   # Blender MixRGB: fac t from a to b, per vertex
    t = np.asarray(t)[..., None]; return a + (b - a) * t

def pointiness(V, N, E):
    """Blender's pointiness, approximately: 0.5 on flat skin, above on convex tips, below in concave creases."""
    d = V[E[:, 1]] - V[E[:, 0]]; L = np.linalg.norm(d, axis=1) + 1e-9; d /= L[:, None]
    acc = np.zeros(len(V)); cnt = np.zeros(len(V))
    np.add.at(acc, E[:, 0], -(N[E[:, 0]] * d).sum(1)); np.add.at(acc, E[:, 1], (N[E[:, 1]] * d).sum(1))
    np.add.at(cnt, E[:, 0], 1); np.add.at(cnt, E[:, 1], 1)
    return 0.5 + 0.5 * acc / np.maximum(cnt, 1)

def broad(V, scale=2.0, seed=0):
    """A smooth field in [-1, 1] with features ~scale metres: sum of 6 plane waves on fixed incommensurate directions (no pixel noise)."""
    rng = np.random.default_rng(seed); d = rng.normal(size=(6, 3)); d /= np.linalg.norm(d, axis=1)[:, None]
    f = rng.uniform(0.7, 1.4, 6) * 2 * np.pi / scale; ph = rng.uniform(0, 2 * np.pi, 6)
    return np.clip((np.sin(V @ d.T * f + ph)).sum(1) / 2.2, -1, 1)

def zones(V, N, E):
    up = N[:, 2]; p = pointiness(V, N, E)
    side = smooth(np.abs(up), 0.45, 0.90, invert=True)
    return dict(Up=up, Turf=smooth(up, 0.30, 0.75), Under=smooth(up, -0.65, -0.15, invert=True), Tip=smooth(p, 0.52, 0.60) * side, P=p)

def rock(V, N, E, z0=0.0, W=None):
    """W: world positions (piece placed) for the broad field, so neighbouring pieces share one painted variation."""
    Z = zones(V, N, E); h = V[:, 2] - z0
    top_hi = sat(mixl(lin(PAL['turf']), lin('#c99a50'), 0.90), 1.10 * TOP_CHROMA); top_lo = sat(mixl(lin(PAL['turf']), lin('#c99a50'), 0.75), 1.05 * TOP_CHROMA)
    wall_hi = sat(mixl(lin(PAL['rock'], 1.5), lin('#a39a8c', 1.5), 0.4), 0.85 * WALL_CHROMA) * 0.75 * WALL_DARK
    wall_lo = sat(mixl(lin(PAL['rock'], 1.4), lin(WALL_FOOT, 1.4), 0.5), 0.45 * WALL_CHROMA) * 0.75 * WALL_DARK
    topm = smooth(Z['Up'], 0.35, 0.80)
    top = mix(smooth(Z['Up'], 0.70, 0.98), top_lo, top_hi)
    wall = mix(smooth(h, 0.0, 1.4), wall_lo, wall_hi)
    col = mix(topm, wall, top)
    col = mix(Z['Under'] * 0.35, col, wall_lo)
    foot = mixl(lin(PAL['sand']), wall_hi, 0.25)
    if STYLE == 'nemo':   # big painted variation (STYLE_AB A): +-14 % value and an olive <-> warm grey shift at ~2.5 m, on the walls and tops
        P = V if W is None else W; b1 = broad(P, 2.5, 1); b2 = broad(P, 1.2, 2)
        col = col * (1.0 + 0.14 * b1 + 0.05 * b2)[:, None]
        col = mix(np.clip(0.5 + 0.5 * broad(P, 3.5, 3), 0, 1) * 0.35, col, sat(mixl(col, lin('#b0a07a', 0.6), 0.5), 1.1))
        # GROWN ENCRUSTING LAYER = round A1 (blind Fable A6/A7 05:40Z: A1 ranked first on all views; liked the key view's moss-green
        # tops on teal; disliked the near rock's pastel pink + lime blotches -> coralline dropped, turf claims only clearly lit tops
        # and its field edges are wider so it reads as moss over the top, not lime spots on the slopes). Later A2-A6 layers (plane
        # claims, strata, recess darkening, muted olive) read as "muddy rust spots" and were dropped.
        up = Z['Up']; pt = Z['P']
        turf = smooth(up, 0.50, 0.80) * smooth(broad(P, 0.9, 5), -0.25, 0.10)
        shade = np.maximum(smooth(up, -0.05, -0.35), smooth(pt, 0.49, 0.46))
        spon = shade * smooth(broad(P, 0.5, 7), 0.40, 0.55) * (1 - turf)   # A8: fewer, smaller sponge claims (orange in shade read as rust spots)
        sp_c = mix(smooth(broad(P, 1.6, 8), -0.2, 0.2), lin('#c4703c'), lin('#a0705c'))   # orange = the one warm accent
        col = mix(turf * 0.75, col, sat(lin('#6e7b48'), 0.95))
        col = mix(spon * 0.55, col, sp_c)
        # A10 (blind A9 06:36Z: r8 won, faces "a little blank"): A1's face patches back at half strength, no pink: the A1 turf field
        # on the slopes and the A1 coralline claims (lit convex walls) as a pale warm grey, both 0.3-1 m patches with soft edges.
        a10 = 1.0 if os.environ.get('AO_PAINT_TRIAL') == 'a10' else 0.0   # trial until it beats A9 blind (pieces: plans/lagoon_surfaces/trial_a10)
        slope = a10 * smooth(up, 0.30, 0.55) * (1 - turf) * smooth(broad(P, 0.9, 5), -0.05, 0.10)
        cora = a10 * smooth(np.abs(up), 0.75, 0.45) * smooth(pt, 0.50, 0.54) * smooth(h, 0.25, 0.45) * smooth(broad(P, 0.7, 6), 0.15, 0.30) * (1 - turf)
        col = mix(slope * 0.38, col, sat(lin('#6e7b48'), 0.95))
        col = mix(cora * 0.42, col, sat(lin('#bdb5a2'), 0.8))
        # V8 colour script (V8_BRIEF palette 14 + Fable v8 r2 review: "all rock one grey-green, the bommie merges with the arch"):
        # AO_PAINT_TRIAL=v8 on the v8 heads only (export_pieces V8_ONLY): lilac-rose crust, low saturation, claims 60-70 % of the rock in
        # 0.5-1.5 m patches (value kept from the layer below), and lit tops half a stop lighter than the arch, which is not repainted.
        if os.environ.get('AO_PAINT_TRIAL') == 'v8':
            f = broad(P, 1.0, 9); thr = np.quantile(f, 0.35)   # 65 % of the skin
            crust = smooth(f, thr - 0.08, thr + 0.08) * (1 - 0.6 * turf)
            y = (col @ np.array([0.2126, 0.7152, 0.0722]))[:, None]
            cc = sat(lin('#b597a8'), 0.55); cc = cc / (cc @ np.array([0.2126, 0.7152, 0.0722])) * y   # lilac-rose at the layer's own value
            col = mix(crust * 0.8, col, cc)
            col = col * (1.0 + 0.41 * smooth(up, 0.55, 0.90))[:, None]   # +0.5 stop on lit tops
        # v8b (Fable v8 r4 head asks: "crust reads airbrushed olive/yellow on clay"): crisp lilac-rose crust over ~80 % (edges +-0.02,
        # not thinned by the olive turf), a crisp lighter top plane (up 0.80-0.86, pale rose, +0.6 stop) and dark joints in the concave
        # creases (pointiness), so the head reads as planes and joints, not a soft spray. Trial until it beats r5c blind.
        if os.environ.get('AO_PAINT_TRIAL') == 'v8b':
            Yw = np.array([0.2126, 0.7152, 0.0722])
            f = broad(P, 0.8, 9) + 0.35 * broad(P, 0.3, 10); thr = np.quantile(f, 0.20)   # 80 % of the skin, 0.3-0.8 m patch edges
            crust = smooth(f, thr - 0.02, thr + 0.02)
            y = (col @ Yw)[:, None]
            col = sat(col, 0.35)   # the bare 20 % between claims: grey stone, not olive turf (r5d first try kept yellow-green spots on tops)
            cc = sat(lin('#c39aae'), 0.75); cc = cc / (cc @ Yw) * np.maximum(y, 0.06)   # lilac-rose at the layer's value (no clay-dark floor)
            col = mix(crust * 0.95, col, cc)
            plane = smooth(up, 0.80, 0.86)
            col = mix(plane * 0.55, col, lin('#e6cfd6') * float(np.median(y)) / float(lin('#e6cfd6') @ Yw)) * (1.0 + 0.52 * plane)[:, None]
            joint = smooth(pt, 0.49, 0.45) * (1 - plane)
            col = col * (1.0 - 0.70 * joint)[:, None]
    col = mix(smooth(h, 0.0, 0.18, invert=True) * 0.85, col, foot)
    return col

RUBBLE_STAGE = {   # coral rubble by age (Debris Maker kit stages), in the rock family so it sits in one hand with the heads and pavement
    'fresh':     ('#e3d9c6', 0.55, 1.00),   # bare bone-pale skeleton: (colour, saturation x, value x)
    'broken':    ('#cbbfa8', 0.60, 0.90),
    'colonised': (None, 1.00, 0.80),        # turf: the rock top's olive-gold at TOP_CHROMA
    'encrusted': (None, 1.00, 0.85),        # coralline crust at WALL_CHROMA
}
def rubble(stage, V, vc=None, z_sand=0.0, N=None):
    """Coral rubble (12 Dec, coherence round 1: the apron read as flat grey cut-outs with raw kit colours, sitting on the sand).
    The rock family's colours by age, the kit's own pattern kept as a value ratio, and the sand film on the part in the sediment
    (h < 2-6 cm above the sand), as rock() does at a rock's foot, so a half-buried piece meets the sand instead of floating on it.
    V (n, 3) in the place frame (Z up, m), z_sand the sand height under the piece."""
    c, sk, vk = RUBBLE_STAGE.get(stage, RUBBLE_STAGE['colonised'])
    if stage == 'colonised': base = sat(mixl(lin(PAL['turf']), lin('#c99a50'), 0.6), 1.05 * TOP_CHROMA) * vk
    elif stage == 'encrusted': base = sat(lin(PAL['crust']), CRUST_SAT * 0.5 * WALL_CHROMA) * vk
    else: base = sat(lin(c), sk) * vk
    col = np.tile(base, (len(V), 1))
    if vc is not None:   # the kit's pattern (pits, turf tufts, crust spots) as a value ratio around its own mean
        bw = vc[:, :3] @ np.array([0.2126, 0.7152, 0.0722]); ratio = np.clip(bw / max(float(bw.mean()), 1e-3), 0.5, 1.5)
        col = col * ratio[:, None]
    h = V[:, 2] - z_sand
    foot = mixl(lin(PAL['sand']), base, 0.30)
    if STYLE == 'nemo' and N is not None:   # settled and sand-dusted (STYLE_AB A): sediment on the up-facing skin, thicker low down
        dust = smooth(N[:, 2], 0.35, 0.85) * (0.35 + 0.4 * smooth(h, 0.15, 0.0))
        col = mix(dust, col, mixl(lin(PAL['sand']), col, 0.25))
    col = mix(smooth(h, 0.02, 0.06 if STYLE != 'nemo' else 0.10, invert=True) * 0.9, col, foot)
    return col

def coral_colours(kind):
    spec = CORAL_KINDS[kind]['colours']
    if kind in CORAL_PAL:   # v75 candidate palette: base + tip straight from colony.js
        b_, t_ = CORAL_PAL[kind]; return dict(base=b_, tip=t_, groove=PAL_GROOVE.get(kind, b_), crown=t_)
    if CORAL_KINDS[kind].get('tip'):
        h_ = CORAL_KINDS[kind]['hex']; return dict(base=h_, tip=CORAL_KINDS[kind]['tip'], groove=h_, crown=h_)
    if CORAL_KINDS[kind].get('hex'): base = CORAL_KINDS[kind]['hex']; spec = None
    try:
        if spec: return dict(json.load(open(LAGOON + 'plate_corals/b1/%s_spec.json' % spec))['pieces'][0]['colours'])
    except Exception: pass
    if not CORAL_KINDS[kind].get('hex'):
        try: base = json.load(open(LAGOON + 'lagoon_slice/kinds_v27/colours.json'))['g_' + kind]
        except Exception: base = PAL['table']
    def mixh(h, t, k):
        a = [int(h[i:i + 2], 16) for i in (1, 3, 5)]; b = [int(t[i:i + 2], 16) for i in (1, 3, 5)]
        return '#' + ''.join('%02x' % round(x + (y - x) * k) for x, y in zip(a, b))
    return dict(base=base, tip=mixh(base, '#ffffff', 0.30), groove=mixh(base, '#000000', 0.25), crown=mixh(base, '#ffffff', 0.15))

def coral(kind, V, N, E, vc=None, edge=None):
    if kind in VC_DIRECT and vc is not None: return np.clip(vc[:, :3], 0, 1).astype(float)
    K = CORAL_KINDS[kind]; C = coral_colours(kind); Z = zones(V, N, E); k = CORAL_SAT
    if kind == 'table': k *= TABLE_SAT
    ct = kind == 'table' and os.environ.get('AO_TABLE_COL') == 'creamteal'   # V8 brief palette 4: non-focal tables cream-teal, orange only at the focal crown
    if ct: C = dict(C, base='#9fcbbf', tip='#efe6d2'); k = CORAL_SAT
    if K['tips'] == 'crown':   # mounds (_build_mound): crown -> side -> under, one gradient
        base = lin(C['base'], 1.25)
        if STYLE == 'nemo' and kind not in CORAL_PAL:   # round A1-6: ochre heads (hue ~101, C 39) missed v7c, whose warm accent is salmon (hue 68): toward peach-salmon
            base = mixl(base, lin('#e2876a', 1.25), 0.85)   # A1 interim: frame still 71/-5/36 at 0.5; water pulls a* ~-8, aim frame ~65/+10/32
        bf = kind == 'brain' and kind in CORAL_PAL and os.environ.get('AO_BRAIN_FORM') == '1'   # v83b (r7d: cream brain = "translucent ghost disc, no form shadow")
        if bf: base = base * 0.82
        crown = sat(mixl(base, lin(C['tip'] if kind in CORAL_PAL else '#f3dccf' if STYLE == 'nemo' else '#f6e2b8'), 0.22 if kind not in CORAL_PAL else (0.22 if bf else 0.45)), k * (1.15 if kind not in CORAL_PAL else 0.9))   # nemo: pale pink-cream crowns (A1: cream-yellow tops 73/-4/26 off v7c, whose pale tones sit at b* 4-16)
        side = sat(mixl(base, lin('#5f9c9a'), 0.15), k * 1.05) * 0.80
        under = sat(mixl(base, lin('#2e5c64'), 0.50), k) * 0.60
        col = mix(smooth(Z['Up'], -0.15, 0.85), side, crown)
        col = mix(Z['Under'] * 0.9, col, under)
    else:
        base = sat(lin(C['base']), k); tip = sat(lin(TABLE_TIP if (kind == 'table' and not ct) else C.get('tip', C['base'])), k)
        h3 = kind == 'table' and STYLE == 'nemo' and os.environ.get('AO_TABLE_TOP', '') == 'hold3'   # v68p3 (A22 critics, see below)
        if h3: tip = mixl(base, sat(lin('#ffffff'), 1.0), 0.30)   # A22: "a lighter-ORANGE rim, not cream": the rim is the base orange lifted, same hue
        if K['tips'] == 'rim': tipm = Z['Tip'] * 0.8
        if K['tips'] == 'rim' and edge is not None:   # blind A10: "one flat orange, no rim-to-centre change" -> colony.js _EDGE (AO_EDGE_W 8): pale growing margin -> base centre
            tipm = np.maximum(smooth(edge, 0.82, 1.0) * 0.5, Z['Tip'] * 0.4)   # outer band only: the orange accent must stay (first try 0.15-0.95 x .85 washed the plate pink)
            if kind == 'table' and STYLE == 'nemo' and os.environ.get('AO_TABLE_TOP', '') == 'hold4':
                # v68p4 (A22 blind: v68's cream rim = the growth margin that carries the focal contrast, but a constant-width rim reads as
                # a drawn outline at wide range): same cream rim and orange top, the rim's width (6-24 % of the margin ramp) and strength
                # (0.2-1) wander along the edge, and it fades out where the margin faces down / away from the light
                bw = 0.5 + 0.5 * broad(V, 0.35, 11); ba = 0.5 + 0.5 * broad(V, 0.25, 12)
                w = 0.06 + 0.18 * bw; amp = (0.2 + 0.8 * ba) * smooth(Z['Up'], -0.35, 0.55)
                tipm = np.maximum(smooth(edge, 1.0 - w, 1.0) * 0.55 * amp, Z['Tip'] * 0.25 * amp)
        else:
            hz = (V[:, 2] - V[:, 2].min()) / max(1e-6, np.ptp(V[:, 2]))
            tipm = np.maximum(smooth(hz, 0.62, 0.95), Z['Tip'] * 0.6)
            if kind in PAL_HGRAD: tipm = smooth(hz, 0.0, 1.0)
        h2 = kind == 'table' and STYLE == 'nemo' and os.environ.get('AO_TABLE_TOP', '') == 'hold2'   # v68 repaint (A20 critics, see below)
        if h2: tipm = tipm * (0.3 + 0.7 * smooth(broad(V, 0.22, 4), -0.35, 0.45))   # the growing rim varies: pale in runs, base colour between (A20: "a uniform pale rim reads as an outline")
        col = mix(tipm, base, tip)
        col = mix(Z['Under'], col, sat(lin(C['base'], K['under']), k))
        if h2: col = mix(Z['Under'] * 0.85, col, sat(mixl(lin(C['base']), lin('#7c2f1c'), 0.55), k) * 0.55)   # A20: "underside wants a deeper warm shade"
        if h3: col = mix(Z['Under'] * 0.85, col, sat(lin(C['base']), k) * 0.55)   # A22: deeper underside in the plate's own orange (p2's #7c2f1c pulled it red)
        if kind == 'table' and STYLE == 'nemo' and os.environ.get('AO_TABLE_TOP', '') in ('hold', 'hold2', 'hold3', 'hold4'):
            # v66 candidate (blind A16: v64's tilted plate read "pale peach/cream" though its paint equals v62's, linear mean
            # .74/.18/.04 vs .75/.17/.02: the tilt turns the top to the sun and caustics). Hold the accent on the lit top: more chroma,
            # a little less value where the plate faces up.
            upk = smooth(Z['Up'], 0.3, 0.9)[:, None]
            y = col @ np.array([0.2126, 0.7152, 0.0722]); y = y[:, None]
            hk = 0.65 if h2 else 0.35   # hold2: v62-level saturation on the lit top (A20: v68 top paler and peachier than v62)
            if h3:   # A22: p2's saturation and value weight, v68's hue (not red), NO dark centre / radial ramp. A chroma boost of the
                # red-orange base clips toward red (first try: hue 46 like p2), so the plate takes one fixed orange (Lab 60/89/h51, the sRGB gamut edge near v68's
                # hue at p2's chroma) scaled by the painted value pattern; the growing rim a lighter orange (70/72/h60), not cream
                y1 = y[:, 0]; yr = float(np.median(y1[Z['Up'] > 0.5])) if (Z['Up'] > 0.5).any() else float(np.median(y1))
                v = np.clip(y1 / max(yr, 1e-4), 0.35, 1.0)   # tops capped at the reference value: no brighter or darker centre
                col = mix(tipm ** 2 * (1 - Z['Under']), lin(TABLE_HOLD[0]) * v[:, None], lin(TABLE_HOLD[1]) * v[:, None])
            else:
                col = (y + (col - y) * (1.0 + hk * upk)) * (1.0 - 0.12 * upk)
    if vc is not None:   # the colony maker's own pattern kept as a value ratio around the base value
        bw = vc[:, :3] @ np.array([0.2126, 0.7152, 0.0722]); y = float(lin(C['base']) @ np.array([0.2126, 0.7152, 0.0722]))
        ratio = np.clip(bw / max(y, 1e-3), 0.25, 1.8)
        kv = PAL_VC.get(kind, K.get('vc', 1.0))
        if kind == 'brain' and kind in CORAL_PAL and os.environ.get('AO_BRAIN_FORM') == '1': kv = 1.0   # grooves from the remap below (cream base needs them for form)
        col = col * (1.0 + (ratio - 1.0) * kv)[:, None]
        if kind == 'brain' and kind in CORAL_PAL and os.environ.get('AO_BRAIN_FORM') == '1':   # value plan: p5 -> 0.07 (groove shade), p95 -> 0.78
            # (v83 clipped 7 % of the crown to white and had no form shadow: a "ghost disc"); a linear remap keeps the groove pattern
            yv = col @ np.array([0.2126, 0.7152, 0.0722]); lo_, hi_ = np.percentile(yv, [5, 95])
            yt = 0.07 + np.clip((yv - lo_) / max(hi_ - lo_, 1e-4), -0.1, 1.05) * 0.71; col = col * (yt / np.maximum(yv, 1e-4))[:, None]
        if kind in PAL_GROOVE:   # v84: the colony's darker recesses (value ratio < 1) take its groove colour, not just a darker base
            g = np.clip((1.0 - ratio) / 0.45, 0, 1)[:, None] * 0.8
            col = mixl(col, sat(lin(PAL_GROOVE[kind]), k) * np.minimum(ratio, 1.0)[:, None] ** 0.5, g)
    return col

def paint(kind, V, N, E, vc=None, z0=0.0, edge=None, sheet=None):
    col = rock(V, N, E, z0) if kind == 'rock' else coral(kind, V, N, E, vc, edge)
    a = np.ones((len(V), 1))
    if sheet is not None and sheet.any():   # colony.js v79 fan membrane: its own lighter colour, alpha 0.5 = the shader's back-light flag (seabed_surface sheet_k)
        hz = (V[:, 2] - V[:, 2].min()) / max(1e-6, np.ptp(V[:, 2]))
        sc = sat(lin(SHEET_HEX.get(kind, '#8fa6d0')), CORAL_SAT)[None, :] * (0.85 + 0.25 * smooth(hz, 0.2, 0.9))[:, None]
        if kind in RIM_HEX and vc is not None:   # v80 ring: where the colony painted the membrane toward its rim colour (by value, linear)
            Yw = np.array([0.2126, 0.7152, 0.0722]); ys = float(lin(SHEET_HEX[kind]) @ Yw); yr = float(lin(RIM_HEX[kind]) @ Yw)
            t = np.clip((ys - vc[:, :3] @ Yw) / max(ys - yr, 1e-4), 0, 1)
            sc = mixl(sc, sat(lin(RIM_HEX[kind]), CORAL_SAT)[None, :], t[:, None])
        col = np.where(sheet[:, None], sc, col); a[sheet] = 0.5
    return np.concatenate([np.clip(col, 0, 1), a], 1)

def grass(vc, uv):
    """kf_grass.build_grass_material (Textures 15 Nov) per vertex: the leaf's own colour (as the key frame rig read it: the stored
    COLOR_0 values, which is what Gary approved) at saturation 1.2, older leaves (alpha) browner toward the tip, both margins
    (uv.x < 0.10 or > 0.90, the modelled thickened edge) paler and warmer: the drawn outline. uv.y: 0 base .. 1 tip (glTF V)."""
    col = sat(np.clip(vc[:, :3], 0, 1), 1.2)
    u, v = uv[:, 0], uv[:, 1]
    age_tip = vc[:, 3] * smooth(v, 0.55, 1.0)
    col = mix(age_tip * 0.55, col, lin('#6f6a3a'))
    edge = np.maximum(smooth(u, 0.03, 0.10, invert=True), smooth(u, 0.90, 0.97))
    pale = mixl(col, lin('#d9e6a0'), 0.55)
    col = col + (pale - col) * (edge * 0.85)[:, None]
    return np.concatenate([np.clip(col, 0, 1), np.ones((len(col), 1))], 1)
