// A body in the light of the plankton round it 1.0.0 (29 Dec 2026, Gary: "shouldn't the animal get slightly lit by the bio plankton too"): laid over its own skin (material_overlay, so bones and pictures stay its own;
// adapters/godot/plankton_skin.gd light()). Each spot looks a hand's breadth out along its normal: how much glows there (the coarse map of look/plankton_water.glsl). Always under the rim: the shape stays dark.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_back;
#include "res://fish/giant_lift.gdshaderinc"
uniform sampler3D map : filter_linear, repeat_enable;
uniform vec3 box_mid; uniform vec3 box = vec3(1.0); uniform float level = 1.0; uniform float share = 1.0; uniform float sea_y = 0.0;
uniform float phase = 0.0; uniform bool bends = false; uniform float reach = 0.3;
varying vec3 v_at; varying vec3 v_n;
void vertex() {
	vec3 a = VERTEX, n = NORMAL;
	if (bends) { float e = 0.004 * len_m, y = lift_at(VERTEX, COLOR, phase); a.y += y; n = normalize(n - vec3(mode == 1 ? (lift_at(VERTEX + vec3(e, 0.0, 0.0), COLOR, phase) - y) / e : 0.0, 0.0, (lift_at(VERTEX + vec3(0.0, 0.0, e), COLOR, phase) - y) / e) * n.y); }
	v_at = (MODEL_MATRIX * vec4(a, 1.0)).xyz; v_n = normalize(mat3(MODEL_MATRIX) * n);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v_at + (CAMERA_POSITION_WORLD - v_at) * 0.005, 1.0);
}
float glow(vec3 x) { vec3 o = abs(x - box_mid) / box; return min(textureLod(map, x / box, 0.0).x, 1.5) * (1.0 - smoothstep(0.40, 0.47, max(o.x, max(o.y, o.z)))); }
void fragment() {
	bool over = CAMERA_POSITION_WORLD.y > sea_y; if (over && v_at.y < sea_y) discard;      // (from over the sea it is seen through the surface, which knows nothing of this)
	vec3 n = normalize(v_n), at = v_at; float up = max(at.y - sea_y + 0.15, 0.0); at.y = min(at.y, sea_y - 0.15);
	float e = 0.6 * glow(at + n * reach) + 0.4 * glow(at + n * reach * 2.4 - vec3(0.0, 0.1, 0.0)), side = 1.0 - max(dot(n, normalize(CAMERA_POSITION_WORLD - v_at)), 0.0);
	ALBEDO = vec3(0.0, 0.11, 1.0) * level * share * e * mix(0.30, 1.0, side * sqrt(side)) * exp(-up / 0.7);
}
