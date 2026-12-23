// The girl's body (stand-in ceramic mannequin): lit by the same ported lagoon water physics as the seabed
// (look/seabed_surface.gdshader). Under water the sun's beam loses exp(-Kd z) to the pixel's own depth and carries the light net,
// and the sky's fill comes through the water from above and the sand's bounce from below. Before this she was a plain
// StandardMaterial3D and read bright cream at 1-3 m with no water tint (Gary's Mac run, 28 Nov, test-level T1.1 gap 9).
// Used only where WorldRoot has registered the water_* globals; the tests' plain worlds keep the standard material.
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_schlick_ggx;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
varying vec3 v_fr;   // the fill ratio ALBEDO carries; light() takes it back out
#include "res://look/port_view.gdshaderinc"   // aquarium/port windows: the per-vertex apparent position (sandbox thread 18 Dec)
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_screen.gdshaderinc"
#include "res://look/body_masks.gdshaderinc"

uniform float roughness_base : hint_range(0.0, 1.0) = 0.6;
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;
uniform vec3 tint = vec3(1.0);   // x the vertex colour (the test lamp's grey and white reference balls)
uniform float net_wrap = 0.35;   // art lever (0.8.2): how far round toward the shade the light net reaches on a body under water
varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	PORT_VIEW(wpos);   // seen through a window from air: drawn where the bent light shows it (look/port_view.gdshaderinc)
}
void fragment() {
	MIRROR_CLIP(wpos)   // the mirror's camera: nothing above the still level
	ALBEDO = (masks_in_color ? body_masks_standin_albedo(COLOR.rgb) : COLOR.rgb) * tint;
	ROUGHNESS = roughness_base;
	float z = max(water_y - wpos.y, 0.0);
	// the same normal light() reads (NORMAL, flipped on back faces: cull_disabled), so the fill ratio light() divides out is the
	// one ALBEDO carries; the vertex normal differed on back faces and down-facing skin glowed deep down (5 Dec)
	float up = 0.5 + 0.5 * normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	vec3 nemo_b = ALBEDO * w_nemo_bounce(z, 2.0 * up - 1.0);   // style A shared sand bounce (0 otherwise)
	if (water_fill_ao > 0.5) {
		vec3 fr = w_fill_here(wpos, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), z, up);
		AO = ao_reef(min(AO, screen_ao(SCREEN_UV)), fr, z, up);   // CORTAO when on (look/screen_ao.gdshaderinc)
		fr *= ao_own(AO, ALBEDO); v_fr = fr;
		ALBEDO *= fr;
		// the sheen reflects Godot's sky, which under water is the field at z_ref: dim it with the fill at this depth, as the
		// diffuse fill is (deep down she read pale from the 2 m reflection alone)
		SPECULAR = 0.5 * clamp(dot(fr, vec3(0.2126, 0.7152, 0.0722)), 0.0, 1.0);
	} else {
		EMISSION = ALBEDO * w_fill(z, up);
		AO = 0.0;
	}
	EMISSION += nemo_b * screen_ao(SCREEN_UV);
}
void light() {
	float z = max(water_y - wpos.y, 0.0);
	vec3 corr = (w_Td(z) / w_Td(water_zref));
	float px = length(wpos - INV_VIEW_MATRIX[3].xyz) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float caus = caustic_sun_seen(SUN_SCREEN(wpos), wpos, water_y - wpos.y, water_sun_w, px, TIME, caustic_strength);
#ifdef AO_WATER_BOX
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = w_box_level(wpos) > -1e8 ? caustic_lamp(wpos, w_box_level(wpos) - wpos.y, vec3(0.0, 1.0, 0.0), px, TIME, caustic_strength) : 1.0; }   // a local light (the test lamp): only the water between
#else
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = 1.0; }   // a local light (the test lamp): only the water between
#endif
	vec3 fr = vec3(1.0);
	if (water_fill_ao > 0.5) fr = v_fr;
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += ndl * ATTENUATION * LIGHT_COLOR / PI * corr * caus / fr;
	// 0.8.2 (Gary 28 Nov, bodies under the surface read dry): the light net only rode on N.L, so flanks upright under a high
	// sun showed none of the dappling the sand has. Sides near the terminator take the net's swing too (its mean is 1, so
	// the brightness is unchanged), never below zero
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT + max(net_wrap - ndl, 0.0) * ATTENUATION * LIGHT_COLOR / PI * corr * (caus - 1.0) / fr, vec3(0.0));
}
