// A LIT SCREEN IN THE SUB (26 Dec 2026, thread "Design and build the ships"): shows a picture as bright by day as by night, with round corners and dark glass round it.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform sampler2D page : source_color, filter_linear_mipmap;
uniform vec2 part = vec2(0.0, 0.5);      // where its share of the page begins (x) and how wide it is
uniform vec2 size = vec2(0.276, 0.160);      // m
uniform float glow = 0.0;      // 0 = off
void fragment() {
	vec2 p = (UV - 0.5) * size; vec2 q = abs(p) - size * 0.5 + 0.018; float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.018; if (d > 0.0) discard;
	ALBEDO = texture(page, vec2(part.x + UV.x * part.y, UV.y)).rgb * glow + vec3(0.004, 0.010, 0.014);      // unshaded = already in the camera's units
}
