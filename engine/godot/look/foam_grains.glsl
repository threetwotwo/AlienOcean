#version 450
// Foam grains 0.2.1 (2 Jan 2027, white water; Gary: "Improve white water. Any ready made solutions online ?"): foam the way films make it. No pattern is laid on the water: foam IS many thousand small rafts of bubbles that the water carries.
// Ihmsen and others 2012 (spray, foam and air bubbles told apart by where they are), and the white water of Houdini (foam opens because holes among the grains grow and push the grains aside: what is left between them is the net; thin foam dies first).
//  FIELD  what each spot of the pool does: how its water runs, how much white is beaten in there (256 x 256)
//  GRAINS each grain: born where white is beaten in and not yet enough lies, goes with the water, is pushed aside by holes and by too many others, draws to its neighbours when it lies alone, dies. One in HOLE_ is a hole instead: it rides along and grows
//         and, moved, each is counted into the map that is drawn (how thick, how young) or into the map of holes
//  LAY    the counted map as a picture, one turn softer
layout(push_constant, std430) uniform Pass { int a; int b; int c; int d; } Q;
layout(set = 0, binding = 0, std140) uniform Params {
	vec4 at;       // the map's middle, island x, y; its size m; a picture's time s
	vec4 was;      // the same a picture ago; w 1 = start anew
	vec4 wash;     // the white water solver's pool: middle x, y, size m; a clock s
	vec4 k;        // grains at work, foam's life s, how many layers fresh white is thick, the holes' largest radius m
	vec4 push;     // how fast holes open m/s, how hard too many push apart m/s, how lone grains draw together m/s, how fast beaten water stirs m/s
	vec4 touch[3]; // the touched water's squares (adapters/godot/touch_pool.gd), the finest first: middle x, y, size m; 1 = it runs
	vec4 more;     // 1 = there is a white water solver's pool; how large a raft is, 1 = round a rock (a swimmer's wake is a metre wide: drawn with a rock's rafts it was crumbs)
};
const int M = 2048, H = 1024, F = 256; const float ONE = 96.0, AREA = 8.0; const uint HOLE_ = 96u;
uint pcg(uint h) { h = h * 747796405u + 2891336453u; h = ((h >> ((h >> 28u) + 4u)) ^ h) * 277803737u; return (h >> 22u) ^ h; }
float rnd(inout uint s) { s = pcg(s); return float(s & 0xFFFFFFu) / 16777216.0; }

uvec3 pcg3(uvec3 v) { v = v * 1664525u + 1013904223u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; v ^= v >> 16u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; return v; }
float lump(vec3 q) {
	ivec3 i = ivec3(floor(q)); vec3 f = q - vec3(i), u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0); float v[8];
	for (int k = 0; k < 8; k++) { ivec3 o = ivec3(k & 1, (k >> 1) & 1, k >> 2); v[k] = dot(vec3(pcg3(uvec3(i + o + 32768)) & 0xFFFFu) / 32767.5 - 1.0, f - vec3(o)); }
	vec4 m = mix(vec4(v[0], v[1], v[2], v[3]), vec4(v[4], v[5], v[6], v[7]), u.z); vec2 a = mix(m.xz, m.yw, u.x); return mix(a.x, a.y, u.y);
}

#ifdef FIELD
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D wash_top;      // higher than the sea m, depth m, white, the net's height
layout(set = 0, binding = 2) uniform sampler2D wash_flow;     // run-off, how it runs x, y m/s, how fast it shoots up
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D field;      // how the water runs x, y m/s, white beaten in 0..1, depth m
layout(set = 0, binding = 4, std430) restrict buffer Land { uint land[]; };      // what spray fell back since the last picture (look/spray_parcels.glsl): thousandths of a square metre of foam a spot
layout(set = 0, binding = 5) uniform sampler2DArray way;      // what bodies do to the water (look/sea_touch_wake.glsl): how it goes x, y m/s, white beaten in now, a body's own place
vec4 touched(vec2 x) {      // the finest square that reaches there, the next beyond its rim
	vec4 s = vec4(0.0); float rest = 1.0;
	for (int l = 0; l < 3 && rest > 0.0; l++) { if (touch[l].w < 0.5) continue; vec2 d = abs(x - touch[l].xy) / touch[l].z; float k_ = l == 2 ? 1.0 - smoothstep(0.44, 0.48, max(d.x, d.y)) : 1.0 - smoothstep(0.38, 0.46, max(d.x, d.y)); if (k_ <= 0.0) continue;
		float h = 0.25 * at.z / float(F); vec4 v = vec4(0.0); for (int j = 0; j < 4; j++) v += 0.25 * textureLod(way, vec3((x + vec2(j % 2 == 0 ? -h : h, j < 2 ? -h : h)) / touch[l].z, float(l)), 0.0); s += rest * k_ * v; rest *= 1.0 - k_; }
	return s;
}
float fell(ivec2 p) { p = clamp(p, ivec2(0), ivec2(F - 1)); return float(land[p.y * F + p.x]); }
float swirl(vec2 x, float t) { return lump(vec3(x / 0.9, t * 0.9)) + 0.5 * lump(vec3(x / 0.38 + 11.0, t * 1.7)); }
void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy); vec2 uv = (vec2(p) + 0.5) / float(F), x = at.xy + (uv - 0.5) * at.z, w = (x - wash.xy) / wash.z + 0.5; vec2 d = abs(w - 0.5); float e = more.x * (1.0 - smoothstep(0.43, 0.49, max(d.x, d.y)));
	vec4 t = vec4(0.0), f = vec4(0.0), b_ = touch[0].w + touch[1].w > 0.5 ? touched(x) : vec4(0.0); if (e > 0.0) { t = textureLod(wash_top, w, 0.0); f = textureLod(wash_flow, w, 0.0); } float c = e * smoothstep(0.10, 0.80, t.z) * smoothstep(0.01, 0.06, t.y); vec2 u = mix(b_.xy, f.yz, smoothstep(0.0, 0.05, e));
	// what is beaten white boils: small turning eddies, gone with the white
	if (c > 0.02) { const float h = 0.06; float a = swirl(x + vec2(h, 0.0), wash.w), b = swirl(x - vec2(h, 0.0), wash.w), g = swirl(x + vec2(0.0, h), wash.w), j = swirl(x - vec2(0.0, h), wash.w); u += push.w * c * vec2(g - j, b - a) / (2.0 * h) * 0.5; }
	{ float l = 0.25 * fell(p) + 0.125 * (fell(p + ivec2(1, 0)) + fell(p - ivec2(1, 0)) + fell(p + ivec2(0, 1)) + fell(p - ivec2(0, 1))) + 0.0625 * (fell(p + ivec2(1, 1)) + fell(p - ivec2(1, 1)) + fell(p + ivec2(1, -1)) + fell(p + ivec2(-1, 1))); float d_ = at.z / float(F); c = max(c, min(l * 0.001 / (d_ * d_) * 2.0, 1.0) * step(0.03, t.y)); }
	c = max(c, b_.z);      // (after the boiling above: how her water boils is in her own pool's way already)
	imageStore(field, p, vec4(u, c, mix(touch[1].w * smoothstep(0.5, 0.2, b_.w), t.y, e)));
}
#endif

#ifdef RIDE
// how far the water at each spot has come, for the bubbles finer than the map, which ride on it. Carried on and on they would be drawn out to brush strokes wherever the water shears, so each start anew every TURN_ seconds, two of them in turns, every spot at its own moment; while one starts only the other is seen
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D field;
layout(set = 0, binding = 2) uniform sampler2D ride_was;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D ride;
const float TURN_ = 0.7;      // (adapters/godot/foam_grains.gd has the same)
void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy); vec2 uv = (vec2(p) + 0.5) / float(F), x = at.xy + (uv - 0.5) * at.z, v = textureLod(field, uv, 0.0).xy; float dt = at.w, h = fract(wash.w / TURN_ + 0.45 * sin(1.7 * x.x + 0.6 * x.y) + 0.45 * sin(1.9 * x.y - 0.9 * x.x + 1.3)), g = fract(h + 0.5);
	{ vec2 m = v; for (int k = 0; k < 8; k++) { float a = 0.7854 * float(k) + 0.3; m += textureLod(field, uv + (k % 2 == 0 ? 0.55 : 0.28) * vec2(cos(a), sin(a)) / at.z, 0.0).xy; } v = m / 9.0; }      // (the tile goes with the water of a whole metre, as a raft does: by each spot's own speed it was combed into hair where a rush runs beside still water)
	vec4 o = was.w > 0.5 ? vec4(0.0) : textureLod(ride_was, (x - was.xy) / was.z + 0.5, 0.0) + vec4(v, v) * dt;      // (added up where one stands, not where the water came from: where two streams meet that had a seam, and the tile along it was a saw)
	 if (h < dt / TURN_) o.xy = vec2(0.0); if (g < dt / TURN_) o.zw = vec2(0.0); imageStore(ride, p, o);
}
#endif

#ifdef GRAINS
layout(local_size_x = 64, local_size_y = 1, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D field;
layout(set = 0, binding = 2) uniform sampler2D map_was;      // how many layers / 8, how young, from a picture ago
layout(set = 0, binding = 3) uniform sampler2D holes_was;    // how deep inside a hole a spot lies m
layout(set = 0, binding = 4, std430) restrict buffer Grains { vec4 g[]; };      // x, y (island m), what is left of its life 1..0 (0: not there), its age s
layout(set = 0, binding = 5, std430) restrict coherent buffer Count { uint n[]; };
layout(set = 0, binding = 6, std430) restrict coherent buffer Holes { uint o[]; };
void main() {
	uint i = gl_GlobalInvocationID.x; if (i >= uint(k.x)) return; vec4 q = was.w > 0.5 ? vec4(0.0) : g[i]; float dt = at.w; uint s = pcg(i ^ pcg(floatBitsToUint(wash.w) * 2654435761u)), own = pcg(i * 7919u + 13u); bool hole = i % HOLE_ == 0u;
	float mine = rnd(own), mine2 = rnd(own);
	if (q.z <= 0.0) {
		vec2 uv; vec4 f = vec4(0.0); bool go = false;
		for (int j = 0; j < 4 && !go; j++) { uv = vec2(rnd(s), rnd(s)); if (j > 1 && touch[0].w > 0.5 && touch[0].z < 0.5 * at.z) uv = (touch[0].xy - at.xy + (uv - 0.5) * touch[0].z) / at.z + 0.5; f = textureLod(field, uv, 0.0);      // (half of them look where she is, or few would find her in so wide a sea)
			 float have = 8.0 * textureLod(map_was, uv, 2.0).r, want = k.z * f.z; go = f.z > 0.12 && have < want && rnd(s) < min(6.0 * dt * (1.0 - have / max(want, 1e-3)) * 4.0, 1.0); }
		if (!go) { if (was.w > 0.5) g[i] = q; return; }
		q = vec4(at.xy + (uv - 0.5) * at.z, 1.0, 0.0);
	}
	vec2 uv = (q.xy - at.xy) / at.z + 0.5; vec4 f = textureLod(field, uv, 0.0); vec2 uw = (q.xy - was.xy) / was.z + 0.5; vec2 v = f.xy; float have = 8.0 * textureLod(map_was, uw, 2.0).r;
	if (!hole) {
		const float e = 1.0 / float(H); float c0 = textureLod(holes_was, uw, 0.0).r;
		if (c0 > 0.0) { vec2 dn = vec2(textureLod(holes_was, uw + vec2(e, 0.0), 0.0).r - textureLod(holes_was, uw - vec2(e, 0.0), 0.0).r, textureLod(holes_was, uw + vec2(0.0, e), 0.0).r - textureLod(holes_was, uw - vec2(0.0, e), 0.0).r); float l = length(dn); if (l > 1e-5) v -= push.x * dn / max(l, 0.5 * at.z * e) * smoothstep(0.0, 0.05, c0); }
		// (each feels the crowd from a spot a little to its own side: felt all from the texels' middles they stood in rows, like woven cloth)
		vec2 us = uw + (vec2(rnd(own), rnd(own)) - 0.5) * 10.0 / float(M); const float b = 5.0 / float(M); vec2 dm = 8.0 * vec2(textureLod(map_was, us + vec2(b, 0.0), 2.0).r - textureLod(map_was, us - vec2(b, 0.0), 2.0).r, textureLod(map_was, us + vec2(0.0, b), 2.0).r - textureLod(map_was, us - vec2(0.0, b), 2.0).r);
		v -= push.y * dm / (1.0 + length(dm)) * smoothstep(1.2, 2.6, have);
		const float b3 = 7.0 / float(M); vec2 dl = 8.0 * vec2(textureLod(map_was, us + vec2(b3, 0.0), 3.0).r - textureLod(map_was, us - vec2(b3, 0.0), 3.0).r, textureLod(map_was, us + vec2(0.0, b3), 3.0).r - textureLod(map_was, us - vec2(0.0, b3), 3.0).r);
		v += push.z * (more.y < 0.5 ? 0.35 : 1.0) * dl / (0.15 + length(dl)) * (1.0 - smoothstep(0.5, 1.5, have)) * smoothstep(0.5, 2.0, q.w);
	}
	q.xy += v * dt; q.w += dt; uv = (q.xy - at.xy) / at.z + 0.5;
	bool small_ = more.y < 0.5; float life = k.y * (small_ ? mix(0.12, 2.0, mine * mine) : mix(0.5, 1.9, mine * mine));      // (a swimmer's: most of it is gone within a second, little stays for five: bright at her feet and thin soon after. All of one age it grew whiter away from her)
	 q.z -= dt / life * (hole ? 0.6 : mix(2.6, 0.7, smoothstep(0.15, 1.3, have)) + 0.5 * max(have - 4.0, 0.0)) * (1.0 + 6.0 * smoothstep(0.02, 0.0, f.w));      // (thin foam dies first, and what is left on dry stone)
	if (q.z <= 0.0 || any(lessThan(uv, vec2(0.006))) || any(greaterThan(uv, vec2(0.994)))) { g[i] = vec4(0.0); return; }
	g[i] = q;
	if (hole) {
		float open_ = more.y < 0.5 ? 1.0 : clamp(0.5 + 2.1 * lump(vec3(q.xy / 2.4, wash.w * 0.06)) + 0.9 * lump(vec3(q.xy / 1.0 + 7.0, wash.w * 0.1)), 0.0, 1.0);      // (air comes up in gusts: here foam opens in wide windows, some metres on it stays a closed raft. One law everywhere, in water that lies still, packed the holes into a honeycomb)
		float R = k.w * mix(0.16, 1.0, mine2 * mine2 * mine2) * (more.y < 0.5 ? 1.0 : mix(0.25, 1.75, open_ * open_)) * smoothstep(0.2, 1.0 + 2.5 * mine2, q.w - 0.3 * mine - 1.6 * (1.0 - open_)) * smoothstep(0.0, 0.25, q.z), t = at.z / float(H); if (R < 0.6 * t) return; vec2 c = uv * float(H) - 0.5; int r = int(ceil(R / t)); ivec2 m = ivec2(round(c));
		for (int y = -r; y <= r; y++) for (int x = -r; x <= r; x++) { ivec2 p = m + ivec2(x, y); if (any(lessThan(p, ivec2(0))) || any(greaterThanEqual(p, ivec2(H)))) continue; float in_ = R - t * length(vec2(p) - c); if (in_ > 0.0) atomicMax(o[p.y * H + p.x], uint(in_ * 65536.0)); }
		return;
	}
	float mass = more.y * mix(0.45, 1.7, mine2 * mine2) * smoothstep(0.0, 0.35, q.z) * smoothstep(0.0, more.y < 0.5 ? 0.04 : 0.12, q.w), young = exp(-q.w / 1.1); vec2 c = uv * float(M) - 0.5; ivec2 m = ivec2(floor(c + 0.5)); vec2 d = c - vec2(m), a0 = 0.5 * (0.5 - d) * (0.5 - d), a1 = 0.75 - d * d, a2 = 0.5 * (0.5 + d) * (0.5 + d); float wx[3] = float[](a0.x, a1.x, a2.x), wy[3] = float[](a0.y, a1.y, a2.y);
	{ ivec2 a = clamp((m - 2) >> 3, ivec2(0), ivec2(M / 8 - 1)), b = clamp((m + 2) >> 3, ivec2(0), ivec2(M / 8 - 1)); for (int y = a.y; y <= b.y; y++) for (int x = a.x; x <= b.x; x++) n[M * M + y * (M / 8) + x] = 1u; }      // (which squares of the map have anything in them)
	for (int y = 0; y < 3; y++) for (int x = 0; x < 3; x++) { ivec2 p = m + ivec2(x - 1, y - 1); if (any(lessThan(p, ivec2(0))) || any(greaterThanEqual(p, ivec2(M)))) continue; uint a = uint(wx[x] * wy[y] * mass * AREA * ONE + 0.5); atomicAdd(n[p.y * M + p.x], a | (uint(float(a) * young) << 16u)); }
}
#endif

#ifdef LAY
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1, std430) restrict readonly buffer Count { uint n[]; };
layout(set = 0, binding = 2, std430) restrict readonly buffer Holes { uint o[]; };
layout(rg16f, set = 0, binding = 3) uniform restrict writeonly image2D map;
layout(r16f, set = 0, binding = 4) uniform restrict writeonly image2D holes;
layout(set = 0, binding = 5, std430) restrict buffer Full { uint full[]; };      // the squares that had something in them a picture ago
vec2 N_(ivec2 p) { p = clamp(p, ivec2(0), ivec2(M - 1)); uint a = n[p.y * M + p.x]; return vec2(float(a & 0xFFFFu), float(a >> 16u)) / ONE; }
void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	if (Q.a == 1) { if (p.x < H && p.y < H) imageStore(holes, p, vec4(float(o[p.y * H + p.x]) / 65536.0)); return; }
	int t_ = (p.y >> 3) * (M / 8) + (p.x >> 3); bool has = n[M * M + t_] != 0u; if (!has && full[t_] == 0u) return;      // (most of the sea has no foam: nothing to do there)
	if (gl_LocalInvocationIndex == 0u) full[t_] = has ? 3u : max(full[t_], 1u) - 1u;
	vec2 s = 0.25 * N_(p) + 0.125 * (N_(p + ivec2(1, 0)) + N_(p - ivec2(1, 0)) + N_(p + ivec2(0, 1)) + N_(p - ivec2(0, 1))) + 0.0625 * (N_(p + ivec2(1, 1)) + N_(p - ivec2(1, 1)) + N_(p + ivec2(1, -1)) + N_(p + ivec2(-1, 1)));
	imageStore(map, p, vec4(s.x / 8.0, s.y / max(s.x, 1e-3), 0.0, 0.0));
}
#endif

#ifdef MIP
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rg16f, set = 0, binding = 1) uniform restrict readonly image2D big;
layout(rg16f, set = 0, binding = 2) uniform restrict writeonly image2D small;
void main() { ivec2 p = ivec2(gl_GlobalInvocationID.xy), q = p * 2; vec4 a = imageLoad(big, q), b = imageLoad(big, q + ivec2(1, 0)), c = imageLoad(big, q + ivec2(0, 1)), d = imageLoad(big, q + ivec2(1, 1)); float s = a.r + b.r + c.r + d.r; imageStore(small, p, vec4(0.25 * s, (a.r * a.g + b.r * b.g + c.r * c.g + d.r * d.g) / max(s, 1e-4), 0.0, 0.0)); }
#endif
