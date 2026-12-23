// Blockout bubble bed 0.1.0 (23 Dec 2026): the clear slime a parrotfish sleeps in: nearly nothing in the middle, a pale rim. It is spun from the
// mouth (-Z) backwards: done = how far, 0..1. Drawn after the underwater view, so it carries the water's part itself (as blockout_silt.gdshader).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, fog_disabled, shadows_disabled;
#include "res://look/water_physics.gdshaderinc"
uniform float done = 1.0;
varying vec3 own;
void vertex() { own = VERTEX; }
void fragment() {
	float at = own.z + 0.5;                                   // 0 at the mouth, 1 at the tail
	float edge = done * 1.08;
	if (at > edge) discard;
	vec3 eye = CAMERA_POSITION_WORLD; vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; float len = length(w - eye); vec3 dir = (w - eye) / max(len, 1e-3);
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	float lip = done < 0.99 ? smoothstep(edge - 0.07, edge, at) : 0.0;      // the open end
	float wrinkle = 0.5 + 0.5 * sin(own.x * 31.0 + 4.0 * sin(own.z * 17.0)) * sin(own.y * 27.0 + 2.0);
	vec3 nits = w_floor_nits() * 1.5 * exp(-w_c_eye() * len) + w_glow(dir, max(water_y - eye.y, 0.0), len);
	ALBEDO = nits * water_exposure;
	ALPHA = clamp(0.10 + 0.62 * rim + 0.45 * lip + 0.07 * wrinkle, 0.0, 0.85);
}
