// THE BALL SEEN FROM INSIDE (26 Dec 2026, thread "Design and build the ships"): clear acrylic is nearly gone under water, which bends light almost as it does. What is left to see: the bright surface
// mirrored high on it, sliding as the sub turns, and a pale edge where the ball meets its seat. Adds light only; needs render_priority 2 like the film outside (girl_light_glass.gdshader).
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_front, shadows_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
uniform float sky_k = 0.32; uniform float seat_k = 0.10; uniform float seat_y = -0.42;
varying vec3 at; varying vec3 wpos;
void vertex() { at = VERTEX; wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 p = normalize(at); float round_ = atan(p.x, -p.z);
	float arc = smoothstep(0.455, 0.515, p.y) * (1.0 - smoothstep(0.515, 0.522, p.y)); float where = smoothstep(0.28, 0.62, abs(round_ + 0.05)) * (1.0 - smoothstep(0.80, 1.25, abs(round_ + 0.05)));
	vec3 n = normalize((MODEL_MATRIX * vec4(-p, 0.0)).xyz); float lean = 0.6 + 0.4 * smoothstep(-0.9, -0.3, n.y);
	float seat = exp(-max(at.y - seat_y, 0.0) * 22.0);
	ALBEDO = water_exposure * w_fill_at(max(water_y - wpos.y, 0.0), 1.0) * (sky_k * arc * where * lean + seat_k * seat);
}
