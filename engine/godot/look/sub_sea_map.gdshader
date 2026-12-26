// THE SEA FLOOR ROUND THE SUB, seen from above, ahead = up (26 Dec 2026, thread "Design and build the ships"). heights: metres of the ground, one cell a texel, wrapped round the world
// (cockpit.gd fills it with rays). Near the keel is pale, deep is dark, lit from the upper left so that a hill reads as a hill; a fine line every 3 m; a bright ochre line where the ground is as high as the keel,
// and quiet warm rock inside it. Idea: Thalassa v20.19 cockpit-mfd.js, terrain scan.
shader_type canvas_item;
uniform sampler2D heights : repeat_enable, filter_nearest;
uniform vec2 at; uniform float yaw; uniform float keel; uniform float span = 80.0; uniform float reach = 34.0; uniform vec2 wide = vec2(1.0); uniform float open = 1.0;
float cell(vec2 i) { return texelFetch(heights, ivec2(mod(i, 64.0)), 0).r; }
float ground(vec2 u) {      // a soft curve through the cells (cubic), so the lines run round and not in steps
	vec2 t = u * 64.0 - 0.5; vec2 i = floor(t), f = t - i; vec2 a = 1.0 - f; vec4 x = vec4(a.x * a.x * a.x, 4.0 - 6.0 * f.x * f.x + 3.0 * f.x * f.x * f.x, 4.0 - 6.0 * a.x * a.x + 3.0 * a.x * a.x * a.x, f.x * f.x * f.x) / 6.0;
	vec4 y = vec4(a.y * a.y * a.y, 4.0 - 6.0 * f.y * f.y + 3.0 * f.y * f.y * f.y, 4.0 - 6.0 * a.y * a.y + 3.0 * a.y * a.y * a.y, f.y * f.y * f.y) / 6.0; float h = 0.0;
	for (int n = 0; n < 4; n++) for (int m = 0; m < 4; m++) h += max(cell(i + vec2(float(m), float(n)) - 1.0), -60.0) * x[m] * y[n];
	return h;
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * wide * reach; float c = cos(yaw), s = sin(yaw); vec2 w = at + vec2(c * p.x + s * p.y, -s * p.x + c * p.y); vec2 u = w / span;
	float h = ground(u); float under = keel - h; float k = clamp(under / 18.0, 0.0, 1.0); float fw = max(fwidth(h), 1e-4);
	vec3 col = mix(vec3(0.10, 0.40, 0.44), vec3(0.015, 0.075, 0.12), pow(k, 0.6)); vec3 rock = mix(vec3(0.42, 0.27, 0.10), vec3(0.20, 0.13, 0.07), clamp(-under / 6.0, 0.0, 1.0)); col = mix(col, rock, smoothstep(0.1, -0.1, under));
	float e = 1.0 / 64.0; vec2 g = vec2(ground(u + vec2(e, 0.0)) - ground(u - vec2(e, 0.0)), ground(u + vec2(0.0, e)) - ground(u - vec2(0.0, e))) / (2.0 * span * e);
	vec2 q = vec2(c * g.x - s * g.y, s * g.x + c * g.y); float lit = dot(normalize(vec3(-q.x, -q.y, 0.9)), normalize(vec3(-0.6, -0.6, 0.7))); col *= 0.45 + 0.85 * clamp(lit, 0.0, 1.0);
	float l = abs(fract(h / 3.0 - 0.5) - 0.5) * 3.0 / fw; col += vec3(0.05, 0.12, 0.12) * (1.0 - clamp(l - 0.4, 0.0, 1.0)) * step(0.0, under);
	float own = abs(under) / fw; col = mix(vec3(1.0, 0.66, 0.24), col, clamp(own - 1.2, 0.0, 1.0));
	if (h < -45.0) col = vec3(0.015, 0.06, 0.09);
	float r = length(p); col = mix(vec3(0.012, 0.05, 0.07), col, 1.0 - smoothstep(open * open * 75.0 - 3.0, open * open * 75.0, r));
	COLOR = vec4(col, 1.0);
}
