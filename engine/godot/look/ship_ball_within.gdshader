// THE SHIP'S BALL FROM HER SEAT (27 Dec 2026, Gary: "10/10 glass"): from inside, clear acrylic shows next to nothing by day, and that is right: she looks out through it. What tells her that it is there:
// a breath of the sea's moving light on it, high up and broken by the waves; and the darker the water, the plainer the glowing line of her dashboard, mirrored in it (4 in 100 of its light, as acrylic does).
// Adds light only; needs render_priority 2 like the ball outside (ship_ball.gdshader).
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_front, shadows_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/ship_cast.gdshaderinc"
uniform float made = 0.55;
uniform float light_k = 0.10; uniform float line_y = -0.150; uniform float line_r = 0.905; uniform vec3 line_colour = vec3(0.30, 1.0, 0.86); uniform float line_k = 0.0; uniform float seat_k = 0.05; uniform float seat_y = -0.42;
varying vec3 at; varying vec3 wpos; varying flat vec3 eye;
void vertex() { at = VERTEX; wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; }
void fragment() {
	vec3 n = -normalize(at); vec3 d = normalize(at - eye); vec3 r = reflect(d, n); vec3 up = normalize((MODEL_MATRIX * vec4(-n, 0.0)).xyz); vec3 soft = w_fill_at(max(water_y - wpos.y, 0.0), 1.0);
	float net = caustic_net(wpos * 1.6, 1.6, water_sun_w, 0.02, TIME); float high = smoothstep(0.35, 0.95, up.y);
	vec3 c = soft * (light_k * high * max(net - 0.7, 0.0) + seat_k * exp(-max(at.y - seat_y, 0.0) * 22.0));
	c += cast_light(soft) * made * 0.7 * cast_joint(-n, length(fwidth(n)) * 0.7);
	float t = (line_y - at.y) / min(r.y, -1e-3); vec3 q = at + r * t; float off = abs(length(q.xz) - line_r), px = max(fwidth(length(q.xz)), 1e-4);
	float seen = (r.y < -0.02 && t > 0.0) ? smoothstep(0.010 + px * 1.5, 0.004, off) * smoothstep(0.35, -0.25, q.z / line_r) * smoothstep(1.40, 1.20, length(eye)) : 0.0; float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(-d, n), 0.0, 1.0), 5.0);
	ALBEDO = water_exposure * c + line_colour * line_k * seen * f;
}
