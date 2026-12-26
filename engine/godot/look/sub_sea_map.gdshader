// THE SEA FLOOR ROUND THE SUB, seen from above, ahead = up (26 Dec 2026, thread "Design and build the ships"). heights: metres of the ground, one cell a texel, wrapped round the world
// (cockpit.gd fills it with rays). Deep is dark, near the keel is pale, what stands higher than the keel is ochre; a fine line every 2 m of depth. Idea: Thalassa v20.19 cockpit-mfd.js, terrain scan.
shader_type canvas_item;
uniform sampler2D heights : repeat_enable, filter_linear;
uniform vec2 at; uniform float yaw; uniform float keel; uniform float span = 80.0; uniform float reach = 34.0; uniform vec2 wide = vec2(1.0);
void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * wide * reach; float c = cos(yaw), s = sin(yaw); vec2 w = at + vec2(c * p.x + s * p.y, -s * p.x + c * p.y);
	float h = texture(heights, w / span).r; float under = keel - h; float k = clamp(under / 24.0, 0.0, 1.0);
	vec3 col = mix(vec3(0.36, 0.80, 0.78), vec3(0.02, 0.13, 0.22), pow(k, 0.55)); col = mix(col, vec3(0.93, 0.62, 0.20), smoothstep(0.3, -0.3, under));
	vec2 e = vec2(1.0 / 64.0, 0.0); vec2 g = vec2(texture(heights, w / span + e.xy).r - h, texture(heights, w / span + e.yx).r - h); col *= clamp(1.0 + 0.16 * (g.x + g.y), 0.6, 1.4);
	float f = h / 2.0; float l = abs(fract(f - 0.5) - 0.5) / max(fwidth(f), 1e-4); col = mix(col * 1.35 + 0.03, col, clamp(l - 0.3, 0.0, 1.0));
	if (h < -900.0) col = vec3(0.02, 0.07, 0.11);
	float r = length(p); float px = fwidth(r); for (float q = 10.0; q < 31.0; q += 10.0) col += 0.10 * (1.0 - clamp(abs(r - q) / px, 0.0, 1.0));
	COLOR = vec4(col, 1.0);
}
