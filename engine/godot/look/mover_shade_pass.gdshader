// Mover shade pass 0.1.0 (look thread, 14 Dec 2026): drawn only by adapters/godot/mover_shade.gd's camera (orthographic, along the
// sun, sees only the movers and this quad). Writes R = the nearest mover's depth along the beam from the camera minus 40 m (m), G = 1 where a
// mover is. Written opaque (ALPHA 1): a blended alpha would be overwritten. Any camera that sees layer 1 (the world) discards it.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	if ((CAMERA_VISIBLE_LAYERS & 1u) != 0u || (CAMERA_VISIBLE_LAYERS & (1u << 18u)) == 0u) discard;
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vp.xyz /= vp.w;
	bool ok = depth > 1e-6;
	ALBEDO = vec3(ok ? -vp.z - 40.0 : 0.0,   // minus mover_shade.gd BACK_M: half-float precision near 0
		 ok ? 1.0 : 0.0, 0.0);
	ALPHA = 1.0;
}
