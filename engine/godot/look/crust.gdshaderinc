// What grows on a rock does not stop at a line: it runs out over the stone as a thin crust with a ragged, rounded edge (28 Dec 2026, Gary: "Can we have better mesh blending?"). The crust is drawn on the stone's own skin, pixel by pixel, from a
// picture seen from above of where the two meet and in what colour (tools/rock_cast/crust_map.py; a level's "ledges": "crust"). Every place is stone or crust, never half of each. Needs coral_tree_noise.gdshaderinc.
uniform float crust_k = 0.0;                              // how far it runs out, 1 = a finger to two hands; 0 = none: it ends at the line
uniform sampler2D crust_c : source_color, filter_linear, repeat_disable;      // the neighbour's paint, alpha = how far the line is: 0 at the reach, 1 as far under the neighbour's body as CRUST_IN
uniform sampler2D crust_y : filter_linear, repeat_disable;                    // red: how high the line runs here; green: how steeply the neighbour's side stands there, 0 = it lies flat, 1 = a flank; blue, alpha: the way out from it (x, z), as long as there is room for a crust: 1 = open stone before a root's end, near 0 = a gap between two roots, which must stay a gap
uniform vec4 crust_at = vec4(0.0);                        // its corner x, z and its size, m
uniform vec3 crust_h = vec3(0.0, 1.0, 0.45);              // the heights at red 0 and 1, and the reach, m
const float CRUST_TALL = 0.13;                            // so far above and below that height it counts as beside the line, m
const float CRUST_IN = 0.10;                              // (tools/rock_cast/crust_map.py IN)
const float CRUST_M = 0.016, CRUST_RIM = 0.022;           // how thick it is, and within how far of its edge it has that

// The two sides lean to each other in colour: the nearer the edge, the more the flesh has of the grey rose of the stone
vec3 crust_tone(vec3 c, float t) { return mix(c, dot(c, vec3(0.3, 0.55, 0.15)) * vec3(1.16, 0.97, 0.90), t); }
const float CRUST_LINE = 0.28;                            // how much of it right where the two meet
float crust_worn(float s, float steep) { return steep * (1.0 - smoothstep(0.02, 0.16, s)); }      // where the coat of fine hairs is worn off, on both sides of the line: it whitens what one looks along, so the flat crust was a pale ribbon beside a root's steep flank (29 Dec). Where the root lies flat too both keep it
vec2 crust_near(vec3 p) {      // for the skin of what grows there: 1 at the line, 0 from two hands off; and how worn its coat is
	vec2 u = (p.xz - crust_at.xy) / crust_at.zw; if (any(lessThan(u, vec2(0.0))) || any(greaterThan(u, vec2(1.0)))) return vec2(0.0);
	float a = textureLod(crust_c, u, 0.0).a; if (a <= 0.0) return vec2(0.0); vec2 y = textureLod(crust_y, u, 0.0).rg;
	float s = length(vec2(crust_h.z - a * (crust_h.z + CRUST_IN), max(abs(p.y - mix(crust_h.x, crust_h.y, y.r)) - CRUST_TALL, 0.0))); return vec2(1.0 - smoothstep(0.02, 0.30, s), crust_worn(s, y.g));
}
// Towards which side that skin turns for the light from all round: a root's flank looks at the sunlit stone beside it and is warm, the flat crust looks up into blue water. Within a hand of the line the flank turns up too, or the two part in colour right there
vec3 crust_skin(vec3 n, float k) { return normalize(n + vec3(0.0, 3.0 * k * k * k, 0.0)); }
struct Crust { float on; float film; float in_m; vec3 paint; vec3 lean; float line; float worn; };      // on: 1 = crust; film: before it, where only a thin film of its colour lies on the stone; in_m: m inside its edge (outside: below 0); lean: how its thickness and the neighbour's foot tilt the skin; line: 1 where the two meet, 0 a few hands off
Crust crust_here(vec3 p, vec3 n, float px, float open) {      // open: 1 on the stone's face, 0 in its pits: a crust bridges none of them at its edge
	Crust o = Crust(0.0, 0.0, -1.0, vec3(0.0), vec3(0.0), 0.0, 0.0); vec2 u = (p.xz - crust_at.xy) / crust_at.zw; if (any(lessThan(u, vec2(0.0))) || any(greaterThan(u, vec2(1.0)))) return o;
	vec4 c = textureLod(crust_c, u, 0.0); if (c.a <= 0.0) return o;
	vec4 y = textureLod(crust_y, u, 0.0); float over = p.y - mix(crust_h.x, crust_h.y, y.r), e = crust_h.z - c.a * (crust_h.z + CRUST_IN), dy = max(abs(over) - CRUST_TALL, 0.0), s = dy > 0.0 ? length(vec2(e, dy)) : e, s0 = max(s, 0.0); if (s > crust_h.z) return o;      // s: below 0 under the body itself, so that the line runs smoothly between the picture's texels
	vec2 way = y.ba * 2.0 - 1.0; float room = clamp(length(way), 0.0, 1.0); way /= max(room, 0.05); vec3 out_ = vec3(way.x, 0.0, way.y) * max(e, 0.0) / max(s0, 1e-3); if (s0 < 0.01) out_ = vec3(way.x, 0.0, way.y); out_.y = sign(over) * dy / max(s0, 1e-3); out_ -= n * dot(out_, n);
	float flat_ = smoothstep(0.20, 0.50, n.y); room *= flat_;      // down a wall roots hang, they do not spread: there the crust goes back under them. How the stone lies as a whole the picture knows (crust_map.py lies); here only the face under a ledge is left out (asked pixel by pixel the slope has the bumps of the stone in it, and the edge got teeth)
	vec4 a = ct_noise(p * 2.7 + 5.0), b = ct_noise(p * 8.0 + 2.0), f = ct_noise(p * 24.0 + 8.0); float t = clamp((a.x - 0.32) / 0.46, 0.0, 1.0), calm = 0.10 + 0.90 * room, wild = flat_ * calm * (0.30 + 0.70 * smoothstep(0.35, 0.60, ct_noise(p * 1.7 + 17.0).x));      // broad: where it has room it runs far; then a few broad lobes, and long quiet stretches between them (small teeth all along looked like a saw or frayed cloth; crumbs before it like flakes of paint). calm: along a root's side it is a quiet band; one looks along it, and lobes of a hand stood there like the teeth of a saw
	float wide = crust_k * (0.024 - 0.055 * (1.0 - flat_) + 0.16 * min(room, 0.25) + 0.20 * room * t * t * (3.0 - 2.0 * t)); o.in_m = wide + wild * (0.014 + 0.095 * (b.x - 0.5)) + flat_ * (0.4 + 0.6 * room) * (0.010 * (f.x - 0.5) - 0.010 * (1.0 - open)) - s; o.on = smoothstep(-px, px, o.in_m); o.film = smoothstep(-0.16, 0.16, 1.0 + o.in_m / (0.03 + 0.08 * room) - 0.15 - (0.8 * f.x + 0.35 * (1.0 - open) + 0.25 * b.x)) * smoothstep(crust_h.z, 0.7 * crust_h.z, s0);      // grain by grain, dense at the crust, single specks farther out: with one edge of its own it was a wet stain
	vec3 g = crust_k * 0.20 * room * 6.0 * t * (1.0 - t) / 0.46 * 2.7 * a.yzw + wild * 0.095 * 8.0 * b.yzw + flat_ * (0.4 + 0.6 * room) * 0.010 * 24.0 * f.yzw - out_; g -= n * dot(g, n); g /= max(1.0, length(g) / 1.5);
	float l = dot(c.rgb, vec3(0.3, 0.55, 0.15)); o.paint = crust_tone(c.rgb, 0.12 * clamp((l - 0.19) / 0.2, 0.0, 1.0)) * (l > 0.19 ? 0.19 / l + 0.35 * (1.0 - 0.19 / l) : 1.0);      // (a root's tip is pale: as pale again on sunlit stone the crust lay there like wet paper)
	o.line = 1.0 - s0 / crust_h.z; o.worn = crust_worn(s0, y.g); o.lean = -g * CRUST_M / CRUST_RIM * exp(-max(o.in_m, 0.0) / CRUST_RIM) * o.on * clamp(CRUST_RIM / px, 0.0, 1.0) + out_ * 0.60 * exp(-s0 / 0.07); return o;
}
