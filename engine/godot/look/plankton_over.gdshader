// A swimmer seen from over a glowing sea 1.0.0 (29 Dec 2026): it stands between the eye and the glow under it, so it is a dark shape in it. The glow is worked out against the sea's surface and
// knows nothing of the body (look/plankton_haze.glsl), so the body itself takes the light away here, drawn between the glow (2) and the points on its skin (4). Only when the eye is over the sea
// (adapters/godot/plankton_skin.gd). The deeper it swims the less of it shows.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled, cull_back;
#include "res://fish/giant_lift.gdshaderinc"
uniform float phase = 0.0; uniform bool bends = false; uniform float sea_y = 0.0; uniform float dark = 0.85;
varying float v_deep; varying float v_free;
void vertex() {
	vec3 a = VERTEX; if (bends) a.y += lift_at(VERTEX, COLOR, phase);
	vec3 at = (MODEL_MATRIX * vec4(a, 1.0)).xyz, up = CAMERA_POSITION_WORLD - at; v_deep = max(sea_y - at.y, 0.0) * length(up) / max(up.y, 0.05);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	vec2 d = (inverse(MODEL_MATRIX) * vec4(up, 0.0)).xy; float t = -dot(VERTEX.xy, d) / max(dot(d, d), 1e-6); v_free = bends && t > 0.0 && VERTEX.z < 0.25 * len_m ? smoothstep(0.055, 0.1, length(VERTEX.xy + d * t) / len_m) : 1.0;      // a fin on the far side does not darken the trunk before it a second time
	if (at.y < sea_y) { vec4 c = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + up * clamp((sea_y + 0.55 - at.y) / max(up.y, 1e-3), 0.0, 0.95), 1.0); POSITION.z = c.z / c.w * POSITION.w; }      // just over the waves, as the points
}
void fragment() { ALBEDO = vec3(1.0 - dark * exp(-0.10 * v_deep) * smoothstep(0.0, 0.3, v_deep) * v_free); }
