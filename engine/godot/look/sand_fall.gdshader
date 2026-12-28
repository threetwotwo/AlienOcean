// FALLING SAND 0.1.0 (28 Dec 2026, sand thread): grains that slide off a back and rain down. One draw for all of them; a drop is a small bunch of grains, placed from its own numbers and its age, no state (adapters/godot/sand_back.gd).
//   MODEL_MATRIX: [3] where it let go, [0] how fast it moved, [1] (when, how long it is seen, its number), [2] (the floor's height, how wide the bunch, 0)
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;
#include "res://look/water_physics.gdshaderinc"
uniform float now = 0.0;
varying flat vec3 col;
void vertex() {
	vec3 h = COLOR.rgb; float age = now - MODEL_MATRIX[1].x, life = MODEL_MATRIX[1].y; h = fract(h + MODEL_MATRIX[1].z * vec3(1.0, 1.7, 2.3)); vec3 r = h * 2.0 - 1.0;
	float sink = mix(0.05, 0.17, h.x * h.x), k = 0.28 * (1.0 - exp(-max(age, 0.0) / 0.28)); vec3 p = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * k + r * MODEL_MATRIX[2].y * (0.5 + 1.6 * max(age, 0.0)); p.y -= sink * max(age - 0.05, 0.0);
	float lies = step(p.y, MODEL_MATRIX[2].x), s = 0.0011 * mix(0.6, 1.3, h.y) * step(0.0, age) * (1.0 - smoothstep(0.7 * life, life, age)) * (1.0 - lies);
	vec4 v = VIEW_MATRIX * vec4(p, 1.0); float px = -v.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), least = 0.6 * px; s = s <= 0.0 || h.z > s / least + 0.25 ? 0.0 : max(s, least);
	v.xy += VERTEX.xy * vec2(1.0, 1.0 + 4.0 * sink) * s; VERTEX = v.xyz; NORMAL = (VIEW_MATRIX * vec4(normalize(vec3(0.0, 1.0, 0.0) + 0.5 * INV_VIEW_MATRIX[2].xyz), 0.0)).xyz; col = w_floor_nits() * water_exposure * mix(0.62, 1.15, h.y);      // lit as the floor it came from
}
void fragment() { ALBEDO = col; }
