// Seabed surface 0.5.1 (0.5.1 reef life 20 Dec: reef window moved to look/reef_window.gdshaderinc, same code; engine thread; 0.5.0 look thread 11 Dec: glow_k own-colour glow for hero corals). Static world pieces whose COLOR_0 is paint (floor, rocks, corals, grass).
// Lit by the ported lagoon water physics (water_* globals from adapters/godot/world_root.gd): the sun's beam loses exp(-Kd z) on its
// way down (the key light arrives pre-attenuated to water_zref; this corrects to the pixel's own depth), the
// sky's diffuse light exp(-Ku z) from above, and the sand's upwelling from below, as in under_model.py.
// The light net (look/caustics.gdshaderinc, ported from Unreal lagoonwater v98) modulates the sun's beam only, as the
// Unreal light function did: mean ~1, strength by depth, slid by the refracted sun.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/fill_one.gdshaderinc"   // lever AO_FILL_ONE: the fill through the shapes that block it
varying vec3 v_fill_k;   // AO_FILL_ONE: the fill's visibility ratio riding in ALBEDO, for light() to take back out
#include "res://look/port_view.gdshaderinc"   // aquarium/port windows: the per-vertex apparent position (sandbox thread 18 Dec)
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_under.gdshaderinc"
#include "res://look/wet_ground.gdshaderinc"

// Better sand colour lock (SD2, Gary-approved design 14 Nov; passed in Unreal: #cbc8c2 vs lock #cdcac4): bare sand takes the
// locked colour, darker sorted sand #c8c4bb in the paint's darker patches. Floor pieces only (sand_lock 1).
instance uniform float contact_k = 0.0;   // skirts: occlusion by the rock in UV2.x (see ground_surface)
uniform float sand_lock : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sand_c : source_color = vec3(0.941, 0.882, 0.753);    // #f0e1c0 (key frame sand, Gary card 28 Nov; was #cdcac4)
uniform vec3 sand_d : source_color = vec3(0.890, 0.800, 0.635);    // #e3cca2 (was #c8c4bb)
uniform float roughness_base : hint_range(0.0, 1.0) = 0.92;
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;   // Unreal's NetK: x the saved net strength (1 = the Unreal picture)
#include "res://look/sediment_skirt.gdshaderinc"
#include "res://look/style_light.gdshaderinc"
varying vec3 wpos;
varying float v_sheet;
uniform float sheet_k = 0.0;       // 1 on sea fan pieces (dress_cell): vertices painted with COLOR.a 0.5 are the colony's membrane (colony.js v79 sheet)
uniform float sheet_trans : hint_range(0.0, 2.0) = 0.5;   // back-light through the membrane (x the front sun term), on the pixels it covers
uniform float sheet_cov : hint_range(0.0, 1.0) = 0.4;     // membrane coverage (lead v8 r6: a dithered 40 % veil, one value for all fans, not an opaque sheet)
uniform float sheet_cov_far : hint_range(0.0, 1.0) = 0.2; // Fable v8 r7b: at 40 % the veil closes into paddles at 4-8 m (each pixel averages more membrane)
uniform vec2 sheet_far_m = vec2(2.0, 4.0);                // coverage eases from sheet_cov to sheet_cov_far over this view distance (m)
varying vec3 wnorm;

// Instanced pieces that stream in (shell beds, adapters/godot/shell_bed_view.gd): within fade_r of the eye they stand full size, over the
// last 20 % they sink into the sand about their own base (the mesh origin rests on the floor), so a tile coming in never pops. 0 = off.
uniform float fade_r = 0.0;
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

// Reef colonies (world_dress/reef_cell.gd, reef life thread 5 Dec): MultiMesh instances with INSTANCE_CUSTOM = (r = colony radius m,
// dy = the coarse (morph target) ground's y minus the drawn live ground's y under the colony). reef_tier >= 0 turns it on:
//  - detail by size: each MultiMesh is one level of its kind's detail chain; an instance shows only while its distance from
//    morph_eye is in [reef_win.x r, reef_win.y r) (clamped to reef_end_m): the chain's switch distances measured by Horizon LOD
//    (tools/reef/measure_tiers.js: shape <= 1 px through the game's fog, gate facet row), so detail follows the colony's size on
//    screen (no cross-fade yet; the last level, reef_win.z = 1, shrinks onto its seat over its last 20 %: no pop);
//  - CDLOD: inside the live morph band the colony rides the ground's morph by dy (stays on the ground the eye sees).
#include "res://look/reef_window.gdshaderinc"   // reef_tier, reef_end_m, reef_win + reef_window() (shared with look/reef_mask.gdshader)
void vertex() {
	v_sheet = sheet_k * clamp((1.0 - COLOR.a) * 2.0, 0.0, 1.0);
	if (reef_tier >= 0) {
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
		VERTEX *= 1.0 - smoothstep(0.8 * fade_r, fade_r, d);
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	PORT_VIEW(wpos);   // seen through a window from air: drawn where the bent light shows it (look/port_view.gdshaderinc)
}
void fragment() {
	MIRROR_CLIP(wpos)   // the planar mirror's cameras: nothing above the still level
	if (v_sheet > 0.5) {   // membrane: screen-space dither (interleaved gradient noise) keeps sheet_cov of its pixels; stays in the opaque pass
		float ign = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		float cov = mix(sheet_cov, sheet_cov_far, smoothstep(sheet_far_m.x, sheet_far_m.y, length(wpos - CAMERA_POSITION_WORLD)));
		if (ign >= cov) discard;
	}
	ALBEDO = COLOR.rgb * tier_tint;
	if (sand_lock > 0.0) {
		float pm = clamp(dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722)) / 0.30, 0.0, 1.0);   // the paint's own light/dark patches
		ALBEDO = mix(COLOR.rgb, mix(sand_d, sand_c, smoothstep(0.6, 1.0, pm)), sand_lock);
		ALBEDO = wet_albedo(ALBEDO, sand_lock * water_sand_wet * smoothstep(0.0, 0.05, water_y - wpos.y));   // the far sand tiers are wet under water too (look/wet_ground.gdshaderinc), so the near floor fades into the same sand
	}
	ALBEDO *= mix(1.0, clamp(UV2.x, 0.0, 1.0), contact_k);
	ALBEDO = sediment_skirt(ALBEDO, wpos, wnorm);
	ROUGHNESS = roughness_base;
	float z = max(water_y - wpos.y, 0.0);
	float up = 0.5 + 0.5 * wnorm.y;
	v_fill_k = vec3(1.0);
	vec3 fill_v = water_fill_one > 0.5 ? fill_one_vis(wpos, wnorm) : vec3(1.0);   // AO_FILL_ONE: (sky, floor seen, floor's sunlit share)
	vec3 nemo_b = ALBEDO * w_nemo_bounce(z, 2.0 * up - 1.0);
	nemo_b *= fill_v.z;   // the explicit bounce only from sand the sun reaches (1 unless AO_FILL_ONE)   // style A shared sand bounce (0 otherwise)
	vec3 diag_alb = ALBEDO;
	if (water_fill_ao > 0.5) {   // the fill through Godot's ambient (occluded by SSAO / SSIL / AO); light() divides the ratio back out
		AO = min(AO, screen_ao(SCREEN_UV));   // CORTAO when on (look/screen_ao.gdshaderinc)
		if (water_fill_one > 0.5) { vec3 r0 = w_fill_ratio(z, up); vec3 r1 = w_fill_ratio_vis(z, up, fill_v); v_fill_k = r1 / r0; ALBEDO *= r1; }
		else ALBEDO *= w_fill_ratio(z, up);
	} else {
		EMISSION = ALBEDO * w_fill(z, up);   // nits; Godot applies the exposure
		AO = 0.0;                  // no Godot ambient on top
	}
	if (glow_k > 0.0) EMISSION += glow_k * COLOR.rgb * (water_es0 + water_ek0) / PI;   // nits (the surface's white daylight, sun + sky)
	EMISSION += nemo_b * screen_ao(SCREEN_UV);
	if (water_diag_albedo > 0.5) { EMISSION = diag_alb * 0.5 / max(water_exposure, 1e-12); ALBEDO = vec3(0.0); SPECULAR = 0.0; AO = 1.0; }
	if (water_diag_albedo > 1.5) { EMISSION = vec3(0.0); ALBEDO = vec3(1.0); AO = 0.0; }   // AO_DIAG_ALBEDO=2: light() draws the sun's n.l alone   // AO_DIAG_ALBEDO=1 (engine-gap step 2): the paint alone, linear x 0.5, no light
}
void light() {
	if (water_diag_albedo > 1.5) { if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += vec3(0.5 * clamp(dot(NORMAL, LIGHT), 0.0, 1.0)) / max(water_exposure, 1e-12); return; }   // AO_DIAG_ALBEDO=2: n.l, no shadow, linear x 0.5
	float z = max(water_y - wpos.y, 0.0);
	// the sun's beam at this depth, with the light net (look/sun_under.gdshaderinc, one copy with the creatures)
	// style A (critic A11: rock tops "a flat grey-green lump", no net or warm light on them): up-facing faces of the dress pieces keep
	// most of their net at distance and take a warm top light (v7c's lit sage tops); the floor (ground_surface) is unchanged
	float ndl_r = dot(NORMAL, LIGHT);
	float top_r = (water_style > 0.5 && water_style < 1.5) ? clamp((ndl_r - 0.15) / 0.5, 0.0, 1.0) : 0.0;
	float far_r = caus_far(length(wpos - INV_VIEW_MATRIX[3].xyz));
	vec3 sun_k = LIGHT_UNDER(wpos, sun_under_pixel_m(wpos, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE), TIME, caustic_strength * mix(1.0, 1.0 / max(far_r, 0.15), 0.7 * top_r * water_top_warm));   // water_top_warm 0 (lever AO_TOP_WARM=0): no far boost of the net on tops
	sun_k *= mix(vec3(1.0), vec3(1.4, 1.05, 0.72), top_r * sun_tint_k * water_top_warm);   // sun_tint_k 0 (lever AO_SUN_WARM_SAND): no warm top light either
	vec3 fr = vec3(1.0);
	if (water_fill_ao > 0.5) fr = w_fill_ratio(z, 0.5 + 0.5 * normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y);   // ALBEDO carries the fill ratio: take it back out
	fr *= v_fill_k;
	DIFFUSE_LIGHT += style_nl(dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR / PI * sun_k / fr;
	if (v_sheet > 0.0)   // thin membrane: the sun on the far side shows through (wrapped back-light), so a fan against the light glows
		DIFFUSE_LIGHT += v_sheet * sheet_trans * clamp(0.25 - dot(NORMAL, LIGHT), 0.0, 1.0) / 1.25 * ATTENUATION * LIGHT_COLOR / PI * sun_k / fr;
}
