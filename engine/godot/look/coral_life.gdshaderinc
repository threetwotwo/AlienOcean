// Coral life 0.1.0 (hero corals thread, 24 Dec 2026; Gary: "too copy pasted and chaotic ... depth value ... procedural noise /normals to surfaces? Breaking the values"): what tells one living colony from the next.
// Cause of the copied look: every colony of a kind wore one exact paint (1,145 lilac thickets, 1,112 teal bushes in the calm garden). Cause of the chaos: each small arm ran from a dark foot to a pale tip,
// so a field was one even speckle with no large light or dark in it. Four parts, all in the colony's own size:
//   tone    each colony is lighter or darker, warmer or cooler than its neighbour (from where it stands), and its skin carries soft patches of its own;
//   coat    one gradient over the whole colony instead of one per arm: dark in its heart and at the foot, its own colour in the middle, pale only along its outer growing edge (Gary: "lighter values at the tip"), a wide pale edge on one, almost none on the next;
//   calm    with distance the paint draws in towards the colony's own mean (its colour stays, its speckle goes), and a bush of arms turns its light like the one round mass it is;
//   relief  near the eye low swellings and a fine grain, bent into the light and a little uneven in colour. Each size is gone before a pixel holds a few of it, so none becomes noise.
// Off (life_k 0, and out of the program by look/program_fit.gd) unless a place asks for it (world_dress/reef_cell.gd, life). The great light and dark groups of a place are not made here: they are laid by hand (INSTANCE_CUSTOM.w).
uniform float life_k : hint_range(0.0, 1.0) = 0.0;
uniform float life_tone : hint_range(0.0, 0.6) = 0.24;      // how much lighter or darker a colony may be
uniform float life_hue : hint_range(0.0, 0.3) = 0.10;       // how far it may lean warm or cool
uniform float life_patch : hint_range(0.0, 0.6) = 0.26;     // the soft patches on one colony
uniform float life_heart : hint_range(0.0, 1.0) = 0.72;     // how much light its heart loses
uniform float life_edge : hint_range(0.0, 1.0) = 0.45;      // how pale the growing edge of the palest colony is
uniform vec2 life_calm = vec2(0.95, 0.60);                  // the share of the paint's own contrast that is left: near, and from life_far_m on
uniform vec2 life_far_m = vec2(1.2, 4.0);
uniform vec2 life_round = vec2(0.10, 0.35);                 // how far a bush turns its light as the one round mass it is: near, and from 6 m on (more reads as cut paper: no shade is left between its arms)
uniform float life_relief : hint_range(0.0, 1.5) = 0.65;    // how steep the relief is
uniform float life_uneven : hint_range(0.0, 1.0) = 0.55;    // and how uneven the colour on it
instance uniform vec4 life_mean = vec4(0.0);                // the mesh's own mean paint, and its reach from the foot (m, at scale 1)
instance uniform vec3 life_form = vec3(0.0);                // how much of it is a round mass of arms (1) or one surface (0), and how much of the coat it takes from here (0 = its file is painted so), and how much relief it bears (none on a sea fan's twigs)
varying vec4 life_v;      // what the paint is multiplied by, and the share of its contrast that is left
varying float life_e;     // how pale its growing edge is here
varying vec3 life_p;      // the colony's own space, metres as drawn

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
void coral_life_v(vec3 v, inout vec3 n, mat4 M, vec3 eye, out vec4 paint, out vec3 p, out float edge) {
	paint = vec4(1.0); p = vec3(0.0); edge = 0.0;
	if (life_k <= 0.0 || life_mean.a <= 0.0) return;
	float s = length(M[0].xyz), d = distance((M * vec4(v, 1.0)).xyz, eye), far = smoothstep(life_far_m.x, life_far_m.y, d); vec3 seat = floor(M[3].xyz * 50.0 + 0.5);
	float a = life_h(seat) * 2.0 - 1.0, b = life_h(seat + 17.0) * 2.0 - 1.0;
	p = v * s + 40.0 * vec3(life_h(seat + 31.0), life_h(seat + 47.0), life_h(seat + 59.0));      // (no two colonies cut the same piece out of the noise)
	float patch_ = life_noise(p / clamp(0.45 * life_mean.a * s, 0.08, 0.60)).x * 2.0 - 1.0;
	float out_ = length(v) / max(life_mean.a, 1e-3), c = life_h(seat + 71.0);      // 0 at the foot, 1 at its farthest tip
	float heart = 1.0 - life_heart * life_form.y * (1.0 - smoothstep(0.15, 0.62, out_ + 0.10 * patch_));
	edge = life_edge * life_form.y * c * smoothstep(mix(0.80, 0.55, c), 0.95, out_ + 0.06 * patch_);
	paint.rgb = (1.0 + life_tone * a + life_patch * patch_) * heart * (1.0 + life_hue * b * vec3(1.0, 0.0, -1.0) + 0.5 * life_hue * patch_ * vec3(-0.6, 1.0, -0.4));
	paint.a = mix(1.0, mix(life_calm.x, life_calm.y, far), life_form.x);      // (a brain coral's ridges and a plate's rim are its form: they keep their contrast)
	n = normalize(mix(n, normalize(vec3(0.0, 0.5, 0.0) + 0.7 * normalize(v + vec3(0.0, 1e-3, 0.0))), mix(life_round.x, life_round.y, smoothstep(1.5, 6.0, d)) * life_form.x));
}

// the paint, before the light: own = the file's (x the group's light, INSTANCE_CUSTOM.w)
vec3 coral_life_paint(vec3 own, float light) {
	if (life_mean.a <= 0.0) return own;
	vec3 c = min(mix(life_mean.rgb * light, own, life_v.a) * life_v.rgb, max(own, vec3(0.66)));
	vec3 pale = 1.6 * light * life_mean.rgb + 0.03;
	return mix(c, max(c, pale * min(1.0, 0.70 / max(pale.r, max(pale.g, pale.b)))), life_e);      // (lighter in its own hue: with white in it gold went lime; above .7 a tip burns out in the sun)
}

// the relief: px = metres in a pixel, m = colony to view (turn only)
void coral_life_relief(float px, mat3 m, inout vec3 nrm, inout vec3 alb) {
	if (life_form.z <= 0.0) return;
	float w1 = 1.0 - smoothstep(0.07, 0.22, px / 0.055), w2 = 1.0 - smoothstep(0.07, 0.22, px / 0.014);
	if (w1 <= 0.0) return;
	vec4 a = life_noise(life_p / 0.055), b = vec4(0.5, 0.0, 0.0, 0.0); if (w2 > 0.0) b = life_noise(life_p / 0.014 + 9.0);
	vec3 g = m * (a.yzw * w1 + 0.55 * b.yzw * w2); g -= nrm * dot(g, nrm);
	nrm = normalize(nrm - life_relief * life_form.z * g);
	alb *= 1.0 + life_uneven * life_form.z * ((a.x - 0.5) * w1 + 0.6 * (b.x - 0.5) * w2);
}
