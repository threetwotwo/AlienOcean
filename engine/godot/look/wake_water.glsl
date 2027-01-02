#version 450
// Wake water 0.1.0 (30 Dec 2026, white water; Gary: "The wake trails need upgrades", "Check for solutions online"): the water a hull leaves behind it, as water that MOVES and carries its foam, not as foam painted on the sea.
// What a real wake is (sources: plans/whitewater/NOTES.md, "A ship's wake"): water beaten full of air under the stern. It boils: water wells up in domes, runs apart over the top and sinks between them. The foam floats, so it is swept off the domes and gathers
// where the water sinks: that is the net of a wake, white threads round holes of pale green water. The boiling tires as 1/t, the wake widens fast at first and hardly at all later, the foam at its edge is pushed into a rim. The bubbles below stay longest: a pale road.
// The map: N x N texels over Map.z m round the ship, kept where the water rests (as look/sea_white.glsl), so the waves carry it by themselves.
//  A: r = foam (1 = covered; more where it is pushed together), g = air under the water 0..1, b = how hard it boils, m/s, a = how fresh, 1 .. 0
//  B: r = how far the boil lifts the water, m, gb = how the surface runs, m/s, a = how fast it runs apart, 1/s        (half as fine: nothing in it is shorter than a yard)
// STAGE 0 the running (B) out of the boiling (A). STAGE 1 the carrying: A of a step ago, read where the water came from; what the hull adds; what dies
// OPEN_SEA (30 Dec 2026; Gary: "Want to fix the others open sea foams? Coherence"; adapters/godot/sea_water.gd): the same water behind the gale's own breakers. Not a hull but the roller of look/sea_white.glsl beats it white: the map is that one's, 1024 x 1024 over
// 400 m round the eye. A holds the roller itself in its fourth number. And the gale has rolls of its own in the water, long ones side by side down the wind (Langmuir 1938; they run together at about a hundredth of the wind's speed): what floats is gathered between
// them in long threads. A ship's wake is too young for that, a storm's old foam is nothing else.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform image2D A;
layout(rgba16f, set = 0, binding = 1) uniform image2D B;
layout(rgba16f, set = 0, binding = 2) uniform image2D Out;
#ifdef OPEN_SEA
layout(rgba16f, set = 0, binding = 3) uniform readonly image2D White;      // foam, the roller, seconds since it broke here, how fast the breaker runs m/s (look/sea_white.glsl): the same texels as A
layout(rgba16f, set = 1, binding = 0) uniform readonly image2D Wash;       // the pool round a rock in the surf (look/rock_wash.glsl: higher than the sea m, depth m, white, the net's height), or nothing. Q.a b c: its middle x, y and its size m (0 = none, below 0: it lays its own foam, look/foam_grains.glsl)
layout(rgba16f, set = 1, binding = 1) uniform restrict readonly image2D disp[4];
#else
layout(rgba32f, set = 0, binding = 3) uniform readonly image2D H;      // the hull's half width at (along, height)
layout(rgba16f, set = 0, binding = 4) uniform restrict readonly image2D disp[4];
layout(r32ui, set = 0, binding = 5) uniform uimage2D Add;       // what fell on the water since the last step (look/hull_wave.glsl), 1000 = covered
#endif
layout(set = 0, binding = 6, std140) uniform Wake {
	vec4 Clock;     // time s, dt s, 1 on the first step, 1 = a flat sea
	vec4 X; vec4 Y; vec4 Z; vec4 O; vec4 V;      // the ship's frame (Godot's axes; O.y over the still level) and speed. OPEN_SEA: O.xy how far the wind has carried the water m, V.xy the wind's way, V.z its speed m/s, V.w how hard the rolls run (x the wind's speed)
	vec4 Map;       // middle x, y (island m), size m, N
	vec4 Prev;      // the middle a step ago, the wind's drift m/s
	vec4 Patch;
	vec4 Hull;      // the table's ends: along (stern, bow), height (low, high)
	vec4 Law;       // how wide the hull is m, how hard it boils (x the speed), foam's life s, the air's life s
	vec4 Law2;      // how far it runs outward, how much of the running turns instead of parting, how high the domes stand, foam a second from the bubbles below
} P;
layout(push_constant, std430) uniform Push { int stage; int a; int b; int c; } Q;
const float G = 9.81;
#ifdef OPEN_SEA
const int HB = 1, DOMES = 3;      // (its texels are 40 cm: B as fine as A, and no dome smaller than four of them, or they weave a pattern of their own)
#else
const int HB = 2, DOMES = 4;
#endif

uvec3 pcg3(uvec3 v) { v = v * 1664525u + 1013904223u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; v ^= v >> 16u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; return v; }
vec3 g3(ivec3 i) { return vec3(pcg3(uvec3(i + 32768)) & 0xFFFFu) / 32767.5 - 1.0; }
vec3 lump(vec3 q) {      // smooth noise and its slope along x and y: value, d/dx, d/dy. (0.2.0: its lattice stands on its corner, so no layer of it lies in the water's plane: laid flat it drew the open sea's foam in squares, like woven cloth)
#ifdef OPEN_SEA
	const float A = -0.2113249, B = 0.5773503; float d_ = (q.x + q.y) * A + q.z * B; vec3 p = vec3(q.x + d_, q.y + d_, q.z * B - (q.x + q.y) * B);
#else
	vec3 p = q;      // (a wake's, as Gary saw it on 30 Dec; it can go the same way once the open sea's foam is done)
#endif
	ivec3 i = ivec3(floor(p)); vec3 f = p - vec3(i), u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0), du = 30.0 * f * f * (f * (f - 2.0) + 1.0); vec3 g[8]; float v[8];
	for (int k = 0; k < 8; k++) { ivec3 o = ivec3(k & 1, (k >> 1) & 1, k >> 2); g[k] = g3(i + o); v[k] = dot(g[k], f - vec3(o)); }
	vec4 lo = vec4(v[0], v[1], v[2], v[3]), hi = vec4(v[4], v[5], v[6], v[7]), m = mix(lo, hi, u.z), z = hi - lo; vec2 a = mix(m.xz, m.yw, u.x), b = mix(z.xz, z.yw, u.x);
	vec3 s0 = mix(mix(g[0], g[1], u.x), mix(g[2], g[3], u.x), u.y), s1 = mix(mix(g[4], g[5], u.x), mix(g[6], g[7], u.x), u.y);
	vec3 s = mix(s0, s1, u.z) + du * vec3(mix(m.y - m.x, m.w - m.z, u.y), a.y - a.x, mix(b.x, b.y, u.y));
#ifdef OPEN_SEA
	float all_ = (s.x + s.y) * A - s.z * B; return vec3(mix(a.x, a.y, u.y), s.x + all_, s.y + all_);
#else
	return vec3(mix(a.x, a.y, u.y), s.xy);
#endif
}
vec3 tap(int c, vec2 X) {
	vec2 u = fract(X / P.Patch[c]) * 256.0 - 0.5; ivec2 i = ivec2(floor(u)); vec2 f = u - vec2(i); ivec2 a = (i + 256) & 255, b = (i + 257) & 255;
	return mix(mix(imageLoad(disp[c], a).xyz, imageLoad(disp[c], ivec2(b.x, a.y)).xyz, f.x), mix(imageLoad(disp[c], ivec2(a.x, b.y)).xyz, imageLoad(disp[c], b).xyz, f.x), f.y);
}
#ifndef OPEN_SEA
vec3 isl(vec3 v) { return vec3(v.x, -v.z, v.y); }
float half_(vec2 q) {
	ivec2 n = imageSize(H); vec2 u = clamp((q - P.Hull.xz) / (P.Hull.yw - P.Hull.xz), 0.0, 1.0) * vec2(n - 1); ivec2 i = min(ivec2(u), n - 2); vec2 f = u - vec2(i);
	return mix(mix(imageLoad(H, i).x, imageLoad(H, i + ivec2(1, 0)).x, f.x), mix(imageLoad(H, i + ivec2(0, 1)).x, imageLoad(H, i + ivec2(1, 1)).x, f.x), f.y);
}
#endif
vec4 at_(ivec2 q) { return any(lessThan(q, ivec2(0))) || any(greaterThanEqual(q, imageSize(A))) ? vec4(0.0) : imageLoad(A, q); }
vec4 old(vec2 p) {      // the last map between its texels, sharp (Catmull and Rom's curve, never past its four neighbours: read plainly it greys to a smear in ten seconds)
	p -= 0.5; ivec2 i = ivec2(floor(p)); vec2 f = p - vec2(i); vec4 a = at_(i), b = at_(i + ivec2(1, 0)), c = at_(i + ivec2(0, 1)), d = at_(i + ivec2(1, 1)); if (max(max(a.r + a.g + a.b, b.r + b.g + b.b), max(c.r + c.g + c.b, d.r + d.g + d.b)) < 1e-4) return vec4(0.0);
	vec4 wx = vec4(f.x * (-0.5 + f.x * (1.0 - 0.5 * f.x)), 1.0 + f.x * f.x * (-2.5 + 1.5 * f.x), f.x * (0.5 + f.x * (2.0 - 1.5 * f.x)), f.x * f.x * (-0.5 + 0.5 * f.x)), wy = vec4(f.y * (-0.5 + f.y * (1.0 - 0.5 * f.y)), 1.0 + f.y * f.y * (-2.5 + 1.5 * f.y), f.y * (0.5 + f.y * (2.0 - 1.5 * f.y)), f.y * f.y * (-0.5 + 0.5 * f.y));
	vec4 s = (a * wx.y + b * wx.z) * wy.y + (c * wx.y + d * wx.z) * wy.z;
	s += (at_(i + ivec2(-1, 0)) * wx.x + at_(i + ivec2(2, 0)) * wx.w) * wy.y + (at_(i + ivec2(-1, 1)) * wx.x + at_(i + ivec2(2, 1)) * wx.w) * wy.z + (at_(i + ivec2(0, -1)) * wx.y + at_(i + ivec2(1, -1)) * wx.z) * wy.x + (at_(i + ivec2(0, 2)) * wx.y + at_(i + ivec2(1, 2)) * wx.z) * wy.w;
	s /= wx.y * wy.y + wx.z * wy.y + wx.y * wy.z + wx.z * wy.z + (wx.x + wx.w) * (wy.y + wy.z) + (wx.y + wx.z) * (wy.x + wy.w); return clamp(s, min(min(a, b), min(c, d)), max(max(a, b), max(c, d)));
}

void running(ivec2 at) {
	ivec2 q = at * HB; float px = P.Map.z / P.Map.w; vec2 X = P.Map.xy + ((vec2(q) + 0.5 * float(HB)) / P.Map.w - 0.5) * P.Map.z;
	float t0 = 0.25 * (at_(q).b + at_(q + ivec2(1, 0)).b + at_(q + ivec2(0, 1)).b + at_(q + ivec2(1, 1)).b); int e = 4;
	vec2 dT = vec2(at_(q + ivec2(e, 0)).b - at_(q - ivec2(e, 0)).b, at_(q + ivec2(0, e)).b - at_(q - ivec2(0, e)).b) / (2.0 * float(e) * px); 
#ifdef OPEN_SEA
	float a0 = max(at_(q).g, at_(q).r); X -= P.O.xy;      // (what is stirred goes along with the water)
	if (t0 + length(dT) < 1e-3 && a0 < 0.02) { imageStore(B, at, vec4(0.0)); return; }
#else
	if (t0 + length(dT) < 1e-3) { imageStore(B, at, vec4(0.0)); return; }
#endif
	// domes of four sizes; each lives as long as its water takes to turn over once. (Its pace is the same everywhere: were it to hang on how hard it boils here, the domes would shear)
	float L = P.Law.x, h = 0.0; vec2 u = vec2(0.0); const float SZ[4] = float[](1.25, 0.55, 0.24, 0.11), WT[4] = float[](0.60, 0.72, 0.58, 0.36);
	for (int k = 0; k < DOMES; k++) {
		float l = L * SZ[k], w = WT[k] * (k < 2 ? 1.0 : clamp(k == 2 ? (t0 - 0.12) / 0.45 : (t0 - 0.28) / 0.6, 0.10, 1.0)), tl = 1.4 * l; vec3 n = lump(vec3(X / l + float(k) * 17.3, P.Clock.x / tl)), r = lump(vec3(X / l + float(k) * 9.1 + 40.0, P.Clock.x / tl + 5.0));
#ifdef OPEN_SEA
		n.yz *= 1.25 * n.x / sqrt(n.x * n.x + 0.006);      // (what floats runs to the lines where one dome meets the next, not to single spots: a net, not flecks)
#endif
		u += 1.05 * w * (-n.yz * (1.0 - P.Law2.y) + vec2(r.z, -r.y) * P.Law2.y); h += w * n.x * (k == 0 ? 0.6 : 1.0);
	}
	u = u * t0 - P.Law2.x * L * dT;
	// the gale's rolls: what floats is gathered between them in threads, and there the water runs down the wind faster than beside them (Langmuir's streaks; here quicker than at sea, for our foam lives seconds, not minutes). So old foam is drawn out long:
	// without it each patch stayed the round tuft it was born as (a critic, unlabelled, 1 Jan 2027: "cotton wool"; "real patches are stretched into streaks")
#ifdef OPEN_SEA
	vec2 w_ = P.V.xy; float U_ = P.V.z, roll_ = P.V.w, a0_ = a0;
#else
	vec2 w_ = length(P.Prev.zw) > 1e-4 ? normalize(P.Prev.zw) : vec2(0.0); float U_ = P.O.w, roll_ = 0.008, a0_ = max(at_(q).g, at_(q).r);
#endif
	if (U_ > 8.0) {
	vec2 c_ = vec2(-w_.y, w_.x);
	vec3 m_ = lump(vec3(X / 19.0, P.Clock.x / 30.0 + 7.0)); vec2 Y = X + vec2(5.0, 9.0) * m_.x + 4.0 * m_.yz;      // (they meander: laid straight they were ruled lines)
	for (int k = 0; k < 2; k++) { float l = k == 0 ? 6.5 : 2.4; vec3 n = lump(vec3(dot(Y, w_) / (3.5 * l) + float(k) * 31.7, dot(Y, c_) / l, P.Clock.x / (k == 0 ? 16.0 : 7.0))); float j_ = 0.22 - abs(n.x); n.z *= 1.25 * n.x / sqrt(n.x * n.x + 0.004); u += (w_ * j_ * 5.0 - c_ * n.z) * roll_ * U_ * (k == 0 ? 1.0 : 0.7) * smoothstep(0.02, 0.2, a0_); }
	}
	imageStore(B, at, vec4(P.Law2.z * t0 * t0 / (2.0 * G) * h * 3.0, u, 0.0));
}

vec4 run_at(vec2 p) {      // B between its texels, and how fast the water runs apart there
	p = p / float(HB) - 0.5; ivec2 i = ivec2(floor(p)), m = imageSize(B) - 1; vec2 f = p - vec2(i); vec4 a = imageLoad(B, clamp(i, ivec2(0), m)), b = imageLoad(B, clamp(i + ivec2(1, 0), ivec2(0), m)), c = imageLoad(B, clamp(i + ivec2(0, 1), ivec2(0), m)), d = imageLoad(B, clamp(i + ivec2(1, 1), ivec2(0), m));
	vec4 r = mix(mix(a, b, f.x), mix(c, d, f.x), f.y); float s = float(HB) * P.Map.z / P.Map.w; r.a = (mix(b.g - a.g, d.g - c.g, f.y) + mix(c.b - a.b, d.b - b.b, f.x)) / s; return r;
}

float r_k(float boil) { return 0.25 + boil; }
void carrying(ivec2 at) {
	vec2 p = vec2(at) + 0.5, X = P.Map.xy + (p / P.Map.w - 0.5) * P.Map.z; float dt = P.Clock.y, px = P.Map.z / P.Map.w; vec2 go = (P.Map.xy - P.Prev.xy) / px;      // (the map has moved on by whole texels)
	vec4 a = vec4(0.0);
	if (P.Clock.z < 0.5) {
		vec2 p0 = p + go; vec4 r = run_at(p0); r = run_at(p0 - 0.5 * r.gb * dt / px); a = old(p0 - (r.gb + P.Prev.zw) * dt / px);
		a.r *= exp(-r.a * dt * smoothstep(1.45, 1.0, a.r + step(0.0, r.a)) * (r.a > 0.0 ? 1.0 : smoothstep(0.35, 0.95, a.g)));      // (what floats is pushed together where the water sinks, and drawn thin where it wells up. A bed of foam gives way only so far)
		{ float k = clamp(0.10 * r_k(a.b) * dt / px, 0.0, 0.12); ivec2 q = ivec2(floor(p0 - (r.gb + P.Prev.zw) * dt / px)); a.rg = mix(a.rg, 0.25 * (at_(q + ivec2(1, 0)).rg + at_(q - ivec2(1, 0)).rg + at_(q + ivec2(0, 1)).rg + at_(q - ivec2(0, 1)).rg), k * vec2(1.0 + 5.0 * (1.0 - smoothstep(0.4, 0.95, a.g)), 6.0)); }      // (eddies smaller than a texel: they rub a thread wide again as fast as the big ones draw it thin)
		a.b /= 1.0 + dt * a.b / (0.55 * P.Law.x);      // the boiling eats itself: as 1 / t
#ifdef OPEN_SEA
		a.r *= exp(-dt / (P.Law.z * mix(0.22, 1.0, smoothstep(0.02, 0.45, a.g))));      // (foam lives by the bubbles that come up under it: a small wave drives none down, and its white is gone in a second)
#else
		a.r *= exp(-dt / P.Law.z);
#endif
	 a.r = max(a.r - 0.004 * dt, 0.0) + P.Law2.w * a.g * dt; a.g *= exp(-dt / P.Law.w); a.a *= exp(-dt / 3.0);
	}
#ifdef OPEN_SEA
	vec4 br = imageLoad(White, at); float lone_ = 1.0; if (br.g > 0.02) { float s_ = 0.0; ivec2 n_ = imageSize(White) - 1; for (int k = 0; k < 8; k++) { float t_ = 0.7854 * float(k); s_ += imageLoad(White, clamp(at + ivec2(round((k % 2 == 0 ? 7.0 : 12.0) * vec2(cos(t_), sin(t_)))), ivec2(0), n_)).g; } lone_ = mix(0.35, 1.0, smoothstep(0.02, 0.22, s_ / 8.0)); }      // (lone_: no other roller within three to five metres: a wavelet tipping over, thin and ragged. Beside the great crests those lay there like eggs)
	float on_ = smoothstep(0.12, 0.65, br.g); a.a = br.g * lone_;      // the roller: it beats the water white as it goes over it, and the faster it runs the deeper the air is driven and the harder the water boils
	if (on_ > 0.0) {
		vec2 Y = X - P.O.xy; float n = lump(vec3(Y / 2.6, P.Clock.x * 1.3)).x, n2 = lump(vec3(Y / 1.1 + 9.0, P.Clock.x * 2.3)).x, hard = clamp((br.a - 1.5) / 5.0, 0.12, 1.1);
		a.r = max(a.r, on_ * lone_ * mix(0.40, 1.0, smoothstep(2.0, 6.5, br.a)) * clamp(1.02 + 0.8 * n + 0.45 * n2, 0.0, 1.35)); a.g = max(a.g, on_ * lone_ * clamp(hard * (0.9 + 0.5 * n), 0.0, 1.0)); a.b = max(a.b, on_ * P.Law.y * br.a * (0.85 + 0.5 * n));
	}
	// what a rock has beaten white (2 Jan 2027; the rock's foam had a law of its own, a flat net with a hem beside the storm's soft one): the same water, so the same foam, from the pool's own white. It boils where it was struck, drifts off and is drawn out down the wind like all the rest
	float wide_ = abs(intBitsToFloat(Q.c)), net_ = intBitsToFloat(Q.c) < 0.0 ? 1.0 : 0.0; vec2 to_ = X - vec2(intBitsToFloat(Q.a), intBitsToFloat(Q.b));
	if (wide_ > 0.0 && max(abs(to_.x), abs(to_.y)) < 0.5 * wide_ + 14.0) {
		to_ += (tap(0, X) + tap(1, X) + tap(2, X)).xy; vec2 u_ = to_ / wide_ + 0.5; float in_ = 1.0 - smoothstep(0.43, 0.49, max(abs(u_.x - 0.5), abs(u_.y - 0.5)));
		if (in_ > 0.0) {
			vec2 n_ = vec2(imageSize(Wash)); ivec2 i_ = ivec2(u_ * n_); int s_ = max(int(0.5 * px / wide_ * n_.x), 1); vec4 w_ = 0.25 * (imageLoad(Wash, i_ + ivec2(s_, 0)) + imageLoad(Wash, i_ - ivec2(s_, 0)) + imageLoad(Wash, i_ + ivec2(0, s_)) + imageLoad(Wash, i_ - ivec2(0, s_)));
			float k_ = in_ * smoothstep(0.10, 0.80, w_.z) * smoothstep(0.02, 0.15, w_.y); vec2 Y = X - P.O.xy; float n = lump(vec3(Y / 2.6, P.Clock.x * 1.3)).x, n2 = lump(vec3(Y / 1.1 + 9.0, P.Clock.x * 2.3)).x;
			float rim_ = mix(1.0, smoothstep(0.30, 0.43, max(abs(u_.x - 0.5), abs(u_.y - 0.5))), net_);      // (where the white water solver's own rafts lie, look/foam_grains.glsl, this map only takes over at the pool's edge what leaves it; the air under them stays here)
			a.r = max(a.r, rim_ * k_ * clamp(0.95 + 0.9 * n + 0.5 * n2, 0.0, 1.3)); a.g = max(a.g, k_ * clamp(0.85 + 0.5 * n, 0.0, 1.0)); a.b = max(a.b, rim_ * k_ * (1.5 + 0.9 * n));
		}
	}
	imageStore(Out, at, a); return;
#else
	ivec2 was = at + ivec2(round(go)); uint add = all(greaterThanEqual(was, ivec2(0))) && all(lessThan(was, imageSize(A))) ? imageLoad(Add, was).x : 0u; if (add > 0u) { float w = min(float(add) / 1000.0, 1.0); a.r = max(a.r, w); a.g = max(a.g, 0.55 * w); a.b = max(a.b, 0.9 * w); a.a = max(a.a, w); imageStore(Add, was, uvec4(0u)); }
	// (Law2.w: the bubbles below go on rising for minutes and feed the foam: a frigate's trail still has white threads two lengths behind her. With foam from the hull alone it was either white all along or bare after one length)
	// the hull: only where it is, and a little round it
	vec2 mid = vec2(P.O.x, -P.O.z), far = abs(X - mid); float len = P.Hull.x - P.Hull.y;
	if (max(far.x, far.y) < 0.62 * len + 12.0) {
		vec3 s = P.Clock.w > 0.5 ? vec3(0.0) : tap(0, X) + tap(1, X) + tap(2, X); mat3 M = mat3(P.X.xyz, P.Y.xyz, P.Z.xyz); vec3 l = transpose(M) * (vec3(X.x + s.x, s.z, -(X.y + s.y)) - P.O.xyz); float hw = half_(l.zy) * step(P.Hull.z, l.y), wide = hw - abs(l.x), v = length(P.V.xz);
		float on = (P.Hull.x + 0.6 - l.z), aft = clamp((l.z - P.Hull.y) / len, 0.0, 1.0);      // 0 at the stem, 1 at the stern
		if (on > 0.0 && l.z > P.Hull.y && hw > 0.05) {
			float n = lump(vec3(l.xz / (0.16 * P.Law.x), P.Clock.x * 1.7)).x, n2 = lump(vec3(l.xz / (0.07 * P.Law.x) + 9.0, P.Clock.x * 3.1)).x, b = P.Law.y * v;
			// under the stern, from side to side; and along the sides a belt that grows from the stem back
			float under = smoothstep(0.80, 0.93, aft) * smoothstep(-0.06, 0.10, wide / P.Law.x + 0.10 * n), belt = smoothstep(0.075 * aft + 0.02 + 0.20 * smoothstep(0.90, 1.0, aft), 0.0, -wide / P.Law.x + 0.05 * n) * step(-0.5, wide) * smoothstep(0.02, 0.30, aft);
			float w = clamp(max(under, 0.62 * belt), 0.0, 1.0) * smoothstep(0.8, 3.5, v); a.b = max(a.b, b * w * (0.85 + 0.5 * n)); a.g = max(a.g, clamp(w * 1.05, 0.0, 1.0)); a.r = max(a.r, clamp(w * (mix(0.95, 1.25, under) + 0.9 * n * mix(1.0, 0.5, under) + 0.5 * n2), 0.0, 1.35)); a.a = max(a.a, w);
		}
	}
	imageStore(Out, at, a);
#endif
}

void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy);
	if (Q.stage == 0) { if (all(lessThan(at, imageSize(B)))) running(at); return; }
	if (Q.stage == 2) { if (all(lessThan(at, imageSize(Out)))) { ivec2 q = at * 2; imageStore(Out, at, 0.25 * (imageLoad(A, q) + imageLoad(A, q + ivec2(1, 0)) + imageLoad(A, q + ivec2(0, 1)) + imageLoad(A, q + ivec2(1, 1)))); } return; }      // STAGE 2: the same map, coarser, for an eye far off
	if (all(lessThan(at, imageSize(A)))) carrying(at);
}
