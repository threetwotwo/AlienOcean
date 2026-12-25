// HER HAIR IN THE GAME (25 Dec 2026): two thousand locks over one closed volume (under = 1). Colour on the points (square root), TANGENT = the way the
// hair lies (its shine runs along it), UV.x = across a lock, UV.y = root to tip, UV2 = chance per lock. Light law as look/girl_light.gdshader.
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_schlick_ggx;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_screen.gdshaderinc"
#include "res://look/style_light.gdshaderinc"
uniform float under = 0.0;
uniform float vary = 0.22;          // lock to lock
uniform float streak = 0.30;        // hair to hair inside a lock
uniform vec3 hair_tone = vec3(1.0);
uniform vec3 hair_scatter = vec3(0.45, 0.36, 0.28);
uniform float shine = 0.55;
uniform float water_rim_k = 0.10;
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;
varying vec3 v_fr;
varying vec3 wpos;
varying vec3 v_col;
varying vec3 v_tw;
float h1(float x) { return fract(sin(x * 91.17) * 4375.85); }
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_tw = normalize(mat3(MODEL_MATRIX) * TANGENT);
	v_col = COLOR.rgb * COLOR.rgb * hair_tone * (1.0 + vary * (2.0 * UV2.x - 1.0)) * mix(1.0, 0.75, under);
	PORT_VIEW(wpos);
}
void fragment() {
	float x = UV.x * 7.0 + UV2.y * 40.0; float fx = fract(x); float s = mix(h1(floor(x)), h1(floor(x) + 1.0), smoothstep(0.25, 0.75, fx)) - 0.5;
	float fine = clamp(1.4 - fwidth(x), 0.0, 1.0) * (1.0 - under);
	vec3 n = NORMAL * (FRONT_FACING ? 1.0 : -1.0); vec3 tv = normalize(mat3(VIEW_MATRIX) * v_tw); NORMAL = normalize(n + normalize(cross(tv, VIEW)) * s * 0.5 * fine);
	vec3 base = v_col * (1.0 + streak * 2.0 * s * fine) * mix(0.72, 1.0, smoothstep(0.0, 0.25, UV.y)); SPECULAR = 0.0; ROUGHNESS = 0.6;
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); float z = max(water_y - wpos.y, 0.0); float up = 0.5 + 0.5 * nw.y; float sa = screen_ao(SCREEN_UV);
	vec3 rim = water_rim_k * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * mix(base * 4.0, vec3(1.0), 0.3) * w_fill_at(z, 1.0); vec3 bounce = base * w_bounce_at(z, 2.0 * up - 1.0);
	if (water_fill_ao > 0.5) {
		vec3 fr = w_fill_here(wpos, nw, z, up); AO = ao_reef(min(AO, sa), fr, z, up); fr *= ao_own(AO, base, 1.0); v_fr = fr; ALBEDO = base * fr; EMISSION = rim;
	} else { EMISSION = base * w_fill_at(z, up) + rim; ALBEDO = base; AO = 0.0; }
	EMISSION += bounce * sa;
}
void light() {
	float z = max(water_y - wpos.y, 0.0); vec3 corr = w_sun_at(z);
	float px = length(wpos - INV_VIEW_MATRIX[3].xyz) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float caus = mix(1.0, caustic_sun_seen(SUN_SCREEN(wpos), wpos, water_y - wpos.y, water_sun_w, px, TIME, caustic_strength), 0.5);
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = 1.0; }
	vec3 fr = water_fill_ao > 0.5 ? v_fr : vec3(1.0); float nl = dot(NORMAL, LIGHT); vec3 lk = ATTENUATION * LIGHT_COLOR / PI * corr / fr * caus;
	DIFFUSE_LIGHT += clamp((vec3(nl) + hair_scatter) / (1.0 + hair_scatter), 0.0, 1.0) * lk;
	vec3 tv = normalize(mat3(VIEW_MATRIX) * v_tw); float c = dot(tv, normalize(LIGHT + VIEW)); float k = pow(max(1.0 - c * c, 0.0), 24.0) * smoothstep(-0.1, 0.5, nl);
	DIFFUSE_LIGHT += shine * k * lk * vec3(2.2, 1.7, 1.2);      // in the hair's own colour, as light that has been inside it
}
