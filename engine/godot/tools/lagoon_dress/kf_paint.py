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
}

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
        # GROWN ENCRUSTING LAYER, following the planes (round A2, blind Fable: A1's layer read as "spray-can blotches with soft airbrush
        # edges and no form logic"; the arch "flat single-value teal with a uniformly dark underside band"). Who settles where is set by
        # the face itself: algal turf claims the lit TOPS (up > 0.6) up to their edge, pink coralline the lit CONVEX faces and lips,
        # sponges the recesses; edges follow the form (narrow normal/convexity bands), the broad field only thins a claim, never draws it.
        up = Z['Up']; pt = Z['P']
        fld = broad(P, 1.1, 5)
        top = smooth(up, 0.45, 0.85)   # A3: a hard top claim read as a separate dark slab on the arch
        lip = smooth(pt, 0.515, 0.545) * smooth(up, -0.15, 0.10) * (1 - top)
        rec = smooth(pt, 0.490, 0.465)
        turf = top * smooth(fld, -0.55, -0.35)
        cora = lip * smooth(h, 0.20, 0.35) * smooth(broad(P, 0.8, 6), -0.30, -0.10)
        spon = rec * (1 - top) * smooth(broad(P, 0.6, 7), 0.15, 0.30)
        # value down the faces: lit upper wall, darker toward the foot, and soft strata (the reef rock's growth layers, ~35 cm)
        wallm = 1 - top
        strata = 0.5 + 0.5 * np.sin((h + 0.06 * broad(P, 0.9, 9)) * (2 * np.pi / 0.35))
        col = col * (1.0 + wallm * (0.10 * smooth(h, 0.2, 1.6) - 0.06 + 0.07 * (strata - 0.5)))[:, None]
        col = col * (1.0 - 0.45 * rec)[:, None]   # recesses darker (form, not a band; A2: darker crevices)
        sp_c = mix(smooth(broad(P, 1.6, 8), -0.2, 0.2), lin('#c4703c'), lin('#a0705c'))
        # A2 blind: orange, pink and lime read as three accents -> one: turf a muted olive-grey, coralline near-neutral pale rose-grey
        col = mix(turf * 0.45, col, sat(lin('#8a8c70'), 0.6))   # turf tints the top, the face's own value stays
        col = mix(cora * 0.85, col, sat(lin('#b9aaa6'), 0.6))
        col = mix(spon * 0.70, col, sp_c)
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
    try:
        if spec: return dict(json.load(open(LAGOON + 'plate_corals/b1/%s_spec.json' % spec))['pieces'][0]['colours'])
    except Exception: pass
    try: base = json.load(open(LAGOON + 'lagoon_slice/kinds_v27/colours.json'))['g_' + kind]
    except Exception: base = PAL['table']
    def mixh(h, t, k):
        a = [int(h[i:i + 2], 16) for i in (1, 3, 5)]; b = [int(t[i:i + 2], 16) for i in (1, 3, 5)]
        return '#' + ''.join('%02x' % round(x + (y - x) * k) for x, y in zip(a, b))
    return dict(base=base, tip=mixh(base, '#ffffff', 0.30), groove=mixh(base, '#000000', 0.25), crown=mixh(base, '#ffffff', 0.15))

def coral(kind, V, N, E, vc=None):
    K = CORAL_KINDS[kind]; C = coral_colours(kind); Z = zones(V, N, E); k = CORAL_SAT
    if kind == 'table': k *= TABLE_SAT
    if K['tips'] == 'crown':   # mounds (_build_mound): crown -> side -> under, one gradient
        base = lin(C['base'], 1.25)
        if STYLE == 'nemo':   # round A1-6: ochre heads (hue ~101, C 39) missed v7c, whose warm accent is salmon (hue 68): toward peach-salmon
            base = mixl(base, lin('#e2876a', 1.25), 0.85)   # A1 interim: frame still 71/-5/36 at 0.5; water pulls a* ~-8, aim frame ~65/+10/32
        crown = sat(mixl(base, lin('#f3dccf' if STYLE == 'nemo' else '#f6e2b8'), 0.22), k * 1.15)   # nemo: pale pink-cream crowns (A1: cream-yellow tops 73/-4/26 off v7c, whose pale tones sit at b* 4-16)
        side = sat(mixl(base, lin('#5f9c9a'), 0.15), k * 1.05) * 0.80
        under = sat(mixl(base, lin('#2e5c64'), 0.50), k) * 0.60
        col = mix(smooth(Z['Up'], -0.15, 0.85), side, crown)
        col = mix(Z['Under'] * 0.9, col, under)
    else:
        base = sat(lin(C['base']), k); tip = sat(lin(TABLE_TIP if kind == 'table' else C.get('tip', C['base'])), k)
        if K['tips'] == 'rim': tipm = Z['Tip'] * 0.8
        else:
            hz = (V[:, 2] - V[:, 2].min()) / max(1e-6, np.ptp(V[:, 2]))
            tipm = np.maximum(smooth(hz, 0.62, 0.95), Z['Tip'] * 0.6)
        col = mix(tipm, base, tip)
        col = mix(Z['Under'], col, sat(lin(C['base'], K['under']), k))
    if vc is not None:   # the colony maker's own pattern kept as a value ratio around the base value
        bw = vc[:, :3] @ np.array([0.2126, 0.7152, 0.0722]); y = float(lin(C['base']) @ np.array([0.2126, 0.7152, 0.0722]))
        ratio = np.clip(bw / max(y, 1e-3), 0.25, 1.8)
        col = col * (1.0 + (ratio - 1.0) * K.get('vc', 1.0))[:, None]
    return col

def paint(kind, V, N, E, vc=None, z0=0.0):
    col = rock(V, N, E, z0) if kind == 'rock' else coral(kind, V, N, E, vc)
    return np.concatenate([np.clip(col, 0, 1), np.ones((len(V), 1))], 1)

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
