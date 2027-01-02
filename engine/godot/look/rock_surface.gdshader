// Rock surface 0.2.0 (Audit lagoon slice gaps thread, 28 Nov 2026; 0.2.0 lagoon surfaces thread, 11 Dec): dress pieces (rocks, corals) with the key frame's own material
// baked into maps (tools/lagoon_dress/bake_surfaces.py), lit exactly like look/seabed_surface.gdshader (same water physics, light
// net, fill and CORTAO; light() is the same code).
// 0.2.0: ONE colour source. The albedo is the piece's COLOR_0 (tools/lagoon_dress/kf_paint.py: the family's zones with the Godot art
// direction from the Fable critiques), as in seabed_surface; bake_bc (the raw Blender family) only with use_bake_bc = 1 for comparisons.
// AO and roughness come packed in one map (bake_orm: R = AO, G = roughness).
// What it adds over seabed_surface (which reads only the vertex colour):
//   - bake_n: the family's 10-30 cm form (mounds, lips, crevices at the v7c KF_ROCK_FORM 0.3) as a tangent normal map.
//   - bake_ao: Cycles AO within 0.5 m (the family's Hollow distance), into the fill only (the sun keeps its own shadow).
//   - near grain: the family's _detail port. The same world texture tiles (T_Rock_Reef_Turf/Crust, T_CoralD_<kind>), box projected
//     on object coordinates, as a luminance ratio around the tile's own mean times (0.7 + 0.6 height), plus a bump from the
//     height, faded by the family's Near curve (1 inside 0.5 m, 0.45 at the middle, 0 past near_end): no grain far away (style
//     guide bands: far = one value, close = real detail). Rocks mix turf on lit tops and crust on walls, as the family does.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
varying vec3 v_gap;   // "gap_dark": what a closed-in spot leaves of the sun (look/reef_light sun_in)
varying vec3 v_fr;   // the fill ratio ALBEDO carries; light() takes it back out
#include "res://look/port_view.gdshaderinc"   // aquarium/port windows: the per-vertex apparent position (sandbox thread 18 Dec)
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_under.gdshaderinc"

uniform sampler2D bake_bc : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bake_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bake_orm : hint_default_white, filter_linear_mipmap, repeat_disable;   // R = AO (0.5 m), G = roughness
uniform float ao_albedo_k = 0.0;    // 0 = AO only in the fill (today); style nemo 0.85
uniform float ao_albedo_pow = 1.6;
uniform float paint_k = 1.0;        // the stone's own paint, 1 = as painted. Less = the bare stone steps back and what grows on it shines (in the film stills bare rock has a sixteenth of the light of the corals on it)
uniform float paint_deep = 1.0;     // more than 1 = the darker, the fuller its colour: a pink stone goes to wine, a green one to moss, never to brown
uniform float paint_floor = 0.0;    // no part of the stone is painted darker than this (its strongest channel, linear): a hollow in the shade keeps its colour and never goes black
uniform float use_bake_bc = 0.0;
// a rock of the cast (tools/rock_cast), which may lie on any side: its map holds no colour, only R = how high on the living body (seam 0 .. crown 1), G = its tone, B = the share of the quiet kind. The colour is the
// place's (three shades of the ruling kind, three of its quiet kin) and the light follows the world's up, so what grows is always on top, whichever side that is
uniform sampler2D bake_rc : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float use_rc = 0.0; uniform float shade_form = 0.0;      // 1 = the soft light falls on every bump the sun falls on (a cave: most of it lies out of the sun); 0 = on the broad form alone
#ifdef MOSS      // what grows on a rock in a dim place (tools/reef/kit/cave_moss.py): a program of its own (scene_place.gd _mossy), so no other rock carries it. The fourth channel of the rock's own map: .5 = bare, above it turf, below it crust, the farther the thicker. Small stones lie any side up: moss_up is that value for whatever faces up
uniform float moss_k = 1.0; uniform float moss_up = 0.0; uniform float moss_high = 0.04; uniform float moss_fine = 1.0; uniform float moss_steep = 0.3; uniform sampler2D moss_map : filter_linear_mipmap, repeat_disable; uniform float moss_own = 0.0;      // 1 = this rock has a map of its own for it, as the fourth channel (tools/reef/kit/moss.py: the thin film that runs out from under raised moss)
const float MOSS_NEAR = 9.0, MOSS_MOST = 0.9;
uniform vec3 moss_turf = vec3(0.112, 0.104, 0.045); uniform vec3 moss_turf_deep = vec3(0.040, 0.040, 0.019);
const vec3 MOSS_CRUST = vec3(0.130, 0.069, 0.069), MOSS_CRUST_DEEP = vec3(0.060, 0.025, 0.027);
#endif
uniform sampler2D sand_map : filter_nearest, repeat_disable;      // the level's ground itself, its height at every place of its grid (scene_place.gd). Fitted to each stone by a slope and a curve, as it was first, it missed by up to 24 cm under a bed 9 m long, and the bed stood on a grey plinth
uniform vec4 sand_at = vec4(0.0);  // its corner x and z, the grid's width, 1 where it is known
uniform sampler2D bank_map : filter_linear, repeat_disable;       // how much higher the drawn sand lies than that grid: its ripples, and what has drifted against the rocks (tools/rock_cast/sand_bank.py .sand)
uniform vec4 bank_at = vec4(0.0);
uniform float blend_h = 0.0;        // m: the band in which rock runs into sand (our own mesh blend; Gary 27 Dec "can we use mesh blend"): full sand at the line, above it only in the rock's pits, on slopes farther up. 0 = only the thin dust. Needs bank_map: a band laid from the grid alone lies beside the line
uniform float blend_own = 1000.0;    // m: how wide a loose stone is at scale 1 (rubble): sand never climbs more than a tenth of it, or crumbs drown in it
uniform float dust_dark = 1.0;       // how light the drawn sand is right at this rock's foot: below 0 = as bank_map says for the place (sand_bank.py `dark`); one number for a whole rock turned the sand on a low foot grey
uniform float under_k = 0.0;         // how much darker the underside of a rock is where it comes down to the sand: little light gets in there, and without it a foot looks set on a table
uniform float calm_k = 0.0;          // how far the fine relief goes back in calm places a few metres wide: pits all over a big rock, evenly, look hammered
uniform float fresh_k = 0.0;         // 1 = the whole stone broke off lately: pale, bare (rock_fall.py: a young fall)
uniform float dust_shade : hint_range(0.0, 1.0) = 0.0;      // how much of the rock's own broad shade the sand on it takes: 0 = as in the calm garden today, 0.8 = no pale rag of sand between two knobs (adapters/godot/scene_place.gd)
uniform vec3 dust_c : source_color = vec3(0.74, 0.79, 0.66);      // measured against the sand beside it, a shade darker: as bright as the sand it still drew a pale line round every stone
uniform float dust_slope = 1.0;    // the sun sees this ground's slopes so many times steeper (ground_surface.gdshader slope_k): the dust on a hillside must be lit as the sand beside it, or it stands there as a white rim
uniform float dust_k = 0.92;       // how closed it is; thin where real sand has drifted against the rock (scene_place.gd): a closed coat on a rock's own steep foot is a pale skirt with a hard edge, whatever its colour (27 Dec)
uniform float dust_h = 0.022;     // m over the sand that wear its dust, more on what faces up and in its hollows (at .05 whole low slabs went pale, like a plaster cast: seen by the red fans, 27 Dec)
uniform float life_shade : hint_range(0.0, 1.0) = 1.0;      // how much of its own shade is painted on it (what faces down or lies in a hollow: down to .4 of its colour, and always the quiet kind). Right for a stone she looks down on; under a roof that she swims below, where the water's own light is counted, it made the shade twice: black
uniform vec3 life_crown : source_color; uniform vec3 life_body : source_color; uniform vec3 life_seam : source_color;
uniform vec3 calm_crown : source_color; uniform vec3 calm_body : source_color; uniform vec3 calm_seam : source_color;
uniform sampler2D det_a_bc : filter_linear_mipmap_anisotropic, repeat_enable;    // tops (rock: turf) / the coral's own tile
uniform sampler2D det_a_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D det_b_bc : filter_linear_mipmap_anisotropic, repeat_enable;    // walls (rock: crust); coral: same as a
uniform sampler2D det_b_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile_a = 0.30;      // m per tile (kf_family TILE_M)
uniform float tile_b = 0.30;
uniform float mean_a = 0.432;     // the tile BC's own mean luminance (kf_family TEX_MEAN: turf 0.432, crust 0.462, coral 0.500)
uniform float mean_b = 0.462;
uniform float amount = 0.9;       // kf_family _detail amount (rock 0.9, coral 0.6)
uniform float grain_shade_k = 0.0;   // 1 = the wall tile also in creases and under lips, by the baked AO (grown rocks, tools/reef_rock)
uniform float top_mix = 1.0;      // 1 = rock (tile a on lit tops, b on walls), 0 = one tile everywhere
uniform vec2 near_start_end = vec2(0.5, 6.0);   // v7c near0, near1
uniform float near_mid_value = 0.45;
uniform vec2 grain_px = vec2(150.0, 300.0);   // px per tile where the grain fades in (features ~3 -> ~6 px)
// a wall too big for maps of its own (blockout_level.gd _ledges): one tile of thin beds, joints, cracks and crusts on its sides (tools/blockout/ledge_stone.py), the grown crust plates on its tops
uniform sampler2D wide_c : filter_linear_mipmap_anisotropic, repeat_enable;    // paint as a factor round 0.5; alpha = how open
uniform sampler2D wide_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wide_top : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float hue_k = 1.0;        // how strongly a wall's own colours (ochre, plum, slate) stand apart: 1 = as painted; more where blue water greys them (a level's "ledges": "hue")
uniform float wide_k = 0.0;       // 0 = off
uniform float wide_paint = 2.0;   // brings the tile, a factor round 0.5, back to 1; less = darker stone (a level's "ledges": "tone", 1 = as painted)
uniform float wide_tile = 5.0;
uniform float wide_top_tile = 2.2;
uniform float wide_bump = 1.0;
uniform float wide_pits : hint_range(0.0, 1.0) = 1.0;      // how dark the tile's pits lie in it (a level's "stones": "pits"): 1 = as on the canyon's walls, less = calmer stone
uniform float wide_top_own = 0.0;   // 1 = the tops wear the same tile as the sides (a level's "ledges": "other"): its paint in full and its relief too. Without it every ledge lay smooth and smeared under the light (25 Dec)
uniform float wide_one = 4.0;   // how surely one of the tile's three directions wins on a slope: at 4 two lie over each other half transparent over most slopes, and every pit has a slanted ghost (streaks: every blind judge, 25 Dec); at 16 only along a narrow border ("ledges": "other": "one")
// another rock pushed into this one (tools/rock_cast/rock_field.py, scene_place.gd): how far away its skin is. Within mate_h of it both lean to the same light and the same colour, so no line shows where they meet
uniform sampler3D mate_map : filter_linear, repeat_disable;
uniform mat4 mate_xf;              // from the world into its block, 0 .. 1
uniform float mate_reach = 0.0;    // m at the block's 0 and 1 (0 = no such rock)
uniform float mate_h = 0.55;       // m
uniform vec4 scar[6];               // where a block broke off this rock (world, its size in w): tools/rock_cast/rock_fall.py "scars"
uniform int scar_n = 0;
#ifdef WIDE_HOLES
uniform float wide_holes = 0.024;      // m: how deep the tile's alpha goes (stone_eaten.py DEEP)
const float HOLES_M = 5.0;      // past here a hole is a few pixels wide and its paint alone does
#endif
uniform float wide_top_soft = 1.0;   // how many times wider the tops read their tile: at 1 as sharp as the sides; more = calmer tops ("ledges": "other": "top_soft")
uniform float bump_m = 0.012;     // kf_family _finish near bump distance
uniform float bump_k = 0.9;       // and strength
uniform float normal_k = 1.0;     // baked form normal strength (1 = as baked)
uniform float roughness_base : hint_range(0.0, 1.0) = 0.85;
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;

#include "res://look/sediment_skirt.gdshaderinc"
#include "res://look/style_light.gdshaderinc"
#ifdef CRUST      // what grows on this rock runs out over it: a program of its own (blockout_level.gd _crust), so no other rock carries it
#include "res://look/coral_tree_noise.gdshaderinc"
#include "res://look/crust.gdshaderinc"
uniform float glow_nits = 0.0;    // the crust's own light at night, as of the corals it belongs to (adapters/godot/coral_forest.gd)
#define IS_CORAL (water_fill_ao > 0.5 && v_gap.x > 1.5)      // (v_gap 2: fragment() says that this is crust, and light() lights it as the coral's own skin)
#else
#define IS_CORAL false
#endif
#ifdef WET      // a rock that stands out of the sea (adapters/godot/wet_body.gd): each wave leaves a sheet of water on it that runs off, and the stone dries behind it
#include "res://look/sky_dome.gdshaderinc"
#include "res://look/rock_sheet.gdshaderinc"
#define WET_WASH
#include "res://look/wet.gdshaderinc"
#endif
varying vec3 wpos;
varying vec3 wnorm;
varying vec3 opos;
varying vec3 onorm;
#ifdef WET
varying vec3 v_slide; varying float v_shine;      // how much water lies on the stone here: light() gives it the sun's sparkle
#endif

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	opos = VERTEX; onorm = NORMAL;
	PORT_VIEW(wpos);   // seen through a window from air: drawn where the bent light shows it (look/port_view.gdshaderinc)
}

// box projection (kf_family: projection BOX, blend 0.3): three reads weighted by the object normal.
// 0.2.0: textureGrad with derivatives taken in uniform control flow (the caller computes them before any branch). Plain texture()
// inside the near/weight branches had undefined derivatives, so the GPU read mip 0 of a 0.25 m tile: a stipple/moire on the brain
// coral and the rock at 1-3 m (11 Dec close-ups).
vec3 box_read(sampler2D bc, sampler2D orm, vec3 p, vec3 n, float tile, vec3 dpx, vec3 dpy) {
	vec3 w = pow(max(abs(n), vec3(1e-4)), vec3(4.0)); w /= (w.x + w.y + w.z);
	vec3 q = p / tile; vec3 gx = dpx / tile, gy = dpy / tile;
	// z: the height for the screen-space bump, read 2 mips coarser (gradients x4): its dFdx/dFdy step per 2x2 pixel quad, so a height
	// that still varies inside 4 px turns into a blocky moire (11 Dec brain close-up); smooth over 4 px it bumps cleanly.
	vec3 gx4 = gx * 4.0, gy4 = gy * 4.0;
	float l = 0.0, h = 0.0, hb = 0.0;
	if (w.x > 0.01) { l += w.x * dot(textureGrad(bc, q.yz, gx.yz, gy.yz).rgb, vec3(0.2126, 0.7152, 0.0722)); h += w.x * textureGrad(orm, q.yz, gx.yz, gy.yz).b; hb += w.x * textureGrad(orm, q.yz, gx4.yz, gy4.yz).b; }
	if (w.y > 0.01) { l += w.y * dot(textureGrad(bc, q.xz, gx.xz, gy.xz).rgb, vec3(0.2126, 0.7152, 0.0722)); h += w.y * textureGrad(orm, q.xz, gx.xz, gy.xz).b; hb += w.y * textureGrad(orm, q.xz, gx4.xz, gy4.xz).b; }
	if (w.z > 0.01) { l += w.z * dot(textureGrad(bc, q.xy, gx.xy, gy.xy).rgb, vec3(0.2126, 0.7152, 0.0722)); h += w.z * textureGrad(orm, q.xy, gx.xy, gy.xy).b; hb += w.z * textureGrad(orm, q.xy, gx4.xy, gy4.xy).b; }
	return vec3(l, h, hb);
}

float near_curve(float d) {   // kf_family _near4 with a 2-tuple: 1 to near0, near_mid_value at the middle, 0 at near1
	float a = near_start_end.x, b = near_start_end.y, m = 0.5 * (a + b);
	if (d <= a) return 1.0;
	if (d <= m) return mix(1.0, near_mid_value, smoothstep(a, m, d));
	return mix(near_mid_value, 0.0, smoothstep(m, b, d));
}

vec4 mate(vec3 p) {      // xyz: the way out of the other rock here; w: how much this skin leans to it, .5 where they meet
	if (mate_reach <= 0.0) return vec4(0.0);
	vec3 u = (mate_xf * vec4(p, 1.0)).xyz; if (any(lessThan(u, vec3(0.0))) || any(greaterThan(u, vec3(1.0)))) return vec4(0.0);
	float d = (texture(mate_map, u).r * 2.0 - 1.0) * mate_reach, h = mate_h * (0.7 + 0.6 * skirt_field(p.xz * 1.3 + p.yy)); if (d > h) return vec4(0.0);
	vec3 e = 1.0 / vec3(textureSize(mate_map, 0)), g = vec3(texture(mate_map, u + vec3(e.x, 0, 0)).r - texture(mate_map, u - vec3(e.x, 0, 0)).r, texture(mate_map, u + vec3(0, e.y, 0)).r - texture(mate_map, u - vec3(0, e.y, 0)).r, texture(mate_map, u + vec3(0, 0, e.z)).r - texture(mate_map, u - vec3(0, 0, e.z)).r) / e;
	return vec4(normalize(transpose(mat3(mate_xf)) * g + vec3(0.0, 1e-5, 0.0)), 0.5 * (1.0 - smoothstep(0.0, h, max(d, 0.0))));
}

float fresh(vec3 p) {      // 1 = rock that saw the water only lately: nothing has settled on it yet. Its edge is broken, not round
	float f = 0.0;
	for (int i = 0; i < scar_n; i++) { vec3 q = p - scar[i].xyz; float l = length(q) / scar[i].w; if (l < 1.5) f = max(f, 1.0 - smoothstep(0.86, 1.0, l * (0.72 + 0.35 * skirt_field(q.xz / scar[i].w * 1.7 + q.yy * 1.3 + float(i)) + 0.30 * skirt_field(p.zx * 5.3 + p.yy * 4.1)))); }
	return f;
}

vec3 life(vec3 rc, float open, float up) {      // tools/reef_rock/cover.py paint(), with the world's up in it
	float sky = open * smoothstep(-0.75, 0.55, up); float quiet = clamp(rc.b + 0.85 * life_shade * (1.0 - smoothstep(-0.30, 0.25, up)), 0.0, 1.0);
	vec3 crown = mix(life_crown, calm_crown, quiet), body = mix(life_body, calm_body, quiet), seam = mix(life_seam, calm_seam, quiet);
	vec3 c = mix(mix(seam, body, smoothstep(-0.10, 0.40, rc.r)), crown, smoothstep(0.40, 1.0, rc.r) * (0.45 + 0.55 * smoothstep(0.25, 0.65, sky)));
	return c * (1.0 + 0.30 * (2.0 * rc.g - 1.0)) * mix(1.0, 0.40 + 0.60 * smoothstep(0.02, 0.45, sky), life_shade);
}
vec3 sand_here(vec2 p) {      // the sand's height, and how it rises to x and to z
	vec2 q = clamp((p - sand_at.xy) / sand_at.z, vec2(0.0), vec2(textureSize(sand_map, 0)) - 1.001); ivec2 i = ivec2(q); vec2 f = q - vec2(i);
	float a = texelFetch(sand_map, i, 0).r, b = texelFetch(sand_map, i + ivec2(1, 0), 0).r, c = texelFetch(sand_map, i + ivec2(0, 1), 0).r, d = texelFetch(sand_map, i + ivec2(1, 1), 0).r;
	vec3 g = vec3(mix(mix(a, b, f.x), mix(c, d, f.x), f.y), mix(b - a, d - c, f.y) / sand_at.z, mix(c - a, d - b, f.x) / sand_at.z);
	if (bank_at.w > 0.0) { vec2 e = 1.0 / vec2(textureSize(bank_map, 0)), u = ((p - bank_at.xy) / bank_at.z + 0.5) * e; float r = texture(bank_map, u).r; g += vec3(r, vec2(texture(bank_map, u + vec2(e.x, 0.0)).r - r, texture(bank_map, u + vec2(0.0, e.y)).r - r) / bank_at.z); }
	return g;
}

float dust(vec3 p, float sand, float up, float high, float fine, float band) {      // how much of the skin here is sand: it lies on the lowest hand's breadth, thicker on what faces up; right at the line it is the sand's own colour, so no edge is drawn there. Next to nothing stays on a wall: at half its height a tall stone stood in a thin white line
	float t = dust_h * (0.45 + 1.1 * skirt_field(p.xz * 2.3)) * mix(0.15, 1.6, smoothstep(0.1, 0.9, up)) * mix(1.7, 0.7, high);
	float d = dust_k * (1.0 - smoothstep(0.15 * t, t, p.y - sand));
	if (band <= 0.0 || p.y - sand > 2.5 * band) return d;
	float w = 1.6 * band * smoothstep(0.15, 0.85, up) + 0.001;      // as high as sand can lie: a veil on what slopes, nothing on a wall, where a clean line is right (the edge once wandered by patches of 30 cm on walls too, and every line of sand looked torn)
	float full = 1.0 - (p.y - sand) / w - 0.35 * (skirt_field(p.xz * 0.9) - 0.5), stone = 0.12 + 0.45 * high + 0.9 * (fine - 0.5);      // sand fills the rock's pits from below, and what stands out of it is bare: each place is sand or rock. Half of each, it was a grey ghost of the rock (27 Dec)
	return smoothstep(-0.11, 0.11, 1.25 * full - 0.06 - stone);
}

vec3 sand_up(vec2 g) {      // the way the sand faces at a stone's foot, as the sun sees it
	g *= dust_slope * water_sand_slope; g *= min(1.0, 1.6 / max(length(g), 0.001)); return normalize(vec3(-g.x, 1.0, -g.y));      // (the sand, too, is never darker than .45 of a flat floor)
}

#ifdef MOSS
// The moss's tufts, a pattern with no direction of its own: skirt_field read at a slant (height added to x and z) never changed along that slant, and every steep rock wore long streaks (First Cave, 1 Jan 2027)
float moss_field(vec3 p) { return 0.5 + 0.18 * (sin(p.x * 3.1 + 1.7 * sin(p.y * 2.3)) + sin(p.y * 4.3 + 1.3 * sin(p.z * 3.7)) + sin(p.z * 3.7 + 1.5 * sin(p.x * 2.9))); }
#endif
void fragment() {
	vec4 other = mate(wpos); vec4 rc_own = texture(bake_rc, UV); vec3 rc0 = rc_own.rgb; float open0 = texture(bake_orm, UV).b, up0 = wnorm.y;
	if (other.w > 0.0) {      // the colour both wear at the line comes from the place, not from either rock's map
		float a = skirt_field(wpos.xz * 1.9 + wpos.yy * 1.3), b = skirt_field(wpos.zx * 4.7 - wpos.yy * 3.1); rc0 = mix(rc0, vec3(0.15 + 0.35 * a + 0.25 * b, 0.35 + 0.3 * b, rc0.b), 1.8 * other.w); open0 = mix(open0, 0.45, 1.8 * other.w); vec3 m = normalize(mix(wnorm, other.xyz, other.w)); up0 = m.y; NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(other.xyz, 0.0)).xyz, other.w));
	}
	float raw = max(scar_n > 0 ? 0.8 * fresh(wpos) : 0.0, fresh_k); vec3 made = texture(bake_rc, UV).rgb;
	vec3 alb = use_rc > 0.5 ? life(rc0, open0, up0) : use_bake_bc > 0.5 ? texture(bake_bc, UV).rgb : COLOR.rgb;
	float d = length(wpos - CAMERA_POSITION_WORLD);
	float nk = near_curve(d) * amount;
	vec3 opx = dFdx(opos), opy = dFdy(opos);   // uniform control flow: valid derivatives for the tiles' mips
	vec3 dpx = dFdx(VERTEX), dpy = dFdy(VERTEX);
	// Grain only where its own features read (R10 "noise is not detail", critique 11 Dec): a tile holds ~50 features, so below
	// ~300 px per tile they are under ~6 px and turn into a fine stripe/stipple (brain coral at 1.2 m: ~150 px per tile, 3 px stripes).
	float px_m = max(length(opx), length(opy));
	float tile_px = min(tile_a, top_mix > 0.5 ? tile_b : tile_a) / max(px_m, 1e-6);
	nk *= smoothstep(grain_px.x, grain_px.y, tile_px);
#ifdef MOSS
	float tile_h = 0.5;      // the tile's own height here: what grows takes its fine grain from it
#endif
	if (nk > 0.002) {
		vec3 n = normalize(onorm);
		vec3 la = box_read(det_a_bc, det_a_orm, opos, n, tile_a, opx, opy);
		vec3 lb = top_mix > 0.5 ? box_read(det_b_bc, det_b_orm, opos, n, tile_b, opx, opy) : la;
		float topm = smoothstep(0.35, 0.80, wnorm.y) * top_mix + (1.0 - top_mix);
		topm *= mix(1.0, smoothstep(0.45, 0.80, texture(bake_orm, UV).r), grain_shade_k);
		float ra = la.x / mean_a * (0.70 + 0.60 * la.y), rb = lb.x / mean_b * (0.70 + 0.60 * lb.y);
		float ratio = mix(rb, ra, topm);
		alb *= 1.0 + (ratio - 1.0) * nk;
		// near bump from the tiles' height (surface gradient, Mikkelsen 2020): kf_family _finish bump_near
		float h = (mix(lb.z, la.z, topm) - 0.5) * nk * bump_m * bump_k;
#ifdef MOSS
		tile_h = mix(0.5, mix(lb.z, la.z, topm), min(nk, 1.0));
#endif
		vec3 r1 = cross(dpy, NORMAL), r2 = cross(NORMAL, dpx);
		float det = dot(dpx, r1);
		vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
		NORMAL = normalize(abs(det) * NORMAL - grad);
	}
	vec3 wn = wnorm; float wide_ao = 1.0, grit = 1.0;
	if (wide_k > 0.0) {
		vec3 n0 = normalize(onorm); vec3 w = pow(max(abs(n0), vec3(1e-4)), vec3(wide_one)); w /= w.x + w.y + w.z; vec3 q = opos + 0.12 * sin(opos.yzx * 0.7); q.y = -q.y; vec3 gx = vec3(opx.x, -opx.y, opx.z), gy = vec3(opy.x, -opy.y, opy.z); float T = wide_tile, P = wide_top_tile, F = P / wide_top_soft, S = T / mix(1.0, wide_top_soft, wide_top_own * smoothstep(0.3, 0.7, n0.y));
#ifdef WIDE_HOLES      // the tile's pits as real holes: the line of sight goes down into them to their own floor, so the near lip hides the foot and the far wall shows (blockout_level "holes"; its wide_c keeps in alpha how high the stone stands)
		if (d < HOLES_M) {
			vec3 nq = vec3(n0.x, -n0.y, n0.z), v = transpose(mat3(MODEL_MATRIX)) * (wpos - CAMERA_POSITION_WORLD) / max(d, 1e-4); v.y = -v.y; vec3 go = v / max(-dot(v, nq), 0.3) + nq; float full = wide_holes * smoothstep(HOLES_M, 0.6 * HOLES_M, d), at = 0.0, was = 0.0;
			for (int i = 1; i <= 8; i++) {
				float to = full * float(i) / 8.0; vec3 p = q + go * to; vec2 uv = w.x > max(w.y, w.z) ? p.zy / T : w.z > w.y ? p.xy / T + 0.37 : p.xz / P; float deep = (1.0 - textureLod(wide_c, uv, log2(max(px_m * float(textureSize(wide_c, 0).x) / T, 1.0))).a) * full;
				if (deep <= to) { float a0 = was, b0 = to - deep; at += full / 8.0 * a0 / max(a0 + b0, 1e-6); break; }
				at = to; was = deep - to;
			}
			q += go * at;
		}
#endif
		vec4 c = w.x * textureGrad(wide_c, q.zy / T, gx.zy / S, gy.zy / S) + w.z * textureGrad(wide_c, q.xy / T + 0.37, gx.xy / S, gy.xy / S) + w.y * (wide_top_own > 0.5 ? textureGrad(wide_c, q.xz / P, gx.xz / F, gy.xz / F) : vec4(vec3(pow(textureGrad(wide_top, q.xz / P, gx.xz / P, gy.xz / P).r / 0.5, 2.2) * 0.5), 1.0));
		vec2 a = textureGrad(wide_n, q.zy / T, gx.zy / S, gy.zy / S).xy * 2.0 - 1.0, b = textureGrad(wide_n, q.xy / T + 0.37, gx.xy / S, gy.xy / S).xy * 2.0 - 1.0;
		vec2 u = wide_top_own > 0.5 ? textureGrad(wide_n, q.xz / P, gx.xz / F, gy.xz / F).xy * 2.0 - 1.0 : vec2(0.0);
		wn = normalize(mat3(MODEL_MATRIX) * (n0 + wide_bump * (w.x * vec3(0.0, a.y, a.x) + w.z * vec3(b.x, b.y, 0.0) + w.y * vec3(u.x, 0.0, -u.y)))); alb *= mix(vec3(0.5), c.rgb, wide_pits) * wide_paint; grit = 2.0 * dot(c.rgb, vec3(0.3, 0.55, 0.15)); alb = max(mix(vec3(dot(alb, vec3(0.3, 0.55, 0.15))), alb, hue_k), vec3(0.01)); wide_ao = mix(1.0, c.a, wide_pits); NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
#ifdef WIDE_HOLES
		wide_ao = 1.0;      // (its alpha is a height; what a hole sees of the light is in its paint)
#endif
	}
	// crevice colour (style A round 6: 'clay / airbrushed' at 8-20 m is crevice value, not normals): the baked 0.5 m AO darkens the
	// paint itself in the vertical slots and under overhangs (silt, shade-loving growth), strongly enough to survive the haze
	float ao_c = texture(bake_orm, UV).r;
	alb *= mix(1.0, pow(clamp(ao_c, 1e-4, 1.0), ao_albedo_pow), ao_albedo_k);
	alb = paint_k * pow(max(alb, vec3(1e-4)), vec3(paint_deep));      // (never of nought: seabed_surface.gdshader PAINT_LEAST)
	alb *= clamp(paint_floor / max(max(alb.r, max(alb.g, alb.b)), 0.004), 1.0, 6.0);
#ifdef MOSS
	{
		float ma = moss_up > 0.0 ? mix(0.5, moss_up, smoothstep(0.05, 0.65, up0) * smoothstep(0.26, 0.62, 0.55 * skirt_field(wpos.xz * 1.7 + wpos.yy) + 0.20 * skirt_field(wpos.xz * 7.0 + wpos.yy * 5.0) + 0.25 * rc0.g)) : moss_own > 0.5 ? texture(moss_map, UV).r : rc_own.a;
		float thick = abs(2.0 * ma - 1.0), turf = step(0.5, ma), near = turf * smoothstep(MOSS_NEAR, 0.5 * MOSS_NEAR, d);
		// close by it stands up from the stone: soft cushions, fine tufts on them, and a rounded edge. Nothing of it is reckoned farther off
		float tuft = 0.5; vec3 mx = dFdx(wpos), my = dFdy(wpos); float pm = moss_fine * (1.0 + 2.0 * shade_form) * sqrt(max(dot(mx, mx), dot(my, my)));      // how much rock one dot of the picture covers, metres (three times as careful where the soft light falls on the tufts too: in it the finest looked woven)
		// each size of tuft leaves before a dot is as wide as half of it: finer than that the slope between two dots is chance, and the sunny side broke into light and dark dots (2 Jan 2027)
		if (near > 0.0 && thick > 0.02) { vec3 q = wpos * 11.0, fit = 1.0 - smoothstep(vec3(0.5), vec3(1.8), pm * vec3(60.0, 230.0, 700.0)); tuft = 0.5 + 0.35 * fit.x * (moss_field(q) - 0.5); if (fit.y > 0.0) tuft += 0.45 * fit.y * (moss_field(q.yzx * 3.7 + 2.1 * moss_field(q * 1.9)) - 0.5) + 1.6 * fit.y * (tile_h - 0.5); if (fit.z > 0.0) tuft += 0.35 * fit.z * (moss_field(q * 9.3 + 3.0 * moss_field(q.zxy * 5.1)) - 0.5); }
		float has = smoothstep(0.04, 0.75, thick + 0.5 * near * (tuft - 0.5) * smoothstep(0.02, 0.2, thick)), tone = clamp(0.5 + 1.6 * (rc0.g - 0.5) + 0.5 * (rc0.r - 0.4) + (1.7 - 0.8 * near) * (thick - 0.76) + 0.9 * near * (tuft - 0.5), 0.0, 1.0);
		if (near > 0.0) { float h = moss_high * near * smoothstep(0.0, 0.6, has) * (0.5 + 0.5 * thick + 0.8 * (tuft - 0.5)); vec3 r1 = cross(dpy, NORMAL), r2 = cross(NORMAL, dpx); float det = dot(dpx, r1); vec3 lean = dFdx(h) * r1 + dFdy(h) * r2; lean /= sqrt(1.0 + shade_form * dot(lean, lean) / max(moss_steep * moss_steep * det * det, 1e-20)); NORMAL = normalize(abs(det) * NORMAL - sign(det) * lean);      // where thin moss ends its edge is a cliff finer than a dot, read two dots at a time: in the soft light it stood there as small stairs. No steeper than moss_steep
		 }
		alb *= 1.0 - 0.22 * near * smoothstep(0.0, 0.30, thick) * (1.0 - has);      // the stone right beside it lies in its shade
		alb = mix(alb, mix(mix(MOSS_CRUST_DEEP, MOSS_CRUST, tone), mix(moss_turf_deep, moss_turf, tone), turf) * mix(0.55, 1.0, ao_c), moss_k * MOSS_MOST * has);
	}
#endif
#ifdef CRUST
	float grown = 0.0;
	if (crust_k > 0.0) {      // what grows on this rock runs out over it (look/crust.gdshaderinc), in the paint, the warts and the light of look/giant_coral.gdshaderinc
		float px = 2.0 * d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y); vec3 gn = normalize(wnorm); Crust c = crust_here(wpos, gn, 0.7 * px, wide_ao);
		if (c.line > 0.0) {
			grown = c.on; vec3 stain = crust_tone(c.paint, 0.45); c.paint = crust_tone(c.paint, mix(0.42, 0.8 * CRUST_LINE, clamp(c.in_m / 0.05, 0.0, 1.0))); vec3 film = stain * dot(alb, vec3(0.3, 0.55, 0.15)) / max(dot(stain, vec3(0.3, 0.55, 0.15)), 0.02); alb = mix(alb, film, (1.0 - grown) * 0.40 * c.film); alb *= 1.0 - 0.32 * (1.0 - grown) * exp(min(c.in_m, 0.0) / 0.022) * clamp(0.03 / px, 0.0, 1.0); float thick = grown * (1.0 - exp(-max(c.in_m, 0.0) / 0.035)); wn = normalize(mix(wn, gn, 0.55 * thick) + c.lean);      // before the crust a film of its colour on the bare stone, in patches; it ends nowhere in one line
			if (grown > 0.0) {
				float wart = 1.0 - smoothstep(0.25, 0.7, px / 0.022), bead = 1.0 - smoothstep(0.20, 0.55, px / 0.009); vec3 pale = mix(c.paint, dot(c.paint, vec3(0.3, 0.5, 0.2)) * 0.5 + vec3(0.55, 0.44, 0.374), 0.5), flesh = c.paint * 0.80 * (1.0 + 0.3 * (ct_noise(wpos * 3.4).x - 0.5)) * mix(clamp(grit, 0.45, 1.5), 1.0, 0.65 * thick); flesh = mix(flesh, film, 0.55 * (1.0 - thick / max(grown, 0.01)));      // thin at its edge: the stone's grain and pits show through it
				vec4 q = warts(wpos, 0.034, 0.95); wn = normalize(wn - (q.yzw - gn * dot(q.yzw, gn)) * 0.17 * wart * grown); flesh *= 1.0 + wart * (0.30 * q.x - 0.12);
				if (bead > 0.0) { q = warts(wpos + 3.7, 0.0135, 0.8); wn = normalize(wn - (q.yzw - gn * dot(q.yzw, gn)) * 0.3 * bead * grown); flesh *= 1.0 + bead * (0.85 * smoothstep(0.0, 0.5, q.x) - 0.42 - 0.55 * smoothstep(0.86, 0.97, q.x)); }
				float many = 0.50 * thick * smoothstep(0.40, 0.90, c.line), R = 0.35 * 0.044, seen = 1.0 - smoothstep(0.30, 0.90, px / R), ring = 0.0; vec3 A = normalize(cross(gn, abs(gn.y) < 0.8 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))), B = cross(gn, A); vec4 f = vec4(0.0); if (seen > 0.0 && many > 0.0) f = open_polyps(wpos, gn, A, B, many, 0.044, ring);
				flesh *= 1.0 - 0.45 * ring * seen * (1.0 - f.x); flesh = mix(flesh, pale, mix(0.26 * many, f.x, seen)); flesh *= 1.0 - 0.55 * f.y * seen; wn = normalize(wn + (A * f.z + B * f.w) * 0.65 * seen);      // the flowers thin out over it
				flesh = mix(flesh, pale, 0.08 * smoothstep(0.40, 0.70, ct_noise(wpos * 9.0 + 1.0).x) * exp(-max(c.in_m, 0.0) / 0.020) * clamp(0.012 / px, 0.0, 1.0)); float nv = clamp(dot(gn, normalize(CAMERA_POSITION_WORLD - wpos)), 0.3, 1.0); flesh = mix(flesh, mix(c.paint, pale, 0.45) * 1.05, 0.55 * (1.0 - exp(-(1.0 - exp(-0.1 / (nv * nv * nv))) / 0.55)) * (1.0 - c.worn)); alb = mix(alb, flesh, grown); wide_ao = mix(wide_ao, 1.0, 0.8 * grown);      // (its growing edge is the palest; over it the coat of fine hairs, as on the wood)
			}
			NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
		}
	}
#endif
	float df = 0.0; vec3 lies = vec3(0.0, 1.0, 0.0), rc = texture(bake_rc, UV).rgb;
	if (raw > 0.0) alb = mix(alb, dust_c * vec3(0.56, 0.49, 0.40) * (0.70 + 0.60 * made.g) * (0.55 + 0.45 * smoothstep(0.1, 0.6, open0)), raw);      // reef sand is this rock ground down, so a fresh break has the sand's colour, half as light (at .72 a break in the sun was a white blob) and warmer (greyed, the stones no longer belonged to the brown rock beside them), bare of all that settles on old rock
	if (use_rc > 0.5 && sand_at.w > 0.0) { vec3 g = sand_here(wpos.xz); float own = length(dFdx(wpos)) / max(length(dFdx(opos)), 1e-7), band = min(blend_h, 0.10 * blend_own * own);      // (how big this very stone is drawn, and its band of sand; read off here, not handed over by the vertex: a Mac allows 31 values between the two and this program was full)
		if (band > 0.0) alb *= 1.0 - under_k * (1.0 - smoothstep(0.0, min(0.55, 0.35 * blend_own * own), wpos.y - g.x)) * smoothstep(0.30, -0.40, wnorm.y); df = dust(wpos, g.x, wnorm.y, rc.r, rc.g, band); if (df > 0.0) lies = sand_up(g.yz); alb = mix(alb, dust_c * (band > 0.0 ? mix(dust_dark < 0.0 ? texture(bank_map, ((wpos.xz - bank_at.xy) / bank_at.z + 0.5) / vec2(textureSize(bank_map, 0))).g : dust_dark, 1.0, smoothstep(0.0, 2.5 * band, wpos.y - g.x)) * mix(1.0, texture(bake_orm, UV, 4.0).r, dust_shade) : 1.0), df); }      // (sand between two knobs gets as little sky as the rock there, read broadly so that no pit shows through it: lit as open sand it was a pale rag, 27 Dec.)      // (the sand right beside a rock lies in its shade, sand_bank.py `dark`: sand on the rock starts as dark, or a pale thread runs along the line)
	float jf = join_f(wpos);
	alb = mix(alb, skirt_c, jf); jf = max(jf, 0.85 * df);      // under sand no pit of the rock shows, in relief or in shade
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(lies, 0.0)).xyz, max(jf * 0.85, df)));
#ifdef WET
	v_shine = 0.0; v_slide = vec3(0.0); vec3 wet_e = vec3(0.0); float above_ = wet_over(wpos, INV_VIEW_MATRIX[3].xyz);
	if (above_ > 0.0) {
		mat3 m_ = mat3(MODEL_MATRIX); float one_ = length(m_[0]); vec3 up_ = normalize(vec3(0.0, 1.0, 0.0) * m_); float px_ = d * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y) / max(sqrt(clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 0.35);
		vec3 p_ = opos * one_, no_ = normalize(onorm), w_ = wet_here(p_, no_), v_ = normalize(CAMERA_POSITION_WORLD - wpos), rn_ = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 climb_ = rock_sheet(wpos, rn_); w_ = max(w_, vec3(climb_.y, climb_.y, climb_.y));      // (a wave that has climbed it: the pool's own water, sharper than the cells)
		float held_ = smoothstep(0.12, 0.62, w_.x + 0.40 * (wet_n(vec2(p_.x + 0.6 * p_.y, p_.z - 0.5 * p_.y) / 0.13) - 0.5) * (1.0 - w_.x)) * above_;      // (the stone drinks unevenly: its wet edge is soft and no line)
		float gloss_ = max(max(0.30 * held_, 0.85 * smoothstep(0.15, 0.9, w_.y)), smoothstep(0.05, 0.45, w_.z)) * above_, run_ = wet_stream(p_, no_, up_, 0.45 * smoothstep(0.2, 1.0, w_.y) * (1.0 - w_.z), 0.5, px_) * smoothstep(0.0, 0.06, wpos.y - wet_sea_y(wpos)), line_ = smoothstep(0.0, 0.06, wpos.y - wet_sea_y(wpos)), white_ = wet_stream(p_, no_, up_, max(w_.z, 0.62 * smoothstep(0.25, 1.1, w_.y) * (1.0 - rain_k.x)), smoothstep(0.85, 0.35, texture(bake_orm, UV).r), px_) * line_; white_ = mix(white_, 0.0, step(0.5, wash_at.w)); white_ = max(white_, climb_.x * 1.6);      // (a drying stone loses its shine long before its dark)
		alb = mix(alb, alb * (0.24 + 0.05 * rain_k.x + 0.36 * alb), held_);      // (wet stone is a third as bright: Lekner & Dorf 1988)
		alb = mix(alb, vec3(0.80, 0.84, 0.86), 0.52 * white_); v_shine = gloss_ * (1.0 - white_);
		vec2 pit_ = (texture(bake_n, UV).xy * 2.0 - 1.0) * normal_k * (1.0 - 0.35 * gloss_); vec4 f_ = wet_film(p_, no_, up_, max(w_.z, 0.5 * smoothstep(0.2, 1.0, w_.y)), px_); vec3 slide_ = m_ * f_.rgb / one_; v_slide = (VIEW_MATRIX * vec4(slide_ * 0.5, 0.0)).xyz;      // (the water on it runs: its shine slides down)
		vec3 fn_ = normalize(rn_ + slide_ * 0.5 + (INV_VIEW_MATRIX * vec4(TANGENT * pit_.x + BINORMAL * pit_.y, 0.0)).xyz); wet_e = wet_sky(normalize(reflect(-v_, fn_) + vec3(0.0, 0.5, 0.0))) * (0.10 + 0.19 * rain_k.x * smoothstep(0.25, 0.9, fn_.y) + 0.65 * pow(1.0 - clamp(dot(fn_, v_), 0.0, 1.0), 3.0)) * smoothstep(-0.5, 0.6, fn_.y) * v_shine * smoothstep(-0.12, 0.03, wpos.y - wet_sea_y(wpos)) + wet_sky(vec3(0.0, 1.0, 0.0)) * 0.10 * run_;      // (rough stone under water's skin: never a full mirror at its edge)
	}
#endif
#ifdef WET
	alb = mix(alb, alb * (0.24 + 0.05 * rain_k.x + 0.36 * alb), 1.0 - above_);      // (what lies under the line is wet through too: seen from the air it was a pale skirt under dark stone)
#endif
	ALBEDO = sediment_skirt(alb, wpos, wnorm);
	NORMAL_MAP = mix(texture(bake_n, UV).rgb, vec3(0.5, 0.5, 1.0), max(jf, calm_k > 0.0 ? calm_k * smoothstep(0.62, 0.38, 0.65 * skirt_field(wpos.xz * 0.42 + wpos.yy * 0.5) + 0.35 * skirt_field(wpos.zx * 1.3 - wpos.yy * 0.9)) : 0.0));
	NORMAL_MAP_DEPTH = normal_k;
	vec2 orm = texture(bake_orm, UV).rg; orm.r = mix(orm.r, 1.0, 0.8 * df);
	ROUGHNESS = roughness_base * orm.g / 0.85;
	if (wide_k > 0.5) SPECULAR = 0.05;   // stone against water mirrors a tenth of what stone in air does (index 1.5 to 1.33: 0.4 %, not 4 %); at Godot's 4 % the bright water lay on shaded stone as a navy film (24 Dec)
	float aob = orm.r * mix(1.0, (reef_light_k.w < 0.0 ? 0.35 + 0.65 * COLOR.a : 1.0) * wide_ao, wide_k);      // a wall's paint carries in its alpha how much of the sky reaches it (tools/blockout/ledge_rock.py sky_seen); a place with its own light grid knows that already
	float z = max(water_y - wpos.y, 0.0);
	if (shade_form > 0.0) {      // the soft light too falls on the whole surface: the moss's tufts and the rock's own baked forms bent only the sun, so out of the sun a wall close by was smooth as clay (2 Jan 2027)
		vec2 m = (NORMAL_MAP.xy * 2.0 - 1.0) * NORMAL_MAP_DEPTH; vec3 full = normalize(TANGENT * m.x + BINORMAL * m.y + NORMAL * sqrt(max(1.0 - dot(m, m), 0.04)));
		wn = normalize(wn + shade_form * ((INV_VIEW_MATRIX * vec4(full, 0.0)).xyz - wn));
	}
#ifdef CRUST      // (the light from all round falls on the crust's broad form, as on the coral's skin, and on every bump of the stone)
	if (grown > 0.5) wn = normalize(wnorm);
	float up = grown > 0.5 ? 0.5 + 0.5 * wn.y : w_up(wn), living = grown;
#else
	float up = w_up(wn), living = 0.0;
#endif
	vec3 nemo_b = ALBEDO * w_bounce_at(z, wn.y);   // style A shared sand bounce (0 otherwise)
	if (water_fill_ao > 0.5) {
		v_fr = w_fill_here(wpos, wn, z, up);
#ifdef WET
		v_fr = mix(v_fr, wet_fill(wn, up), wet_air(above_, wpos, INV_VIEW_MATRIX[3].xyz));
#endif
#ifdef CRUST
		if (grown > 0.0) EMISSION = grown * (1.6 * ct_pigment(w_fill_pigment(v_fr, z, up, 0.2), z, d) * ALBEDO * vec3(1.06, 0.72, 0.52) * mix(0.55, 1.0, screen_ao(SCREEN_UV)) + glow_nits * ct_canopy(ALBEDO, wn.y) * screen_ao(SCREEN_UV));      // the coral's own light, as in look/giant_coral.gdshaderinc: by day what its pigment gives back, at night the canopy's
#endif
		AO = min(ao_reef(min(AO, screen_ao(SCREEN_UV)), v_fr, z, up), wide_k > 0.5 ? ao_reef(aob, v_fr, z, up) : aob);      // (a wall's painted openness and the light grid's count the same rock: the darker stands, never both)
		v_fr *= ao_own(AO, ALBEDO, living);
		v_gap = reef_gap_dark > 0.0 ? sun_in(screen_ao(SCREEN_UV), vec2(0.25, 0.9), reef_gap_dark, ALBEDO, 1.0) : vec3(1.0);
#ifdef CRUST
		if (grown > 0.5) v_gap = vec3(2.0);
#endif
		ALBEDO *= v_fr;
	} else {
		EMISSION = ALBEDO * w_fill_at(z, up) * aob;
		AO = 0.0;
	}
	EMISSION += nemo_b * aob * screen_ao(SCREEN_UV);
#ifdef WET
	EMISSION += wet_e * aob;
#endif
}

void light() { float sun_att = SUN_ATT(wpos);
	float z = max(water_y - wpos.y, 0.0);
	// style A (critic A11: rock tops "a flat grey-green lump", no net or warm light on them): up-facing faces of the dress pieces keep
	// most of their net at distance and take a warm top light (v7c's lit sage tops); the floor (ground_surface) is unchanged
	bool coral = IS_CORAL;
	float ndl_r = dot(NORMAL, LIGHT);
	float top_r = (water_style > 0.5 && water_style < 1.5 && !coral) ? clamp((ndl_r - 0.15) / 0.5, 0.0, 1.0) : 0.0;
	float far_r = caus_far(length(wpos - INV_VIEW_MATRIX[3].xyz));
	vec3 sun_k = LIGHT_UNDER(wpos, sun_under_pixel_m(wpos, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE), TIME, coral ? 1.0 : caustic_strength * mix(1.0, 1.0 / max(far_r, 0.15), 0.7 * top_r));
	sun_k *= mix(vec3(1.0), vec3(1.4, 1.05, 0.72), top_r * sun_tint_k);   // sun_tint_k 0 (lever AO_SUN_WARM_SAND): no warm top light either
	if (coral) sun_k *= mix(water_lit_tint, vec3(1.0), sun_tint_k);      // the coral stands in the warm sun, the stone in the plain one: beside each other the crust was violet
	else if (LIGHT_IS_DIRECTIONAL && water_fill_ao > 0.5) sun_k *= v_gap;
	vec3 fr = vec3(1.0);
	if (water_fill_ao > 0.5) fr = v_fr;
	DIFFUSE_LIGHT += style_nl(dot(NORMAL, LIGHT)) * sun_att * LIGHT_COLOR / PI * sun_k / fr;
#ifdef WET
	if (v_shine > 0.0) SPECULAR_LIGHT += v_shine * (0.34 * pow(clamp(dot(normalize(NORMAL + v_slide), normalize(LIGHT + VIEW)), 0.0, 1.0), 70.0) + 0.07 * pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), 14.0)) * clamp(ndl_r * 4.0, 0.0, 1.0) * sun_att * LIGHT_COLOR / PI;      // the sun in the water on every small face of the stone
#endif
	if (LIGHT_IS_DIRECTIONAL && reef_shade_water > 0.0 && !coral) SPECULAR_LIGHT += shade_water(sun_att, ndl_r, ALBEDO / fr, z, fr);
}
