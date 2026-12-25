// THE GIRL IN THE GAME (25 Dec 2026): suit, gear and skin of adapters/godot/girl_model.gd. Colour and relief come from two sheets baked from
// the film model; the light is the scene's, by the same law as look/body_style_nemo.gdshader (soft wrap, light net, the water's fill, screen shade).
// COLOR: r = polished shell (skin: wet, teeth and tear line), g = glows, b = dull and dark. far > 0.5: COLOR is the colour itself (square root), no sheets.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_schlick_ggx;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_screen.gdshaderinc"
#include "res://look/style_light.gdshaderinc"
uniform sampler2D tex_color : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float far = 0.0;
uniform float skin_v = 0.0;
uniform float relief_k = 1.0;
uniform vec3 skin_scatter = vec3(0.44, 0.28, 0.20);   // how far light runs round into the shade of skin, red furthest
uniform float cloth_through = 0.30;                    // and of thick soft cloth
uniform float sheen_k = 0.18;
uniform float water_rim_k = 0.20;
uniform float rim_k = 0.35;
uniform float glow_k = 1.2;
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;
uniform float net_wrap = 0.35;
varying vec3 v_fr;
varying vec3 wpos;
varying vec3 v_kind;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_kind = COLOR.rgb;
	PORT_VIEW(wpos);
}
void fragment() {
	vec3 base; vec3 kind = v_kind;
	if (far > 0.5) { base = v_kind * v_kind; kind = vec3(0.0); }
	else { base = texture(tex_color, UV).rgb; NORMAL_MAP = texture(tex_relief, UV).rgb; NORMAL_MAP_DEPTH = relief_k; }
	SPECULAR = 0.0; ALBEDO = base; ROUGHNESS = mix(mix(0.85, 0.62, skin_v), mix(0.42, 0.25, skin_v), kind.r);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float z = max(water_y - wpos.y, 0.0); float up = 0.5 + 0.5 * nw.y; float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float sa = screen_ao(SCREEN_UV);
	vec3 rim = water_rim_k * pow(1.0 - nv, 3.0) * (1.0 - 0.7 * skin_v) * (1.0 - kind.b) * w_fill_at(z, 1.0);
	vec3 bounce = base * w_bounce_at(z, 2.0 * up - 1.0);
	if (water_fill_ao > 0.5) {
		vec3 fr = w_fill_here(wpos, nw, z, up);
		AO = ao_reef(min(AO, sa), fr, z, up);
		fr *= ao_own(AO, base, 1.0); v_fr = fr; ALBEDO = base * fr; EMISSION = rim;
	} else { EMISSION = base * w_fill_at(z, up) + rim; AO = 0.0; }
	EMISSION += bounce * sa + base * kind.g * glow_k * w_fill_at(z, 1.0);
}
void light() {
	float z = max(water_y - wpos.y, 0.0); vec3 corr = w_sun_at(z);
	float px = length(wpos - INV_VIEW_MATRIX[3].xyz) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float caus = caustic_sun_seen(SUN_SCREEN(wpos), wpos, water_y - wpos.y, water_sun_w, px, TIME, caustic_strength);
	caus = mix(caus, mix(1.0, caus, 0.60), skin_v);      // skin spreads the light net inside itself
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = 1.0; }
	vec3 fr = water_fill_ao > 0.5 ? v_fr : vec3(1.0);
	float nl = dot(NORMAL, LIGHT); float ndl = clamp(nl, 0.0, 1.0);
	vec3 lk = ATTENUATION * LIGHT_COLOR / PI * corr / fr;
	vec3 wr = mix(vec3(max(wrap_k, cloth_through)), skin_scatter, skin_v);
	DIFFUSE_LIGHT += clamp((vec3(nl) + wr) / (1.0 + wr), 0.0, 1.0) * lk * caus;
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT + max(net_wrap - ndl, 0.0) * lk * (caus - 1.0), vec3(0.0));
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	DIFFUSE_LIGHT += rim_k * pow(1.0 - nv, 3.0) * smoothstep(-0.3, 0.4, nl + 0.3 * (1.0 - nv)) * lk * mix(vec3(1.0), vec3(1.0, 0.75, 0.6), skin_v);
	float r2 = ROUGHNESS * ROUGHNESS; float shin = 2.0 / max(r2 * r2, 1e-3) - 2.0; vec3 h = normalize(LIGHT + VIEW);
	float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(h, VIEW), 0.0, 1.0), 5.0);
	SPECULAR_LIGHT += mix(sheen_k, 0.9, step(ROUGHNESS, 0.5)) * pow(clamp(dot(NORMAL, h), 0.0, 1.0), shin) * (shin + 8.0) / (8.0 * PI) * ndl * f * ATTENUATION * LIGHT_COLOR * corr * caus;
}
