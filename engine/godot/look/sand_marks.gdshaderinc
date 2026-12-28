// SAND MARKS, DRAWN 0.1.0 (28 Dec 2026, sand thread): a small fine piece of the ground, laid only where the sand has been touched (adapters/godot/sand_marks.gd). It is drawn with the ground's own
// program (look/ground_surface.gdshader, SAND_MARKS defined), so it is the same sand; it stands on the drawn floor's own height, normal and paint and adds the marks.
// The floor is not cut and not told: a pit is given the DEPTH of the floor's plane (a hair nearer), so it is seen in place of the floor, opaque, and whatever stands on the sand still stands before it.
#include "res://look/sand_marks_layout.gdshaderinc"
uniform sampler2D sm_marks : filter_linear, repeat_disable;       // sand_marks_step.gdshader's picture
uniform sampler2D sm_rest : filter_nearest, repeat_disable;       // the floor under it: y, normal x z, 1 = sand
uniform sampler2D sm_paint : filter_linear, repeat_disable;       // its vertex colour
varying vec3 v_sm_n;              // the floor's own normal
varying vec3 v_sm;                // atlas uv, how much of it still shows
vec4 sm_rest_at(vec2 cell, vec2 m) {      // four reads by hand: a 32 bit picture need not be filterable
	vec2 x = clamp(m / SM_REST_M, vec2(0.0), vec2(29.999)); ivec2 i = ivec2(x), o = ivec2(cell) * SM_REST; vec2 f = x - vec2(i);
	vec4 a = texelFetch(sm_rest, o + i, 0), b = texelFetch(sm_rest, o + i + ivec2(1, 0), 0), c = texelFetch(sm_rest, o + i + ivec2(0, 1), 0), d = texelFetch(sm_rest, o + i + ivec2(1, 1), 0);
	vec4 r = mix(mix(a, b, f.x), mix(c, d, f.x), f.y); r.w = min(min(a.w, b.w), min(c.w, d.w)); return r;
}
vec2 sm_uv(vec2 cell, vec2 m) { return (cell * float(SM_TILE) + float(SM_GUTTER) + m / SM_CELL) / float(SM_ATLAS); }
// how much of the sun a spot sees past the rim beside it: to = toward the sun, x z a metre up
float sm_sun(vec2 uv, float h, vec2 to, float k) {
	float dark = 0.0; vec2 st = to / (SM_CELL * float(SM_ATLAS));
	for (int i = 1; i <= 4; i++) { float up = 0.0035 * float(i * i); float over = texture(sm_marks, uv + st * up).r * k * 0.001 - h - up; dark = max(dark, over / (0.35 * up + 0.0015)); }
	return 1.0 - clamp(dark, 0.0, 1.0);
}
