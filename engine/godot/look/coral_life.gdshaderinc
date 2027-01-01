// Coral life 0.5.0 (hero corals thread, 24 Dec 2026; Gary: "too copy pasted and chaotic ... depth value ... procedural noise /normals to surfaces? Breaking the values"): what tells one living colony from the next.
// Cause of the copied look: every colony of a kind wore one exact paint (1,145 lilac thickets, 1,112 teal bushes in the calm garden). Cause of the chaos: each small arm ran from a dark foot to a pale tip,
// so a field was one even speckle with no large light or dark in it. Four parts, all in the colony's own size:
//   tone    each colony is lighter or darker, warmer or cooler than its neighbour (ReefCell.own_light, from where it stands), and its skin carries soft patches of its own;
//   coat    one gradient over the whole colony instead of one per arm: dark in its heart and at the foot, its own colour in the middle, pale only along its outer growing edge (Gary: "lighter values at the tip"), a wide pale edge on one, almost none on the next;
//   root    (0.2.0, 25 Dec; four critics beside film stills: "one matt colour from root to tip") the root turns to a cool plum shade instead of only a darker one, the tip a little warm, and light comes through the thin growing edge;
//           a coral of one surface (dome, brain, pillar) takes the root as a dark line where it leaves the stone, so it grows out of it and does not lie on it;
//   glow    (0.3.0) the ends of the arms are living, thin and clear: light from every side wanders through them and comes out in the coral's own rich colour. Never paler: pale ends read as painted plaster (four critics, 25 Dec).
//           An end is where the file's paint is lighter than the coral's mean, so each arm has its own;
//   fuzz    (0.4.0) a dark, rich skin under a coat of fine fuzz that is pale along every outline (at the end of this file);
//   calm    with distance the paint draws in towards the colony's own mean (its colour stays, its speckle goes), and a bush of arms turns its light like the one round mass it is;
//   relief  near the eye low swellings and a fine grain, bent into the light and a little uneven in colour. Each size is gone before a pixel holds a few of it, so none becomes noise.
// Off (life_k 0, and out of the program by look/program_fit.gd) unless a place asks for it (world_dress/reef_cell.gd, life). The great light and dark groups of a place are not made here: they are laid by hand (INSTANCE_CUSTOM.w).
uniform float life_k : hint_range(0.0, 1.0) = 0.0;
uniform vec2 life_patch = vec2(0.06, 0.22);                 // the soft patches on one colony: near the eye, and from 6 m on (near, strong ones read as camouflage or bruises: blind judges, 25 Dec)
uniform float life_near_k : hint_range(0.0, 1.0) = 0.35;    // how much of the place's light and dark a coral takes up close (whole from 8 m): at arm's length it read as stain (polyp_field.gd, ReefCell.tint_of use the same)
uniform vec2 life_heart = vec2(0.30, 0.65);                 // how much light its heart loses: near, far
uniform float life_rich : hint_range(0.0, 1.5) = 0.70;      // a darkened paint goes deeper in its own hue (what light is left has met more pigment); 0 = only darker, and pinks turn brown
uniform float life_root : hint_range(0.0, 1.0) = 0.80;      // how far the root turns to the cool dark shade
uniform float life_thin : hint_range(0.0, 4.0) = 2.20;      // how much sun comes through the growing edge from behind
uniform float life_edge : hint_range(0.0, 1.0) = 0.75;      // how pale the growing edge of the palest colony is
uniform vec2 life_calm = vec2(0.95, 0.60);                  // the share of the paint's own contrast that is left: near, and from life_far_m on
uniform vec2 life_far_m = vec2(1.2, 4.0);
uniform vec2 life_round = vec2(0.10, 0.35);                 // how far a bush turns its light as the one round mass it is: near, and from 6 m on (more reads as cut paper: no shade is left between its arms)
uniform float life_relief : hint_range(0.0, 1.5) = 0.25;    // how steep the relief is
uniform float life_uneven : hint_range(0.0, 1.0) = 0.14;    // and how uneven the colour on it
uniform float life_glow : hint_range(0.0, 2.0) = 0.9;       // how strongly the ends of the arms glow
uniform float life_fuzz : hint_range(0.0, 1.0) = 0.085;      // how thick the coat of fuzz is (its optical depth looked at straight on); 0 = the old small rim
// "coral_grain" and "coral_lit" of a level's light (reef_coral_grain, reef_coral_lit in look/shader_numbers.gdshaderinc), both 0 where a level says nothing:
// coral_grain: the skin up close as fine even bumps, as on a real coral, in place of soft dents (lumpy domes keep their rings instead: seabed_surface.gdshader "ringed"), no pale edge within 2 m. 0 = the skin of 26 Dec (Gary, that day: "Microscopic cell organisms")
uniform float life_grain_m = 0.015;      // how far apart the bumps stand (m)
// coral_lit: how far a coral takes light as any round thing does: brightest where the sun meets it, its coat of fuzz pale only there. 0 = the coat glows along every outline, in sun and shade alike
uniform vec2 life_body = vec2(0.42, 0.80);                  // how light the skin under the fuzz is, against the file's paint: near, and from 16 m on (there its bright edges are too thin to be seen, and the reef would only go dull)
instance uniform vec4 life_mean = vec4(0.0);                // the mesh's own mean paint, and its reach from the foot (m, at scale 1)
instance uniform vec4 life_form = vec4(0.0);                // how much of it is a round mass of arms (1) or one surface (0), and how much of the coat it takes from here (0 = its file is painted so), and how much relief it bears (none on a sea fan's twigs), and how strong its soft patches are (a brain coral's ridges are its pattern: both held back)
// life_w.x = how much of the place's light and dark it takes here
varying vec3 life_w;      // (one varying for the three: a shader may have 32)
#ifndef CORAL_FAR
varying vec4 life_v;      // how light it is here, its lean of hue (red, blue), and the share of its contrast that is left
#endif
// life_w.y = how pale its growing edge is here
// life_w.z = how much of the root's shade is here
#ifndef CORAL_FAR
varying vec3 life_p;      // the colony's own space, metres as drawn (for the relief alone)
#endif

float life_h(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
vec4 life_noise(vec3 x) {      // value noise 0..1 (yzw: its slope), its lattice askew so that no grid shows
	const mat3 T = mat3(vec3(0.00, 0.80, 0.60), vec3(-0.80, 0.36, -0.48), vec3(-0.60, -0.48, 0.64));
	x = T * x; vec3 i = floor(x), f = x - i, u = f * f * (3.0 - 2.0 * f), du = 6.0 * f * (1.0 - f);
	float a = life_h(i), b = life_h(i + vec3(1, 0, 0)), c = life_h(i + vec3(0, 1, 0)), d = life_h(i + vec3(1, 1, 0)), e = life_h(i + vec3(0, 0, 1)), g = life_h(i + vec3(1, 0, 1)), h = life_h(i + vec3(0, 1, 1)), k = life_h(i + vec3(1));
	float k1 = b - a, k2 = c - a, k3 = e - a, k4 = a - b - c + d, k5 = a - c - e + h, k6 = a - b - e + g, k7 = -a + b + c - d + e - g - h + k;
	return vec4(a + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z,
		(du * vec3(k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z, k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x, k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y)) * T);
}

// vertex(), after the shape is final and before the world normal is taken. eye = the swimmer's, also in the shadow passes
void coral_life_v(vec3 v, inout vec3 n, mat4 M, vec3 eye, out vec4 paint, out vec3 p, out float edge, out float root, float lean) {      // lean = the colony's own, -1 cool to 1 warm (ReefCell.own_light)
	paint = vec4(1.0); p = vec3(0.0); edge = 0.0; root = 0.0;
	if (life_k <= 0.0 || life_mean.a <= 0.0) return;
	float s = length(M[0].xyz), d = distance((M * vec4(v, 1.0)).xyz, eye), far = smoothstep(life_far_m.x, life_far_m.y, d); vec3 seat = floor(M[3].xyz * 50.0 + 0.5);
	float off = smoothstep(2.5, 8.0, d);
	p = v * s + 40.0 * vec3(life_h(seat + 31.0), life_h(seat + 47.0), life_h(seat + 59.0));      // (no two colonies cut the same piece out of the noise)
	float patch_ = life_form.w * (life_noise(p / clamp(0.45 * life_mean.a * s, 0.08, 0.60)).x * 2.0 - 1.0);
	float out_ = length(v) / max(life_mean.a, 1e-3), c = life_h(seat + 71.0);      // 0 at the foot, 1 at its farthest tip
	float heart = 1.0 - mix(life_heart.x, life_heart.y, off) * life_form.y * (1.0 - smoothstep(0.15, 0.62, out_ + 0.10 * patch_));
	edge = life_edge * life_form.y * (0.60 + 0.40 * c) * smoothstep(mix(0.80, 0.55, c), 0.95, out_ + 0.06 * patch_);
	float up_ = v.y / max(life_mean.a, 1e-3) + 0.05 * patch_;
	root = life_root * mix(1.0 - smoothstep(0.02, 0.42, up_), 1.0 - smoothstep(0.20, 0.80, out_ + 0.08 * patch_), life_form.x);
	heart *= 1.0 - 0.18 * life_form.x * (1.0 - smoothstep(1.4, 2.4, d));      // under its polyps (world_dress/polyp_field.gd) an arm lies in their shade
	paint.xyz = vec3((1.0 + mix(life_patch.x, life_patch.y, off) * patch_) * heart, 1.0 + 0.10 * lean, 1.0 - 0.10 * lean);
	paint.a = mix(1.0, mix(life_calm.x, life_calm.y, far), life_form.x);      // (a brain coral's ridges and a plate's rim are its form: they keep their contrast)
	n = normalize(mix(n, normalize(vec3(0.0, 0.5, 0.0) + 0.7 * normalize(v + vec3(0.0, 1e-3, 0.0))), mix(life_round.x, life_round.y, off) * life_form.x));
}

// the paint, before the light: own = the file's; light = the colony's share of the place's light and dark, with its own tone in it (INSTANCE_CUSTOM.w)
vec3 coral_life_paint(vec3 own, float light, vec4 lv, vec3 lw) {      // (the two are handed over: a coral far off is painted at its corners)
	if (life_mean.a <= 0.0) return own * light;
	vec3 c = mix(life_mean.rgb, own, lv.a) * vec3(lv.y, 1.0, lv.z), pale = (1.7 * life_mean.rgb + 0.03) * vec3(1.14, 1.0, 0.90); float k = mix(1.0, light, lw.x) * lv.x;
	c = mix(c, max(c, pale * min(1.0, 0.62 / max(pale.r, max(pale.g, pale.b)))), lw.y);      // (lighter in its own hue: with white in it gold went lime; above .62 a tip burns out in the sun)
	float top = max(max(c.r, max(c.g, c.b)), 1e-3), warm = smoothstep(0.10, 0.45, (c.r - c.g) / top) * smoothstep(-0.10, 0.25, (c.r - c.b) / top);      // gold and pink go to plum, green, teal and blue stay deep in their own hue: plum on green is a dead grey (blind judges, 25 Dec)
	vec3 deep = c * sqrt(c / top) * 0.41; deep = mix(deep, dot(c, vec3(0.30, 0.59, 0.11)) * vec3(0.42, 0.22, 0.52), 0.12 + 0.55 * warm);
	c = mix(c, mix(min(deep, c), deep, life_form.x), lw.z);      // (one surface never gains in any channel: in blue water the plum's blue made a table's dark underside pale)
	c *= k; c *= min(1.0, 0.64 / max(max(c.r, max(c.g, c.b)), 1e-3));      // (whole, not channel by channel: a cream or lilac cut only in its brightest channel went to chalk in the sun)
	return c * pow(max(c / max(max(c.r, max(c.g, c.b)), 1e-3), vec3(1e-4)), vec3(life_rich * clamp(1.0 - k, 0.0, 0.6)));
}

// the sun that comes through the thin growing edge from behind, in the paint's own deep colour (skin_through is the same law for flesh and fans). A tip lies in its own shadow there, so the shadow map may take only part of it: THIN_LIT is what stays
const float THIN_LIT = 0.35;
// (it comes out through the pale coat, too: with the coat glowing less, "reef_coral_lit", a pale mint's tips showed it as neon jade, 27 Dec)
vec3 coral_life_thin(float nl, vec3 c) { return life_thin * (1.0 - 0.5 * reef_coral_lit) * life_w.y * clamp(0.45 - nl, 0.0, 1.0) * c * mix(c / max(max(c.r, max(c.g, c.b)), 1e-3), vec3(0.8), min(reef_coral_lit, 1.0)); }

// the sun that comes out on the far side of a thin plate or finger (thin: 1 = a few mm, 0 = a hand): it has gone through the living skin on both sides, so it wears the colony's own colour, deeper, whatever paint this side has (1.6 and the full colour twice: stained glass)
uniform float life_through : hint_range(0.0, 2.0) = 0.70;
vec3 coral_through(float nl, float thin) { vec3 m = life_mean.rgb; return life_through * thin * clamp(0.25 - nl, 0.0, 1.0) * m * mix(m / max(max(m.r, max(m.g, m.b)), 1e-3), vec3(0.8), 0.68); }

// A brain coral's groove: the wall turned from the sun looks onto the wall across, a finger's breadth away and in the sun, and what that one sends on is most of its light: a deep plum. Without it that wall had only the
// water's thin blue light, a sooty line under every ridge (two blind judges, 27 Dec). n, l: the skin's way and the sun's, u: the round head's own way there (all in the eye's frame): on the head's far side no wall is in the sun
uniform float life_groove : hint_range(0.0, 4.0) = 1.2;
vec3 coral_groove(vec3 n, vec3 l, vec3 u) { return life_groove * reef_coral_lit * life_mean.rgb * smoothstep(0.10, 0.60, length(n - u * dot(n, u))) * smoothstep(0.0, 0.5, dot(u, l)) * (1.0 - smoothstep(0.0, 0.40, dot(n, l))); }

// where an arm ends, 0..1, and the colour it glows in
float coral_life_tip(vec3 own) { const vec3 L = vec3(0.30, 0.59, 0.11); return life_form.x * min(life_glow, 1.0) * smoothstep(1.0, 1.50, dot(own, L) / max(dot(life_mean.rgb, L), 1e-3)); }
vec3 coral_life_rich() { vec3 h = life_mean.rgb / max(max(life_mean.r, max(life_mean.g, life_mean.b)), 1e-3); return h * mix(vec3(1.0), h, 0.27); }

// the relief: px = metres in a pixel, m = colony to view (turn only)
#ifndef CORAL_FAR
// One small round bump beside the other, all of about one size, as on a film coral (value noise gave wrinkles and blotches there: blind judge, 26 Dec). x = height 0..1, yzw = its slope
vec4 life_bumps(vec3 x) {
	const mat3 T = mat3(vec3(0.00, 0.80, 0.60), vec3(-0.80, 0.36, -0.48), vec3(-0.60, -0.48, 0.64));
	x = T * x; x += 0.40 * sin(0.9 * x.yzx + vec3(0.0, 2.0, 4.0)) + 0.10 * sin(2.3 * x.zxy);      // askew and bent, or the bumps stand in rows like knitting
	vec3 i = floor(x - 0.5), v = vec3(0.0); float best = 9.0;
	for (int k = 0; k < 8; k++) {      // (the eight cells round a point are enough: beyond them a bump has run out)
		vec3 c = i + vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2)); vec3 r = c + 0.5 + 0.55 * (vec3(life_h(c), life_h(c + 17.0), life_h(c + 43.0)) - 0.5) - x; float d = dot(r, r);
		if (d < best) { best = d; v = r; } }
	float h = clamp(1.0 - best / 0.42, 0.0, 1.0); return vec4(h * h, (4.0 * h * v / 0.42) * T);
}
// -> how much fuzz stands here: more on the bumps, less between them
// sun: the way to the sun, in the eye's frame
float coral_life_grain(float px, mat3 m, vec3 sun, inout vec3 nrm, inout vec3 alb) {
	float w1 = 1.0 - smoothstep(0.07, 0.22, px / 0.055), w2 = 1.0 - smoothstep(0.24, 0.50, px / life_grain_m);
	if (life_form.z <= 0.0 || w2 <= 0.0) return 1.0;      // (before anything is asked of the noise: a coral past its bumps pays nothing)
	float much = life_form.z * reef_coral_grain * (life_form.x > 0.0 ? 1.0 : life_form.y > 0.0 ? 0.45 : 1.0) * (0.55 + 0.90 * life_noise(life_p / 0.11 + 5.0).x);      // (a plate has ribs of its own: whole, the bumps lay on it like a leopard's coat; and no coral bears them evenly. Steeper than .13 they go black where the light leaves the round: lizard skin)
	float slant = smoothstep(0.10, 0.55, abs(nrm.z));      // seen along the skin a bump's slope flips its light: dark scratches in every crease
	slant *= mix(0.2, 1.0, smoothstep(0.0, 0.5, dot(nrm, sun)));      // where the sun leaves a round body each bump had a black side of its own: a jagged edge of scales round every lump (judges and phone zoom, 27 Dec)
	vec4 b = life_bumps(life_p / life_grain_m); float k = (b.x - 0.35) * w2 * much, part = 1.0 + 0.15 * k; vec3 g = 0.13 * much * w2 * slant * b.yzw;
	if (w1 > 0.0) { vec4 a = life_noise(life_p / 0.055); g += life_relief * life_form.z * w1 * slant * a.yzw; part += life_uneven * life_form.z * w1 * (a.x - 0.5); }
	g = m * g; g -= nrm * dot(g, nrm); nrm = normalize(nrm - g); alb *= part;
	return 1.0 + 0.35 * k;      // (at .9, and .55 in the paint, an orange dome wore printed polka dots: two blind judges, 27 Dec. The bumps show by their light)
}
void coral_life_relief(float px, mat3 m, inout vec3 nrm, inout vec3 alb) {
	if (life_form.z <= 0.0) return;
	float w1 = 1.0 - smoothstep(0.07, 0.22, px / 0.055), w2 = 1.0 - smoothstep(0.07, 0.22, px / 0.014);
	if (w1 <= 0.0) return;
	vec4 a = life_noise(life_p / 0.055), b = vec4(0.5, 0.0, 0.0, 0.0); if (w2 > 0.0) b = life_noise(life_p / 0.014 + 9.0);
	vec3 g = m * (a.yzw * w1 + 0.55 * b.yzw * w2); g -= nrm * dot(g, nrm);
	nrm = normalize(nrm - life_relief * life_form.z * g);
	alb *= 1.0 + life_uneven * life_form.z * ((a.x - 0.5) * w1 + 0.6 * (b.x - 0.5) * w2);
}
#endif

// The coat of fuzz: polyps' arms and cilia a fraction of a mm long stand on every living coral. Looked at straight on you see between them to the dark, rich skin; along the outline you look through many of them,
// so there the coral is pale and bright (film stills: a lobe's edge is 2 to 4 times as light as its middle, ours was 0.3 to 0.8; garden thread, 25 Dec 2026).
// share of the view the fuzz fills: Beer's law through a coat of depth life_fuzz whose hairs also stand closer the more you look along them. Where a pixel holds a good part of an arm it goes to the arm's own mean, so no outline is drawn far off
float coral_fuzz(float nv, float d, float thick) {      // d: metres to the eye. With the grain the coat has no bright edge up close: a pale rim round a dark middle is a cell. thick: x its usual thickness, inside the power, so that the coat never hides more than all of the skin (times the share, a skin seen along itself went under nothing and stood there in black dots, 27 Dec)
	float w = fwidth(nv); nv = clamp(nv, mix(0.3, mix(0.58, 0.44, smoothstep(2.0, 8.0, d)), min(reef_coral_grain, 1.0)), 1.0); nv *= nv;
	return mix(1.0 - exp(-thick * life_fuzz / (nv * nv)), min(2.0 * thick * life_fuzz, 0.5), smoothstep(0.4, 1.0, w));
}
// deeper in its own hue the darker it is, a rose less than the others: at full depth the lit pinks went to signal red (garden thread, 25 Dec)
// the warm paints were mixed for a water that ate their red; the garden's gives it back (a level's "red" 1), so a gold went orange and a rose to signal red: a seventh of the red goes, and they deepen less
float coral_warm(vec3 h) { return clamp(2.0 * (h.r - h.b), 0.0, 1.0); }
float coral_rose(vec3 h) { return clamp(4.0 * min(h.r - h.b, h.b - h.g + 0.15), 0.0, 1.0); }
// A violet is two pigments, a rose one and a blue one: the warm sun brings the rose out, the blue light of the shade the blue (one flat blue violet lay over coral and shadow alike: two critics, 25 Dec). f = the fuzz's paint
vec3 coral_sunny(vec3 f) { float v = clamp(5.0 * min(f.b - f.r, f.r - f.g), 0.0, 1.0); return vec3(1.0 + 0.08 * v, 1.0, 1.0 - 0.06 * v); }
vec3 coral_skin_under(vec3 c, float d) {
	float t = max(max(c.r, max(c.g, c.b)), 1e-3); vec3 h = c / t; float rose = coral_rose(h), warm = coral_warm(h);
	return mix(mix(life_body.x + 0.09 * rose, 0.90, reef_coral_lit), life_body.y, clamp((d - 4.0) / 12.0, 0.0, 1.0)) * c * vec3(1.0 - 0.15 * warm, 1.0, 1.0) * mix(h, vec3(1.0), max(max(max(mix(0.66, 0.86, reef_coral_lit) * rose, mix(0.4, 0.6, reef_coral_lit) * warm), 0.6 * reef_coral_lit), (0.5 - 0.5 * life_form.x) * warm));      // (lit as a round thing the skin shows as light as its paint: at full depth a pale mint wore jade spots there and a gold a red one, 27 Dec)
}
// the hairs wear the paint they stand on, paler: in the coral's dark heart they are dark too
vec3 coral_fuzz_paint(vec3 c) { float t = max(max(c.r, max(c.g, c.b)), 1e-3); vec3 h = c / t; float warm = coral_warm(h); return vec3(0.95 - 0.14 * warm, 0.95, 0.95) * mix(h * mix(vec3(1.0), h, 0.38 - 0.30 * warm), vec3(1.0), 0.10 + 0.08 * coral_rose(h)) * smoothstep(0.0, 0.40, t); }
