// THE LINE OF LIGHT UNDER THE DASHBOARD'S EDGE (26 Dec 2026, thread "Design and build the ships"; Gary: "diegetic design ... Tactile"): it lies round the driver like the water round the sub, and glows
// ochre on the side where rock is close. near = 24 directions from ahead clockwise, 0 free .. 1 close. whole > 0: one light for all of it (the ring round a key). own: a colour of its own (the small lamp on the lamps' lever). sign: the picture beside a control: printed pale on the leather and lit by the day like it, with a little light of its own at dusk, to be read while it is off too; lit in its own colour while it is on. quiet: the quiet watch, a low ember that spoils nobody's eyes for the dark.
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
uniform float near[24]; uniform float glow = 0.0; uniform float whole = 0.0; uniform float quiet = 0.0; uniform vec3 own : source_color = vec3(0.0); uniform float sign = 0.0;
varying float way; varying float deep_;
void vertex() { deep_ = water_y - (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; way = atan(VERTEX.x, -VERTEX.z) / TAU * 24.0; }
void fragment() {
	float w = way < 0.0 ? way + 24.0 : way; int a = int(floor(w)) % 24; float n = whole > 0.0 ? 0.0 : mix(near[a], near[(a + 1) % 24], fract(w));
	vec3 calm = mix(max(own.r, own.g) > 0.0 ? own : vec3(0.18, 0.62, 0.58), vec3(1.0, 0.24, 0.012), quiet), off = mix(vec3(0.004, 0.012, 0.012), own * 0.16, step(0.001, own.r));
	if (sign > 0.0) off = vec3(0.42, 0.40, 0.35) * (sign + 1.5 * w_fill_at(max(deep_, 0.0), 0.75) * water_exposure) * (1.0 - smoothstep(0.0, 0.3, glow));      // what is on is amber, what is off is pale: one rule for all four
	float sun = sign > 0.0 || own.r == 0.0 ? 1.0 : 1.0 + 2.0 * w_fill_at(max(deep_, 0.0), 0.75).g * water_exposure;      // the little lamp in the switch's end must outshine the sunlit paint round it
	ALBEDO = sun * (mix(calm, vec3(1.0, 0.36, 0.03), smoothstep(0.0, 0.55, n)) * (1.0 + 1.6 * n)) * ((sign > 0.0 ? 0.0 : 0.06) + (sign > 0.0 ? smoothstep(0.0, 0.3, glow) * 0.7 : 0.0) + glow * mix(1.0, 1.5, quiet)) + off;      // unshaded = already in the camera's units
}
