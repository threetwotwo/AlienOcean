#version 450
// Kelp rope 0.1.0 (thread "Grow a forest of kelp", 29 Dec 2026; Gary: "if they are too stationary like they are now, they read as plastic"): the stems of giant kelp.
// A stem is a rope that hardly weighs anything in water: it is held at its foot, its air bulbs pull it up, and the water carries it until it is taut. So each of its K points goes
// where the water goes, plus the rise of its bulbs, and then every stretch gets its length back, all of them at once (a tridiagonal solve: no stretch, however long the stem).
// What comes of it, and is written nowhere: a stem leans with the current, swings round with the swell late and lower down less, lies along the surface where it is longer than the
// water is deep, streams out behind a gust, gives way to her and floats back up.
//  - water: the sea's own longest waves (LagoonCurrent.comps, what carries her and the fish), the forest's current, slow eddies a few metres wide so that no two plants move alike,
//    and what she moves (look/water_sheet.glsl, a sheet of it at her depth).
//  - lean: how the water runs past each point, kept with a memory: the leaves trail along it (look/kelp.gdshader).
layout(local_size_x = 8) in;
#define K 40
#define WAVES 16
layout(set = 0, binding = 0, std430) readonly buffer Stems { vec4 stem[]; };      // three each: foot, length | rise (m/s), own phase, how freely it goes, thickness with its leaves (m) | out of the bundle x z, leaf size, age
layout(set = 0, binding = 1, std430) buffer State { vec4 st[]; };                 // 2 K each: points (w: 0), leans (w: how much a body holds it)
layout(set = 0, binding = 2, std430) readonly buffer Frame { vec4 wave[WAVES]; vec4 wave2[WAVES]; vec4 sheet; vec4 her; vec4 body[]; };   // wave: direction x z, k, w | wave2: speed at the surface (a w), phase now, height a | her: the sheet's height, how far it is felt over and under, 0, 0
layout(set = 0, binding = 3, rgba32f) uniform writeonly image2D pose;
layout(set = 0, binding = 4) uniform sampler2D flow;
layout(push_constant) uniform Now { int stems; int bodies; int subs; float dt; float t; float surf; float depth; float eddy; vec4 current; vec4 bound; };   // current: x z m/s at the surface, share of it at the bed, 0

const float STIFF = 0.10;       // how much of a bend goes out of it a step: a stem is limp but not a thread
const float TRAIL_S = 0.45;     // s: how late the leaves follow the water
const float TAKE = 0.8;         // how much of the way her water goes a stem goes with it
const int ROUNDS = 3;

vec3 P[K], Q[K]; vec3 L_[K];

//>>WATER (look/kelp_leaf.glsl reads this part too)
vec3 water(vec3 p, float ph) {
	float z = p.y - surf, up = clamp(1.0 + z / depth, 0.0, 1.0);
	vec3 u = vec3(current.x, 0.0, current.y) * mix(current.z, 1.0, up * up);
	for (int i = 0; i < WAVES; i++) {
		float k = wave[i].z, e1 = exp(k * min(z, 0.0)), e2 = exp(-k * (z + 2.0 * depth)), den = max(1.0 - exp(-2.0 * k * depth), 1e-6);
		float th = k * dot(wave[i].xy, p.xz) + wave2[i].y; vec2 o = wave2[i].x * vec2(e1 + e2, e1 - e2) / den;
		u += vec3(wave[i].x * o.x * cos(th), o.y * sin(th), wave[i].y * o.x * cos(th));
	}
	// eddies: two sizes, slow, turning; divergence-free enough for a rope
	vec3 q = p * 0.42 + vec3(-current.x, 0.0, -current.y) * t * 0.42; vec3 r = p * 1.1 - vec3(current.x, 0.0, current.y) * t * 1.1;
	u += eddy * (vec3(sin(q.z + 0.5 * q.y + 0.31 * t), 0.25 * sin(q.x + q.z), sin(q.x * 1.13 - 0.6 * q.y + 0.27 * t + 1.7)) + 0.45 * vec3(sin(r.z + r.y + 0.7 * t + ph * 0.3), 0.0, sin(r.x - r.y + 0.6 * t + 2.1 + ph * 0.3)));
	return u;
}
vec3 hers(vec3 p) {      // what she has set going
	if (sheet.w < 1.0) return vec3(0.0);
	float side = sheet.z * sheet.w; vec2 o = abs(p.xz - sheet.xy); if (max(o.x, o.y) > 0.49 * side) return vec3(0.0);
	float d = (p.y - her.x) / her.y; vec4 v = textureLod(flow, p.xz / side, 0.0); return vec3(v.x, 0.0, v.y) * exp(-d * d);
}
//<<WATER
void lengths(float ds) {       // every stretch back to its length, all at once (Newton on the chain: Thomas)
	vec3 n[K - 1]; float c[K - 1], d[K - 1];
	for (int i = 0; i < K - 1; i++) {
		vec3 e = P[i + 1] - P[i]; float l = max(length(e), 1e-5); n[i] = e / l; float C = l - ds;
		float a = i == 0 ? 0.0 : -dot(n[i - 1], n[i]), b = (i == 0 ? 1.0 : 2.0) + 1e-3;
		float m = i == 0 ? b : b - a * c[i - 1];
		float over = i < K - 2 ? -dot(n[i], normalize(P[i + 2] - P[i + 1] + vec3(1e-6, 1e-5, 0.0))) : 0.0;
		c[i] = over / m; d[i] = (C - (i == 0 ? 0.0 : a * d[i - 1])) / m;
	}
	for (int i = K - 3; i >= 0; i--) d[i] -= c[i] * d[i + 1];
	for (int i = 0; i < K - 1; i++) { vec3 s = n[i] * d[i]; if (i > 0) P[i] += s; P[i + 1] -= s; }
}
void follow(float ds) { for (int i = 1; i < K; i++) { vec3 e = P[i] - P[i - 1]; P[i] = P[i - 1] + e * (ds / max(length(e), 1e-5)); } }      // what is left, from the foot up: exact
void meet(vec3 p, vec3 p1, vec3 a, vec3 b, out float s, out float t_) {
	vec3 u = p1 - p, v = b - a, r = p - a; float A = dot(u, u) + 1e-9, E = dot(v, v) + 1e-9, F = dot(v, r), C = dot(u, r), B = dot(u, v), den = A * E - B * B;
	s = den > 1e-9 * A * E + 1e-12 ? clamp((B * F - C * E) / den, 0.0, 1.0) : 0.5; t_ = clamp((B * s + F) / E, 0.0, 1.0); s = clamp((B * t_ - C) / A, 0.0, 1.0);
}

//FORM
// how far the stem that is drawn stands off this rope at each point: the stems of a plant twine and bow. A body pushes what is seen, not the line behind it (until 2 Jan 2027 stems and bulbs ran through her hair)
vec3 off[K];
void drawn(float ds, float ph) { for (int i = 0; i < K; i++) { vec3 o = vec3(0.0), T = normalize(P[min(i + 1, K - 1)] - P[max(i - 1, 0)] + vec3(0.0, 1e-5, 0.0)); kelp_twine(float(i) * ds, ph, o, T); off[i] = o; } }

void main() {
	int id = int(gl_GlobalInvocationID.x); if (id >= stems) return;
	vec4 s0 = stem[3 * id], s1 = stem[3 * id + 1], s2 = stem[3 * id + 2]; float ds = s0.w / float(K - 1), h = dt / float(max(subs, 1)); int at = id * 2 * K;
	for (int i = 0; i < K; i++) { P[i] = st[at + i].xyz; L_[i] = st[at + K + i].xyz; }
	int nb[16], n = 0; float held[K]; for (int i = 0; i < K; i++) held[i] = 0.0;
	if (bodies > 0) {
		vec3 lo = P[0], hi = P[0]; for (int i = 1; i < K; i++) { lo = min(lo, P[i]); hi = max(hi, P[i]); }
		vec3 c = clamp(bound.xyz, lo, hi); if (distance(c, bound.xyz) < bound.w + 0.5) for (int b = 0; b < bodies && n < 16; b++) {
			vec3 m = 0.5 * (body[4 * b].xyz + body[4 * b + 1].xyz); float r = 0.5 * distance(body[4 * b].xyz, body[4 * b + 1].xyz) + body[4 * b].w + 0.5; if (distance(clamp(m, lo, hi), m) < r) nb[n++] = b; }
	}
	if (dt > 0.0) for (int u = 0; u < subs; u++) {
		for (int i = 0; i < K; i++) Q[i] = P[i];
		for (int i = 1; i < K; i++) {
			float q = float(i) / float(K - 1); vec3 w = water(P[i], s1.y); vec3 g = hers(P[i]);
			P[i] += h * (w * s1.z + g * TAKE + vec3(0.0, s1.x * mix(0.55, 1.0, q), 0.0) + vec3(s2.x, 0.0, s2.y) * (1.0 - q));
		}
		vec3 was = P[0]; for (int i = 1; i < K - 1; i++) { vec3 e = P[i]; P[i] += STIFF * (0.5 * (was + P[i + 1]) - P[i]); was = e; }
		if (n > 0) drawn(ds, s1.y);
		for (int r = 0; r < ROUNDS; r++) {
			lengths(ds);
			for (int b = 0; b < n; b++) {
				int j = 4 * nb[b]; float f = float(u + 1) / float(subs); vec3 a = mix(body[j + 2].xyz, body[j].xyz, f), e = mix(body[j + 3].xyz, body[j + 1].xyz, f); float ra = body[j].w, rb = body[j + 1].w;
				for (int i = 1; i < K - 1; i++) {
					float s, k; vec3 p0 = P[i] + off[i], p1 = P[i + 1] + off[i + 1]; meet(p0, p1, a, e, s, k); vec3 v = mix(p0, p1, s) - mix(a, e, k); float l = length(v), deep = mix(ra, rb, k) + s1.w - l;
					if (deep > 0.0) { vec3 go = v / max(l, 1e-4) * deep; float ww = (1.0 - s) * (1.0 - s) + s * s; P[i] += go * (1.0 - s) / ww; P[i + 1] += go * s / ww; held[i] = held[i + 1] = 1.0; }
				}
			}
			for (int i = 1; i < K; i++) P[i].y = min(P[i].y, surf - 0.06 - 0.10 * fract(s1.y * 7.3));
		}
		follow(ds);
		for (int i = 0; i < K; i++) { vec3 past = water(P[i], s1.y) + hers(P[i]) * 1.2 - (P[i] - Q[i]) / h; L_[i] += (clamp(past, vec3(-1.5), vec3(1.5)) - L_[i]) * (1.0 - exp(-h / TRAIL_S)); }
	}
	for (int i = 0; i < K; i++) {
		st[at + i] = vec4(P[i], 0.0); st[at + K + i] = vec4(L_[i], held[i]);
		imageStore(pose, ivec2(i, 2 * id), vec4(P[i], held[i])); imageStore(pose, ivec2(i, 2 * id + 1), vec4(L_[i], 0.0));
	}
}
