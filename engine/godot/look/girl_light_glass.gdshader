// THE FILM OF AIR before her face (25 Dec 2026): clear in the middle, a fine bright edge, a soft window of sky high on it.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back, shadows_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
uniform float edge = 0.55; uniform float power = 5.0; uniform float sky_k = 0.10; uniform float wrap_k = 0.0; uniform float caustic_strength = 1.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; PORT_VIEW(wpos); }
void fragment() {
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0); vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	ALBEDO = w_fill_at(max(water_y - wpos.y, 0.0), 1.0) * (edge * pow(1.0 - nv, power) + sky_k * smoothstep(0.82, 0.97, r.y) * smoothstep(1.0, 0.7, nv)) * water_exposure;      // unshaded light goes to the picture as it is, so it must be in the camera's units; and the material needs render_priority 2: the underwater view (0) repaints the whole screen
}
