// STAND-IN (R15) girl body, style candidate B "abzu" (plans/look/STYLE_AB.md; AO_STYLE=abzu, mannequin.gd _water_material).
// Material only, on the current stand-in body: flat painted colour fields (a deep teal suit, warm amber accent bands across
// the chest, wrists and ankles, flat peach skin on the face, hands and feet, a simple face of eye shapes) under the scene's
// abzu light law: the sun's diffuse in two soft bands (look/style_light.gdshaderinc, band_k 1 set by the owner, as DressCell
// does for the rock and sand: shade band 0.32 of the lit band, cast shadows kept). No specular, no rim, no scatter, no
// shading detail. The water light is the scene's (water physics fill, the light net at the scene's abzu 0.4).
// Region masks come from the stand-in mesh (body_skin.gd _style_masks): UV.x skin, UV.y accent band, UV2.x painted feature.
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/style_light.gdshaderinc"

// linear albedo
uniform vec3 suit_col = vec3(0.012, 0.16, 0.16);      // deep teal (sRGB ~ 0.11, 0.44, 0.44)
uniform vec3 band_col = vec3(0.80, 0.30, 0.045);      // warm amber/orange (sRGB ~ 0.91, 0.58, 0.24)
uniform vec3 skin_col = vec3(0.72, 0.42, 0.28);       // flat peach (sRGB ~ 0.87, 0.68, 0.57)
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;
uniform float net_wrap = 0.35;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 base = mix(suit_col, band_col, UV.y);
	base = mix(base, skin_col, UV.x);
	ALBEDO = mix(base, COLOR.rgb, UV2.x);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float z = max(water_y - wpos.y, 0.0);
	float up = 0.5 + 0.5 * normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	if (water_fill_ao > 0.5) {
		AO = min(AO, screen_ao(SCREEN_UV));
		ALBEDO *= w_fill_ratio(z, up);
	} else {
		EMISSION = ALBEDO * w_fill(z, up);
		AO = 0.0;
	}
}
void light() {
	float z = max(water_y - wpos.y, 0.0);
	vec3 corr = (w_Td(z) / w_Td(water_zref));
	float px = length(wpos - INV_VIEW_MATRIX[3].xyz) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float caus = caustic_sun(wpos, water_y - wpos.y, water_sun_w, px, TIME, caustic_strength);
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = 1.0; }
	vec3 fr = vec3(1.0);
	if (water_fill_ao > 0.5) fr = w_fill_ratio(z, 0.5 + 0.5 * normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y);
	float nl = dot(NORMAL, LIGHT);
	vec3 lk = ATTENUATION * LIGHT_COLOR / PI * corr / fr;
	DIFFUSE_LIGHT += style_nl(nl) * lk * caus;
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT + max(net_wrap - clamp(nl, 0.0, 1.0), 0.0) * lk * (caus - 1.0), vec3(0.0));
}
