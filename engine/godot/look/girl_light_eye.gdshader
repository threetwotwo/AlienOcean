// HER EYE IN THE GAME (25 Dec 2026), made from the film model's (plans/girl_body/redesign_dec22/src/sh/girl_eye.gdshader). The ball stays still in the head; eye_b (its own
// axes, front = -y, one ball radius long, in the head's frame) is turned by the rig's gaze (girl_model.gd). UV = below the upper lid, above the lower lid (0..1 = 0..30 mm), UV2.x = along the eye.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_schlick_ggx;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_screen.gdshaderinc"
#include "res://look/style_light.gdshaderinc"
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;
uniform vec3 eye_o; uniform mat3 eye_b; uniform float iris_r = 0.5617; uniform float pupil_r = 0.5; uniform float glint_up = 0.115; uniform float glint_side = 0.12; uniform float lid_up = 0.0;      // the upper lid follows her eyes upwards

uniform vec3 iris_deep = vec3(0.018, 0.007, 0.004); uniform vec3 iris_mid = vec3(0.074, 0.028, 0.011); uniform vec3 iris_gold = vec3(0.165, 0.068, 0.022);
uniform sampler2D iris_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;      // the grown iris: round the eye by pupil to rim (tools/girl_light/iris.py)
uniform float white_k = 0.0; uniform float iris_k = 0.0; uniform vec3 iris_out = vec3(0.10, 0.04, 0.015); uniform vec3 iris_lit = vec3(0.3, 0.13, 0.04); uniform vec3 iris_in = vec3(0.3, 0.13, 0.04); uniform vec3 iris_rim = vec3(0.012, 0.006, 0.004); uniform float iris_turn = 0.0;
varying vec3 v_fr; varying vec3 wpos; varying vec3 v_lid; varying vec3 v_e; varying vec3 v_ce; varying vec3 v_up; varying vec3 v_gl; varying vec3 v_g2;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_lid = vec3(UV, UV2.x);
	mat3 bi = inverse(eye_b); mat3 rt = transpose(mat3(MODEL_MATRIX)); vec3 cm = rt * (INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz);
	v_e = bi * (VERTEX - eye_o); v_ce = bi * (cm - eye_o); v_up = bi * (rt * vec3(0.0, 1.0, 0.0));
	// the bright window of sky in her eye: up and a little to one side, between her gaze and us
	vec3 g_ = normalize(eye_b * vec3(0.0, -1.0, 0.0)); vec3 vw = normalize(cm - eye_o); vec3 b_ = normalize(g_ * 0.72 + vw * 0.28); vec3 u_ = normalize(vec3(-0.35, 0.95, -0.1)); v_gl = normalize(bi * normalize(b_ + u_ * glint_up - cross(u_, vw) * glint_side));
	v_g2 = normalize(bi * normalize(b_ - u_ * 0.235 + cross(u_, vw) * 0.15));      // and the bright sand below, softly, across from it
	PORT_VIEW(wpos);
}
void fragment() {
	SPECULAR = 0.0; ROUGHNESS = 0.5; float du = v_lid.x + lid_up; float dl = v_lid.y; vec3 ne = normalize(v_e); vec3 rd = normalize(v_e - v_ce); vec3 upe = normalize(v_up);
	float rs = ne.y < 0.0 ? length(ne.xz) / iris_r : 9.0; float im = smoothstep(1.030, 0.955, rs);
	vec3 rf = refract(rd, normalize(v_e + vec3(0.0, 0.30, 0.0)), 1.0 / 1.336); float yi = -sqrt(1.0 - iris_r * iris_r) + 0.060; vec2 h = (v_e + rf * ((yi - v_e.y) / max(rf.y, 0.10))).xz; float rho = length(h) / iris_r; vec2 c = h / max(length(h), 1e-4);
	// the fibres of the iris: waves round the pupil at three sizes
	float an = atan(c.y, c.x); float f1 = 0.5 + 0.5 * sin(an * 5.0 + 2.0 * sin(an * 2.0) + rho * 2.0); float f2 = 0.5 + 0.5 * sin(an * 17.0 + 3.0 * sin(an * 3.0 + 1.0) - rho * 3.0); float f3 = 0.5 + 0.5 * sin(an * 41.0 + 4.0 * f1); float fib = 0.34 * f1 + 0.38 * f2 + 0.28 * f3;
	vec3 ir = mix(iris_mid * 0.86, iris_mid * 1.50, smoothstep(0.30, 0.68, fib)); ir = mix(ir, iris_gold, 0.75 * smoothstep(0.76, 0.60, rho + 0.1 * (f1 - 0.5)) * smoothstep(0.25, 0.62, fib) + 0.35 * smoothstep(0.62, 0.78, fib));
	ir = mix(ir, iris_deep, 0.96 * smoothstep(0.70, 0.95, rho + 0.05 * (f2 - 0.5)));
	float side = dot(c, normalize(upe.xz + vec2(0.0001))); ir *= mix(1.0, 0.46, smoothstep(-0.1, 1.0, side)) * (0.92 + 2.30 * smoothstep(0.25, -0.90, side) * smoothstep(0.36, 0.72, rho) * smoothstep(1.02, 0.84, rho));
	if (iris_k > 0.0) {      // the grown one: dye lies in clouds, fibres stand out of it and catch the light, pits between them are deep; a warmer ring round the pupil, a dark soft rim
		float t = clamp((rho - pupil_r) / (1.0 - pupil_r), 0.0, 1.0); vec2 uv = vec2(an / TAU + iris_turn, t * 0.985 + 0.007); vec2 gx = vec2(dFdx(h.x), dFdx(h.y)), gy = vec2(dFdy(h.x), dFdy(h.y)); float il = 1.0 / max(length(h) * TAU, 1e-3); vec2 tc = vec2(-c.y, c.x);
		vec3 q = textureGrad(iris_tex, uv, vec2(dot(gx, tc) * il, dot(gx, c) / (iris_r * (1.0 - pupil_r))), vec2(dot(gy, tc) * il, dot(gy, c) / (iris_r * (1.0 - pupil_r)))).rgb;
		vec3 dye = mix(iris_out, iris_in, smoothstep(0.62, 0.10, t + 0.55 * (q.b - 0.5))); vec3 g = dye * mix(0.55, 1.25, q.b) * mix(0.62, 1.0, smoothstep(0.0, 0.25, q.r)); g = mix(g, mix(iris_lit, iris_in * 1.35, smoothstep(0.55, 0.12, t)), 0.80 * smoothstep(0.18, 0.95, q.r)); g *= 1.0 - 0.72 * q.g;
		g = mix(g, iris_rim, 0.93 * smoothstep(0.70, 1.0, t + 0.10 * (q.b - 0.5) - 0.06 * q.r)); g *= mix(0.60, 1.0, smoothstep(0.0, 0.10, t));
		float sd = dot(c, normalize(upe.xz + vec2(0.0001))); g *= mix(1.0, 0.50, smoothstep(-0.15, 0.95, sd)) * (0.95 + 1.15 * smoothstep(0.20, -0.95, sd) * smoothstep(0.05, 0.45, t) * smoothstep(1.02, 0.70, t)); ir = mix(ir, g, iris_k);
	}
	ir = mix(ir, vec3(0.0035, 0.0028, 0.0030), smoothstep(pupil_r + 0.034, pupil_r - 0.026, rho));
	float lid_w = 0.82 * mix(0.24, 1.0, smoothstep(-0.02, 0.48, du)) * mix(0.50, 1.0, smoothstep(0.0, 0.085, du)) * mix(0.74, 1.0, smoothstep(0.0, 0.17, dl)); float lid_i = mix(0.34, 1.0, smoothstep(0.02, 0.42, du)) * mix(0.45, 1.0, smoothstep(0.0, 0.085, du));
	float cn = min(v_lid.z, 1.0 - v_lid.z); vec3 wh = mix(vec3(0.62, 0.36, 0.28), vec3(0.92, 0.87, 0.80), smoothstep(-0.02, 0.13, cn)) * mix(0.66, 1.0, smoothstep(0.0, 0.27, cn)) * mix(0.62, 1.0, smoothstep(1.0, 1.16, rs));
	vec3 base = mix(wh * lid_w, ir * lid_i, im); vec3 ns = NORMAL; vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); float z = max(water_y - wpos.y, 0.0); float up = 0.5 + 0.5 * nw.y; float sa = screen_ao(SCREEN_UV);
	vec3 bounce = base * w_bounce_at(z, 2.0 * up - 1.0);
	if (water_fill_ao > 0.5) { vec3 fr = w_fill_here(wpos, nw, z, up); fr = mix(fr, vec3(dot(fr, vec3(0.30, 0.59, 0.11))) * vec3(1.06, 1.0, 0.95), white_k * (1.0 - im)); AO = ao_reef(min(AO, sa), fr, z, up); fr *= ao_own(AO, base, 1.0); v_fr = fr; ALBEDO = base * fr; EMISSION = vec3(0.0); }
	else { EMISSION = base * w_fill_at(z, up); ALBEDO = base; AO = 0.0; }
	vec3 f1_ = w_fill_at(z, 1.0); float sky = dot(f1_, vec3(0.2126, 0.7152, 0.0722)); vec3 s_ = normalize(cross(v_gl, vec3(0.0, 0.0, 1.0))); vec3 q_ = cross(s_, v_gl); vec2 d_ = vec2(dot(ne - v_gl, s_) / 0.080, dot(ne - v_gl, q_) / 0.072);
	float a_ = atan(d_.y, d_.x); float win = smoothstep(1.22, 0.55, length(d_) + 0.05 * sin(2.0 * a_ + TIME * 0.7) + 0.03 * sin(3.0 * a_ - TIME * 1.1)); float open_ = smoothstep(0.015, 0.075, du) * smoothstep(-0.005, 0.03, dl);
	vec3 rr = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, ns), 0.0)).xyz; float fz = 0.035 + 0.96 * pow(1.0 - clamp(dot(ns, VIEW), 0.0, 1.0), 5.0);
	EMISSION += bounce * sa + vec3(0.94, 1.0, 1.0) * win * sky * 7.0 * open_ + iris_k * vec3(0.80, 0.97, 1.0) * sky * 0.34 * smoothstep(1.3, 0.0, length(vec2(dot(ne - v_g2, s_) / 0.095, dot(ne - v_g2, q_) / 0.050 + 0.6 * pow(dot(ne - v_g2, s_) / 0.095, 2.0)))) * open_ * im + fz * smoothstep(-0.15, 0.85, rr.y) * mix(vec3(sky), f1_, 0.3) * 0.8 * smoothstep(0.04, 0.50, du) + vec3(0.95, 1.0, 1.0) * sky * 0.8 * exp(-pow((dl - 0.016) / 0.008, 2.0)) * smoothstep(0.05, 0.25, cn);
}
void light() { float sun_att = SUN_ATT(wpos);
	float z = max(water_y - wpos.y, 0.0); vec3 corr = LIGHT_IS_DIRECTIONAL ? w_sun_at(z) : w_lamp_k(wpos);
	vec3 fr = water_fill_ao > 0.5 ? v_fr : vec3(1.0); float nl = dot(NORMAL, LIGHT); vec3 wr = vec3(0.40, 0.32, 0.28);
	DIFFUSE_LIGHT += clamp((vec3(nl) + wr) / (1.0 + wr), 0.0, 1.0) * sun_att * LIGHT_COLOR / PI * corr / fr;
}
