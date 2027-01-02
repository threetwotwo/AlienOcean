// THE SHIP'S SCARS (27 Dec 2026, thread "Design and build the ships"): core/m09_vessel/ship_scars.gd says where paint was taken, how much, and which way the rock went; here the lacquer breaks along its own grain.
// In the order it was laid on: scuffed lacquer (matt, paler), then the pale primer as a thin rim, then bare metal. One look into the box for every point of the hull, and nothing more where nothing happened.
// 29 Dec 2026 (the catalogue: "Damage looks like flat grey stickers."): the metal gives way under a hard blow, a smooth dent with a raised rim that bends every reflection; the edge of the paint stands up and catches the light from every distance at which one sees the chip;
// what lies bare is bright brushed metal, not grey paint.
// 29 Dec 2026, second pass (Gary: "Check values. Add more layers. If not they would still look like stickers. Can de dent system be improved too"). Seen in grey, metal and orange paint were equally light, and only their hue told them apart. Now
// (1) every layer has its own lightness: matt scuffed paint, paint worn thin (deep orange), pale primer, dark undercoat, metal with gouges in it; each comes to light by its own grain, so they never run round a hole as even rings;
// (2) a dent is a real hollow: the skin itself goes in (scar_dent moves the points of the model too), folded like sheet metal, with a crest round it, dark at its bottom; (3) paint breaks where the metal bends, so what is torn follows the dent.
uniform float scar_k = 0.0;          // 0: it never touched anything
uniform sampler3D scar_box : filter_linear, repeat_disable;      // rgb = the way it was dragged (its length: 1 dragged, 0 a straight blow), a = how much paint is gone
// 2 Jan 2027 (the catalogue: "a jagged tangle, like a stamped picture"): what dragging leaves is a few long gouges for each scrape, each scrape with its own straight frame (scar_gouges). Before, all took their lines from one grain laid through the whole ship, along a direction read from the box: wherever two marks met, that direction turned
// a little, two metres from the middle of the ship every line jumped by centimetres, and the lines knotted.
uniform sampler3D scar_side : filter_linear, repeat_disable;      // which way the hull looks where the rock pressed on it
uniform vec3 scar_lo = vec3(-2.24, -1.54, -0.56);
uniform vec3 scar_size = vec3(4.48, 3.08, 3.64);
uniform sampler2D scar_grain : filter_linear_mipmap_anisotropic, repeat_enable;      // r = how fast the paint holds there; gb = which way it holds faster (0.5 = level)
uniform int dents_n = 0;
uniform vec4 dent_at[8];          // xyz, m: the worst places; w = how far the dent reaches
uniform vec4 dent_way[8];         // xyz = the way it was dragged (0 = a straight blow), w = how deep it is, m
uniform vec4 dent_out[8];         // xyz = which way the hull looks there; w = how its folds lie, rad
uniform vec4 dent_axle = vec4(1.8, -0.3, -0.36, 1.15);      // m: how far out and how high an engine's axle lies, where its front and its back end
uniform int gouges_n = 0;
uniform vec4 gouge_at[8];         // xyz, m: where a scrape first caught; w = half its width
uniform vec4 gouge_way[8];        // xyz = the way it went, w = how bad it is
uniform vec4 gouge_out[8];        // xyz = which way the hull looks there; w = its own number
uniform vec2 gouge_ends[8];       // m: from and to, along the way
uniform vec4 lime_at[4];          // xyz, m: where the reef's lime sits; w = its radius
uniform vec4 lime_way[4];         // xyz = the way it was rubbed on, w = how much is left
uniform vec4 lime_out[4];         // xyz = which way the hull looks there; 0 = not known
uniform vec3 scar_primer = vec3(0.66, 0.62, 0.52);      // linear, all three: the pale primer
uniform vec3 scar_coat = vec3(0.040, 0.050, 0.060);      // the dark undercoat that holds on the metal
uniform vec3 scar_metal = vec3(0.50, 0.46, 0.40);      // aluminium of the sea; a little warm, as the water makes everything it mirrors blue
// the grain on a body with any shape, without a seam and without bending: seen from three sides, or from two along a scratch, as the teeth of a rock cut straight through every bulge. xyz = which way the paint holds faster, w = how fast it holds
vec2 scar_lean(vec4 t) { return t.gb * 2.0 - 1.0; }
vec4 scar_chip(vec3 at, vec3 n, float tile) {
	vec3 w = pow(abs(n), vec3(6.0)); w /= w.x + w.y + w.z; at /= tile;
	vec4 a = texture(scar_grain, at.yz), b = texture(scar_grain, at.zx + 0.31), c = texture(scar_grain, at.xy + 0.67); vec2 i = scar_lean(a), j = scar_lean(b), k = scar_lean(c);
	return vec4(vec3(0.0, i.x, i.y) * w.x + vec3(j.y, 0.0, j.x) * w.y + vec3(k.x, k.y, 0.0) * w.z, a.r * w.x + b.r * w.y + c.r * w.z);
}
// along a scratch: the teeth of the rock cut planes that hold the way it went (d) and the way it pressed (side), straight through every bulge, seam and bend
vec4 scar_line(vec3 at, vec3 d, vec3 side, float far, float tile) {
	vec3 b = normalize(cross(d, side)); vec4 p = texture(scar_grain, vec2(dot(at, d) / far, dot(at, b) / tile + 0.37)); return vec4(b * scar_lean(p).y, p.r);
}
// how the metal gave way: a hollow whose sides are a few flat folds, a crest round it. push = how far the skin goes, m, g = its slope in the hull's own axes; bend = how hard the metal is bent there (1 = the crest of the worst blow), low = how deep in the hollow. soft: how round the crest is (the model's points stand 4 cm apart and take it rounder than the light does)
const vec2 FOLD[5] = { vec2(1.00, 0.00), vec2(0.32, 0.80), vec2(-0.91, 0.55), vec2(-0.75, -0.50), vec2(0.35, -0.91) };
// gum: 1 = rubber, which gives and stands up again; only where a whole lip is bent in (an engine's front or back, dent_out.w 10 and more) it goes along with the metal it sits on
void scar_dent(vec3 at, vec3 n, float gum, float soft, out vec3 push, out vec3 g, out float bend, out float low) {
	push = vec3(0.0); g = vec3(0.0); bend = 0.0; low = 0.0;
	for (int i = 0; i < dents_n; i++) {
		float r = dent_at[i].w; vec3 d = at - dent_at[i].xyz, s = dent_out[i].xyz, w = dent_way[i].xyz; float drag = step(0.5, dot(w, w)), far = r * (1.0 + 1.6 * drag); if (dot(d, d) > 4.0 * far * far) continue;
		vec3 e = drag > 0.5 ? w : (abs(s.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)); e = normalize(e - s * dot(e, s)); vec3 f = cross(s, e); vec2 q = vec2(dot(d, e) / far, dot(d, f) / r); if (dot(q, q) > 3.6) continue;
		float lip = step(9.0, dent_out[i].w), sunk = dot(d, s), on = (1.0 - smoothstep(0.6, 1.2, abs(sunk) / r)) * mix(smoothstep(0.0, 0.35, dot(n, s)) * (1.0 - gum), 1.0, lip); if (on <= 0.0) continue;      // the wall behind stays as it is
		if (lip > 0.5) {      // both walls of a lip go in together; but the ring that holds the lamp's lens is stiff, and the ring round the duct goes in only as far as the screw leaves room (19 mm; its wall is one straight piece), while the thick cowl outside it folds
			float out_ = length(vec2(abs(at.x) - dent_axle.x, at.y - dent_axle.y)); on *= at.z < 0.0 ? smoothstep(0.165, 0.225, out_) : mix(min(1.0, 0.020 / (dent_way[i].w * length(s.xy) + 1e-4)), 1.0, smoothstep(0.262, 0.300, out_)); if (on <= 0.0) continue;
		}
		float ca = cos(dent_out[i].w - 10.0 * lip), sa = sin(dent_out[i].w - 10.0 * lip); vec2 k = vec2(ca * q.x - sa * q.y, sa * q.x + ca * q.y), up = vec2(0.0); float s8 = 1e-9, s4 = 1e-9;
		for (int j = 0; j < 5; j++) { float x = max(dot(k, FOLD[j]), 0.0), x2 = x * x, x4 = x2 * x2; s4 += x4; s8 += x4 * x4; up += FOLD[j] * (x4 * x2 * x); }
		float rho = sqrt(sqrt(sqrt(s8))); up /= rho * rho * rho * rho * rho * rho * rho; up = vec2(ca * up.x + sa * up.y, -sa * up.x + ca * up.y);
		float past_ = smoothstep(1.0 - soft, 1.0 + soft, rho), x = clamp((rho - 1.0) / 0.45, 0.0, 1.0), deep = dent_way[i].w, m = mix(1.0, smoothstep(-1.2, 0.4, q.x), drag) * on;      // a furrow is ploughed deeper towards its end
		push += s * deep * m * mix(1.12 * rho * rho - 1.0, 0.12 * (1.0 - x) * (1.0 - x), past_); g += (e * up.x / far + f * up.y / r) * deep * m * mix(2.24 * rho, -0.53 * (1.0 - x), past_) * mix(1.0, dot(n, s), lip);
		float hard = clamp(deep / (0.24 * r), 0.0, 1.0) * m, fold = smoothstep(0.80, 0.52, s8 / (s4 * s4)) * smoothstep(0.15, 0.5, rho) * (1.0 - past_), c = (rho - 1.0) / 0.12, o = rho / 0.30;
		bend = max(bend, hard * max(exp(-c * c), max(0.55 * fold, 0.8 * exp(-o * o)))); low = max(low, hard * clamp(1.0 - rho, 0.0, 1.0));
	}
}
// The gouges of one scrape: up to four, side by side, all the way it went; the worst one goes from end to end, the others begin later and let go sooner. Each is a round groove, deepest soon after it caught, running out thin, and it CUTS through the coat in the order it was laid on (Gary, 2 Jan 2027: "Right direction. But may need layers
// and refinement", "Yes, but fainter"): how deep it is at a point says what lies bare there, so a shallow one only wears the paint thin, a middling one shows primer, and metal lies only along the bottom of the deepest.
// lay = how much shows of: paint worn thin, primer, dark undercoat, metal; line = fine lines between the gouges; wall = 1 on the wall of the groove that looks up, -1 on the one that looks down; edge = the steps between the layers, 1 lit, -1 in the shade; curl = the lacquer's lifted edge; lean = how the light shall turn. px: m, one dot of the picture
void scar_gouges(vec3 at, vec3 n, vec3 up, float hurt, float px, out vec4 lay, out float line, out float wall, out float edge, out float curl, out float brush, out vec3 lean) {
	lay = vec4(0.0); line = 0.0; wall = 0.0; edge = 0.0; curl = 0.0; brush = 0.5; lean = vec3(0.0);
	for (int i = 0; i < gouges_n; i++) {
		vec3 d = at - gouge_at[i].xyz, w = gouge_way[i].xyz, s = gouge_out[i].xyz, b = cross(w, s); float r = gouge_at[i].w, u = dot(d, w), v = dot(d, b), a = gouge_way[i].w, own = gouge_out[i].w; vec2 e = gouge_ends[i];
		if (u < e.x || u > e.y || abs(v) > r || abs(dot(d, s)) > 0.6) continue;
		float on = smoothstep(0.10, 0.50, dot(n, s)) * smoothstep(0.01, 0.12, hurt); if (on <= 0.0) continue;      // a side that the rock never saw keeps its paint
		v += 0.10 * r * sin(u * 2.3 + own * 6.28);      // they swing a little, all together
		float j = clamp(floor((v / r + 0.84) / 0.42), 0.0, 3.0), j1 = 1.0 + floor(own * 1.99), first = step(abs(j - j1), 0.5), t1 = (u - e.x) / (e.y - e.x);
		float sx = (v + (0.63 - 0.42 * j1 - 0.12 * (fract(sin((own * 7.0 + j1 + 1.0) * 37.72) * 437.58) - 0.5)) * r) / 0.070; lean += b * 1.5 * sx * exp(-sx * sx) * smoothstep(1.0, 0.6, abs(v) / r) * smoothstep(0.30, 0.80, a) * smoothstep(0.0, 0.22, t1) * sqrt(1.0 - t1) * on;      // under the worst one the sheet itself has given way: a broad shallow furrow, which bends the light a hand's width to both sides
		vec3 k = fract(sin((own * 7.0 + j + 1.0) * vec3(12.99, 78.23, 37.72)) * 437.58);
		float len = e.y - e.x, span = mix(0.20 + 0.60 * k.y * k.y, 1.0, first), from = e.x + len * (1.0 - span) * k.x, to = from + len * span, t = (u - from) / (to - from), lies = (k.x - 0.5) * 0.17 * (1.0 - 0.75 * first) * (u - 0.5 * (from + to));      // short ones and long ones, each at its own slant: a rock turns as it goes by. All of one length and side by side they looked like strokes of silver paint (the judges, 2 Jan)
		vec4 g = texture(scar_grain, vec2(u / 0.62 + k.z, 0.23 * j + own)), f = texture(scar_grain, vec2(u * 2.3 - abs(v) * 1.1, v * 4.0 + own)), h = texture(scar_grain, vec2(u * 1.5 + own, v * 2.2 + k.x)); float x = v - lies - (-0.63 + 0.42 * j + 0.12 * (k.z - 0.5)) * r - 0.003 * (g.b - 0.5), side = sign(x);      // g: how the groove swells and wanders along its way, f: how the lacquer holds beside it, h: how the primer and the undercoat hold
		float run = smoothstep(0.0, 0.22, t) * pow(clamp(1.0 - t, 0.0, 1.0), 0.80) * mix(smoothstep(0.50, 0.90, dot(n, s)), smoothstep(0.22, 0.72, dot(n, s)), first) * mix(0.16, 1.0, smoothstep(0.34, 0.56, texture(scar_grain, vec2(u / 2.4 + own * 3.1, 0.37 * j + own * 1.7)).r));      // how deep it goes along its way: in, then out over more than half of it; and it bites where the hull bulges toward the rock and lets go where it turns away, at a bend or before a gap; and the rock presses harder and softer on its way, so a long one thins out and swells again
		float wide = mix(0.30 + 0.30 * k.z, 1.0, first) * mix(0.0042, 0.0130, smoothstep(0.28, 0.72, a)) * step(0.28 + 0.10 * (1.0 - first) * (1.0 + j), a) * (1.30 * run + 0.10 * smoothstep(0.0, 0.10, run)) * on * (0.70 + 0.6 * g.g);      // the rock jumps and bites: nowhere the same width
		float flake = wide * (0.22 + 2.0 * smoothstep(0.25, 0.75, run) * smoothstep(0.50, 0.80, f.r) * smoothstep(0.35, 0.65, g.r)), q = abs(x) - wide, p = q - flake, soft = max(px * 0.6, 0.0007), seen = clamp(wide / max(0.45 * px, 1e-5), 0.0, 1.0) * step(0.0005, wide), ew = max(0.0032, px), over = side * dot(b, up), far = 1.0 - smoothstep(0.005, 0.014, px);
		float roof = 0.5 - 0.5 * over, held = (0.12 + 0.38 * smoothstep(0.50, 0.66, h.r)) * (0.35 + 0.65 * roof) + 1.3 * smoothstep(0.62, 0.12, run) + 0.55 * (1.0 - first), left = smoothstep(0.54, 0.66, h.b);      // here the undercoat still covers the metal's edge; here even the groove's bottom keeps some primer
		vec4 c = vec4(smoothstep(wide * (0.3 + 2.6 * f.g) + 0.002, 0.0, p), clamp(0.5 - 0.5 * vec3(p, q, q + wide * (held + 1.7 * left * (1.0 - 0.6 * first))) / soft, 0.0, 1.0)) * seen; c.z *= c.y; c.w *= c.z;
		float e1 = (p + 0.6 * ew) / ew, e2 = (q + 0.6 * ew) / ew, o1 = (p - 0.7 * ew) / ew, in1 = exp(-e1 * e1) * seen, in2 = exp(-e2 * e2) * c.y, out1 = exp(-o1 * o1) * seen;      // just inside the two steps, and on the lacquer just outside
		float bowl = clamp(x / max(wide, 1e-4), -1.0, 1.0); lean += b * (0.85 * bowl * c.z + side * (0.45 * in1 + 0.30 * in2 - 0.60 * out1) * far); wall = mix(wall, -bowl * dot(b, up), c.y); edge = mix(edge, -over * min(in1 + 0.6 * in2, 1.0), max(in1, in2) * far); curl = max(curl, out1); lay = max(lay, c);
		brush = mix(brush, texture(scar_grain, vec2(u / 1.7 + own, v / 0.040)).r, c.w * (1.0 - smoothstep(0.002, 0.006, px)));
		float m = smoothstep(0.60, 0.72, texture(scar_grain, vec2(u / 3.1 + own, v / 0.11 + own * 3.0)).r) * smoothstep(1.0, 0.4, abs(v) / r) * smoothstep(0.0, 0.2, (u - e.x) / len) * smoothstep(0.0, 0.3, (e.y - u) / len); line = max(line, m * on * (1.0 - smoothstep(0.004, 0.012, px)));
	}
}
// kind: how rough the stuff is by nature, and that tells what it is: lacquer (under 0.44) over primer and metal; the dark frame (0.5), metal under a thin skin; rubber and the tail's fin (0.65), the same stuff all through, which only turns pale where it is torn
// open: how free the place lies (1 = free): a rock does not reach into a slot. to_eye: from the hull's own axes to the eye's; up: the way to the surface, in the hull's own axes; face: the point's direction as the eye sees it
void ship_scars(vec3 at, vec3 n, inout float open, float kind, mat3 to_eye, vec3 up, inout vec3 face, inout vec3 base, inout float rough, inout float metal) {
	vec4 s = textureLod(scar_box, (at - scar_lo) / scar_size + 0.5 / vec3(64.0, 44.0, 52.0), 0.0); float bend, low; vec3 push, slope; scar_dent(at, n, smoothstep(0.55, 0.61, kind) * (1.0 - metal), 0.07, push, slope, bend, low);
	vec3 side = n;
	if (s.a > 0.01) { side = textureLod(scar_side, (at - scar_lo) / scar_size + 0.5 / vec3(64.0, 44.0, 52.0), 0.0).xyz * 2.0 - 1.0; float l = length(side); side = l > 0.15 ? side / l : n; s.a *= smoothstep(0.10, 0.55, dot(n, side)); }      // a side that the rock never saw keeps its paint
	float hurt = s.a, pulled = smoothstep(0.35, 0.8, length(s.rgb * 2.0 - 1.0)); s.a = s.a * mix(1.0, 0.92, pulled) + mix(0.16, 0.42, pulled) * bend * mix(0.0, 1.0, smoothstep(0.42, 0.58, texture(scar_grain, vec2(at.x * 0.5 + at.z * 0.8, at.y * 0.9 + at.x * 0.3) + 0.21).r)); s.a = min(s.a, 1.0) * smoothstep(0.30, 0.62, open);      // paint holds on the flat folds and breaks where the metal bends, though not all round
	if (s.a > 0.01) {
		float px = length(fwidth(at)); vec3 d = s.rgb * 2.0 - 1.0; float l = length(d); float drag = smoothstep(0.35, 0.8, l); d = l > 0.1 ? d / l : vec3(0.0, 0.0, 1.0); d -= side * dot(d, side); d = dot(d, d) > 0.01 ? normalize(d) : normalize(cross(side, vec3(0.31, 0.93, 0.17)));
		float blur = smoothstep(0.006, 0.030, px), close = 1.0 - smoothstep(0.003, 0.010, px);
		vec4 g4 = mix(scar_chip(at, n, 0.95), scar_chip(at + 0.4, n, 0.17), 0.05 * (1.0 - smoothstep(0.004, 0.012, px))); float g = g4.w;
		float p = mix(0.44, 0.76, smoothstep(0.25, 0.75, g)) + 1.2 * drag;      // a blow bares ONE calm patch, as wide as the hollow is deep, its edge wandering with the grain; a scrape only rubs the lacquer matt between its gouges
		float deep = smoothstep(0.40, 0.74, s.a), a = s.a * 1.15, t = a - p, soft = max(fwidth(p) + fwidth(s.a), 0.012);
		// how broad each layer shows: by grains of their own, so one place goes from paint straight to metal and the next keeps a broad field of primer
		vec3 b2 = cross(side, d); vec2 flat_ = vec2(dot(at, d), dot(at, b2)); float own = smoothstep(0.30, 0.70, texture(scar_grain, flat_ * vec2(mix(1.3, 0.5, drag), 1.7) + 0.13).r), own2 = smoothstep(0.30, 0.70, texture(scar_grain, flat_.yx * vec2(2.1, mix(1.7, 0.6, drag)) + 0.57).r);
		vec3 hold = g4.xyz - n * dot(g4.xyz, n); hold /= max(length(hold), 0.08); float over = dot(hold, up);      // over: 1 = this is the upper edge of a hole, and the lacquer hangs over it; -1 = the lower one, which the light from above falls on
		float wide = mix(0.015 + 0.24 * smoothstep(0.40, 0.90, own), 0.06 * smoothstep(0.15, 0.95, own), drag) * smoothstep(0.30, 0.60, s.a), dark = mix(0.075, 0.012, drag) * (0.3 + 0.7 * smoothstep(0.25, 0.75, own2)) * smoothstep(-0.2, 0.7, over);      // broad flakes here, next to nothing there; the undercoat holds longest under the upper edge
		float gone = clamp(t / soft + 0.5, 0.0, 1.0), coat = clamp((t - wide) / soft + 0.5, 0.0, 1.0), bare = clamp((t - wide - dark) / soft + 0.5, 0.0, 1.0);
		float gum = smoothstep(0.55, 0.61, kind) * (1.0 - metal), frame = max(smoothstep(0.43, 0.47, kind) * (1.0 - gum), metal), lacquer = 1.0 - max(frame, gum);
		// 1 the paint that is still there: matt and a little pale where it was rubbed, fine lines in it, and worn thin, deeper in colour, before it breaks
		float scuff = smoothstep(0.03, 0.40, s.a), thin = smoothstep(mix(-0.24, -0.09, drag), 0.0, t) * lacquer * mix(0.6, 1.0, own), hair, wall, edge2, curl, fine; vec4 lay; vec3 lean; scar_gouges(at, n, up, hurt, px, lay, hair, wall, edge2, curl, fine, lean);
		base = mix(base, base * 0.86 + 0.05, scuff * 0.6 * lacquer); base = mix(base, base * 1.15 + 0.14, hair * 0.75 * lacquer); base = mix(base, base * base * 0.62 + base * 0.10, thin * 0.75); rough = mix(rough, 0.60, max(scuff * 0.7, hair * 0.5));
		// 2 what lies under it
		vec3 pale = mix(scar_primer * (0.86 + 0.28 * own2), base * 1.25 + 0.03, frame), low_ = mix(scar_coat * 1.6 + 0.05, base * 0.8, frame);
		vec4 br = scar_line(at + 0.2, normalize(cross(side, vec3(0.31, 0.93, 0.17))), side, 2.2, 0.22); float brush = mix(0.5, br.w, close), gouge = smoothstep(0.33, 0.22, brush) * 0.30;      // under a blow the metal is brushed the way it was ground at the yard; the hardest teeth left gouges
		float hollow = clamp(dot(slope, up) * 2.2, -0.75, 1.0);      // 1 = the hollow's upper wall, which looks down and lies in the shade; below 0 = the lower one, in the light
		pale *= 1.06 - 0.26 * hollow; vec3 raw = scar_metal * mix(0.95, 1.0, drag) * mix(1.0, 0.86, smoothstep(0.35, 0.95, low)) * (1.16 - 0.62 * hollow) * (1.0 + mix(0.16, 0.9, drag) * (brush - 0.5)) * (1.0 - 0.60 * gouge) * mix(0.78, 1.0, smoothstep(0.0, 0.16, t - wide - dark));      // dull towards its edge, where the sea has worked on it, bright where the rock was last
		pale = mix(pale, base * 0.85 + 0.13, gum); low_ = mix(low_, pale, gum); raw = mix(raw, base * 0.70 + mix(0.20, 0.30, deep), gum);
		// 3 the steps between them: outside the edge the lacquer has lifted a little, inside it drops to the primer, to the undercoat, to the metal. The lip is 3 to 4 mm wide, never thinner than a dot of the screen, and gone where the eye cannot see it any more
		float sl = fwidth(p), w1 = clamp(sl * 0.0035 / max(px, 1e-5), sl * 1.1 + 0.003, 0.05), lift = exp(-pow((t + w1 * 1.3) / w1, 2.0)), fall = exp(-pow(t / w1, 2.0)), step2 = exp(-pow((t - wide) / w1, 2.0)), step3 = exp(-pow((t - wide - dark) / w1, 2.0));
		vec3 tilt = hold * mix(0.55, 1.0, drag) * (1.15 * fall + 0.45 * step2 + 0.45 * step3 - 0.80 * lift) * (1.0 - smoothstep(mix(0.004, 0.002, drag), mix(0.014, 0.007, drag), px)) * smoothstep(0.20, 0.55, s.a) * (1.0 - 0.6 * gum); tilt += (br.xyz - n * dot(br.xyz, n)) * bare * close * mix(0.07, 0.45, drag) * (1.0 - gum);
		base = mix(base, pale, gone); base = mix(base, low_, coat); base = mix(base, raw, bare); rough = mix(rough, 0.8, gone); rough = mix(rough, 0.62, coat); rough = mix(rough, mix(mix(0.42, mix(0.38, 0.30, drag), deep) + 0.25 * gouge, 0.8, gum), bare); metal = mix(metal, 0.42, bare * (1.0 - gum));
		float edge = (1.0 - blur) * smoothstep(0.20, 0.55, s.a) * (1.0 - gum) * mix(1.0, 0.22, drag); base *= 1.0 - 0.72 * smoothstep(-0.1, 0.8, over) * edge * max(exp(-pow(max(t, 0.0) / (w1 * 2.2), 2.0)) * smoothstep(-w1, 0.0, t), 0.6 * step2);      // the shadow the lifted edge throws down into the hole
		base = mix(base, base * 1.2 + 0.06, smoothstep(0.1, 0.8, -over) * fall * edge * 0.8);      // the lower edge is lit: cut paint is pale
		// 4 the gouges, layer by layer: paint worn thin and deep in colour, pale primer, the dark undercoat as a thin uneven seam, metal brushed the way it was dragged; the groove's upper wall in the shade, its lower one in the light, a thin shadow under every edge that looks down
		base = mix(base, base * base * 0.62 + base * 0.10, lay.x * 0.65 * lacquer); rough = mix(rough, 0.62, lay.x * 0.8);
		base = mix(base, pale * 0.58 * (1.0 + 0.16 * wall), lay.y * mix(1.0, 0.5, gum)); rough = mix(rough, 0.82, lay.y); base = mix(base, low_, lay.z); rough = mix(rough, 0.6, lay.z);
		base = mix(base, mix(scar_metal, base * 0.70 + 0.22, gum) * (0.80 + 0.22 * wall) * (0.66 + 0.68 * fine), lay.w); rough = mix(rough, mix(0.50, 0.8, gum), lay.w); metal = mix(metal, 0.42, lay.w * (1.0 - gum));
		base = mix(base, edge2 > 0.0 ? base * 1.20 + 0.03 : base * 0.55, abs(edge2) * 0.55 * (1.0 - gum)); base = mix(base, base * 1.22 + 0.07, curl * lacquer * 0.65);
		n = normalize(n - tilt - lean * (1.0 - 0.6 * gum)); face = normalize(to_eye * n);
	}
	if (dot(slope, slope) > 0.0) { face = normalize(to_eye * (n - slope)); float k = smoothstep(0.0, 0.7, low); open *= 1.0 - 0.6 * k; base *= 1.0 - 0.22 * k; }
	for (int i = 0; i < 4; i++) if (lime_way[i].w > 0.01) {
		vec3 d = at - lime_at[i].xyz; float u = dot(d, lime_way[i].xyz); float l2 = dot(lime_way[i].xyz, lime_way[i].xyz); float k = sqrt(max(dot(d, d) - u * u, 0.0) + u * u / (1.0 + 11.0 * l2)) / lime_at[i].w; if (k >= 1.0) continue;
		float g = mix(scar_chip(at, n, 0.40).w, scar_line(at, normalize(lime_way[i].xyz + vec3(0.0, 0.0, 1e-3)), dot(lime_out[i].xyz, lime_out[i].xyz) > 0.5 ? lime_out[i].xyz : n, 2.2, 0.30).w, smoothstep(0.1, 0.6, l2)); float m = smoothstep(mix(0.35, 0.44, l2), mix(0.65, 0.70, l2), g + 0.22 - 0.40 * k * k) * lime_way[i].w * (1.0 - k * k) * smoothstep(0.30, 0.62, open);
		base = mix(base, vec3(0.66, 0.65, 0.58), m * mix(0.8, 0.6, l2)); rough = mix(rough, 0.9, m); metal *= 1.0 - m;
	}
}
