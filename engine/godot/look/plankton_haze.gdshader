// Plankton haze over the picture (29 Dec 2026): look/plankton_haze.glsl's small picture, laid over the under-water view without crossing an edge
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D haze : filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 hue = vec3(0.0, 0.70, 11.3);
uniform vec3 hot = vec3(0.0, 1.7, 10.8);      // where the water is torn the most: as dolphins' tails in the photos, blue going over into cyan, not into white
uniform float whole = 0.030;      // cd/m2 at which it is all that
uniform float level = 1.0;      // cd/m2 to the picture's own numbers
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0); float far = length(v.xyz / v.w);
	ivec2 n = textureSize(haze, 0); vec2 q = SCREEN_UV * vec2(n) - 0.5; ivec2 b = ivec2(floor(q)); vec2 f = fract(q); float s = 0.0, w = 0.0;
	for (int j = -1; j < 3; j++) for (int i = -1; i < 3; i++) {
		vec2 t = texelFetch(haze, clamp(b + ivec2(i, j), ivec2(0), n - 1), 0).rg, o = abs(vec2(float(i), float(j)) - f); float k = max(1.0 - o.x * 0.5, 0.0) * max(1.0 - o.y * 0.5, 0.0) / (0.02 + abs(1.0 / t.g - 1.0 / far) * 4.0);
		s += t.r * k; w += k;
	}
	s /= max(w, 1e-6); ALBEDO = mix(hue, hot, smoothstep(0.12, 0.85, s / whole)) * level * s; ALPHA = clamp(3.0 * ALBEDO.b, 1e-3, 1.0); ALBEDO /= ALPHA;
}
