#version 450
// Kelp leaf 0.1.0 (thread "Grow a forest of kelp", 29 Dec 2026; Gary: "Physics too", "Tactile"): the leaves near her, each with a movement of its own.
// A leaf is its air bulb and five stretches of blade on a stem: six points that have a place and a speed. The water drags them (across the blade hard, along it hardly), the bulb pulls up, the blade
// wants back to how it would hang (a spring, stiff at its foot, limp at its tip), and every stretch keeps its length. What swims through pushes them aside, the same body it is to the stems, and
// takes them along a little where it rubs. So a leaf that is brushed streams after her hand, slips off, swings back past its rest and settles, and no two do it alike.
// Three passes a frame: MODE 0 gives back the places of stretches of stem that are far again, 1 gives places to those that came near, 2 moves the leaves. Nothing is asked of the processor.
layout(local_size_x = 8) in;
#define K 40
#define WAVES 16
#define N 6
#define LEAVES 9
#define TOUCH 5           // so many stems of its own plant a leaf can lie against (0: it cuts through them)
#define ROWS 16            // stretches a stem can have
layout(set = 0, binding = 0, std430) readonly buffer Stems { vec4 stem[]; };
layout(set = 0, binding = 1, std430) readonly buffer State { vec4 st[]; };
layout(set = 0, binding = 2, std430) readonly buffer Frame { vec4 wave[WAVES]; vec4 wave2[WAVES]; vec4 sheet; vec4 her; vec4 body[]; };
layout(set = 0, binding = 3, rgba16f) uniform writeonly image2D pose;
layout(set = 0, binding = 4) uniform sampler2D flow;
layout(set = 0, binding = 5, std430) buffer Slots { int slot[]; };                // a stretch of stem: its place, or -1
layout(set = 0, binding = 6, std430) buffer Pool { int free_; int pool; int used; int pad; ivec4 own_[]; };      // own_: x a free place on the pile, y whose it is (stem * ROWS + stretch, or -1), z in which frame it was given
layout(set = 0, binding = 7, std430) buffer Leaf { vec4 lf[]; };                  // 3 N a leaf: place | speed | which way it is pressed flat
layout(set = 0, binding = 8, rg32f) uniform writeonly image2D slots;
layout(push_constant) uniform Now { int stems; int bodies; int mode; float dt; float t; float surf; float depth; float eddy; vec4 current; vec4 eye; int frame; float seg; float reach; int slick; };      // eye: round what the leaves live; slick: from this body on nothing rubs
//FORM
//WATER

void stem_at(int id, float u, out vec3 p, out vec3 t_, out vec3 lean) {
	float x = clamp(u, 0.0, 1.0) * float(K - 1); int i = min(int(x), K - 2); float f = x - float(i); int r = id * 2 * K;
	vec3 b = st[r + i].xyz, c = st[r + i + 1].xyz, a = i > 0 ? st[r + i - 1].xyz : 2.0 * b - c, d = i < K - 2 ? st[r + i + 2].xyz : 2.0 * c - b;
	vec3 m0 = 0.5 * (c - a), m1 = 0.5 * (d - b), k2 = 3.0 * (c - b) - 2.0 * m0 - m1, k3 = m0 + m1 - 2.0 * (c - b);
	p = b + f * (m0 + f * (k2 + f * k3)); t_ = normalize(m0 + f * (2.0 * k2 + 3.0 * f * k3) + vec3(0.0, 1e-5, 0.0)); lean = mix(st[r + K + i].xyz, st[r + K + i + 1].xyz, f);
}
float away(int id, int k) {      // how far a stretch is from where the leaves live
	float L = stem[3 * id].w, u = (float(k) + 0.5) * seg / L; if (float(k) * seg >= L) return 1e6;
	int i = clamp(int(u * float(K - 1) + 0.5), 0, K - 1); return distance(st[id * 2 * K + i].xyz, eye.xyz) - 0.5 * seg;
}
void meet(vec3 p, vec3 p1, vec3 a, vec3 b, out float s, out float k) {
	vec3 u = p1 - p, v = b - a, r = p - a; float A = dot(u, u) + 1e-9, E = dot(v, v) + 1e-9, F = dot(v, r), C = dot(u, r), B = dot(u, v), den = A * E - B * B;
	s = den > 1e-9 * A * E + 1e-12 ? clamp((B * F - C * E) / den, 0.0, 1.0) : 0.5; k = clamp((B * s + F) / E, 0.0, 1.0); s = clamp((B * k - C) / A, 0.0, 1.0);
}

const float STEM_ROOM = 0.045;      // m from a stem's middle to a blade's: half the stem, the wrinkles of the blade
const float BEND = 0.90;      // a blade is thick and wet: it goes round a bend, it does not fold like paper. Points two apart keep this share of the way between them (cosine of half the sharpest turn)
void main() {
	int me = int(gl_GlobalInvocationID.x);
	if (mode < 2) {
		if (me >= stems * ROWS) return;
		int id = me / ROWS, k = me % ROWS; float d = away(id, k); int s = slot[me];
		if (mode == 0) { if (s >= 0 && d > reach + 0.6) { slot[me] = -1; own_[s].y = -1; own_[atomicAdd(free_, 1)].x = s; } return; }
		if (s < 0 && d < reach + 0.2) { int i = atomicAdd(free_, -1) - 1; if (i >= 0) { s = own_[i].x; slot[me] = s; own_[s].y = me; own_[s].z = frame; } else atomicAdd(used, 1); }      // (used: how many found no place, put right below)
		imageStore(slots, ivec2(k, id), vec4(max(s, 0), s >= 0 ? 1.0 - smoothstep(reach - 1.2, reach, d) : 0.0, 0.0, 0.0)); return;
	}
	if (mode == 3) { if (me == 0) { free_ += used; used = 0; } return; }
	int s = me / LEAVES, j = me % LEAVES; if (s >= pool) return; int who = own_[s].y; if (who < 0) return;
	int id = who / ROWS, k = who % ROWS; vec4 s0 = stem[3 * id], s1 = stem[3 * id + 1], s2 = stem[3 * id + 2]; float at = (float(j) + 0.5) / float(LEAVES), begin = float(k) * seg, a = begin + at * seg, L = s0.w; if (a > L) return;
	vec4 stem_ = vec4(L, s1.y, s2.z, s2.w); float own = kelp_own(fract(float(j) * 0.618034 + 0.11), s1.y, float(k)); vec3 p, T, lean; stem_at(id, a / L, p, T, lean); kelp_twine(a, s1.y, p, T);
	KelpLeaf q = kelp_leaf(T, lean, a, stem_, at, own, begin, surf - p.y, 1.0); int o = me * 3 * N;
	float l[N]; l[0] = q.bl; for (int i = 1; i < N; i++) l[i] = q.len * 0.2; vec3 e[N]; e[0] = q.d0; for (int i = 1; i < N; i++) e[i] = leaf_dir((float(i) - 0.5) * 0.2, q.d0, q.d1, q.side, t, own, q.amp);
	vec3 X[N], V[N], F[N], W[N]; bool fresh = own_[s].z == frame;
	if (fresh) { vec3 y = p; for (int i = 0; i < N; i++) { y += e[i] * l[i]; X[i] = y; V[i] = vec3(0.0); F[i] = vec3(0.0); } }
	else for (int i = 0; i < N; i++) { X[i] = lf[o + i].xyz; V[i] = lf[o + N + i].xyz; F[i] = lf[o + 2 * N + i].xyz; }
	if (q.slim > 1e-3 && dt > 0.0) {
		float room = 0.02 + 0.03 * min(q.size, 1.3); int nb[12], n = 0; vec3 mid = X[2]; float far = q.len + q.bl + 0.3;
		for (int b = 0; b < bodies && n < 12; b++) { vec3 m = 0.5 * (body[4 * b].xyz + body[4 * b + 1].xyz); if (distance(m, mid) < far + 0.5 * distance(body[4 * b].xyz, body[4 * b + 1].xyz) + body[4 * b].w) nb[n++] = b; }
		for (int i = 0; i < N; i++) { W[i] = water(X[i], s1.y) + hers(X[i]) * 1.3; F[i] *= exp(-dt / 0.35); }
		// the stems of its plant stand next to each other in the table: the nearest few that this leaf can reach, each as the straight piece beside it
		vec3 sa[TOUCH + 1], sb[TOUCH + 1]; float sd[TOUCH + 1]; int ns = 0; vec2 foot = s0.xz - s2.xy * 2.0;      // (a stem is rooted off its plant's middle by twice what the table says)
		for (int c = max(id - 20, 0); c < min(id + 21, stems) && TOUCH > 0; c++) {
			if (c == id) continue; vec4 c0 = stem[3 * c], c1 = stem[3 * c + 1]; if (distance(c0.xz - stem[3 * c + 2].xy * 2.0, foot) > 0.01) continue;
			float h0 = max(a - 0.5, 0.0), h1 = a + 0.6; if (h1 > c0.w) h1 = c0.w; if (h1 - h0 < 0.05) continue;
			vec3 pa, pb, ta, tb, un; stem_at(c, h0 / c0.w, pa, ta, un); kelp_twine(h0, c1.y, pa, ta); stem_at(c, h1 / c0.w, pb, tb, un); kelp_twine(h1, c1.y, pb, tb);
			float g, m; meet(p, X[N - 1], pa, pb, g, m); float d = distance(mix(p, X[N - 1], g), mix(pa, pb, m)); if (d > 0.5 * q.len + 0.08) continue;
			d = 1e3; for (int i = 1; i < N; i++) { float g_, m_; meet(X[i - 1], X[i], pa, pb, g_, m_); float d_ = distance(mix(X[i - 1], X[i], g_), mix(pa, pb, m_)); if (d_ < d) { d = d_; m = m_; } } float hm = mix(h0, h1, m); h0 = max(hm - 0.28, 0.0); h1 = min(hm + 0.28, c0.w); stem_at(c, h0 / c0.w, pa, ta, un); kelp_twine(h0, c1.y, pa, ta); stem_at(c, h1 / c0.w, pb, tb, un); kelp_twine(h1, c1.y, pb, tb);      // (a stem twines: only a short piece of it is straight, over a metre it is 7 cm beside)

			int k_ = min(ns, TOUCH - 1); if (ns >= TOUCH && d >= sd[k_]) continue; while (k_ > 0 && sd[k_ - 1] > d) { sa[k_] = sa[k_ - 1]; sb[k_] = sb[k_ - 1]; sd[k_] = sd[k_ - 1]; k_--; } sa[k_] = pa; sb[k_] = pb; sd[k_] = d; ns = min(ns + 1, TOUCH);
		}
		float push = 0.0; for (int b = 0; b < n; b++) { int z = 4 * nb[b]; push = max(push, max(distance(body[z].xyz, body[z + 2].xyz), distance(body[z + 1].xyz, body[z + 3].xyz)) / dt); }
		int subs = clamp(int(ceil(dt / 0.0085)), 1, 4); float h = dt / float(subs); vec3 was_[N];
		for (int u = 0; u < subs; u++) {
			vec3 prev = p; for (int i = 0; i < N; i++) {
				float x = float(i) / float(N - 1), spring = i == 0 ? 90.0 : mix(34.0, 5.0, sqrt(x)); vec3 want = prev + e[i] * l[i], along = normalize(X[i] - prev + vec3(0.0, 1e-6, 0.0)); prev = X[i]; was_[i] = X[i];
				V[i] += h * (spring * (want - X[i]) + vec3(0.0, i == 0 ? 0.5 : -0.12, 0.0));
				vec3 rel = W[i] - V[i], al = along * dot(rel, along); V[i] += al * (1.0 - exp(-h * 1.2)) + (rel - al) * (1.0 - exp(-h * ((i == 0 ? 3.0 : 4.2) + 13.0 * length(rel - al)))); float sp = length(V[i]); if (sp > 4.0) V[i] *= 4.0 / sp; X[i] += h * V[i];
			}
			for (int i = 2; i < N; i++) { vec3 w = X[i] - X[i - 2]; float len = length(w), low = min(BEND * (l[i - 1] + l[i]), 0.97 * length(e[i - 1] * l[i - 1] + e[i] * l[i])); if (len < low) { vec3 c = w * (0.5 * (low - len) / max(len, 1e-3)) * (1.0 - exp(-h * (14.0 + 220.0 * max((low - len) / low - 0.10, 0.0)))); X[i] += c; was_[i] += c; X[i - 2] -= c; was_[i - 2] -= c; } }      // (never straighter than it grew; it opens slowly and gains no speed from it: wet leaf in water has no snap)
			for (int r = 0; r < 4; r++) {
				prev = p; for (int i = 0; i < N; i++) { vec3 w = X[i] - prev; float len = length(w); vec3 c = w * (1.0 - l[i] / max(len, 1e-5)); if (i == 0) X[0] -= c; else { X[i] -= 0.6 * c; X[i - 1] += 0.4 * c; } prev = X[i]; }
				for (int b = 0; b < ns; b++) for (int i = 1; i < N; i++) {      // a stem is a thin firm thing: the blade comes to lie flat against it
					float g, m; meet(X[i - 1], X[i], sa[b], sb[b], g, m); vec3 v = mix(X[i - 1], X[i], g) - mix(sa[b], sb[b], m); float d = length(v), deep = STEM_ROOM - d; vec3 nn = v / max(d, 1e-4);
					if (deep > -0.04 && r == 0) { float cl = clamp(1.0 + deep / 0.04, 0.0, 1.0) * min(h * 10.0, 1.0); F[i] = mix(F[i], nn, cl); F[i - 1] = mix(F[i - 1], nn, cl); }
					if (deep <= 0.0) continue; float w1 = g, w0 = i == 1 ? 0.7 * (1.0 - g) : 1.0 - g; vec3 go = nn * min(deep, 0.012) * 0.6 / max(w0 * w0 + w1 * w1, 0.25); X[i] += go * w1; X[i - 1] += go * w0; was_[i] += go * w1 * 0.85; was_[i - 1] += go * w0 * 0.85; if (r == 0) { vec3 rub = X[i] - was_[i]; rub -= nn * dot(rub, nn); X[i] -= rub * 0.35 * w1; rub = X[i - 1] - was_[i - 1]; rub -= nn * dot(rub, nn); X[i - 1] -= rub * 0.35 * w0; }      // (gently, and hardly any speed from it: what grew into a stem slides off in some pictures, it is not thrown)
				}
				for (int b = 0; b < n; b++) {
					int z = 4 * nb[b]; float f = float(u + 1) / float(subs), f0 = float(u) / float(subs); vec3 A = mix(body[z + 2].xyz, body[z].xyz, f), B = mix(body[z + 3].xyz, body[z + 1].xyz, f), A0 = mix(body[z + 2].xyz, body[z].xyz, f0), B0 = mix(body[z + 3].xyz, body[z + 1].xyz, f0);
					for (int i = 0; i < N; i++) {
						vec3 y0 = i == 0 ? p : X[i - 1]; float g, m; meet(y0, X[i], A, B, g, m); vec3 v = mix(y0, X[i], g) - mix(A, B, m); float d = length(v), R = mix(body[z].w, body[z + 1].w, m) + room, deep = R - d; vec3 nn = v / max(d, 1e-4);
						if (deep > -0.12 && r == 0) { float cl = clamp(1.0 + deep / 0.12, 0.0, 1.0) * min(h * 14.0, 1.0); F[i] = mix(F[i], nn, cl); if (i > 0) F[i - 1] = mix(F[i - 1], nn, cl); }
						if (deep <= 0.0) continue;
						float w1 = i == 0 ? max(g, 0.3) : g, w0 = i == 0 ? 0.0 : 1.0 - g, ww = max(w0 * w0 + w1 * w1, 0.09); vec3 go = nn * deep / ww; X[i] += go * w1; if (i > 0) X[i - 1] += go * w0;
						if (nb[b] < slick && r == 0) { vec3 dm = mix(A, B, m) - mix(A0, B0, m), rub = dm - (X[i] - was_[i]); rub -= nn * dot(rub, nn); X[i] += rub * 0.30 * w1; if (i > 0) { rub = dm - (X[i - 1] - was_[i - 1]); rub -= nn * dot(rub, nn); X[i - 1] += rub * 0.30 * w0; } }      // skin on wet leaf: it goes along a little, then slips
					}
				}
			}
			for (int i = 0; i < N; i++) { vec3 go = X[i] - was_[i]; float most = (1.50 + 1.4 * push) * h, len = length(go); if (len > most) X[i] = was_[i] + go * (most / len); }      // a leaf she turns over goes round her in a few pictures, not in one
			prev = p; for (int i = 0; i < N; i++) {
				vec3 w = normalize(X[i] - prev + vec3(0.0, 1e-6, 0.0));
				vec3 y = prev + w * l[i], put_ = y - X[i]; X[i] = vec3(y.x, min(y.y, surf - 0.12), y.z); V[i] = (X[i] - was_[i]) / h; if (i > 0) V[i - 1] -= 0.9 * put_ / h; prev = X[i];      // (what this step moves a point, it takes back from the one before: else a leaf drives itself. Mueller, Kim, Chentanez 2012)
			}
		}
	}
	for (int i = 0; i < N; i++) { lf[o + i] = vec4(X[i], q.slim); lf[o + N + i] = vec4(V[i], 0.0); lf[o + 2 * N + i] = vec4(F[i], 0.0); imageStore(pose, ivec2(i, me), vec4(X[i] - p, 0.0)); imageStore(pose, ivec2(N + i, me), vec4(F[i], 0.0)); }
}
