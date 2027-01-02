// Seabed surface 0.7.0 (0.7.0 hero corals thread 22 Dec: near tubes, look/coral_near.gdshaderinc, only on meshes with UV.x below 0; 0.6.0 reef thread 22 Dec: coral macro skin, look/coral_macro.gdshaderinc, only on meshes that carry its UV; 0.5.1 reef life 20 Dec: reef window moved to look/reef_window.gdshaderinc, same code; engine thread; 0.5.0 look thread 11 Dec: glow_k own-colour glow for hero corals). Static world pieces whose COLOR_0 is paint (floor, rocks, corals, grass).
// Lit by the ported lagoon water physics (water_* globals from adapters/godot/world_root.gd): the sun's beam loses exp(-Kd z) on its
// way down (the key light arrives pre-attenuated to water_zref; this corrects to the pixel's own depth), the
// sky's diffuse light exp(-Ku z) from above, and the sand's upwelling from below, as in under_model.py.
// The light net (look/caustics.gdshaderinc, ported from Unreal lagoonwater v98) modulates the sun's beam only, as the
// Unreal light function did: mean ~1, strength by depth, slid by the refracted sun.
// What a coral's program leaves out when its material has not got it (look/program_fit.gd, 60 fps thread 24 Dec): bare sand's colour, tiles that sink, the glow, a sea fan's skin (its
// "discard" made the GPU ask every coral's pixels twice), the skirts. Change one of these later with ProgramFit.set_value.
//! fit: hide_k sand_lock fade_r glow_k sheet_k tier_tint skirt_k join_k own_k life_k velvet_k coral_macro_k skin_k skin_slime
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
varying vec3 v_fr;   // the fill ratio ALBEDO carries; light() takes it back out
#include "res://look/port_view.gdshaderinc"   // aquarium/port windows: the per-vertex apparent position (sandbox thread 18 Dec)
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_under.gdshaderinc"
#include "res://look/wet_ground.gdshaderinc"

// Better sand colour lock (SD2, Gary-approved design 14 Nov; passed in Unreal: #cbc8c2 vs lock #cdcac4): bare sand takes the
// locked colour, darker sorted sand #c8c4bb in the paint's darker patches. Floor pieces only (sand_lock 1).
instance uniform float near_k = 0.0;      // 1 = this mesh is a hero coral's near bodies (dress_cell _add_near). UV.x below 0 alone also named old rocks with plain UVs: their corners flew out as shards (22 Dec)
instance uniform float contact_k = 0.0;   // skirts: occlusion by the rock in UV2.x (see ground_surface)
uniform float sand_lock : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sand_c : source_color = vec3(0.941, 0.882, 0.753);    // #f0e1c0 (key frame sand, Gary card 28 Nov; was #cdcac4)
uniform vec3 sand_d : source_color = vec3(0.890, 0.800, 0.635);    // #e3cca2 (was #c8c4bb)
uniform float roughness_base : hint_range(0.0, 1.0) = 0.92;
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;   // Unreal's NetK: x the saved net strength (1 = the Unreal picture)
#include "res://look/sediment_skirt.gdshaderinc"
#include "res://look/style_light.gdshaderinc"
#include "res://look/water_sway.gdshaderinc"   // sea fans: sway_tau > 0 on their own material (dress_cell)
instance uniform float sway_h = 1.0;   // m: the colony's height
varying vec3 wpos;
varying float v_sheet;
global uniform vec4 sea_god;        // .y: frame mod 8 where frames are averaged (TAA, a temporal upscaler), else 0 (WorldRoot._sea_god)
uniform float sheet_k = 0.0;       // 1 on sea fan pieces (dress_cell): vertices painted with COLOR.a 0.5 are the colony's membrane (colony.js v79 sheet)
uniform float sheet_trans : hint_range(0.0, 2.0) = 0.5;   // back-light through the membrane (x the front sun term), on the pixels it covers
uniform float sheet_cov : hint_range(0.0, 1.0) = 0.4;     // membrane coverage (lead v8 r6: a dithered 40 % veil, one value for all fans, not an opaque sheet)
uniform float sheet_cov_far : hint_range(0.0, 1.0) = 0.2; // Fable v8 r7b: at 40 % the veil closes into paddles at 4-8 m (each pixel averages more membrane)
uniform vec2 sheet_far_m = vec2(2.0, 4.0);                // coverage eases from sheet_cov to sheet_cov_far over this view distance (m)
varying vec3 wnorm;

// Instanced pieces that stream in (shell beds, adapters/godot/shell_bed_view.gd): within fade_r of the eye they stand full size, over the
// last 20 % they sink into the sand about their own base (the mesh origin rests on the floor), so a tile coming in never pops. 0 = off.
uniform float fade_r = 0.0;
uniform vec2 foot_paint = vec2(1.0);   // how a coral's stony foot (vertex alpha 0) is painted: x times its paint to the power y, the same as the bare stone it stands on (rock_surface paint_k, paint_deep; a level's "stones")
uniform float fade_own = 0.0;      // 1 = COLOR.a says what share of fade_r a piece keeps (world_dress/polyp_field.gd: some go before the others)
// Streamed ground (core/m12_streaming/terrain_mesher.gd, CDLOD): each vertex carries its nearest coarser-tier vertex (CUSTOM0 =
// its world y + normal, CUSTOM1 = paint; x z = own x z snapped to morph_step); over morph_band (m from morph_eye, flat distance) the vertex slides onto it and the mesh becomes the coarse mesh, so
// where two tiers meet they draw the same ground. morph_eye is the streamer's eye, set per frame on the material (not the pass's
// camera: the shadow passes must morph exactly as the main view does). morph_band.y = 0: off.
uniform vec2 morph_band = vec2(0.0);
uniform vec3 morph_eye = vec3(0.0);
uniform float morph_step = 8.0;   // the next coarser tier's vertex spacing (m): full CDLOD morph slides vertices onto its grid
uniform vec3 tier_tint = vec3(1.0);   // debug view of the streamed tiers (tools/stream_shots.gd); 1 = off
// Own-colour glow (look thread 11 Dec, ported from the Unreal coral-tree material's 0.25 x own colour emissive; Gary: "tree pink:
// glow only, glow on other hero corals too"): a share of the paint's own colour as lit by the white daylight at the surface,
// so a hero coral keeps its colour where the water has taken the red out of the light reaching it (pink read blue by 10 m).
// It follows the daylight (dim at night: night fluorescence is its own later lever). 0 = off (floor, rocks, ordinary corals).
uniform float glow_k : hint_range(0.0, 1.0) = 0.0;
// Corals of deep blue water drink the blue light and give it back in their own paint: the same law and the same caveat as look/coral_tree.gdshader fluor_k (0 = none: the shallow lagoon and garden)
uniform float fluor_k : hint_range(0.0, 16.0) = 0.0;
uniform float fluor_near : hint_range(0.0, 1.0) = 1.0;     // the share of it close to the eye, all of it from fluor_far on: it is there to carry their pink through the water, and where no water lies between it only takes their form
uniform float fluor_full = 0.0;       // look/reef_light.gdshaderinc pigment_gives
uniform float fluor_far = 20.0;       // m
uniform float fluor_night = 0.0;      // the same pigments under the glow of the crowns by night: 1 in the full dark (adapters/godot/coral_forest.gd)

// Reef colonies (world_dress/reef_cell.gd, reef life thread 5 Dec): MultiMesh instances with INSTANCE_CUSTOM = (r = colony radius m,
// dy = the coarse (morph target) ground's y minus the drawn live ground's y under the colony). reef_tier >= 0 turns it on:
//  - detail by size: each MultiMesh is one level of its kind's detail chain; an instance shows only while its distance from
//    morph_eye is in [reef_win.x r, reef_win.y r) (clamped to reef_end_m): the chain's switch distances measured by Horizon LOD
//    (tools/reef/measure_tiers.js: shape <= 1 px through the game's fog, gate facet row), so detail follows the colony's size on
//    screen (no cross-fade yet; the last level, reef_win.z = 1, shrinks onto its seat over its last 20 %: no pop);
//  - CDLOD: inside the live morph band the colony rides the ground's morph by dy (stays on the ground the eye sees).
#include "res://look/reef_window.gdshaderinc"   // reef_tier, reef_end_m, reef_win + reef_window() (shared with look/reef_mask.gdshader)
#include "res://look/coral_own.gdshaderinc"      // each coral a little bent and stretched on its own (0 = not)
#include "res://look/coral_macro.gdshaderinc"
varying vec3 v_skin;      // three in one, fragment() to light(): how much a wet skin turns inside this pixel, its velvet, the screen's shade here (for "gap_dark"). A Mac's shader has 31 slots, the cloud's 32, 16 of them Godot's own (tests/test_shader_slots.gd)
#include "res://look/coral_skin.gdshaderinc"      // stone, flesh, fan, sponge: how a coral answers light
#include "res://look/coral_tones.gdshaderinc"
uniform float velvet_k = 0.0;      // 1 = this place's corals wear a soft rim of light (look/coral_skin.gdshaderinc velvet_rim)
varying vec3 skin_f;     // the paint of its fuzz
// No paint is ever without a colour altogether (1 Jan 2027). coral_life_paint takes its paint to a power that is nought in full light, and nought to the power nought is no number on the Mac's chip (its quick pow goes by the logarithm); a coral painted at its corners spreads one such corner over whole triangles:
// a mint plate with 74 corners of no red at all burned white in the night garden (Gary, 30 Dec: "the burning patches within coral"; black chips by day). In the cloud it is one, so no picture from there showed it
const float PAINT_LEAST = 1e-4;
#ifndef CORAL_FAR
varying flat vec2 v_tone;     // a grown kit coral: (10 + its tone, how light)
#else
// A coral far off is painted and lit by the water at its corners (28 Dec 2026, speed thread). Its triangles are 2 or 3 pixels wide there, and a chip works on pixels four at a time, so each triangle asked for all of it a dozen times and more: every
// pixel worked out the same slow sums as its neighbour. A corner is shared by six triangles. What turns fast stays with the pixel: the screen's shade, the fuzz along an outline, the sun, its net and its shadow (tests/test_coral_far.gd)
varying vec3 far_c;       // its paint
varying vec3 far_u;       // the skin under its fuzz
varying vec3 far_fill;    // the water's light here (v_fr before the screen's shade)
varying vec3 far_side;    // ... from the side,
varying vec3 far_up;      // ... and from where the skin looks (a fan: from its brighter side)
varying vec3 far_w;       // how its living ends glow, what the grid has darkened already, how near the eye stands to its fuzz
#endif
#include "res://look/hide_skin.gdshaderinc"       // a big shark's skin (off unless hide_k); its place on the straight body travels in CUSTOM0
#include "res://look/coral_life.gdshaderinc"      // each colony its own tone, one coat from heart to edge, calm from afar, relief up close (off unless life_k)
#include "res://look/coral_near.gdshaderinc"   // hero corals: the polyps' tubes rise out of the arm as the eye comes near
#ifdef CORAL_KNOBS
uniform sampler2D knob_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 knob_uv2 = vec2(1.5, 0.0);      // what the file's UV2 says (how near its cups show: one number a file, ReefCell._knob_mat), for UV2 itself carries the place in the picture
#define FILE_UV2 knob_uv2
// The fine shape's normal in the smooth body's own frame (T along the picture's u, B = N x T); returned: its paint against the body's, how open it lies against the body
vec2 knob_at(vec2 at, vec3 v, inout vec3 nrm) {
	vec4 k = texture(knob_map, at); vec2 t1 = dFdx(at), t2 = dFdy(at); vec3 T = (dFdx(v) * t2.y - dFdy(v) * t1.y) * sign(t1.x * t2.y - t2.x * t1.y); T = normalize(T - nrm * dot(nrm, T)); vec2 q = k.rg * 2.0 - 1.0;
	nrm = normalize(T * q.x + cross(nrm, T) * q.y + nrm * sqrt(max(1.0 - dot(q, q), 0.02))); return vec2(k.b * 2.0, max(k.a - 0.1, 0.0) / 0.9);      // (never less than closed: light below nought came of it)
}
#elif defined(CORAL_MARCH)
// Real knobs without their triangles (29 Dec 2026, Gary: "How does crimson desert do its surfaces": parallax with silhouettes). A thin shell round the coral (3,000 triangles) is only where the search begins: each pixel follows its line of sight through
// a small volume that says how far the fine shape is (its alpha, +-4 cells) and its paint (its colours), to the skin itself; where there is none the pixel is left out, so gaps and outlines are the real ones. Costs per pixel, in the depth pass too.
uniform sampler3D march_vol : filter_linear, repeat_disable;
uniform vec3 march_lo; uniform vec3 march_size; uniform float march_h = 0.008;
#define FILE_UV2 vec2(1.5, 0.0)
float march_sd(vec3 p) { return (textureLod(march_vol, (p - march_lo) / march_size, 0.0).a * 2.0 - 1.0) * 4.0 * march_h; }
// o = the shell's point in the file's own space, v = in the eye's. How the one turns into the other is read from the triangle itself (a batch's own place is not known here). Returned: how far on along the line of sight (eye's metres), below 0 = nothing there
float march_to(vec3 o, vec3 v, inout vec3 nrm, inout vec3 paint) {
	vec3 o1 = dFdx(o), o2 = dFdy(o), v1 = dFdx(v), v2 = dFdy(v), on = cross(o1, o2), vn = cross(v1, v2); float s = sqrt(length(vn) / max(length(on), 1e-14)); on = normalize(on); vn = normalize(vn);      // s = eye's metres a metre of the file
	vec3 d = normalize(v), g1 = cross(v2, vn), g2 = cross(vn, v1); float k = dot(v1, g1); vec3 od = normalize(o1 * dot(d, g1) / k + o2 * dot(d, g2) / k + on * dot(d, vn) / s);
	float t = 0.0; bool hit = false;
	for (int i = 0; i < 36; i++) { float q = march_sd(o + od * t); if (q < 0.0008) { hit = true; break; } t += max(q * 0.95, 0.001); vec3 a = (o + od * t - march_lo) / march_size; if (t > 0.6 || any(lessThan(a, vec3(0.0))) || any(greaterThan(a, vec3(1.0)))) break; }
	if (!hit) return -1.0;
	vec3 p = o + od * t; vec2 e = vec2(march_h * 0.6, 0.0); vec3 g = vec3(march_sd(p + e.xyy) - march_sd(p - e.xyy), march_sd(p + e.yxy) - march_sd(p - e.yxy), march_sd(p + e.yyx) - march_sd(p - e.yyx));
	vec3 h1 = cross(o2, on), h2 = cross(on, o1); float j = dot(o1, h1); nrm = normalize(normalize(v1 * dot(g, h1) / j + v2 * dot(g, h2) / j + vn * dot(g, on) * s) + 0.9 * nrm);      // (half the shell's own: the coral's file has its spikes' normals leaning to the plate they stand on, and with the true ones every spike stood there black on its far side)
	
	paint = textureLod(march_vol, (p - march_lo) / march_size, 0.0).rgb; return t * s;
}
#else
#define FILE_UV2 UV2
#endif
void vertex() {
#ifdef CORAL_FAR
	vec2 v_tone; vec4 life_v;
#endif
	v_tone = reef_tier >= 0 ? INSTANCE_CUSTOM.zw : vec2(0.0);
	v_sheet = sheet_k * clamp((1.0 - COLOR.a) * 2.0, 0.0, 1.0);
	if (life_k > 0.0 && sheet_k <= 0.0 && v_tone.x > 9.5 && v_tone.x < 10.5) v_sheet = 1.0 - COLOR.a;      // how thin a coral is here (its file says it: tools/reef/kit/thin_paint.py; 1 in the file = thick)
	if (reef_tier >= 0) {
		if (own_k > 0.0) coral_own(VERTEX, NORMAL, MODEL_MATRIX, INSTANCE_CUSTOM.x);
		VERTEX = reef_window(VERTEX, MODEL_MATRIX, INSTANCE_CUSTOM, morph_eye, morph_band);
	} else
	if (morph_band.y > 0.0) {
		vec3 w0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float m = clamp((length(w0.xz - morph_eye.xz) - morph_band.x) / (morph_band.y - morph_band.x), 0.0, 1.0);
		vec2 sxz = floor(w0.xz / morph_step + 0.5) * morph_step;   // the nearest coarse vertex (vertices are in world space)
		if (m >= 1.0) {                                            // exactly the coarse vertex: shared with the coarser tier
			VERTEX.xz = sxz; VERTEX.y = CUSTOM0.x; NORMAL = CUSTOM0.yzw; COLOR.rgb = CUSTOM1.rgb;
		} else {
			VERTEX.xz = mix(w0.xz, sxz, m); VERTEX.y = mix(VERTEX.y, CUSTOM0.x, m);
			NORMAL = normalize(mix(NORMAL, CUSTOM0.yzw, m)); COLOR.rgb = mix(COLOR.rgb, CUSTOM1.rgb, m);
		}
	}
	if (fade_r > 0.0) {
		float d = distance(MODEL_MATRIX[3].xyz, INV_VIEW_MATRIX[3].xyz);
		VERTEX *= 1.0 - smoothstep(0.8, 1.0, d / (fade_r * mix(1.0, max(COLOR.a, 0.05), fade_own)));
	}
	if (near_k > 0.5) VERTEX = coral_near(VERTEX, UV, UV2, distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, INV_VIEW_MATRIX[3].xyz));
	if (life_k > 0.0 && !IN_SHADOW_PASS) { vec4 lf_v; vec3 lf_p; float lf_e; float lf_r; vec3 lf_n = NORMAL; coral_life_v(VERTEX, lf_n, MODEL_MATRIX, morph_eye, lf_v, lf_p, lf_e, lf_r, v_tone.x > 9.5 && v_tone.x < 10.5 ? (v_tone.x - 10.0) / 0.4 : 0.0); life_v = lf_v; life_w.x = mix(life_near_k, 1.0, smoothstep(2.5, 8.0, distance(MODEL_MATRIX[3].xyz, morph_eye))); life_w.y = lf_e; life_w.z = lf_r; NORMAL = lf_n;
#ifndef CORAL_FAR
		life_p = lf_p;
#endif
	}
#ifndef CORAL_FAR
	if (UV.x > 0.0 || life_k > 0.0) { float s = length(MODEL_MATRIX[0].xyz); cm_p = VERTEX * s; cm_n = NORMAL; cm_m = mat3(MODEL_MATRIX) / s; } else { cm_p = vec3(0.0); cm_n = vec3(0.0, 1.0, 0.0); cm_m = mat3(1.0); }
	if (hide_k > 0.0) { cm_p = CUSTOM0.xyz * length(MODEL_MATRIX[0].xyz); cm_n = vec3(CUSTOM0.w); }
#endif
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
#ifdef SWAYS      // written in by WaterSway.join, for the fans alone: a program whose vertex() so much as names TIME counts as moving, and Godot then works out each corner twice (now and a picture ago), in the depth pass and in a colour pass of its own ("Render Motion Pass"). Until 28 Dec 2026 every coral and stone here did, and none of them moves
	if (sway_tau > 0.0) {
		vec3 sw = colony_sway(wpos, MODEL_MATRIX[3].xyz, sway_h, sway_tau, sway_ago(TIME));
		wpos += sw; VERTEX += inverse(mat3(MODEL_MATRIX)) * sw;
	}
#endif
#ifdef CORAL_FAR
	if (!IN_SHADOW_PASS) {
		vec3 own_p = max(COLOR.rgb, vec3(PAINT_LEAST)); if (foot_paint.y > 1.0) own_p = mix(own_p, foot_paint.x * pow(own_p, vec3(foot_paint.y)), clamp(1.4 - COLOR.a * 16.0, 0.0, 1.0));
		bool lf_o = v_tone.x > 9.5 && v_tone.x < 10.5; vec3 c = lf_o ? own_p : coral_tone(own_p, COLOR.a, v_tone.x, v_tone.y) * tier_tint; c = coral_life_paint(c, lf_o ? v_tone.y : 1.0, life_v, life_w);
		float tip = coral_life_tip(COLOR.rgb); c = mix(c, coral_life_rich() * min(1.15 * max(c.r, max(c.g, c.b)), 0.64), 0.65 * tip); c *= mix(1.0, clamp(UV2.x, 0.0, 1.0), contact_k);
		float z = max(water_y - wpos.y, 0.0), up = w_up(wnorm), eye_m = distance(wpos, CAMERA_POSITION_WORLD);
		far_c = skin_paint(c); skin_f = coral_fuzz_paint(far_c); far_u = coral_skin_under(far_c, eye_m); far_fill = w_fill_here(wpos, wnorm, z, up); far_side = w_fill_at(z, 0.5); far_up = w_fill_at(z, skin_is(3.0) ? max(up, 1.0 - up) : up);
		far_w = vec3(tip * life_glow * 0.40 * dot(w_fill_at(z, 0.8), vec3(0.333)), ao_reef_part(far_fill, z, up), clamp(0.25 + 0.17 * eye_m, 0.45, 1.0));
	}
#endif
#ifdef CORAL_MARCH
	UV2 = CUSTOM0.xy; UV = vec2(0.0, CUSTOM0.z);      // the shell's own point, unbent
#endif
#ifdef CORAL_KNOBS
	UV2 = CUSTOM0.xy;      // (in place of UV2: a Mac has no slot to spare; this program reads nothing else there)
#endif
	PORT_VIEW(wpos);   // seen through a window from air: drawn where the bent light shows it (look/port_view.gdshaderinc)
}
void fragment() {
	float v_tip = 0.0;      // the living end of an arm (look/coral_life.gdshaderinc); not a varying: a Mac has room for 31
	if (sheet_k > 0.0 && v_sheet > 0.5) {   // membrane: screen-space dither (interleaved gradient noise) keeps sheet_cov of its pixels; stays in the opaque pass
		// 22 Dec: the noise steps on each frame wherever frames are averaged (sea_god.y, 0 without TAA), so the veil comes out as a
		// veil. It stood still on the screen before, and every fan's skin was drawn as a sieve of dots.
		float ign = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))) + sea_god.y * 0.618034);
		float cov = mix(sheet_cov, sheet_cov_far, smoothstep(sheet_far_m.x, sheet_far_m.y, length(wpos - CAMERA_POSITION_WORLD)));
		if (ign >= cov) discard;
	}
#ifdef CORAL_MARCH
	vec3 march_c = vec3(1.0); float march_t = march_to(vec3(UV2, UV.y), VERTEX, NORMAL, march_c); if (march_t < 0.0) discard;
	{ vec4 c_ = PROJECTION_MATRIX * vec4(VERTEX + normalize(VERTEX) * march_t, 1.0); DEPTH = c_.z / c_.w; }
#endif
#ifdef CORAL_FAR
	vec3 knob_c = vec3(1.0); float knob_open = 1.0;
#ifdef CORAL_MARCH
	knob_c = march_c / max(COLOR.rgb, vec3(0.02));
#endif
#ifdef CORAL_KNOBS
	vec2 knob = knob_at(UV2, VERTEX, NORMAL); knob_c = vec3(knob.x); knob_open = knob.y;
#endif
	float s_ao = screen_ao(SCREEN_UV) * knob_open, nv = dot(NORMAL, VIEW); vec3 skin_c = far_c * knob_c; vec2 rim = skin_rim(nv); ALBEDO = skin_c * rim.y;
	bool fuzz = life_fuzz > 0.0 && !skin_is(3.0) && UV.x > -0.5; v_skin = vec3(0.0, 0.0, 1.0); float tip = far_w.x;
	if (fuzz) { v_skin.y = coral_fuzz(nv, length(wpos - CAMERA_POSITION_WORLD), 1.0) * far_w.z; tip *= s_ao * s_ao; ALBEDO = far_u * knob_c * rim.y * (1.0 - v_skin.y) * mix(0.55, 1.0, s_ao); }
	ROUGHNESS = roughness_base;
	vec3 nemo_b = ALBEDO * w_bounce_at(max(water_y - wpos.y, 0.0), wnorm.y);
	if (water_fill_ao > 0.5) {
		AO = min(min(AO, s_ao) / far_w.y, 1.0); v_fr = far_fill * ao_own(AO, ALBEDO, 1.0); v_skin.z = skin_is(3.0) ? 1.0 : s_ao; ALBEDO *= v_fr;
	} else { EMISSION = ALBEDO * far_up; AO = 0.0; }
	EMISSION += nemo_b * s_ao;
	if (skin_is(3.0) && reef_fill_form > 0.0) EMISSION += 0.2 * skin_c * skin_c / max(max(skin_c.r, max(skin_c.g, skin_c.b)), 1e-3) * far_up;
	if (fuzz) EMISSION += mix(1.0, 0.35, reef_coral_lit) * v_skin.y * 1.1 * skin_f * mix(0.3, 1.0, s_ao) * (reef_fill_form > 0.0 ? far_up : far_side);
	EMISSION += coral_life_rich() * tip * (fuzz ? 0.15 + 1.5 * v_skin.y : 1.0) * mix(0.4, 1.0, s_ao);
	v_skin.x = skin_turn(NORMAL); rim.x += skin_window(NORMAL, VIEW, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, v_skin.x);
	if (rim.x > 0.0) EMISSION += rim.x * mix(skin_c, vec3(1.0), 0.5) * far_side * s_ao;
#else
#ifdef CORAL_KNOBS
	vec2 knob = knob_at(UV2, VERTEX, NORMAL);
#elif defined(CORAL_MARCH)
	const vec2 knob = vec2(1.0);
#else
	const vec2 knob = vec2(1.0);
#endif
	vec3 own_p = max(COLOR.rgb, vec3(PAINT_LEAST));      // (28 Dec: between two points whose paint is nought in a channel it can come out a hair below it, and a power of that is no number: one pixel, for one picture, and the glare round it made a white ball of it)
	if (foot_paint.y > 1.0) own_p = mix(own_p, foot_paint.x * pow(own_p, vec3(foot_paint.y)), clamp(1.4 - COLOR.a * 16.0, 0.0, 1.0));
	ALBEDO = coral_tone(own_p, COLOR.a, v_tone.x, v_tone.y) * tier_tint;
	if (life_k > 0.0) { bool lf_o = v_tone.x > 9.5 && v_tone.x < 10.5; ALBEDO = coral_life_paint(lf_o ? own_p : ALBEDO, lf_o ? v_tone.y : 1.0, life_v, life_w);
		v_tip = coral_life_tip(COLOR.rgb); vec3 lf_g = coral_life_rich(); ALBEDO = mix(ALBEDO, lf_g * min(1.15 * max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)), 0.64), 0.65 * v_tip); }
	if (sand_lock > 0.0) {
		float pm = clamp(dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722)) / 0.30, 0.0, 1.0);   // the paint's own light/dark patches
		ALBEDO = mix(COLOR.rgb, mix(sand_d, sand_c, smoothstep(0.6, 1.0, pm)), sand_lock);
		ALBEDO = wet_albedo(ALBEDO, sand_lock * water_sand_wet * smoothstep(0.0, 0.05, water_y - wpos.y));   // the far sand tiers are wet under water too (look/wet_ground.gdshaderinc), so the near floor fades into the same sand
	}
	if (hide_k > 0.0) { vec3 hd_c = ALBEDO, hd_n = NORMAL; hide_skin(cm_p, cm_n.x, VERTEX, 0.5 * length(fwidth(cm_p)), hd_c, hd_n); ALBEDO = hd_c; NORMAL = hd_n; }
	ALBEDO *= mix(1.0, clamp(FILE_UV2.x, 0.0, 1.0), contact_k) * knob.x;
	ALBEDO = sediment_skirt(ALBEDO, wpos, wnorm);
	float cm_j = length(fwidth(FILE_UV2)); vec3 lobe_0 = NORMAL, own_0 = ALBEDO;
	bool ringed = UV.x > 0.0 && coral_macro_k > 0.0 && UV.y > 2.5 && UV.y < 4.5;      // a lumpy dome wears its cups as rings; the fine grain stays off it (Gary, 27 Dec, on a smooth one beside it: "Ringed coral was better")
	if (UV.x > 0.0 && coral_macro_k > 0.0) {
		vec3 cm_nrm = NORMAL, cm_alb = ALBEDO; float cm_d = length(wpos - CAMERA_POSITION_WORLD);
		coral_macro(UV, FILE_UV2, cm_j, cm_d, 2.0 * cm_d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), VIEW_MATRIX, cm_nrm, cm_alb);
		NORMAL = cm_nrm; ALBEDO = cm_alb;
	}
	bool cups = UV.y > 6.5 && UV.x > 0.0; vec3 lobe_n = cups ? lobe_0 : NORMAL; float nub = cups ? clamp(1.9 * dot(ALBEDO, vec3(0.333)) / max(dot(own_0, vec3(0.333)), 1e-3) - 0.7, 0.1, 1.3) : 1.0;      // (a star coral's cups wear no pale outline each: that made cells of them; it stands on the rims, not in the dishes)
	if (life_k > 0.0 && !cups) {
		vec3 lf_n = NORMAL, lf_a = ALBEDO; float lf_px = 2.0 * length(wpos - CAMERA_POSITION_WORLD) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y); if (reef_coral_grain > 0.0 && !ringed) nub = coral_life_grain(lf_px, mat3(VIEW_MATRIX) * cm_m, mat3(VIEW_MATRIX) * water_sun_w, lf_n, lf_a); else coral_life_relief(lf_px, mat3(VIEW_MATRIX) * cm_m, lf_n, lf_a);
		NORMAL = lf_n; ALBEDO = lf_a; if (reef_coral_grain <= 0.0 || ringed) lobe_n = lf_n;
	}
	float s_ao = screen_ao(SCREEN_UV) * knob.y; v_skin.z = 1.0;
	ALBEDO = skin_paint(ALBEDO); vec3 skin_c = ALBEDO; vec2 rim = skin_rim(dot(NORMAL, VIEW)); ALBEDO *= rim.y;
	skin_f = coral_fuzz_paint(skin_c); bool fuzz = life_k > 0.0 && life_fuzz > 0.0 && !skin_is(3.0) && UV.x > -0.5; v_skin.y = 0.0;      // UV.x -1 = bare stone grown into a coral's or a shell's file (tools/reef/kit/giant_clam.py): no living coat on it
	if (fuzz) { float eye_m = length(wpos - CAMERA_POSITION_WORLD); v_skin.y = coral_fuzz(dot(lobe_n, VIEW), eye_m, nub) * clamp(0.25 + 0.17 * eye_m, 0.45, 1.0); v_tip *= s_ao * s_ao; ALBEDO = coral_skin_under(ALBEDO, eye_m) * (1.0 - v_skin.y) * mix(0.55, 1.0, s_ao); }
	ROUGHNESS = roughness_base;
	float z = max(water_y - wpos.y, 0.0);
	float up = w_up(wnorm);
	vec3 nemo_b = ALBEDO * w_bounce_at(z, wnorm.y);   // style A shared sand bounce (0 otherwise)
	if (water_fill_ao > 0.5) {   // the fill through Godot's ambient (occluded by SSAO / SSIL / AO); light() divides the ratio back out
		v_fr = w_fill_here(wpos, wnorm, z, up);
		AO = ao_reef(min(AO, s_ao), v_fr, z, up);   // CORTAO when on (look/screen_ao.gdshaderinc)
		v_fr *= ao_own(AO, ALBEDO, reef_tier >= 0 ? 1.0 : 0.0);
		v_skin.z = skin_is(3.0) ? 1.0 : s_ao;      // (a sea fan is all twigs: the screen takes its own net for a closed-in gap, and a rose fan went to brick)
		ALBEDO *= v_fr;
	} else {
		EMISSION = ALBEDO * w_fill_at(z, up);   // nits; Godot applies the exposure
		AO = 0.0;                  // no Godot ambient on top
	}
	if (glow_k > 0.0) EMISSION += glow_k * COLOR.rgb * (water_es0 + water_ek0) / PI;   // nits (the surface's white daylight, sun + sky)
	if (fluor_k > 0.0) EMISSION += fluor_k * smoothstep(5.0, 20.0, z) * pigment_gives(water_fill_ao > 0.5 ? w_fill_pigment(v_fr, z, up, 0.0) : w_fill_at(z, up), z, up, length(wpos - CAMERA_POSITION_WORLD), fluor_near, fluor_full, fluor_far) * ALBEDO / (water_fill_ao > 0.5 ? v_fr : vec3(1.0)) * vec3(1.0, 0.7, 0.75) * mix(0.55, 1.0, s_ao);
	EMISSION += nemo_b * s_ao;
	if (skin_is(3.0) && reef_fill_form > 0.0) EMISSION += 0.2 * skin_c * skin_c / max(max(skin_c.r, max(skin_c.g, skin_c.b)), 1e-3) * w_fill_at(z, max(up, 1.0 - up));      // a fan's twigs are a few mm of horn: soft light comes through them from the other side in their own deep colour. Without it a level whose soft light has a side ("fill_form") turned rose fans to wine
	vec3 fill_side = w_fill_at(z, 0.5);
	if (fuzz) EMISSION += mix(1.0, 0.35, reef_coral_lit) * v_skin.y * 1.1 * skin_f * mix(0.3, 1.0, s_ao) * (reef_fill_form > 0.0 ? w_fill_at(z, up) : fill_side);
	if (life_k > 0.0) EMISSION += coral_life_rich() * v_tip * life_glow * 0.40 * (fuzz ? 0.15 + 1.5 * v_skin.y : 1.0) * mix(0.4, 1.0, s_ao) * dot(w_fill_at(z, 0.8), vec3(0.333));      // (in its own colour whatever the water's: the glow is what the pigment sends on)
	v_skin.x = skin_turn(NORMAL); rim.x += skin_window(NORMAL, VIEW, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, v_skin.x);
	if (rim.x > 0.0) EMISSION += rim.x * mix(skin_c, vec3(1.0), 0.5) * fill_side * s_ao;
#endif
}
#ifdef CORAL_FAR
#define SHADE_WATER(lit, ndl, c, z, fr) shade_water_of(lit, ndl, c, far_side, fr)
#else
#define SHADE_WATER(lit, ndl, c, z, fr) shade_water(lit, ndl, c, z, fr)
#endif
void light() { float sun_att = SUN_ATT(wpos);
	float z = max(water_y - wpos.y, 0.0);
	// the sun's beam at this depth, with the light net (look/sun_under.gdshaderinc, one copy with the creatures)
	// style A (critic A11: rock tops "a flat grey-green lump", no net or warm light on them): up-facing faces of the dress pieces keep
	// most of their net at distance and take a warm top light (v7c's lit sage tops); the floor (ground_surface) is unchanged
	float ndl_r = dot(NORMAL, LIGHT);
	float top_r = (water_style > 0.5 && water_style < 1.5) ? clamp((ndl_r - 0.15) / 0.5, 0.0, 1.0) : 0.0;
	float far_r = caus_far(length(wpos - INV_VIEW_MATRIX[3].xyz));
	vec3 sun_k = LIGHT_UNDER(wpos, sun_under_pixel_m(wpos, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE), TIME, caustic_strength * mix(1.0, 1.0 / max(far_r, 0.15), 0.7 * top_r));
	sun_k *= mix(vec3(1.0), vec3(1.4, 1.05, 0.72), top_r * sun_tint_k);   // sun_tint_k 0 (lever AO_SUN_WARM_SAND): no warm top light either
	vec3 fr = vec3(1.0);
	if (water_fill_ao > 0.5) fr = v_fr;   // ALBEDO carries the fill ratio: take it back out
	if (LIGHT_IS_DIRECTIONAL && reef_gap_dark > 0.0) sun_k *= sun_in(v_skin.z, vec2(0.25, 0.9), reef_gap_dark, ALBEDO / fr, 1.0);      // "gap_dark": what a closed-in spot leaves of the sun (look/reef_light sun_in)
	vec3 sunny = life_k > 0.0 ? coral_sunny(skin_f) : vec3(1.0);
	DIFFUSE_LIGHT += sunny * (skin_nl(ndl_r, style_nl(ndl_r)) + skin_through(ndl_r, ALBEDO / fr)) * sun_att * LIGHT_COLOR / PI * sun_k / fr;
	if (life_k > 0.0) DIFFUSE_LIGHT += (coral_life_thin(ndl_r, ALBEDO / fr) + coral_through(ndl_r, v_sheet * (1.0 - step(0.001, sheet_k)))) * (LIGHT_IS_DIRECTIONAL ? mix(THIN_LIT, 1.0, sun_att) : sun_att) * LIGHT_COLOR / PI * sun_k / fr;
#ifndef CORAL_FAR      // (a brain coral never wears that program)
	if (life_k > 0.0 && LIGHT_IS_DIRECTIONAL && UV.x > 0.0 && UV.y > 4.5 && UV.y < 6.5) DIFFUSE_LIGHT += coral_groove(NORMAL, LIGHT, normalize(mat3(VIEW_MATRIX) * (cm_m * (cm_p + vec3(0.0, 0.10, 0.0))))) * LIGHT_COLOR / PI * sun_k / fr;
#endif
	if (life_k > 0.0 && life_fuzz > 0.0 && !skin_is(3.0)) SPECULAR_LIGHT += v_skin.y * skin_f * sunny * mix(clamp(1.35 * ndl_r + 0.12, 0.0, 1.0), clamp(ndl_r, 0.0, 1.0), reef_coral_lit) * sun_att * LIGHT_COLOR / PI * sun_k;      // (its hairs stand every way, so they take the sun far round the lobe)
	if (LIGHT_IS_DIRECTIONAL && reef_shade_water > 0.0) SPECULAR_LIGHT += mix(0.5, 1.0, v_skin.z) * SHADE_WATER(sun_att, ndl_r, ALBEDO / fr, z, fr);      // (less where the screen sees it closed in: even, it made a flat navy block of a table coral's foot)
	if (hide_k > 0.0) SPECULAR_LIGHT += hide_sheen(NORMAL, LIGHT, VIEW) * sun_att * LIGHT_COLOR / PI * sun_k;
	SPECULAR_LIGHT += skin_wet(NORMAL, LIGHT, VIEW, v_skin.x) * sun_att * LIGHT_COLOR / PI * sun_k;
	if (fluor_night > 0.0 && !LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += fluor_night * 1.6 * (0.35 + 0.65 * max(dot(NORMAL, LIGHT), 0.0)) * min(sun_att, 0.35) * dot(LIGHT_COLOR, vec3(0.0, 0.4, 0.6)) / PI * vec3(1.0, 0.7, 0.75) / fr;
	if (sheet_k > 0.0 && v_sheet > 0.0)   // thin membrane: the sun on the far side shows through (wrapped back-light), so a fan against the light glows
		DIFFUSE_LIGHT += v_sheet * sheet_trans * clamp(0.25 - dot(NORMAL, LIGHT), 0.0, 1.0) / 1.25 * sun_att * LIGHT_COLOR / PI * sun_k / fr;
}
