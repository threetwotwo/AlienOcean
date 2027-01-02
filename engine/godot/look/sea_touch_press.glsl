#version 450
// The touched water 0.1.0 (bubble and splash thread, 28 Dec 2026), step 1 of 4: what bodies did since the last picture is laid on the pool, and what lies on it is carried.
// The pool is three squares of water round the action (adapters/godot/touch_pool.gd): 5 m, 20 m and 72 m wide, 256 x 256 each, one texel = one place of the
// sea for good (place / size, wrapped), so nothing is ever shifted when the squares move along.
//   state = (height m, flow potential m2/s)   foam = (cover, 1 = fresh, how far it was carried x, y m)
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(push_constant, std430) uniform Pass { vec4 none; } P;      // (all steps take 16 bytes: Godot hands the last ones on over a barrier)
layout(rgba32f, set = 0, binding = 0) uniform restrict readonly image2DArray state;
layout(rgba32f, set = 0, binding = 1) uniform restrict writeonly image2DArray work;
layout(set = 0, binding = 2) uniform sampler2DArray foam_was;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2DArray foam_now;
const int SRC = 96, FOAM = 96;
layout(set = 0, binding = 4, std140) uniform Params {
	vec4 at[3];          // the square's middle x, y (island m), its size m, seconds since the last step
	vec4 was_at[3];      // where that middle was at the last step
	vec4 k;              // sources, foam sources, water depth m, 1 = start anew
	vec4 src[SRC];       // x, y, depth m, volume m3 that came there (minus = left); depth < 0: a drop's dimple, -radius m, depth m
	vec4 fsrc[FOAM];     // x, y, radius m, cover per step
};
// SWIM_WAKE (2 Jan 2027): the foam goes on its way in look/sea_touch_wake.glsl, which wants to know only how much broke here
const int N = 256;
const float SIZE[3] = float[](5.0, 20.0, 72.0);      // TouchPool.SIZE
float wrap(float x, float L) { return x - L * floor(x / L + 0.5); }
float flow(ivec2 p, int l) { return imageLoad(state, ivec3(p & (N - 1), l)).y; }
float high(ivec2 p, int l) { return imageLoad(state, ivec3(p & (N - 1), l)).x; }

void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID); int l = id.z; ivec2 p = id.xy;
	float L = at[l].z, dt = at[l].w, dx = L / float(N);
	vec2 off = vec2(wrap((float(p.x) + 0.5) * dx - at[l].x, L), wrap((float(p.y) + 0.5) * dx - at[l].y, L)), x = at[l].xy + off;
	float rim = max(abs(off.x), abs(off.y)) / L;                       // .5 = the square's edge: waves die before they come round
	vec2 before = abs(x - was_at[l].xy) / L;                            // outside the square's last place: what stands here belongs to water at its other side
	float keep = exp(-dt * 9.0 * smoothstep(0.38, 0.49, rim)) * (max(before.x, before.y) > 0.492 ? 0.0 : 1.0) * (1.0 - k.w);
	vec4 s = imageLoad(state, id);
	float h = s.x * keep, f = s.y * keep;
	vec2 g = vec2(high(p + ivec2(1, 0), l) - high(p - ivec2(1, 0), l), high(p + ivec2(0, 1), l) - high(p - ivec2(0, 1), l)) / (2.0 * dx);
	vec2 u = vec2(flow(p + ivec2(1, 0), l) - flow(p - ivec2(1, 0), l), flow(p + ivec2(0, 1), l) - flow(p - ivec2(0, 1), l)) / (2.0 * dx);
	// too steep to stand: it breaks, loses height and leaves white
	float steep = max(length(g) - 0.42, 0.0), brk = 1.0 - exp(-dt * 14.0 * min(steep, 1.0)); h *= 1.0 - brk; f *= 1.0 - brk;
	for (int i = 0; i < int(k.x); i++) {
		vec2 r = x - src[i].xy;
		if (src[i].z < 0.0) { float q = dot(r, r) / (src[i].z * src[i].z); if (l == 0 && q < 9.0) h -= src[i].w * (1.0 - q) * exp(-q); continue; }
		float d = max(src[i].z, 1.25 * dx), q = dot(r, r) + d * d;
		h += src[i].w * d / (6.2831853 * q * sqrt(q)) * (1.0 - smoothstep(0.16, 0.48, sqrt(dot(r, r)) / L));      // softly out before the square's edge: a hard end there is a step in the water, a ring drawn with compasses
	}
#ifdef SWIM_WAKE
	imageStore(work, id, vec4(h, f, brk, 0.0));
#else
	// the foam rides on the flow at the top
	float sp = length(u); u *= min(1.0, 3.0 / max(sp, 1e-3)); vec2 was = (vec2(p) + 0.5 - u * dt / dx) / float(N);
	vec4 o = textureLod(foam_was, vec3(was, float(l)), 0.0) * vec4(keep, keep, 1.0, 1.0); vec2 run = o.zw + u * dt;
	float add = 2.2 * brk;
	for (int i = 0; i < int(k.y); i++) { vec2 r = (x - fsrc[i].xy) / max(fsrc[i].z, 1.2 * dx); float q = dot(r, r); if (q < 5.0) add += fsrc[i].w * exp(-1.6 * q); }
	float big = L / SIZE[l], slow = 0.75 * dt / (big * sqrt(big));      // (a ship's foam, metres deep in air, lies there for a minute, a swimmer's for a few seconds)
	o.x *= exp(-slow * mix(0.95, 0.85, clamp(o.x, 0.0, 1.0))); o.x = max(o.x - slow * 0.035, 0.0);      // thick foam stands longer than its last threads
	o.x = min(o.x + add * (1.0 - 0.7 * min(o.x, 1.0)), 1.15); o.y = mix(o.y * exp(-dt / 0.8), 1.0, clamp(add / max(o.x, 1e-3), 0.0, 1.0));
	o.zw = o.x > 1e-3 ? run : vec2(0.0);      // (new foam takes its place in what lies there and rides along with it. Its own start was mixed in, and round a thing that keeps making foam the whole pattern was drawn back and let go, over and over: it jiggled)
	imageStore(work, id, vec4(h, f, 0.0, 0.0)); imageStore(foam_now, id, o);
#endif
}
