// Rock shade pass 1.0.0: drawn only by adapters/godot/rock_shade.gd's camera (orthographic, along the sun): r = how far along the beam the first still thing stands, from the camera
// less BACK (m; half floats are finest near 0), g = 1 where there is one. Every other camera discards it: only this one sees layer 15 and not the sun's layer 18.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float back = 60.0;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	if (PROJECTION_MATRIX[3][3] < 0.5 || (CAMERA_VISIBLE_LAYERS & (1u << 14u)) == 0u || (CAMERA_VISIBLE_LAYERS & (1u << 17u)) != 0u) discard;
	float d = texture(depth_tex, SCREEN_UV).r; vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	ALBEDO = d > 1e-6 ? vec3(-v.z / v.w - back, 1.0, 0.0) : vec3(0.0); ALPHA = 1.0;
}
