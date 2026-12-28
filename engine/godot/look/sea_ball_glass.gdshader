// THE GLASS OF THE SMALL BALL ON HER CONSOLE (28 Dec 2026, thread "Design and build the ships"): almost nothing in the middle, a pale rim, and the light of the surface as one soft window high on it.
// Its far side, seen from within, is a breath of dark water, so that the small sea stands out against the bright one behind it.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
uniform float glow = 0.0; uniform float dark = 0.55; uniform bool behind = false;      // behind = only the far side, drawn before the light in the ball
varying vec3 w_at;
void vertex() { w_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 v = normalize(w_at - INV_VIEW_MATRIX[3].xyz), n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); float c = min(abs(dot(n, v)), 1.0), s = sqrt(1.0 - c * c); vec3 r = reflect(v, n);
	vec3 day = w_fill_at(max(water_y - w_at.y, 0.0), 1.0) * water_exposure; float f = 0.03 + 0.97 * pow(1.0 - c, 5.0); float window = smoothstep(0.80, 0.93, dot(r, normalize(vec3(-0.35, 0.90, 0.25))));
	vec3 col = day * (f * (0.45 + 0.55 * r.y) * 0.9 + window * 0.20) + vec3(0.20, 0.62, 0.60) * glow * 0.20 * smoothstep(0.80, 1.0, s);
	if (FRONT_FACING == behind) discard;
	if (FRONT_FACING) { ALBEDO = col; ALPHA = clamp(f * 0.6, 0.0, 1.0); }
	else {      // sea-green, never grey: smoke is what a plain dark one looked like over bright sand (seen in the garden, 28 Dec 2026). Thick where the small ground lies, gone at the crown
		float a = dark * (1.0 - smoothstep(0.90, 1.0, s)) * glow * (1.0 - smoothstep(-0.10, 0.85, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y * (FRONT_FACING ? 1.0 : -1.0)));
		ALBEDO = (vec3(0.002, 0.014, 0.020) + day * vec3(0.03, 0.55, 0.62)) * a; ALPHA = a;
	}
}
