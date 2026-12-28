// HER HAIR, real locks (25 Dec 2026, adapters/godot/girl_hair.gd). Every lock is a closed body; what makes it hair is the light on its strands: UV.x counts them (millimetres across the lock at its
// broadest, so they run together towards the point), UV.y = root to tip, TANGENT = the way the hair lies, UV2.x = chance per lock, COLOR = the root of its colour. Light law as look/girl_light.gdshader.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_schlick_ggx;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_screen.gdshaderinc"
#include "res://look/style_light.gdshaderinc"
uniform float vary = 0.11;          // lock to lock
uniform float streak = 0.34;        // hair to hair inside a lock
uniform vec3 hair_tone = vec3(1.0);
uniform vec3 hair_scatter = vec3(0.45, 0.36, 0.28);
uniform float shine = 0.50;
uniform float shade_floor = 0.28;   // how much sun a shadow inside the hair keeps
uniform float through = 0.19;       // how much shines through a lock
uniform vec3 honey = vec3(1.36, 1.05, 0.76);      // and its colour: light that has been through hair comes out warm
uniform float water_rim_k = 0.10;
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;

// ---- HER FINISH (28 Dec 2026; adapters/godot/girl_model.gd FINISH, AO_GIRL_FINISH=0: without). form: the water's soft light comes from a side, as the open sea's does: brighter and warmer where she
// looks up to the sun, cooler and deeper where she looks away and down, so a face in shade has form too. edge: a soft bright rim from the lit water behind her.
uniform float form_k = 0.0;
uniform vec3 form_lit = vec3(1.10, 1.02, 0.90);
uniform vec3 form_shade = vec3(0.80, 0.97, 1.16);
uniform vec3 her_right = vec3(0.0);      // her right hand's side, in the world (girl_model.gd): that light stands on the side of her the sun stands on; with the sun straight ahead or behind it comes from above
varying flat vec3 v_form;
vec3 form_from() { vec2 r = her_right.xz; vec2 s = normalize(water_sun_w.xz + vec2(1e-4)); float k = dot(r, s); k = k / (abs(k) + 0.12); return normalize(vec3(r.x * k * 0.90, 0.52, r.y * k * 0.90)); }
uniform float plane_e = 0.22; uniform float plane_k = 0.0;     // painted: light turns into shade in planes, not in one long slope
uniform float plane_n = 3.0; uniform float brush_w = 0.45;    // and the edge of a plane is a brush's: how far a stroke pushes it
float planes(float x, float b, float n) { if (plane_k <= 0.0) return x; float v = x * n + b * brush_w; float i = floor(v); return mix(x, (i + smoothstep(0.5 - plane_e, 0.5 + plane_e, v - i)) / n, plane_k); }
uniform float edge_k = 0.0;
uniform float dye_k = 0.0;       // cloth and hair: where light goes from fold to fold their own colour gets deeper, white stays white
vec3 form_at(vec3 n, float b, vec3 base) {
	if (form_k <= 0.0) return vec3(1.0);
	float f = smoothstep(-0.75, 0.95, dot(n, v_form)); f = clamp(planes(f, b, plane_n), 0.0, 1.0);
	vec3 own = dye_k > 0.0 ? pow(base / max(max(base.r, base.g), max(base.b, 0.01)), vec3(dye_k * (1.0 - f))) : vec3(1.0);
	return mix(vec3(1.0), mix(form_shade * 0.50, form_lit * 1.42, f) * own, form_k);
}
varying vec3 v_fr;
varying vec3 wpos;
varying vec3 v_col;
varying vec3 v_tw;
float h1(float x) { return fract(sin(x * 91.17) * 4375.85); }
float strand(float x) { float f = fract(x); return mix(h1(floor(x)), h1(floor(x) + 1.0), smoothstep(0.2, 0.8, f)) - 0.5; }
void vertex() {
	v_form = form_from();
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_tw = normalize(mat3(MODEL_MATRIX) * TANGENT);
	v_col = COLOR.rgb * COLOR.rgb * hair_tone * (1.0 + vary * (2.0 * UV2.x - 1.0));
	PORT_VIEW(wpos);
}
void fragment() {
	// three sizes of strand: hanks of 7 mm, bundles of 2 mm, single hairs of 0.6 mm; each fades out when it gets finer than the picture can show
	float x = UV.x + 1.5 * sin(UV.y * 5.0 + UV2.x * 40.0); vec3 w = vec3(1.0 / 7.0, 1.0 / 2.1, 1.0 / 0.62); vec3 fw = clamp(1.3 - fwidth(UV.x) * w, 0.0, 1.0);
	vec3 s = vec3(strand(x * w.x + UV2.x * 91.0), strand(x * w.y + 17.0), strand(x * w.z)) * fw; float g = s.x * 0.50 + s.y * 0.55 + s.z * 0.45;
	vec3 tv = normalize(mat3(VIEW_MATRIX) * v_tw); NORMAL = normalize(NORMAL + normalize(cross(tv, VIEW)) * (s.x * 0.55 + s.y * 0.50 + s.z * 0.35));
	vec3 base = v_col * (1.0 + streak * 2.0 * g); SPECULAR = 0.0; ROUGHNESS = 0.6;
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); float z = max(water_y - wpos.y, 0.0); float up = 0.5 + 0.5 * nw.y; float sa = screen_ao(SCREEN_UV);
	vec3 rim = water_rim_k * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * mix(base * 4.0, vec3(1.0), 0.3) * w_fill_at(z, 1.0); vec3 bounce = base * w_bounce_at(z, 2.0 * up - 1.0);
	if (water_fill_ao > 0.5) {
		vec3 fr = w_fill_here(wpos, nw, z, up) * form_at(nw, 0.0, base); AO = ao_reef(min(AO, sa), fr, z, up); fr *= ao_own(AO, base, 1.0); v_fr = fr; ALBEDO = base * fr; EMISSION = rim;
	} else { EMISSION = base * w_fill_at(z, up) * form_at(nw, 0.0, base) + rim; ALBEDO = base; AO = 0.0; }
	EMISSION += bounce * sa;
	if (edge_k > 0.0) EMISSION += edge_k * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * smoothstep(-0.35, 0.75, nw.y) * (0.25 + 0.75 * sa) * mix(base * 4.0, vec3(1.0), 0.25) * w_fill_at(z, 1.0);
}
void light() { float sun_att = SUN_ATT(wpos);
	float z = max(water_y - wpos.y, 0.0); vec3 corr = w_sun_at(z);
	float px = length(wpos - INV_VIEW_MATRIX[3].xyz) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float caus = mix(1.0, caustic_sun_seen(SUN_SCREEN(wpos), wpos, water_y - wpos.y, water_sun_w, px, TIME, caustic_strength), 0.5);
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = 1.0; }
	vec3 fr = water_fill_ao > 0.5 ? v_fr : vec3(1.0); float nl = dot(NORMAL, LIGHT); float at = sun_att;
	if (LIGHT_IS_DIRECTIONAL) { corr *= water_lit_tint; at = mix(shade_floor, 1.0, mix(sun_att, 0.30, 0.85 * (1.0 - smoothstep(0.10, 0.65, nl)))); }      // hair is no wall: its shadows stay brown, and a lock that turns away is not darkened twice
	vec3 sun = LIGHT_COLOR / PI * corr / fr; vec3 lk = at * sun * caus;
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += through * honey * (1.0 - 0.8 * clamp(nl, 0.0, 1.0)) * sun;      // sun that comes through the lock
	DIFFUSE_LIGHT += clamp((vec3(nl) + hair_scatter) / (1.0 + hair_scatter), 0.0, 1.0) * lk;
	vec3 tv = normalize(mat3(VIEW_MATRIX) * v_tw); float c = dot(tv, normalize(LIGHT + VIEW)); float k = pow(max(1.0 - c * c, 0.0), 24.0) * smoothstep(-0.1, 0.5, nl);
	DIFFUSE_LIGHT += shine * k * lk * honey * 1.55;      // in the hair's own colour, as light that has been inside it
}
