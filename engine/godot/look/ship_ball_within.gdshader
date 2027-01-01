// THE SHIP'S BALL FROM HER SEAT (27 Dec 2026, Gary: "10/10 glass"): from inside, clear acrylic shows next to nothing by day, and that is right: she looks out through it. What tells her that it is there:
// a breath of the sea's moving light on it, high up and broken by the waves, and the joint of its two cast halves. Nothing of the dashboard is mirrored in it: the middle of her view belongs to the sea (Gary, 28 Dec 2026).
// Adds light only; needs render_priority 2 like the ball outside (ship_ball.gdshader).
shader_type spatial;
#ifdef WET
render_mode blend_premul_alpha, unshaded, depth_draw_never, cull_front, shadows_disabled;
#else
render_mode blend_add, unshaded, depth_draw_never, cull_front, shadows_disabled;
#endif
#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/ship_cast.gdshaderinc"
#include "res://look/ship_pane.gdshaderinc"
#ifdef WET      // over the sea: rain and sea water on the glass (adapters/godot/wet_body.gd)
#define WET_GLASS
#include "res://look/sky_dome.gdshaderinc"
#include "res://look/wet.gdshaderinc"
#endif
uniform float worn_k = 0.35; uniform vec3 ahead = vec3(0.0, 0.16, -0.99);      // from her seat scratches are fainter still, and none lies in the middle of her view
uniform float made = 0.55;
uniform float light_k = 0.10; uniform float seat_k = 0.05; uniform float seat_y = -0.42;
varying vec3 at; varying vec3 wpos;
void vertex() { at = VERTEX; wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 n = -normalize(at); vec3 up = normalize((MODEL_MATRIX * vec4(-n, 0.0)).xyz); vec3 soft = w_fill_at(max(water_y - wpos.y, 0.0), 1.0);
	float net = caustic_net(wpos * 1.6, 1.6, water_sun_w, 0.02, TIME); float high = smoothstep(0.35, 0.95, up.y);
	vec3 c = soft * (light_k * high * max(net - 0.7, 0.0) + seat_k * exp(-max(at.y - seat_y, 0.0) * 22.0));
	c += cast_light(soft) * made * 0.7 * cast_joint(-n, length(fwidth(n)) * 0.7);
	if (pane_n > 0) { vec3 V = normalize(wpos - INV_VIEW_MATRIX[3].xyz); vec2 h = pane_lines(at, length(fwidth(at)) * 0.7, normalize((water_sun_w - V) * mat3(MODEL_MATRIX))) * worn_k * smoothstep(0.94, 0.78, dot(-n, ahead)); c += soft * (0.40 * h.x + 1.2 * h.y); }
#ifdef WET
	vec3 V_ = wpos - INV_VIEW_MATRIX[3].xyz; float far_ = length(V_); V_ /= max(far_, 1e-3); vec4 w_ = wet_glass(at, -n, mat3(MODEL_MATRIX), V_, far_ * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y) / max(sqrt(abs(dot(up, V_))), 0.35)) * smoothstep(-0.02, 0.03, wpos.y - wet_sea_y(wpos)); c = c * (1.0 - w_.a) + w_.rgb; ALPHA = w_.a;
#endif
	ALBEDO = water_exposure * c;
}
