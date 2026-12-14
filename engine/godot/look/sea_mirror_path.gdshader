// Sea mirror path pass 0.1.0 (look thread, 14 Dec 2026): drawn only by adapters/godot/sea_mirror.gd's path capture (the
// mirror camera at the eye mirrored in the still level). Writes the water path from the level to what the mirror sees as
// R = exp(-path / 8 m), G = seen (0 = nothing: the underside falls back to the bare mirror). A transmittance blurs
// correctly; a raw distance does not. Any other camera discards it (the floor map's orthographic capture, the main camera).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
global uniform float water_y;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	if (PROJECTION_MATRIX[3][3] > 0.5 || (CAMERA_VISIBLE_LAYERS & (1u << 19u)) == 0u) discard;
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vp.xyz /= vp.w;
	vec3 w = (INV_VIEW_MATRIX * vec4(vp.xyz, 1.0)).xyz;
	vec3 c = INV_VIEW_MATRIX[3].xyz;
	vec3 d = w - c;
	float t = abs(d.y) > 1e-5 ? clamp((water_y - c.y) / d.y, 0.0, 1.0) : 0.0;
	float path = length(d) * (1.0 - t);
	// nothing there, or the world above the still level (a material without the clip, the sky dome): not part of the mirror.
	// R = exp(-path / 8 m), G = 1 where the mirror sees water-world. Written opaque (ALPHA 1): a blended alpha would be
	// overwritten by the opaque world below it (dst alpha 1), so the path rides in the colour, not the alpha.
	bool ok = depth > 1e-6 && w.y < water_y + 0.02;
	ALBEDO = vec3(ok ? max(exp(-path / 8.0), 1e-3) : 0.0, ok ? 1.0 : 0.0, 0.0);
	ALPHA = 1.0;
}
