// What grows on a rock does not stop at a line: it runs out over the stone as a thin crust with a ragged, rounded edge (28 Dec 2026, Gary: "Can we have better mesh blending?"). The crust is drawn on the stone's own skin, pixel by pixel, from a
// picture seen from above of where the two meet and in what colour (tools/rock_cast/crust_map.py; a level's "ledges": "crust"). Every place is stone or crust, never half of each. Needs coral_tree_noise.gdshaderinc.
uniform float crust_k = 0.0;                              // how far it runs out, 1 = a finger to two hands; 0 = none: it ends at the line
uniform sampler2D crust_c : source_color, filter_linear, repeat_disable;      // the neighbour's paint, alpha = how close the line is: 1 there, 0 at the reach
uniform sampler2D crust_y : filter_linear, repeat_disable;                    // red, green: between what heights the line runs here; blue, alpha: the way out from it (x, z), as long as there is room for a crust: 1 = open stone before a root's end, near 0 = a gap between two roots, which must stay a gap
uniform vec4 crust_at = vec4(0.0);                        // its corner x, z and its size, m
uniform vec3 crust_h = vec3(0.0, 1.0, 0.45);              // the heights at red 0 and 1, and the reach, m
const float CRUST_M = 0.016, CRUST_RIM = 0.022;           // how thick it is, and within how far of its edge it has that

// The two sides lean to each other in colour: the nearer the edge, the more the flesh has of the grey rose of the stone
vec3 crust_tone(vec3 c, float t) { return mix(c, dot(c, vec3(0.3, 0.55, 0.15)) * vec3(1.16, 0.97, 0.90), t); }
const float CRUST_LINE = 0.38;                            // how much of it right where the two meet
float crust_near(vec3 p) {      // for the skin of what grows there: 1 at the line, 0 from two hands off
	vec2 u = (p.xz - crust_at.xy) / crust_at.zw; if (any(lessThan(u, vec2(0.0))) || any(greaterThan(u, vec2(1.0)))) return 0.0;
	float a = textureLod(crust_c, u, 0.0).a; if (a <= 0.0) return 0.0; vec2 h = mix(crust_h.xx, crust_h.yy, textureLod(crust_y, u, 0.0).rg);
	return 1.0 - smoothstep(0.02, 0.30, length(vec2((1.0 - a) * crust_h.z, max(max(h.x - 0.03 - p.y, p.y - h.y - 0.03), 0.0))));
}
// Towards which side that skin turns for the light from all round: a root's flank looks at the sunlit stone beside it and is warm, the flat crust looks up into blue water. Within a hand of the line the flank turns up too, or the two part in colour right there
vec3 crust_skin(vec3 p, vec3 n) { float k = crust_near(p); return normalize(n + vec3(0.0, 3.0 * k * k * k, 0.0)); }
struct Crust { float on; float film; float in_m; vec3 paint; vec3 lean; float line; };      // on: 1 = crust; film: before it, where only a thin film of its colour lies on the stone; in_m: m inside its edge (outside: below 0); lean: how its thickness and the neighbour's foot tilt the skin; line: 1 where the two meet, 0 a few hands off
Crust crust_here(vec3 p, vec3 n, float px, float open) {      // open: 1 on the stone's face, 0 in its pits: a crust bridges none of them at its edge
	Crust o = Crust(0.0, 0.0, -1.0, vec3(0.0), vec3(0.0), 0.0); vec2 u = (p.xz - crust_at.xy) / crust_at.zw; if (any(lessThan(u, vec2(0.0))) || any(greaterThan(u, vec2(1.0)))) return o;
	vec4 c = textureLod(crust_c, u, 0.0); if (c.a <= 0.0) return o;
	vec4 y = textureLod(crust_y, u, 0.0); vec2 h = mix(crust_h.xx, crust_h.yy, y.rg); float e = (1.0 - c.a) * crust_h.z, dy = max(max(h.x - 0.03 - p.y, p.y - h.y - 0.03), 0.0), s = length(vec2(e, dy)); if (s > crust_h.z) return o;
	vec2 way = y.ba * 2.0 - 1.0; float room = clamp(length(way), 0.0, 1.0); way /= max(room, 0.05); vec3 out_ = vec3(way.x, 0.0, way.y) * e / max(s, 1e-3); out_.y = sign(p.y - 0.5 * (h.x + h.y)) * dy / max(s, 1e-3); out_ -= n * dot(out_, n);
	float flat_ = mix(0.15, 1.0, smoothstep(0.15, 0.55, n.y)); room *= flat_;      // down a wall roots hang, they do not spread
	vec4 a = ct_noise(p * 2.7 + 5.0), b = ct_noise(p * 8.0 + 2.0), f = ct_noise(p * 24.0 + 8.0), w = warts(p + 9.0, 0.15, 1.2); float t = clamp((a.x - 0.32) / 0.46, 0.0, 1.0), wild = flat_ * (0.55 + 0.45 * room) * (0.30 + 0.70 * smoothstep(0.35, 0.60, ct_noise(p * 1.7 + 17.0).x));      // broad: where it has room it runs far; then a few round lobes, and long quiet stretches between them (small teeth all along looked like a saw or frayed cloth; crumbs before it like flakes of paint)
	float wide = crust_k * (flat_ * 0.024 + 0.16 * min(room, 0.25) + 0.20 * room * t * t * (3.0 - 2.0 * t)); o.in_m = wide + wild * (0.032 * w.x + 0.075 * (b.x - 0.5)) + 0.010 * (f.x - 0.5) - 0.010 * (1.0 - open) - s; o.on = smoothstep(-px, px, o.in_m); o.film = smoothstep(-0.16, 0.16, 1.0 + o.in_m / (0.03 + 0.08 * room) - 0.15 - (0.8 * f.x + 0.35 * (1.0 - open) + 0.25 * b.x)) * smoothstep(crust_h.z, 0.7 * crust_h.z, s);      // grain by grain, dense at the crust, single specks farther out: with one edge of its own it was a wet stain
	vec3 g = crust_k * 0.20 * room * 6.0 * t * (1.0 - t) / 0.46 * 2.7 * a.yzw + wild * (0.032 / 0.15 * w.yzw + 0.075 * 8.0 * b.yzw) + 0.010 * 24.0 * f.yzw - out_; g -= n * dot(g, n); g /= max(1.0, length(g) / 1.5);
	float l = dot(c.rgb, vec3(0.3, 0.55, 0.15)); o.paint = crust_tone(c.rgb, 0.12 * clamp((l - 0.19) / 0.2, 0.0, 1.0)) * (l > 0.19 ? 0.19 / l + 0.35 * (1.0 - 0.19 / l) : 1.0);      // (a root's tip is pale: as pale again on sunlit stone the crust lay there like wet paper)
	 o.line = 1.0 - s / crust_h.z; o.lean = -g * CRUST_M / CRUST_RIM * exp(-max(o.in_m, 0.0) / CRUST_RIM) * o.on * clamp(CRUST_RIM / px, 0.0, 1.0) + out_ * 0.60 * exp(-s / 0.07); return o;
}
