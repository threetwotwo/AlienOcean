// THE PANE OVER THE RIGHT DISPLAY (28 Dec 2026, thread "Design and build the ships"): the light on its round edge, the faint blue of its water, its curve and fine lines; what it covers is look/small_sea.gdshader.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/display_glass.gdshaderinc"
uniform vec2 size = vec2(0.410, 0.228);
uniform float glow = 0.0;      // the display is on: the water in it is dark blue, not black, or by day it is a hole beside the bright sea
varying vec3 w_;
void vertex() { w_ = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = (vec2(UV.x, 1.0 - UV.y) - 0.5) * size; vec2 q = abs(p) - size * 0.5 + 0.052; float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.052; if (d > 0.0) discard; vec3 v = normalize(INV_VIEW_MATRIX[3].xyz - w_); mat3 axes = mat3(MODEL_MATRIX);
	float keeps = (0.93 + 0.07 * tube_lines(p, size * 0.5)) * tube_round(p, size * 0.5);      // what it lets through of the small sea: the same fine lines and the same curve as on the other display
	keeps = mix(1.0, keeps, optics); vec3 lit = mix(vec3(0.0040, 0.0200, 0.0400), vec3(0.0100, 0.0750, 0.1350), smoothstep(-0.5, 0.5, p.y / size.y)) * glow * smoothstep(-0.004, -0.020, d);
	vec2 strike = tube_strike(p, size * 0.5); lit = lit * strike.x + STROKE * strike.y * glow * smoothstep(0.0, -0.004, d);
	ALBEDO = lit * keeps + ground_edge(w_, v, axes, p, size * 0.5, 0.052, d) + tube_sheen(w_, v, axes, p, size * 0.5); ALPHA = 1.0 - keeps;
}
