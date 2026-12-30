#version 450
// Wake water 0.1.0 (30 Dec 2026, white water; Gary: "The wake trails need upgrades", "Check for solutions online"): the water a hull leaves behind it, as water that MOVES and carries its foam, not as foam painted on the sea.
// What a real wake is (sources: plans/whitewater/NOTES.md, "A ship's wake"): water beaten full of air under the stern. It boils: water wells up in domes, runs apart over the top and sinks between them. The foam floats, so it is swept off the domes and gathers
// where the water sinks: that is the net of a wake, white threads round holes of pale green water. The boiling tires as 1/t, the wake widens fast at first and hardly at all later, the foam at its edge is pushed into a rim. The bubbles below stay longest: a pale road.
// The map: N x N texels over Map.z m round the ship, kept where the water rests (as look/sea_white.glsl), so the waves carry it by themselves.
//  A: r = foam (1 = covered; more where it is pushed together), g = air under the water 0..1, b = how hard it boils, m/s, a = how fresh, 1 .. 0
//  B: r = how far the boil lifts the water, m, gb = how the surface runs, m/s, a = how fast it runs apart, 1/s        (half as fine: nothing in it is shorter than a yard)
// STAGE 0 the running (B) out of the boiling (A). STAGE 1 the carrying: A of a step ago, read where the water came from; what the hull adds; what dies
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform image2D A;
layout(rgba16f, set = 0, binding = 1) uniform image2D B;
layout(rgba16f, set = 0, binding = 2) uniform image2D Out;
layout(rgba32f, set = 0, binding = 3) uniform readonly image2D H;      // the hull's half width at (along, height)
layout(rgba16f, set = 0, binding = 4) uniform restrict readonly image2D disp[4];
layout(r32ui, set = 0, binding = 5) uniform uimage2D Add;       // what fell on the water since the last step (look/hull_wave.glsl), 1000 = covered
layout(set = 0, binding = 6, std140) uniform Wake {
	vec4 Clock;     // time s, dt s, 1 on the first step, 1 = a flat sea
	vec4 X; vec4 Y; vec4 Z; vec4 O; vec4 V;      // the ship's frame (Godot's axes; O.y over the still level) and speed
	vec4 Map;       // middle x, y (island m), size m, N
	vec4 Prev;      // the middle a step ago, the wind's drift m/s
	vec4 Patch;
	vec4 Hull;      // the table's ends: along (stern, bow), height (low, high)
	vec4 Law;       // how wide the hull is m, how hard it boils (x the speed), foam's life s, the air's life s
	vec4 Law2;      // how far it runs outward, how much of the running turns instead of parting, how high the domes stand, foam a second from the bubbles below
} P;
layout(push_constant, std430) uniform Push { int stage; int a; int b; int c; } Q;
const float G = 9.81;

uvec3 pcg3(uvec3 v) { v = v * 1664525u + 1013904223u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; v ^= v >> 16u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; return v; }
vec3 g3(ivec3 i) { return vec3(pcg3(uvec3(i + 32768)) & 0xFFFFu) / 32767.5 - 1.0; }
vec3 lump(vec3 p) {      // smooth noise and its slope along x and y: value, d/dx, d/dy
	ivec3 i = ivec3(floor(p)); vec3 f = p - vec3(i), u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0), du = 30.0 * f * f * (f * (f - 2.0) + 1.0); vec3 g[8]; float v[8];
	for (int k = 0; k < 8; k++) { ivec3 o = ivec3(k & 1, (k >> 1) & 1, k >> 2); g[k] = g3(i + o); v[k] = dot(g[k], f - vec3(o)); }
	vec4 lo = vec4(v[0], v[1], v[2], v[3]), hi = vec4(v[4], v[5], v[6], v[7]), m = mix(lo, hi, u.z); vec2 a = mix(m.xz, m.yw, u.x);
	vec2 s0 = mix(mix(g[0].xy, g[1].xy, u.x), mix(g[2].xy, g[3].xy, u.x), u.y), s1 = mix(mix(g[4].xy, g[5].xy, u.x), mix(g[6].xy, g[7].xy, u.x), u.y);
	return vec3(mix(a.x, a.y, u.y), mix(s0, s1, u.z) + vec2(du.x * mix(m.y - m.x, m.w - m.z, u.y), du.y * (a.y - a.x)));
}
vec3 tap(int c, vec2 X) {
	vec2 u = fract(X / P.Patch[c]) * 256.0 - 0.5; ivec2 i = ivec2(floor(u)); vec2 f = u - vec2(i); ivec2 a = (i + 256) & 255, b = (i + 257) & 255;
	return mix(mix(imageLoad(disp[c], a).xyz, imageLoad(disp[c], ivec2(b.x, a.y)).xyz, f.x), mix(imageLoad(disp[c], ivec2(a.x, b.y)).xyz, imageLoad(disp[c], b).xyz, f.x), f.y);
}
vec3 isl(vec3 v) { return vec3(v.x, -v.z, v.y); }
float half_(vec2 q) {
	ivec2 n = imageSize(H); vec2 u = clamp((q - P.Hull.xz) / (P.Hull.yw - P.Hull.xz), 0.0, 1.0) * vec2(n - 1); ivec2 i = min(ivec2(u), n - 2); vec2 f = u - vec2(i);
	return mix(mix(imageLoad(H, i).x, imageLoad(H, i + ivec2(1, 0)).x, f.x), mix(imageLoad(H, i + ivec2(0, 1)).x, imageLoad(H, i + ivec2(1, 1)).x, f.x), f.y);
}
vec4 at_(ivec2 q) { return any(lessThan(q, ivec2(0))) || any(greaterThanEqual(q, imageSize(A))) ? vec4(0.0) : imageLoad(A, q); }
vec4 old(vec2 p) {      // the last map between its texels, sharp (Catmull and Rom's curve, never past its four neighbours: read plainly it greys to a smear in ten seconds)
	p -= 0.5; ivec2 i = ivec2(floor(p)); vec2 f = p - vec2(i); vec4 a = at_(i), b = at_(i + ivec2(1, 0)), c = at_(i + ivec2(0, 1)), d = at_(i + ivec2(1, 1)); if (max(max(a.r + a.g + a.b, b.r + b.g + b.b), max(c.r + c.g + c.b, d.r + d.g + d.b)) < 1e-4) return vec4(0.0);
	vec4 wx = vec4(f.x * (-0.5 + f.x * (1.0 - 0.5 * f.x)), 1.0 + f.x * f.x * (-2.5 + 1.5 * f.x), f.x * (0.5 + f.x * (2.0 - 1.5 * f.x)), f.x * f.x * (-0.5 + 0.5 * f.x)), wy = vec4(f.y * (-0.5 + f.y * (1.0 - 0.5 * f.y)), 1.0 + f.y * f.y * (-2.5 + 1.5 * f.y), f.y * (0.5 + f.y * (2.0 - 1.5 * f.y)), f.y * f.y * (-0.5 + 0.5 * f.y));
	vec4 s = (a * wx.y + b * wx.z) * wy.y + (c * wx.y + d * wx.z) * wy.z;
	s += (at_(i + ivec2(-1, 0)) * wx.x + at_(i + ivec2(2, 0)) * wx.w) * wy.y + (at_(i + ivec2(-1, 1)) * wx.x + at_(i + ivec2(2, 1)) * wx.w) * wy.z + (at_(i + ivec2(0, -1)) * wx.y + at_(i + ivec2(1, -1)) * wx.z) * wy.x + (at_(i + ivec2(0, 2)) * wx.y + at_(i + ivec2(1, 2)) * wx.z) * wy.w;
	s /= wx.y * wy.y + wx.z * wy.y + wx.y * wy.z + wx.z * wy.z + (wx.x + wx.w) * (wy.y + wy.z) + (wx.y + wx.z) * (wy.x + wy.w); return clamp(s, min(min(a, b), min(c, d)), max(max(a, b), max(c, d)));
}

void running(ivec2 at) {
	ivec2 q = at * 2; float px = P.Map.z / P.Map.w; vec2 X = P.Map.xy + ((vec2(q) + 1.0) / P.Map.w - 0.5) * P.Map.z;
	float t0 = 0.25 * (at_(q).b + at_(q + ivec2(1, 0)).b + at_(q + ivec2(0, 1)).b + at_(q + ivec2(1, 1)).b); int e = 4;
	vec2 dT = vec2(at_(q + ivec2(e, 0)).b - at_(q - ivec2(e, 0)).b, at_(q + ivec2(0, e)).b - at_(q - ivec2(0, e)).b) / (2.0 * float(e) * px); if (t0 + length(dT) < 1e-3) { imageStore(B, at, vec4(0.0)); return; }
	// domes of four sizes; each lives as long as its water takes to turn over once. (Its pace is the same everywhere: were it to hang on how hard it boils here, the domes would shear)
	float L = P.Law.x, h = 0.0; vec2 u = vec2(0.0); const float SZ[4] = float[](1.25, 0.55, 0.24, 0.11), WT[4] = float[](0.60, 0.72, 0.58, 0.36);
	for (int k = 0; k < 4; k++) {
		float l = L * SZ[k], w = WT[k], tl = 1.4 * l; vec3 n = lump(vec3(X / l + float(k) * 17.3, P.Clock.x / tl)), r = lump(vec3(X / l + float(k) * 9.1 + 40.0, P.Clock.x / tl + 5.0));
		u += 1.05 * w * (-n.yz * (1.0 - P.Law2.y) + vec2(r.z, -r.y) * P.Law2.y); h += w * n.x * (k == 0 ? 0.6 : 1.0);
	}
	u = u * t0 - P.Law2.x * L * dT;
	imageStore(B, at, vec4(P.Law2.z * t0 * t0 / (2.0 * G) * h * 3.0, u, 0.0));
}

vec4 run_at(vec2 p) {      // B between its texels, and how fast the water runs apart there
	p = p * 0.5 - 0.5; ivec2 i = ivec2(floor(p)), m = imageSize(B) - 1; vec2 f = p - vec2(i); vec4 a = imageLoad(B, clamp(i, ivec2(0), m)), b = imageLoad(B, clamp(i + ivec2(1, 0), ivec2(0), m)), c = imageLoad(B, clamp(i + ivec2(0, 1), ivec2(0), m)), d = imageLoad(B, clamp(i + ivec2(1, 1), ivec2(0), m));
	vec4 r = mix(mix(a, b, f.x), mix(c, d, f.x), f.y); float s = 2.0 * P.Map.z / P.Map.w; r.a = (mix(b.g - a.g, d.g - c.g, f.y) + mix(c.b - a.b, d.b - b.b, f.x)) / s; return r;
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
		a.r *= exp(-dt / P.Law.z) ; a.r = max(a.r - 0.004 * dt, 0.0) + P.Law2.w * a.g * dt; a.g *= exp(-dt / P.Law.w); a.a *= exp(-dt / 3.0);
	}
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
}

void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy);
	if (Q.stage == 0) { if (all(lessThan(at, imageSize(B)))) running(at); return; }
	if (Q.stage == 2) { if (all(lessThan(at, imageSize(Out)))) { ivec2 q = at * 2; imageStore(Out, at, 0.25 * (imageLoad(A, q) + imageLoad(A, q + ivec2(1, 0)) + imageLoad(A, q + ivec2(0, 1)) + imageLoad(A, q + ivec2(1, 1)))); } return; }      // STAGE 2: the same map, coarser, for an eye far off
	if (all(lessThan(at, imageSize(A)))) carrying(at);
}
