#version 450
// Leaf chain 0.2.0 (thread "Rebuild the seagrass", 22 Dec 2026; Gary: "Make sure the grass never clips and reacts to things swimming/moving
// through it"): a leaf that something touches is a bending blade with a memory. One pass a frame, one invocation a leaf (adapters/godot/leaf_chain.gd).
// What is kept is how far each of a leaf's N stretches is turned from where the water alone would lay it (rad toward world x and z).
//  - It leaves a body on the side it lies on, because it was there a moment ago. A shape worked out fresh each frame has to guess the side.
//  - A touch is a force on a blade held at its foot: the turn it takes spreads over the whole length below it (K, a rod's stiffness, and how much the
//    leaf wants to float), so a leaf can not turn a corner, and it keeps its length.
//  - The water a body moves goes along with a leaf as well, over its whole length and without a touch: only what of it goes across the leaf turns it, so
//    a stream lays a leaf along itself and then leaves it alone. (29 Dec 2026, thread "Make the grass react to her")
//  - Let go, it comes back slowly (rest_s), never past its rest.
// CHAIN_CURVE is replaced by the marked part of look/ribbon_leaf.gdshaderinc: the leaf that is bent here is the leaf that is drawn.
layout(local_size_x = 64) in;
#define N 10
#define SWAY_WAVES 28
#define LIFE 5
layout(set = 0, binding = 0, std430) readonly buffer Leaves { vec4 leaf[]; };     // five a leaf: a MultiMesh's own row (three of the matrix, colour, custom)
layout(set = 0, binding = 1, std430) buffer Kept { vec2 kept[]; };                // N + 1 a leaf; the last: x = frames asleep
layout(set = 0, binding = 2, std430) readonly buffer Frame { vec4 sway_k[SWAY_WAVES]; vec4 sway_u[SWAY_WAVES]; vec4 sway_m; vec4 life_k[LIFE]; vec4 life_u[LIFE]; vec4 sheet; vec4 body[]; };   // body: four each: front end + radius, rear end + radius, the two ends a frame ago
layout(set = 0, binding = 3, rg16f) uniform writeonly image2D bent;
layout(set = 0, binding = 4) uniform sampler2D flow;      // the water that what swims by has set going (look/water_sheet.glsl); sheet: its middle x z, one cell (m), cells a side, below 0 = it is at rest
layout(push_constant) uniform Now { int leaves; int bodies; int subs; int rows; float dt; float rest_s; float soft_m; float soft_s; vec4 bound; };
#define sway_mean sway_m.xy
#define sway_tau sway_m.z

// the water's push on this leaf: how far a quick and a slow part of it have been carried (m)
void sway2(vec2 at, float ago, float t0, float t1, out vec2 d0, out vec2 d1) {   // the waves added up; what is drawn reads the same sum from a table (look/water_sway.gdshaderinc), under 1 mm off
	d0 = sway_mean * t0; d1 = sway_mean * t1;
	float a0 = 1.0 / (t0 * t0), a1 = 1.0 / (t1 * t1);
	for (int i = 0; i < SWAY_WAVES; i++) {
		float w = sway_k[i].z, th = dot(sway_k[i].xy, at) + sway_k[i].w - w * ago, c = cos(th), s = sin(th), w2 = w * w;
		d0 += sway_u[i].xy * ((c / t0 - w * s) / (a0 + w2));
		d1 += sway_u[i].xy * ((c / t1 - w * s) / (a1 + w2));
	}
}

CHAIN_CURVE

const float ELL = 0.25;       // m: how far along a leaf a push is felt before its own float takes it back
const float FOOT = 1.0;       // how stiffly it stands in the sand, against one stretch of itself
const float MOST = 2.2;       // rad from upright: further over no leaf is laid
const float CAP = 0.35;       // rad a stretch may turn in one round of the solver
const float EVEN_S = 0.1;     // s
const int ROUNDS = 8;
const float TAKE = 0.6;       // how much of the way the water goes a leaf goes with it, among its neighbours
const float WEAK = 0.8;      // m/s: water drags at a blade by its speed squared: slower than this it hardly moves one, faster it takes it along
const float SHELTER = 0.35;   // the water deep in the bed, against that over its top
const float BY_ROCK = 0.4;    // a leaf with a rock or a coral within reach is given this much of it: the water goes round there
const float BY_ROCK_L = 0.6;  // m: and a shorter one less, by its length: the same way of the water turns it further (paddle grass, 15 cm, went 4 cm into a wall)

Pose q; vec3 root; float W, seg; vec2 rise; vec2 b0[N], be[N]; vec3 P[N + 1]; float cp[N];

vec3 grounded(float h, vec3 c) { float r = 0.02 * smoothstep(0.0, 0.2, h) + dot(rise, c.xz), dy = c.y - r; c.y = r + 0.5 * (dy + sqrt(dy * dy + 0.0025 * h * h)); return c; }
void place() { vec3 c = vec3(0.0); P[0] = root; for (int j = 0; j < N; j++) { c += seg * dir_of(b0[j] + be[j]); P[j + 1] = root + grounded(float(j + 1) / float(N), c); } }
void hold(int j) {            // never further over than MOST, never into the rock beside it
	vec2 b = b0[j] + be[j]; float m = length(b); if (m > MOST) b *= MOST / m;
	float w = length(q.wall); if (w > 0.0 && w < 3.5) { vec2 n = q.wall / w; float h = (float(j) + 0.5) / float(N); b -= n * max(dot(b, n) - (w - 1.0) * rise_of(h), 0.0); }
	be[j] = b - b0[j];
}
// the closest places of the leaf's stretch p..p1 and the body's axis a..b
void meet(vec3 p, vec3 p1, vec3 a, vec3 b, out float s, out float t) {
	vec3 u = p1 - p, v = b - a, r = p - a; float A = dot(u, u) + 1e-9, E = dot(v, v) + 1e-9, F = dot(v, r), C = dot(u, r), B = dot(u, v), den = A * E - B * B;
	s = den > 1e-9 * A * E + 1e-12 ? clamp((B * F - C * E) / den, 0.0, 1.0) : 0.5; t = clamp((B * s + F) / E, 0.0, 1.0); s = clamp((B * t - C) / A, 0.0, 1.0);
}
void push(int k, float s, vec3 n, float d) {      // move the place s of stretch k by d along n, the way a blade gives
	vec2 g[N], x[N];
	for (int j = 0; j < N; j++) {
		g[j] = vec2(0.0); if (j > k) continue;
		vec2 b = b0[j] + be[j]; float m = max(length(b), 1e-3), sn = sin(m) / m, c = (cos(m) - sn) / (m * m), nb = n.x * b.x + n.z * b.y;
		g[j] = (vec2(n.x, n.z) * sn + b * (nb * c - n.y * sn)) * (seg * (j == k ? s : 1.0));
	}
	x[0] = g[0] / (1.0 + FOOT + (seg / ELL) * (seg / ELL));      // K x = g, a rod's three-term rows
	for (int j = 1; j < N; j++) x[j] = (g[j] + x[j - 1]) * cp[j];
	for (int j = N - 2; j >= 0; j--) x[j] += x[j + 1] * cp[j];
	float gx = 0.0, most = 1e-9; for (int j = 0; j < N; j++) { gx += dot(g[j], x[j]); most = max(most, length(x[j])); }
	float l = min(d / max(gx, 1e-6 * q.L * q.L), CAP / most);
	for (int j = 0; j < N; j++) { be[j] += x[j] * l; hold(j); }
}

vec3 water(vec3 p, float top) {      // the moved water at a place of the leaf (m/s)
	vec2 o = abs(p.xz - sheet.xy); float side = sheet.z * sheet.w; if (max(o.x, o.y) > 0.49 * side) return vec3(0.0);
	vec4 v = textureLod(flow, p.xz / side, 0.0); float sp = length(v.xyz); return vec3(v.x, -v.z, v.y) * (sp * (1.0 + WEAK) / (sp + WEAK)) * mix(SHELTER, 1.0, smoothstep(0.1, 0.9, (p.y - root.y) / max(top, 0.1)));
}
void go_along(float top, float h) {       // a push along the whole leaf at once: the same rod, the sum of what lies beyond each stretch
	vec3 f[N], sum = vec3(0.0); vec2 g[N], x[N]; float power = 0.0;
	for (int j = 0; j < N; j++) { vec3 u = water(0.5 * (P[j] + P[j + 1]), top), t = dir_of(b0[j] + be[j]); f[j] = u - t * dot(u, t); power += dot(f[j], f[j]); }
	if (power < 1e-6) return;
	for (int j = N - 1; j >= 0; j--) {
		vec3 n = sum + 0.5 * f[j]; sum += f[j]; vec2 b = b0[j] + be[j]; float m = max(length(b), 1e-3), sn = sin(m) / m, c = (cos(m) - sn) / (m * m), nb = n.x * b.x + n.z * b.y;
		g[j] = (vec2(n.x, n.z) * sn + b * (nb * c - n.y * sn)) * seg;
	}
	x[0] = g[0] * cp[0];
	for (int j = 1; j < N; j++) x[j] = (g[j] + x[j - 1]) * cp[j];
	for (int j = N - 2; j >= 0; j--) x[j] += x[j + 1] * cp[j];
	float gx = 0.0, most = 1e-9; for (int j = 0; j < N; j++) { gx += dot(g[j], x[j]); most = max(most, length(x[j])); }
	float l = h * TAKE * power / max(gx, 1e-6); l /= 1.0 + l * most / CAP;
	for (int j = 0; j < N; j++) { be[j] += x[j] * l; hold(j); }
}

void main() {
	int id = int(gl_GlobalInvocationID.x); if (id >= leaves) return;
	vec4 m0 = leaf[5 * id], m1 = leaf[5 * id + 1], m2 = leaf[5 * id + 2], le = leaf[5 * id + 3]; int at = id * (N + 1); float L = m1.y;
	root = vec3(m0.w, m1.w, m2.w); W = m0.x; seg = L / float(N); rise = vec2(m1.x, m2.x);
	bool near = L > 0.0 && bodies > 0 && length(root - bound.xyz) < bound.w + L; float slept = kept[at + N].x;
	float top = leaf[5 * id + 4].z, side = sheet.z * sheet.w; bool wet = false;
	if (sheet.w > 0.0 && L > 0.0) { vec2 o = abs(root.xz - sheet.xy); if (max(o.x, o.y) < 0.49 * side) wet = length(textureLod(flow, root.xz / side, 0.0).xyz) > 0.012; }
	if (!near && !wet && slept > 0.5) return;                         // at rest, and so is its picture
	float ph = leaf[5 * id + 4].x; q = pose_of(root.xz, le, ph, vec2(m0.y, m2.y), L, 0.0);
	float k2 = (seg / ELL) * (seg / ELL), was = 0.0;
	for (int j = 0; j < N; j++) { b0[j] = lean((float(j) + 0.5) / float(N), q); be[j] = kept[at + j]; was = max(was, dot(be[j], be[j])); }
	cp[0] = 1.0 / (1.0 + FOOT + k2); for (int j = 1; j < N; j++) cp[j] = 1.0 / ((j == N - 1 ? 1.0 : 2.0) + k2 - cp[j - 1]);
	int nb[12], n = 0;
	if (near) for (int i = 0; i < bodies && n < 12; i++) {
		vec4 A = body[4 * i], B = body[4 * i + 1]; vec3 mid = 0.5 * (A.xyz + B.xyz);
		if (length(root + vec3(0.0, 0.4 * L, 0.0) - mid) < 0.5 * length(A.xyz - B.xyz) + max(A.w, B.w) + soft_m + 0.8 * L) nb[n++] = i;
	}
	bool touched = false; float h = dt / float(subs);
	float share = length(q.wall) > 0.0 ? BY_ROCK * min(L / BY_ROCK_L, 1.0) : 1.0;
	if (was > 0.0 || n > 0 || wet) for (int u = 0; u < subs; u++) {
		float back = exp(-h / rest_s), f = float(u + 1) / float(subs), ease = 1.0 - exp(-h / soft_s);
		vec2 pre = be[0]; float even = 0.25 * (1.0 - exp(-h / EVEN_S));      // a sharp bend goes out of a blade long before the blade is back: its own stiffness evens it out
		for (int j = 0; j < N; j++) { vec2 e = be[j]; be[j] = (e + even * (pre + (j < N - 1 ? be[j + 1] : e) - 2.0 * e)) * back; pre = e; hold(j); }
		if (n == 0 && !wet) continue;
		place(); if (wet) { go_along(top, h * share); if (n > 0) place(); }
		for (int r = 0; r < ROUNDS; r++) {
			bool hit = false;
			for (int c = 0; c < n; c++) {
				int i = 4 * nb[c]; vec3 a = mix(body[i + 2].xyz, body[i].xyz, f), b = mix(body[i + 3].xyz, body[i + 1].xyz, f); float ra = body[i].w, rb = body[i + 1].w;
				float deep = -soft_m, sk = 0.0; int k = -1; vec3 way = vec3(0.0);
				for (int j = 0; j < N; j++) {
					float s, t; meet(P[j], P[j + 1], a, b, s, t); if (j == 0 && s < 0.3) continue;       // its foot stands where it stands
					vec3 v = mix(P[j], P[j + 1], s) - mix(a, b, t); float m = length(v), d = mix(ra, rb, t) + 0.35 * W + 0.004 - m;
					if (d > deep) { deep = d; k = j; sk = s; way = v / max(m, 1e-5); }
				}
				if (k < 0 || (deep <= 0.0 && r > 0)) continue;
				touched = true; float d = deep > 0.0 ? deep : ease * (deep + soft_m) * (deep + soft_m) / (2.0 * soft_m);     // the water a body moves reaches a leaf before the body does
				push(k, sk, way, d); place(); hit = hit || deep > 5e-4;
			}
			if (!hit) break;
		}
	}
	float most = 0.0; for (int j = 0; j < N; j++) most = max(most, dot(be[j], be[j]));
	bool rest = !touched && !wet && most < 1e-7; ivec2 px = ivec2((id % rows) * N, id / rows);
	for (int j = 0; j < N; j++) { if (rest) be[j] = vec2(0.0); kept[at + j] = be[j]; imageStore(bent, px + ivec2(j, 0), vec4(be[j], 0.0, 0.0)); }
	kept[at + N].x = rest ? slept + 1.0 : 0.0;
}
