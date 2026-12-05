// Seabed surface 0.4.0 (engine thread). Static world pieces whose COLOR_0 is paint (floor, rocks, corals, grass).
// Lit by the ported lagoon water physics (water_* globals from adapters/godot/world_root.gd): the sun's beam loses exp(-Kd z) on its
// way down (the key light arrives pre-attenuated to water_zref; this corrects to the pixel's own depth), the
// sky's diffuse light exp(-Ku z) from above, and the sand's upwelling from below, as in under_model.py.
// The light net (look/caustics.gdshaderinc, ported from Unreal lagoonwater v98) modulates the sun's beam only, as the
// Unreal light function did: mean ~1, strength by depth, slid by the refracted sun.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_under.gdshaderinc"

// Better sand colour lock (SD2, Gary-approved design 14 Nov; passed in Unreal: #cbc8c2 vs lock #cdcac4): bare sand takes the
// locked colour, darker sorted sand #c8c4bb in the paint's darker patches. Floor pieces only (sand_lock 1).
uniform float sand_lock : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sand_c : source_color = vec3(0.941, 0.882, 0.753);    // #f0e1c0 (key frame sand, Gary card 28 Nov; was #cdcac4)
uniform vec3 sand_d : source_color = vec3(0.890, 0.800, 0.635);    // #e3cca2 (was #c8c4bb)
uniform float roughness_base : hint_range(0.0, 1.0) = 0.92;
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;   // Unreal's NetK: x the saved net strength (1 = the Unreal picture)
varying vec3 wpos;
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
// Reef colonies (world_dress/reef_cell.gd, reef life thread 5 Dec): MultiMesh instances with INSTANCE_CUSTOM = (r = colony radius m,
// dy = the coarse (morph target) ground's y minus the drawn live ground's y under the colony). reef_tier >= 0 turns it on:
//  - detail by size: each MultiMesh is one level of its kind's detail chain; an instance shows only while its distance from
//    morph_eye is in [reef_win.x r, reef_win.y r) (clamped to reef_end_m): the chain's switch distances measured by Horizon LOD
//    (tools/reef/measure_tiers.js: shape <= 1 px through the game's fog, gate facet row), so detail follows the colony's size on
//    screen (no cross-fade yet; the last level, reef_win.z = 1, shrinks onto its seat over its last 20 %: no pop);
//  - CDLOD: inside the live morph band the colony rides the ground's morph by dy (stays on the ground the eye sees).
uniform int reef_tier = -1;
uniform float reef_end_m = 80.0;   // the live morph band's far edge: no colony draws past it
instance uniform vec3 reef_win = vec3(0.0, 1.0e4, 0.0);   // this MultiMesh's window per metre of colony radius, and 1 = last level
void vertex() {
	if (reef_tier >= 0) {
		vec3 o = MODEL_MATRIX[3].xyz;     // the colony's seat (MultiMesh: MODEL_MATRIX is the instance's)
		float d = distance(o, morph_eye);
		float r = INSTANCE_CUSTOM.x;
		float e0 = min(reef_win.x * r, reef_end_m), e1 = min(reef_win.y * r, reef_end_m);
		if (d < e0 || d >= e1) { VERTEX = vec3(0.0); }
		else {
			if (reef_win.z > 0.5) VERTEX *= 1.0 - smoothstep(0.8 * e1, e1, d);   // the last of the far tier shrinks onto its seat: no pop
			if (morph_band.y > 0.0) {
			float m = clamp((length(o.xz - morph_eye.xz) - morph_band.x) / (morph_band.y - morph_band.x), 0.0, 1.0);
			VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(0.0, m * INSTANCE_CUSTOM.y, 0.0);
			}
		}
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
}
void fragment() {
	ALBEDO = COLOR.rgb * tier_tint;
	if (sand_lock > 0.0) {
		float pm = clamp(dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722)) / 0.30, 0.0, 1.0);   // the paint's own light/dark patches
		ALBEDO = mix(COLOR.rgb, mix(sand_d, sand_c, smoothstep(0.6, 1.0, pm)), sand_lock);
	}
	ROUGHNESS = roughness_base;
	float z = max(water_y - wpos.y, 0.0);
	float up = 0.5 + 0.5 * wnorm.y;
	if (water_fill_ao > 0.5) {   // the fill through Godot's ambient (occluded by SSAO / SSIL / AO); light() divides the ratio back out
		AO = min(AO, screen_ao(SCREEN_UV));   // CORTAO when on (look/screen_ao.gdshaderinc)
		ALBEDO *= w_fill_ratio(z, up);
	} else {
		EMISSION = ALBEDO * w_fill(z, up);   // nits; Godot applies the exposure
		AO = 0.0;                  // no Godot ambient on top
	}
}
void light() {
	float z = max(water_y - wpos.y, 0.0);
	// the sun's beam at this depth, with the light net (look/sun_under.gdshaderinc, one copy with the creatures)
	vec3 sun_k = LIGHT_UNDER(wpos, sun_under_pixel_m(wpos, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE), TIME, caustic_strength);
	vec3 fr = vec3(1.0);
	if (water_fill_ao > 0.5) fr = w_fill_ratio(z, 0.5 + 0.5 * normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y);   // ALBEDO carries the fill ratio: take it back out
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * sun_k / fr;
}
