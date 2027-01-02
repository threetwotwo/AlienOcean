#version 450
// The touched water 0.5.0 (2 Jan 2027, white water; Gary: "Girl doesn’t make her own wake yet?"), between steps 1 and 2: what a body leaves behind it, by the law of a ship's wake (look/wake_water.glsl), in the pool's three squares and in the body's own size.
// Water that is dragged along, boils and carries its foam: domes well up, run apart over the top and sink between them, foam gathers where they sink, and so the net, the holes and the widening come by themselves. What goes along the top also pushes the water before it
// aside: what floats parts round it. Nothing here knows who it is: parts of a body, each with its way since the last picture, its width and how near the top it is (adapters/godot/sea_touch.gd _stirs). Slow = a smooth swirl; fast = it beats air in, and that is the white trail.
//   A = (how fast the water runs along x, y m/s, how hard it boils m/s, air under the surface 0..1)   B = (how far the boil lifts the surface m, how its domes run x, y m/s, 0)   foam as in sea_touch_press.glsl
// STAGE 0 the domes (B) out of the boiling (A). STAGE 1 foam and A, read where the water came from; what the bodies stir; what dies
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(push_constant, std430) uniform Pass { int stage; float pad0; float pad1; float pad2; } Q;
layout(rgba32f, set = 0, binding = 0) uniform restrict readonly image2DArray state;
layout(rgba32f, set = 0, binding = 1) uniform restrict readonly image2DArray work;      // z: how much broke here in step 1
layout(set = 0, binding = 2) uniform sampler2DArray foam_was;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2DArray foam_now;
layout(set = 0, binding = 5) uniform sampler2DArray a_was;
layout(rgba16f, set = 0, binding = 6) uniform restrict writeonly image2DArray a_now;
layout(rgba16f, set = 0, binding = 7) uniform restrict image2DArray dome;
layout(rgba16f, set = 0, binding = 8) uniform restrict writeonly image2DArray way;      // for the foam that the water carries (look/foam_grains.glsl): how this water goes x, y m/s, what is beaten white here now 0..1, a body's own place 0..1 (no foam on her back)
layout(set = 1, binding = 0) uniform sampler2D wash_top;      // higher than the sea m, depth m, white, the net's height
layout(set = 1, binding = 1) uniform sampler2D wash_flow;     // run-off, how it runs x, y m/s, how fast it shoots up
const int SRC = 96, FOAM = 96, STIR = 32;
layout(set = 0, binding = 4, std140) uniform Params {
	vec4 at[3]; vec4 was_at[3]; vec4 k; vec4 src[SRC]; vec4 fsrc[FOAM];      // as look/sea_touch_press.glsl
	vec4 w;              // stirs, how wide a wake the body leaves m, a clock s
	vec4 law;            // how hard it boils (x the speed), foam's life s, the air's life s, foam a second from the air below
	vec4 stir[STIR * 2]; // from x, y to x, y (island m); radius m, how near the top 0..1 (below 0: no body, the water that washes along a thing's edge; its way is where the water runs), how hard it boils m/s, how much air it beats in 0..1
	vec4 wash;           // the white water solver's pool (look/rock_wash.glsl): its middle x, y, its size m, 1 = take its white and its way, -1 = there is one, but another map takes it
};
const int N = 256;
const float SIZE[3] = float[](5.0, 20.0, 72.0);

uvec3 pcg3(uvec3 v) { v = v * 1664525u + 1013904223u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; v ^= v >> 16u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; return v; }
vec3 g3(ivec3 i) { return vec3(pcg3(uvec3(i + 32768)) & 0xFFFFu) / 32767.5 - 1.0; }
vec3 lump(vec3 q) {      // smooth noise and its slope along x and y, its lattice standing on its corner (look/wake_water.glsl, OPEN_SEA)
	const float A_ = -0.2113249, B_ = 0.5773503; float d_ = (q.x + q.y) * A_ + q.z * B_; vec3 p = vec3(q.x + d_, q.y + d_, q.z * B_ - (q.x + q.y) * B_);
	ivec3 i = ivec3(floor(p)); vec3 f = p - vec3(i), u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0), du = 30.0 * f * f * (f * (f - 2.0) + 1.0); vec3 g[8]; float v[8];
	for (int n = 0; n < 8; n++) { ivec3 o = ivec3(n & 1, (n >> 1) & 1, n >> 2); g[n] = g3(i + o); v[n] = dot(g[n], f - vec3(o)); }
	vec4 lo = vec4(v[0], v[1], v[2], v[3]), hi = vec4(v[4], v[5], v[6], v[7]), m = mix(lo, hi, u.z), z = hi - lo; vec2 a = mix(m.xz, m.yw, u.x), b = mix(z.xz, z.yw, u.x);
	vec3 s0 = mix(mix(g[0], g[1], u.x), mix(g[2], g[3], u.x), u.y), s1 = mix(mix(g[4], g[5], u.x), mix(g[6], g[7], u.x), u.y);
	vec3 s = mix(s0, s1, u.z) + du * vec3(mix(m.y - m.x, m.w - m.z, u.y), a.y - a.x, mix(b.x, b.y, u.y));
	float all_ = (s.x + s.y) * A_ - s.z * B_; return vec3(mix(a.x, a.y, u.y), s.x + all_, s.y + all_);
}
float wrap(float x, float L) { return x - L * floor(x / L + 0.5); }
float flow(ivec2 p, int l) { return imageLoad(state, ivec3(p & (N - 1), l)).y; }
float boil(ivec2 p, int l) { return texelFetch(a_was, ivec3(p & (N - 1), l), 0).z; }
vec4 dome_at(vec2 p, int l) { p -= 0.5; ivec2 i = ivec2(floor(p)); vec2 f = p - vec2(i); return mix(mix(imageLoad(dome, ivec3(i & (N - 1), l)), imageLoad(dome, ivec3((i + ivec2(1, 0)) & (N - 1), l)), f.x), mix(imageLoad(dome, ivec3((i + ivec2(0, 1)) & (N - 1), l)), imageLoad(dome, ivec3((i + ivec2(1, 1)) & (N - 1), l)), f.x), f.y); }
vec4 foam_(ivec2 q, int l) { return texelFetch(foam_was, ivec3(q & (N - 1), l), 0); }
// the last map between its texels, sharp (Catmull and Rom's curve, never past its four neighbours): read plainly sixty times a second a thread of foam is a smear within half a second
vec4 old(vec2 p, int l) {
	p -= 0.5; ivec2 i = ivec2(floor(p)); vec2 f = p - vec2(i); vec4 a = foam_(i, l), b = foam_(i + ivec2(1, 0), l), c = foam_(i + ivec2(0, 1), l), d = foam_(i + ivec2(1, 1), l); if (max(max(a.r, b.r), max(c.r, d.r)) < 1e-3) return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
	vec4 wx = vec4(f.x * (-0.5 + f.x * (1.0 - 0.5 * f.x)), 1.0 + f.x * f.x * (-2.5 + 1.5 * f.x), f.x * (0.5 + f.x * (2.0 - 1.5 * f.x)), f.x * f.x * (-0.5 + 0.5 * f.x)), wy = vec4(f.y * (-0.5 + f.y * (1.0 - 0.5 * f.y)), 1.0 + f.y * f.y * (-2.5 + 1.5 * f.y), f.y * (0.5 + f.y * (2.0 - 1.5 * f.y)), f.y * f.y * (-0.5 + 0.5 * f.y));
	vec4 s = (a * wx.y + b * wx.z) * wy.y + (c * wx.y + d * wx.z) * wy.z;
	s += (foam_(i + ivec2(-1, 0), l) * wx.x + foam_(i + ivec2(2, 0), l) * wx.w) * wy.y + (foam_(i + ivec2(-1, 1), l) * wx.x + foam_(i + ivec2(2, 1), l) * wx.w) * wy.z + (foam_(i + ivec2(0, -1), l) * wx.y + foam_(i + ivec2(1, -1), l) * wx.z) * wy.x + (foam_(i + ivec2(0, 2), l) * wx.y + foam_(i + ivec2(1, 2), l) * wx.z) * wy.w;
	s /= wx.y * wy.y + wx.z * wy.y + wx.y * wy.z + wx.z * wy.z + (wx.x + wx.w) * (wy.y + wy.z) + (wx.y + wx.z) * (wy.x + wy.w); return clamp(s, min(min(a, b), min(c, d)), max(max(a, b), max(c, d)));
}
vec2 place(ivec2 p, int l, out vec2 off) { float L = at[l].z, dx = L / float(N); off = vec2(wrap((float(p.x) + 0.5) * dx - at[l].x, L), wrap((float(p.y) + 0.5) * dx - at[l].y, L)); return at[l].xy + off; }

void domes(ivec3 id) {
	int l = id.z; ivec2 p = id.xy; float dx = at[l].z / float(N), W = w.y, t0 = boil(p, l); vec2 dT = vec2(boil(p + ivec2(2, 0), l) - boil(p - ivec2(2, 0), l), boil(p + ivec2(0, 2), l) - boil(p - ivec2(0, 2), l)) / (4.0 * dx);
	if (t0 + W * length(dT) < 4e-3) { imageStore(dome, id, vec4(0.0)); return; }
	vec2 off, X = place(p, l, off), u = vec2(0.0); float h = 0.0; const float SZ[4] = float[](1.25, 0.55, 0.24, 0.11), WT[4] = float[](0.60, 0.72, 0.58, 0.36);
	for (int n = 0; n < 4; n++) {      // (each lives about as long as its water takes to turn over once, the small ones a little longer: at their true pace they would flicker)
		float s = W * SZ[n]; if (s < 3.0 * dx) break; float g = WT[n] * (n < 2 ? 1.0 : clamp(n == 2 ? (t0 - 0.06) / 0.25 : (t0 - 0.14) / 0.35, 0.10, 1.0)), tl = 1.1 * s + 0.20; vec3 a = lump(vec3(X / s + float(n) * 17.3, w.z / tl)), b = lump(vec3(X / s + float(n) * 9.1 + 40.0, w.z / tl + 5.0));
		a.yz *= 1.25 * a.x / sqrt(a.x * a.x + 0.006);      // (what floats runs to the lines where one dome meets the next, not to single spots: a net, not flecks)
		u += 1.05 * g * (-a.yz * 0.58 + vec2(b.z, -b.y) * 0.42); h += g * a.x * (n == 0 ? 0.6 : 1.0);
	}
	u = u * t0 - 0.10 * W * dT; float own = 1.0; for (int j = 0; j < l; j++) { vec2 d = abs(X - at[j].xy) / at[j].z; own *= smoothstep(0.40, 0.48, max(d.x, d.y)); }      // (where a finer square lies, that one lifts the surface: they are added up, look/sea_touch.gdshaderinc touch_all)
	imageStore(dome, id, vec4(own * 1.2 * t0 * t0 / 19.6 * h * 3.0 * min(1.0, 0.9 / max(t0, 1e-3)), u, 0.0));
}

// how the water goes round what goes through it: ahead it is pushed on and outward, beside it runs back (the flow round a round thing). Inside: along with it
vec2 round_(vec2 x, float dt, out float own) {      // own: 1 well inside a body, 0 at its rim
	vec2 u = vec2(0.0), in_v = vec2(0.0); float in_ = 0.0; own = 0.0;
	for (int i = 0; i < int(w.x); i++) {
		vec4 s = stir[i * 2], q = stir[i * 2 + 1]; if (q.y < 0.0) continue; vec2 v = (s.zw - s.xy) / max(dt, 1e-3), r = x - s.zw; float R = q.x, r2 = dot(r, r), c = q.y * smoothstep(1.35, 0.8, sqrt(r2) / R);
		if (r2 > 36.0 * R * R) continue; own = max(own, q.y * smoothstep(1.0, 0.45, sqrt(r2) / R)); if (c > in_) { in_ = c; in_v = v * q.y; }
		vec2 n = r / sqrt(max(r2, 1e-8)); u += q.y * R * R / max(r2, R * R) * (2.0 * dot(v, n) * n - v);
	}
	return mix(u, in_v, in_);
}

void carrying(ivec3 id) {
	int l = id.z; ivec2 p = id.xy; float L = at[l].z, dt = at[l].w, dx = L / float(N), W = w.y; vec2 off, x = place(p, l, off);
	float rim = max(abs(off.x), abs(off.y)) / L; vec2 before = abs(x - was_at[l].xy) / L; float keep = exp(-dt * 9.0 * smoothstep(0.38, 0.49, rim)) * (max(before.x, before.y) > 0.492 ? 0.0 : 1.0) * (1.0 - k.w);
	vec2 u = vec2(flow(p + ivec2(1, 0), l) - flow(p - ivec2(1, 0), l), flow(p + ivec2(0, 1), l) - flow(p - ivec2(0, 1), l)) / (2.0 * dx); u *= min(1.0, 3.0 / max(length(u), 1e-3)); float own; u += round_(x, dt, own);
	// water that a rock or a ship has thrown about (2 Jan 2027; the pool's white had been laid flat on the sea with holes stamped into it): its white is foam like all other here, it boils where it was struck, runs the way the pool's own water runs, gathers where that sinks and grows old in this one map
	vec4 wt = vec4(0.0), wf = vec4(0.0); float wk = 0.0, wa = 0.0;
	if (wash.w > 0.5) { vec2 d = abs(x - wash.xy) / wash.z; float e = 1.0 - smoothstep(0.43, 0.49, max(d.x, d.y)); if (e > 0.0) { vec2 uv = (x - wash.xy) / wash.z + 0.5; wt = textureLod(wash_top, uv, 0.0); wf = textureLod(wash_flow, uv, 0.0); u = mix(u, wf.yz, e * smoothstep(0.05, 0.30, wt.y)); wk = e * smoothstep(0.08, 0.75, wt.z) * smoothstep(0.02, 0.15, wt.y);
		vec2 s_ = vec2(0.42 * W / wash.z, 0.0); wa = 0.25 * e * (textureLod(wash_top, uv + s_, 0.0).z + textureLod(wash_top, uv - s_, 0.0).z + textureLod(wash_top, uv + s_.yx, 0.0).z + textureLod(wash_top, uv - s_.yx, 0.0).z); } }      // (wa: the cloud of air under the white reaches farther than the white: foam thins to lace, lace to milk, milk to the sea. Cut straight from white to blue it was a torn sheet)
	vec2 q = vec2(p) + 0.5, half_ = q - 0.5 * dt / dx * (u + imageLoad(dome, id).yz + texelFetch(a_was, id, 0).xy), go = u + dome_at(half_, l).yz + textureLod(a_was, vec3(half_ / float(N), float(l)), 0.0).xy; float sp = length(go); go *= min(1.0, 7.0 / max(sp, 1e-3)); vec2 from = q - go * dt / dx;
	vec4 o = old(from, l) * vec4(keep, keep, 1.0, 1.0), a = textureLod(a_was, vec3(from / float(N), float(l)), 0.0) * keep;
	// (what boils also mixes what floats on it: the edge of the white goes soft within a second or two)
	if (wash.w > 0.5 && a.z > 0.02) { vec4 m = 0.25 * (old(from + vec2(1.5, 0.0), l) + old(from - vec2(1.5, 0.0), l) + old(from + vec2(0.0, 1.5), l) + old(from - vec2(0.0, 1.5), l)); o.xy = mix(o.xy, m.xy * keep, clamp(0.08 * a.z * W * dt / (dx * dx), 0.0, 0.40)); }
	float apart = (dome_at(from + vec2(1.0, 0.0), l).y - dome_at(from - vec2(1.0, 0.0), l).y + dome_at(from + vec2(0.0, 1.0), l).z - dome_at(from - vec2(0.0, 1.0), l).z) / (2.0 * dx);
	o.x = min(o.x * exp(-clamp(apart, -20.0, 20.0) * dt * (apart > 0.0 ? 1.0 : smoothstep(1.45, 1.0, o.x))), 1.6);      // (pushed together where the water sinks, drawn thin where it wells up)
	a.xy /= 1.0 + dt * length(a.xy) / (2.5 * W); a.z /= 1.0 + dt * a.z / (0.55 * W); a.w *= exp(-dt / law.z);
	{ vec4 m = 0.25 * (texelFetch(a_was, ivec3((p + ivec2(1, 0)) & (N - 1), l), 0) + texelFetch(a_was, ivec3((p - ivec2(1, 0)) & (N - 1), l), 0) + texelFetch(a_was, ivec3((p + ivec2(0, 1)) & (N - 1), l), 0) + texelFetch(a_was, ivec3((p - ivec2(0, 1)) & (N - 1), l), 0)); a = mix(a, min(m, a + 0.5), clamp((wash.w > 0.5 ? 0.25 : 0.10) * a.z * W * dt / (dx * dx), 0.0, 0.5)); }      // (what is stirred stirs what lies beside it: so a wake grows wide)
	float add = 2.2 * imageLoad(work, id).z; for (int i = 0; i < int(k.y); i++) { vec2 r = (x - fsrc[i].xy) / max(fsrc[i].z, 1.2 * dx); float e = dot(r, r); if (e < 5.0) add += fsrc[i].w * exp(-1.6 * e); }
	float big = L / SIZE[l]; o.x *= exp(-dt / (law.y * big * sqrt(big)) * mix(1.15, 0.85, clamp(o.x, 0.0, 1.0))); o.x = max(o.x - 0.022 * dt / big, 0.0) + law.w * a.w * dt;
	o.y = mix(o.y * exp(-dt / 0.8), 1.0, clamp(add / max(o.x + add, 1e-3), 0.0, 1.0)); o.x = min(o.x + add * (1.0 - 0.7 * min(o.x, 1.0)), max(o.x, 1.15)); a.w = min(a.w + 0.35 * add, max(a.w, 1.0));
	if (wa > 0.02) a.w = max(a.w, 0.80 * smoothstep(0.03, 0.60, wa));
	if (wk > 0.004) {
		float n = lump(vec3(x / (0.55 * W), w.z * 1.3)).x, n2 = lump(vec3(x / (0.23 * W) + 9.0, w.z * 2.3)).x;
		o.x = max(o.x, wk * clamp(0.85 + 1.0 * n + 0.6 * n2, 0.0, 1.3)); o.y = max(o.y, wk * clamp(0.9 + 0.6 * n, 0.0, 1.0)); a.z = max(a.z, wk * (0.7 + 0.6 * n)); a.w = max(a.w, wk * clamp(0.85 + 0.5 * n, 0.0, 1.0));
	}
	// what the bodies stir, all along their way since the last picture
	float n1 = 9.0, n2 = 0.0, fresh = smoothstep(0.04, 0.70, 0.45 * add / max(dt, 1e-3));      // (what falls in, over the time its white takes to spread)
	
	for (int i = 0; i < int(w.x); i++) {
		vec4 s = stir[i * 2], e = stir[i * 2 + 1]; vec2 v = s.zw - s.xy, r = x - s.xy; vec2 o_ = r - v * clamp(dot(r, v) / max(dot(v, v), 1e-8), 0.0, 1.0); float d = length(o_), R = max(e.y < 0.0 ? e.x : 1.5 * e.x + 0.10 * W, 1.3 * dx); if (d > 1.6 * R) continue;
		if (n1 > 8.0) { n1 = lump(vec3(x / (0.30 * W), w.z * 2.1)).x; n2 = lump(vec3(x / (0.12 * W) + 9.0, w.z * 3.4)).x; }
		float c = smoothstep(1.15, 0.65, d / R + 0.55 * n1 + 0.25 * n2) * abs(e.y); a.xy = mix(a.xy, (e.y < 0.0 ? v : 0.12 * v + 0.20 * length(v) * o_ / R) / max(dt, 1e-3), 0.5 * c);      // (along with the body, and out to both sides: the hole it leaves is filled from below. Without that all foam ran together into one white line behind a slow swimmer)
		 a.z = max(a.z, e.z * c * (0.85 + 0.5 * n1));
		float f = c * e.w; a.w = max(a.w, min(1.05 * f, 1.0)); o.x = max(o.x, clamp(f * (1.0 + 0.9 * n1 + 0.5 * n2), 0.0, 1.3)); o.y = max(o.y, f); if (e.y > 0.0 || abs(wash.w) < 0.5) fresh = max(fresh, smoothstep(0.52, 1.12, f * (1.0 + 0.9 * n1 + 0.5 * n2)));      // (along the edge of a thing with a pool of its own, that one tells the white)
	}
	o.x *= exp(-14.0 * dt * own);      // (where the body itself goes through the top no foam lies: it lay on her back and hid her)
	o.zw = (o.zw + go * dt) * exp(-dt / 9.0) * (keep > 0.0 ? 1.0 : 0.0);      // (how far this water was carried: what is drawn on it rides along. Everywhere, not only under foam: the open sea's own foam parts round her too)
	imageStore(foam_now, id, o); imageStore(a_now, id, a); imageStore(way, id, vec4(go, fresh * (1.0 - own) * keep, own));
}
void main() { ivec3 id = ivec3(gl_GlobalInvocationID); if (Q.stage == 0) domes(id); else carrying(id); }
