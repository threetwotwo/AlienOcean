// A LIT SCREEN IN THE SUB (26 Dec 2026, thread "Design and build the ships"): shows a picture as bright by day as by night, with round corners and dark glass round it.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform sampler2D page : source_color, filter_linear_mipmap;
uniform vec2 part = vec2(0.0, 0.5);      // where its share of the page begins (x) and how wide it is
uniform vec2 size = vec2(0.276, 0.160);      // m
uniform float glow = 0.0;      // 0 = off
uniform sampler2D seen : source_color, filter_linear;      // what Atlas sees (adapters/godot/atlas_lens.gd)
uniform float iris = 0.0;      // how far his lens has opened over the page: a round opening from the middle, 1 = all of it
void fragment() {
	vec2 p = (UV - 0.5) * size; vec2 q = abs(p) - size * 0.5 + 0.018; float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.018; if (d > 0.0) discard;
	vec3 c = texture(page, vec2(part.x + UV.x * part.y, UV.y)).rgb;
	if (iris > 0.0) {      // his picture, a dark ring where it opens, a little darker toward its rim as any lens is
		float r = length(p) / length(size * 0.5); float e = iris * 1.12 - r; float w = max(fwidth(r), 1e-4); vec3 s = texture(seen, UV).rgb * (1.0 - 0.35 * r * r);
		c = mix(c, vec3(0.0), smoothstep(-0.10, -0.02, e)); c = mix(c, s, smoothstep(-w, w, e));
	}
	ALBEDO = c * glow + vec3(0.004, 0.010, 0.014);      // unshaded = already in the camera's units
}
