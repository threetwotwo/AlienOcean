// THE FILM OF AIR before her face (25 Dec 2026): clear in the middle, a fine bright edge, a soft window of sky high on it. Hers is there only under water (only_under 1): it ends at the water's line.
// A material with this shader needs render_priority 2 (girl_model.gd), or the full-screen underwater view paints over it.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back, shadows_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
uniform float edge = 0.55; uniform float power = 5.0; uniform float sky_k = 0.10; uniform float only_under = 0.0; uniform float wrap_k = 0.0; uniform float caustic_strength = 1.0;
// THE SHIP'S CLEAR BALL: where the two rubber wheels run they have polished a dull band into it, longest the way it dives (27 Dec 2026). tracks 0: none.
uniform float tracks = 0.0; uniform vec3 track_at = vec3(0.592, 0.012, 0.986);
varying vec3 wpos; varying vec3 opos;
float worn_way(vec3 p) {
	vec3 a = vec3(abs(p.x), p.yz); float dive = smoothstep(0.027, 0.017, abs(a.x - track_at.x)) * smoothstep(0.62, 0.30, abs(atan(a.y, a.z) - atan(track_at.y, track_at.z))) * step(0.0, a.z);
	float lean = smoothstep(0.027, 0.017, abs(a.z - track_at.z)) * smoothstep(0.30, 0.10, abs(a.y - track_at.y)) * 0.5;
	float lines = 0.62 + 0.38 * sin(a.x * 1900.0) * sin(a.x * 731.0 + 1.3); return max(dive * lines, lean);
}
void vertex() { opos = VERTEX; wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; PORT_VIEW(wpos); }
void fragment() {
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0); vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float under = mix(1.0, smoothstep(0.0, 0.03, water_y - wpos.y), only_under);
	float z = max(water_y - wpos.y, 0.0), ru = 0.5 + 0.5 * r.y; vec3 here = w_sheen_here(w_fill_here(wpos, r, z, ru), z, ru);      // what shines in it comes from where it looks: in a cave there is little
	ALBEDO = under * water_exposure * w_fill_at(z, 1.0) * here * (      // in the camera's units, like the underwater view itself
		edge * pow(1.0 - nv, power) + sky_k * smoothstep(0.82, 0.97, r.y) * smoothstep(1.0, 0.7, nv) + (tracks > 0.0 ? tracks * worn_way(opos) : 0.0));
}
