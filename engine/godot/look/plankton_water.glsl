#version 450
// Plankton water 1.0.0 (thread "Make creatures glow through the plankton", 29 Dec 2026): the Unreal era's glowing plankton (openocean/fluidlab/fluidlab_vortex_v47.py, 31 Oct 2026)
// as compute steps on 3D pictures. A box of water round the eye: what swims drags it along (no slip), it closes behind, curls and calms down; the plankton in it flashes where the
// water is torn (shear, as real dinoflagellates do: research/bioluminescence, report No. 21), tires, and leaves an after-glow that the water carries away.
// The box is wrapped over the world as look/water_sheet.glsl is: a cell is one place for good. adapters/godot/plankton.gd puts "#define STEP_x" in the second line, one program a step.
// water: xyz = m/s, w = how tired the plankton there is (0 rested .. 1 spent). dye: r = after-glow, g = flash, b = for the sparks (over 1: something's skin touched this water)
#if defined(STEP_BODIES) || defined(STEP_GLOW)
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#elif defined(STEP_SPARKS)
layout(local_size_x = 64) in;
#else
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#endif
layout(set = 0, binding = 0, std140) uniform Now {
	vec4 mid_dt;      // the box's middle, s
	vec4 size_t;      // its size (m), the time (s)
	vec4 cells;       // m of a water cell, m of a plankton cell, how many bodies, frame
	vec4 rest;        // 1/s the water calms, s of full shear that tires plankton, s until it is rested, s the after-glow lasts
	vec4 flash;       // s up, s down, 1/s of shear below which it is dark, 1/s over that for all of it
	vec4 skin;        // m/s: slower skin lights nothing, skin that lights all; after-glow a second at the skin; sparks a second in a cubic metre of full flash
	vec4 more;        // the still sea's height, spark slots, x the sparks where a skin touched the water, how fast a body takes the water along (1/s)
	vec4 was_mid;     // the box's middle a step ago
	vec4 pool, pool2;      // the touched water on the sea (adapters/godot/touch_pool.gd): the middles of its 5 m and 20 m squares, of its 72 m one (island x, y); how many times larger they are, 0 = nobody touches the sea
	vec4 whirl[32];           // turning water, two each: middle, radius | the axis it turns about, how fast it goes at its core's rim (m/s); radius 0 = none
} N;
#define dt N.mid_dt.w
#define L N.size_t.xyz
#define hv N.cells.x
#define hd N.cells.y

vec3 place(ivec3 p, float h, out float rim) {      // the middle of a cell in the world
	vec3 x = (vec3(p) + 0.5) * h, o = x - N.mid_dt.xyz; o -= L * floor(o / L + 0.5); vec3 a = abs(o) / L; rim = max(a.x, max(a.y, a.z)); return N.mid_dt.xyz + o;
}
bool new_here(vec3 x) { vec3 o = abs(x - N.was_mid.xyz) / L; return max(o.x, max(o.y, o.z)) > 0.5; }      // the box was not over this place a step ago (the eye jumped): what the cell holds is another place's
// SWIRLS 2.0.0 (30 Dec 2026, Gary on turned patterns: "stuttering ... somewhat angular at some point. Need better fluid sim? And perhaps finer wisps?"). Curls finer than these cells die in them, so every beat of a tail puts a turning
// current into the water (adapters/godot/plankton.gd _shed): fast at its core, slower outward, as a real one, so what drifts there is wound up by the water itself, smoothly, whatever turns beside it
vec3 whirls(vec3 x, out float how) {
	vec3 v = vec3(0.0); how = 0.0;
	for (int i = 0; i < 16; i++) {
		vec4 a = N.whirl[i * 2], b = N.whirl[i * 2 + 1]; if (a.w <= 0.0) break; vec3 r = x - a.xyz; if (dot(r, r) > 6.3 * a.w * a.w) continue;
		float h = dot(r, b.xyz) / a.w; vec3 f = r - b.xyz * h * a.w; float p2 = dot(f, f) / (a.w * a.w), core = p2 / 0.16;      // the core: 0.4 of the radius
		float go = 1.4 * b.w * (core < 1e-3 ? 1.26 : (1.0 - exp(-1.26 * core)) / core) / (0.4 * a.w) * exp(-0.9 * h * h) * smoothstep(6.0, 1.5, p2 + h * h);
		v += cross(b.xyz, f) * go; how += go * exp(-1.2 * p2);
	}
	return v;
}
float still(float rim) { return 1.0 - smoothstep(0.42, 0.485, rim); }      // nothing where the box comes round

#if defined(STEP_BODIES) || defined(STEP_GLOW)
struct Body { vec4 a; vec4 b; vec4 va; vec4 vb; };      // front end, radius | back end, radius | its speed, weight | its speed, how slim its trail is kept (0 = as the water makes it .. 1)
layout(set = 0, binding = 1, std430) readonly buffer Bodies { Body body[]; };
const int NEAR = 24;
shared uint near_n; shared uint near_[NEAR];
void find_near(float h, float reach) {      // which bodies come near this block of 4 x 4 x 4 cells: every invocation asks two of up to 128
	if (gl_LocalInvocationIndex == 0u) near_n = 0u;
	barrier();
	float rim; vec3 x = place(ivec3(gl_WorkGroupID * 4u), h, rim) + 1.5 * h;
	for (uint i = gl_LocalInvocationIndex; i < uint(N.cells.z); i += 64u) {
		vec3 a = body[i].a.xyz, b = body[i].b.xyz - a, r = x - a; r -= b * clamp(dot(r, b) / max(dot(b, b), 1e-6), 0.0, 1.0);
		if (length(r) < max(body[i].a.w, body[i].b.w) + reach + 2.65 * h) { uint k = atomicAdd(near_n, 1u); if (k < uint(NEAR)) near_[k] = i; }
	}
	barrier();
}
float skin_dist(uint i, vec3 x, out float r, out vec3 v) {      // m outside its skin; how thick it is there, how fast
	vec3 a = body[i].a.xyz, b = body[i].b.xyz - a, q = x - a; float s = clamp(dot(q, b) / max(dot(b, b), 1e-6), 0.0, 1.0);
	r = mix(body[i].a.w, body[i].b.w, s); v = mix(body[i].va.xyz, body[i].vb.xyz, s); return length(q - b * s) - r;
}
#endif

#ifdef STEP_CARRY      // the water carries itself, one plain step
layout(set = 0, binding = 2) uniform sampler3D water;
layout(set = 0, binding = 3, rgba16f) uniform writeonly image3D to;
void main() {
	ivec3 p = ivec3(gl_GlobalInvocationID); float rim; vec3 x = place(p, hv, rim), v = texelFetch(water, p, 0).xyz; v = textureLod(water, (x - 0.5 * dt * v) / L, 0.0).xyz;
	imageStore(to, p, new_here(x) ? vec4(0.0) : textureLod(water, (x - dt * v) / L, 0.0));
}
#endif

#ifdef STEP_BODIES      // made sharp again (MacCormack, held within what was there), the curls too small for the cells drained (Smagorinsky), and the bodies drag it along
layout(set = 0, binding = 2) uniform sampler3D water;
layout(set = 0, binding = 4) uniform sampler3D carried;
layout(set = 0, binding = 3, rgba16f) uniform writeonly image3D to;
ivec3 wr(ivec3 p) { ivec3 n = textureSize(water, 0); return (p + n) % n; }
vec4 at(ivec3 p) { return texelFetch(water, wr(p), 0); }
void main() {
	find_near(hv, 0.5 * hv);
	ivec3 p = ivec3(gl_GlobalInvocationID); float rim; vec3 x = place(p, hv, rim); vec4 v0 = at(p), c = texelFetch(carried, p, 0);
	vec4 v = c + 0.5 * (v0 - textureLod(carried, (x + dt * v0.xyz) / L, 0.0));
	vec3 m = textureLod(water, (x - 0.5 * dt * v0.xyz) / L, 0.0).xyz; ivec3 b = ivec3(floor((x - dt * m) / hv - 0.5)); vec4 lo = vec4(1e9), hi = vec4(-1e9); ivec3 n = textureSize(water, 0);
	for (int i = 0; i < 8; i++) { vec4 q = texelFetch(water, ((b + ivec3(i & 1, (i >> 1) & 1, i >> 2)) % n + n) % n, 0); lo = min(lo, q); hi = max(hi, q); }
	v = clamp(v, lo, hi); if (new_here(x)) v = vec4(0.0);
	vec3 xp = at(p + ivec3(1, 0, 0)).xyz, xm = at(p - ivec3(1, 0, 0)).xyz, yp = at(p + ivec3(0, 1, 0)).xyz, ym = at(p - ivec3(0, 1, 0)).xyz, zp = at(p + ivec3(0, 0, 1)).xyz, zm = at(p - ivec3(0, 0, 1)).xyz;
	vec3 gx = (xp - xm) / (2.0 * hv), gy = (yp - ym) / (2.0 * hv), gz = (zp - zm) / (2.0 * hv), s = vec3(gx.y + gy.x, gx.z + gz.x, gy.z + gz.y);
	float S = sqrt(2.0 * (gx.x * gx.x + gy.y * gy.y + gz.z * gz.z) + dot(s, s)), nu = 0.09 * hv * hv * S;      // Cs 0.30 (v18)
	v.xyz += min(dt * nu, 0.15 * hv * hv) * (xp + xm + yp + ym + zp + zm - 6.0 * v0.xyz) / (hv * hv); v.xyz *= exp(-N.rest.x * dt);
	// tired by shear, rested in time
	float tear = clamp((S - N.flash.z) / N.flash.w, 0.0, 1.0); v.w = 1.0 - (1.0 - clamp(v.w, 0.0, 1.0)) * exp(-dt * tear / N.rest.y); v.w *= exp(-dt / N.rest.z);
	for (uint k = 0u; k < min(near_n, uint(NEAR)); k++) {
		float r; vec3 bv; uint i = near_[k]; float d = skin_dist(i, x, r, bv), g = 1.0 - smoothstep(-0.5 * hv, 0.5 * hv, d - 0.5 * hv);
		// a body thinner than a cell moves only its share of that cell's water
		float w = min(1.0, r / (0.6 * hv)); v.xyz = mix(v.xyz, bv, g * body[i].va.w * (1.0 - body[i].vb.w) * (1.0 - exp(-dt * N.more.w * w * w)));
	}
	float edge = still(rim) * (1.0 - smoothstep(-hv, 0.0, x.y - N.more.x)); v.xyz *= edge; v.w *= edge;
	imageStore(to, p, v);
}
#endif

#ifdef STEP_PILED      // what comes in less what goes out
layout(set = 0, binding = 2) uniform sampler3D water;
layout(set = 0, binding = 3, r32f) uniform writeonly image3D to;
ivec3 wr(ivec3 p) { ivec3 n = textureSize(water, 0); return (p + n) % n; }
vec3 at(ivec3 p) { return texelFetch(water, wr(p), 0).xyz; }
void main() {
	ivec3 p = ivec3(gl_GlobalInvocationID);
	imageStore(to, p, vec4((at(p + ivec3(1, 0, 0)).x - at(p - ivec3(1, 0, 0)).x + at(p + ivec3(0, 1, 0)).y - at(p - ivec3(0, 1, 0)).y + at(p + ivec3(0, 0, 1)).z - at(p - ivec3(0, 0, 1)).z) / (2.0 * hv)));
}
#endif

#ifdef STEP_PRESS      // one round of the pressure
layout(set = 0, binding = 2) uniform sampler3D press;
layout(set = 0, binding = 4) uniform sampler3D piled;
layout(set = 0, binding = 3, r32f) uniform writeonly image3D to;
ivec3 wr(ivec3 p) { ivec3 n = textureSize(press, 0); return (p + n) % n; }
float at(ivec3 p) { return texelFetch(press, wr(p), 0).x; }
void main() {
	ivec3 p = ivec3(gl_GlobalInvocationID); float s = at(p + ivec3(1, 0, 0)) + at(p - ivec3(1, 0, 0)) + at(p + ivec3(0, 1, 0)) + at(p - ivec3(0, 1, 0)) + at(p + ivec3(0, 0, 1)) + at(p - ivec3(0, 0, 1));
	imageStore(to, p, vec4((s - hv * hv * texelFetch(piled, p, 0).x) / 6.0));
}
#endif

#ifdef STEP_TURN      // the pressure turns the water aside
layout(set = 0, binding = 2) uniform sampler3D water;
layout(set = 0, binding = 4) uniform sampler3D press;
layout(set = 0, binding = 3, rgba16f) uniform writeonly image3D to;
ivec3 wr(ivec3 p) { ivec3 n = textureSize(press, 0); return (p + n) % n; }
float at(ivec3 p) { return texelFetch(press, wr(p), 0).x; }
void main() {
	ivec3 p = ivec3(gl_GlobalInvocationID); vec4 v = texelFetch(water, p, 0);
	v.xyz -= vec3(at(p + ivec3(1, 0, 0)) - at(p - ivec3(1, 0, 0)), at(p + ivec3(0, 1, 0)) - at(p - ivec3(0, 1, 0)), at(p + ivec3(0, 0, 1)) - at(p - ivec3(0, 0, 1))) / (2.0 * hv);
	imageStore(to, p, v);
}
#endif

#ifdef STEP_DRIFT      // the water carries the glow, one plain step
layout(set = 0, binding = 2) uniform sampler3D water;
layout(set = 0, binding = 4) uniform sampler3D dye;
layout(set = 0, binding = 7) uniform sampler3D map;
layout(set = 0, binding = 3, rgba16f) uniform writeonly image3D to;
void main() {
	ivec3 p = ivec3(gl_GlobalInvocationID); float rim; vec3 x = place(p, hd, rim); if (new_here(x) || textureLod(map, x / L, 0.0).x <= 0.0) { imageStore(to, p, vec4(0.0)); return; }      // dark here and all round
	float how; vec3 v = textureLod(water, x / L, 0.0).xyz + whirls(x, how), y = x - 0.5 * dt * v; v = textureLod(water, y / L, 0.0).xyz + whirls(y, how);
	imageStore(to, p, textureLod(dye, (x - dt * v) / L, 0.0));
}
#endif

#ifdef STEP_FLOW      // where the water that is here now came from (xyz, m) and how much it was wound (w): carried along, so a pattern read there is drawn out and rolled up as the water is, much finer than the cells. It starts afresh where all is dark, unseen
layout(set = 0, binding = 2) uniform sampler3D water;
layout(set = 0, binding = 4) uniform sampler3D flow;
layout(set = 0, binding = 5) uniform sampler3D dye;
layout(set = 0, binding = 7) uniform sampler3D map;
layout(set = 0, binding = 3, rgba16f) uniform writeonly image3D to;
void main() {
	ivec3 p = ivec3(gl_GlobalInvocationID); float rim; vec3 x = place(p, hd, rim); if (new_here(x) || textureLod(map, x / L, 0.0).x <= 0.0) { imageStore(to, p, vec4(0.0)); return; }
	float how; vec3 v = textureLod(water, x / L, 0.0).xyz + whirls(x, how), y = x - 0.5 * dt * v; v = textureLod(water, y / L, 0.0).xyz + whirls(y, how);
	vec4 f = textureLod(flow, (x - dt * v) / L, 0.0); vec4 g = textureLod(dye, x / L, 0.0); float lit = smoothstep(0.0, 0.03, max(g.r, g.g));
	f.xyz += dt * v; f.w = min(f.w + dt * how * 0.25, 1.0) * exp(-dt / 2.5); f *= mix(exp(-dt / 0.15), 1.0, lit);
	imageStore(to, p, f);
}
#endif

#if defined(STEP_GLOW) || defined(STEP_SPARKS)
struct Spark { vec4 at; vec4 is; };      // place, when it was born (s) | how long it lives (s), two chances, 1 = a strong one
#endif
#ifdef STEP_GLOW      // sharp again; flashes where the water is torn and where a skin rubs it; new sparks
layout(set = 0, binding = 2) uniform sampler3D water;
layout(set = 0, binding = 4) uniform sampler3D dye;
layout(set = 0, binding = 5) uniform sampler3D drifted;
layout(set = 0, binding = 7) uniform sampler3D map;
layout(set = 0, binding = 3, rgba16f) uniform writeonly image3D to;
layout(set = 0, binding = 8) uniform sampler2DArray white;      // cover, 1 = fresh, how far it was carried
layout(set = 0, binding = 6, std430) buffer Sparks { uint made; uint p0; uint p1; uint p2; Spark spark[]; };
// what beats the sea white tears the water under it too: splashes, spray that falls back, a wake's boil (Gary, 29 Dec 2026: "wakes, sprays are supposed to light the bioplankton"). 0 .. 1, deepest where it is whitest
float churn(vec3 x) {
	float deep = N.more.x - x.y; if (N.pool2.w < 0.5 || deep > 2.4 * N.pool2.z + 2.0 * hd || deep < -hd) return 0.0;
	vec2 q = vec2(x.x, -x.z); vec2 w = vec2(0.0); float left = 1.0; const float SQ[3] = float[](5.0, 20.0, 72.0); vec2 at_[3] = vec2[](N.pool.xy, N.pool.zw, N.pool2.xy);
	for (int l = 0; l < 3; l++) { float side = SQ[l] * N.pool2.z; vec2 d = abs(q - at_[l]) / side; float k = left * (1.0 - smoothstep(0.40, 0.48, max(d.x, d.y))); if (k > 0.0) { w += k * textureLod(white, vec3(q / side, float(l)), 0.0).xy; left -= k; } }
	return smoothstep(0.03, 0.55, w.x) * mix(0.25, 1.0, clamp(w.y, 0.0, 1.0)) * exp(-max(deep, 0.0) / ((0.18 + 0.75 * min(w.x, 1.0)) * N.pool2.z));
}
uvec3 pcg(uvec3 v) { v = v * 1664525u + 1013904223u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; v ^= v >> 16u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; return v; }
vec3 u01(uvec3 v) { return vec3(v) * (1.0 / 4294967296.0); }
float cloud(vec3 x) {      // 0 .. 1, patches a hand or two wide that stay where they are
	vec3 q = x * 3.4, i = floor(q), f = fract(q); f = f * f * (3.0 - 2.0 * f); float m = 0.0;
	for (int c = 0; c < 8; c++) { ivec3 o = ivec3(c & 1, (c >> 1) & 1, c >> 2); vec3 w = mix(1.0 - f, f, vec3(o)); m += w.x * w.y * w.z * float(pcg(uvec3(ivec3(i) + o + 4096)).x) / 4294967296.0; }
	return smoothstep(0.5, 0.78, m);
}
void main() {
	find_near(hd, 9.0 * hd); const float SKIN = 0.8;      // brightest is the torn water behind a body, not its skin, and the parts that face forward stay dark: so dolphins shine at night (Rohr, Latz et al., J. Exp. Biol. 201, 1998: nothing on beak, forehead and fins' front edges; a parted flow far more than a smooth one)
	
	ivec3 p = ivec3(gl_GlobalInvocationID); float rim; vec3 x = place(p, hd, rim); vec4 w0 = textureLod(water, x / L, 0.0); float how; vec3 wv = w0.xyz + whirls(x, how);
	float beaten = churn(x);
	if (beaten < 0.004 && near_n == 0u && dot(w0.xyz, w0.xyz) < 4e-4 && textureLod(map, x / L, 0.0).x <= 0.0) { imageStore(to, p, vec4(0.0)); return; }      // most of the box, most of the time: still, dark and nobody there
	vec3 y_ = x - 0.5 * dt * wv; float h_; vec3 m = textureLod(water, y_ / L, 0.0).xyz + whirls(y_, h_);
	vec4 was = texelFetch(dye, p, 0), s = texelFetch(drifted, p, 0) + 0.5 * (was - textureLod(drifted, (x + dt * wv) / L, 0.0));
	ivec3 b = ivec3(floor((x - dt * m) / hd - 0.5)), n = textureSize(dye, 0); vec4 lo = vec4(1e9), hi = vec4(-1e9);
	for (int i = 0; i < 8; i++) { vec4 q = texelFetch(dye, ((b + ivec3(i & 1, (i >> 1) & 1, i >> 2)) % n + n) % n, 0); lo = min(lo, q); hi = max(hi, q); }
	s = new_here(x) ? vec4(0.0) : clamp(s, lo, hi); s.r *= exp(-dt / N.rest.w);
	vec3 e = vec3(0.5 * hv, 0.0, 0.0);
	vec3 gx = (textureLod(water, (x + e.xyy) / L, 0.0).xyz - textureLod(water, (x - e.xyy) / L, 0.0).xyz) / hv, gy = (textureLod(water, (x + e.yxy) / L, 0.0).xyz - textureLod(water, (x - e.yxy) / L, 0.0).xyz) / hv,
		gz = (textureLod(water, (x + e.yyx) / L, 0.0).xyz - textureLod(water, (x - e.yyx) / L, 0.0).xyz) / hv, k3 = vec3(gx.y + gy.x, gx.z + gz.x, gy.z + gz.y);
	float S = sqrt(2.0 * (gx.x * gx.x + gy.y * gy.y + gz.z * gz.z) + dot(k3, k3)), fresh = 1.0 - clamp(w0.w, 0.0, 1.0);
	float tg = 2.0 * pow(clamp((S - N.flash.z) / (2.0 * N.flash.w), 0.0, 1.0), 1.2) * fresh, up = clamp(dt / N.flash.x, 0.0, 1.0);
	// the cells are far thicker than the water a skin really drags, so the push before a swimmer would shine as a dome round its head: ahead of a body only its skin lights
	float open_ = 1.0;
	for (uint k = 0u; k < min(near_n, uint(NEAR)); k++) { uint i = near_[k]; vec3 a = body[i].a.xyz, go = body[i].va.xyz; float v = length(go); if (v > 0.2) { vec3 q = x - mix(a, body[i].b.xyz, clamp(dot(x - a, body[i].b.xyz - a) / max(dot(body[i].b.xyz - a, body[i].b.xyz - a), 1e-6), 0.0, 1.0)); float w = max(body[i].a.w, body[i].b.w), l = length(q); open_ = min(open_, 1.0 - 0.97 * smoothstep(-0.25, 0.35, dot(q, go) / (v * max(l, 1e-4))) * (1.0 - smoothstep(2.8 * w + hd, 5.0 * w + 2.0 * hd, l))); } }
	// strong silhouettes, no comets (Gary, 29 Dec 2026): the light stays at whoever tears the water, as deep as half its own thickness; what it leaves behind is a tail that falls off fast and stays under the light at its skin ("the comet tail was awe inspiring. Bring that back, but make falloff higher so the rim is heightened")
	// SLIM TRAILS (1 Jan 2027, Gary: "comet trails of her and atlas might need to be even tighter so they do not hog the screen/view, when observing other animals"): these two are in every picture, so the water beside them lights less and leaves less behind; the light at their skin stays
	float at_it = 0.0, slim = 0.0; for (uint k = 0u; k < min(near_n, uint(NEAR)); k++) { float r; vec3 bv; float d = skin_dist(near_[k], x, r, bv); at_it = max(at_it, exp(-max(d, 0.0) / (0.05 + 0.32 * r))); slim = max(slim, body[near_[k]].vb.w * (1.0 - smoothstep(5.0 * hd, 9.0 * hd, d))); }
	at_it = pow(max(at_it, 1e-6), 1.0 + 2.5 * slim); tg *= open_ * mix(0.66 * (1.0 - slim), 1.0, at_it); tg = max(tg, 0.85 * beaten * (0.35 + 0.65 * fresh));
	s.g = tg > s.g ? mix(s.g, tg, up) : s.g * exp(-dt / N.flash.y);
	s.b = max(s.b * exp(-dt / 1.4), min(tg, 1.0)); s.r = max(s.r, 0.8 * (1.0 - 0.85 * slim) * mix(1.0, at_it, slim) * min(s.g, 1.5));
	float in_ = 0.0, rub = 0.0;
	for (uint k = 0u; k < min(near_n, uint(NEAR)); k++) {
		float r; vec3 bv; uint i = near_[k]; float d = skin_dist(i, x, r, bv), wgt = body[i].va.w; float skin = d > -0.5 * hd ? exp(-pow(d / (0.5 * hd + 0.25 * min(r, 0.3)), 2.0)) : 0.0;
		// the smaller the animal, the faster and wilder it must go for the same light (Gary, 29 Dec 2026): a cruising school is dim, one that darts lights up
		float sp = length(bv - w0.xyz * 0.5) * clamp(pow(r / 0.10, 0.35), 0.55, 1.25), sh = pow(clamp((sp - N.skin.x) / (N.skin.y - N.skin.x), 0.0, 1.0), 1.1) * fresh * skin * wgt * SKIN * smoothstep(0.1, 0.8, open_);      // half the drag: the water at the skin already goes along
		s.r = min(s.r + N.skin.z * (1.0 - 0.85 * slim) * dt * sh, max(s.r, 1.5)); s.g = max(s.g, mix(s.g, sh, up)); s.b = max(s.b, sh); rub = max(rub, (0.1 + 0.9 * smoothstep(0.1, 0.8, open_)) * skin * wgt * fresh * smoothstep(N.skin.x, 1.0, sp));
		if (d < -hd) in_ = 1.0;
	}
	if (rub > 0.02) s.b = max(s.b, 1.0 + rub);
	s *= (1.0 - in_) * still(rim) * (1.0 - smoothstep(-hd, hd, x.y - N.more.x)); s = mix(s, vec4(0.0), lessThan(s, vec4(1e-3)));
	imageStore(to, p, s);
	float torn = clamp(max(s.g, 0.0), 0.0, 1.0), odds = N.skin.w * dt * hd * hd * hd * (torn * torn + 0.10 * smoothstep(0.05, 0.4, s.b) * torn + N.more.z * rub * rub * 0.5) * still(rim) * (1.0 - 0.6 * slim);      // (a slim trail holds its sparks close together: as many as before would crowd it)
	odds *= 3.0 * (0.12 + 2.2 * cloud(x));      // they come in clusters, where the water holds most of it
	if (odds > 0.0 && in_ < 0.5) {
		uvec3 h = pcg(uvec3(p) + uvec3(uint(N.cells.w)) * uvec3(71u, 1931u, 40503u)); vec3 g = u01(h);
		if (g.x < odds) {
			uint j = atomicAdd(made, 1u) % uint(N.more.y); vec3 q = u01(pcg(h ^ 0x9e3779b9u)), c = u01(pcg(h.zxy + 77u));
			spark[j].at = vec4(x + (q - 0.5) * hd * 1.6, N.size_t.w); spark[j].is = vec4(0.5 + 1.3 * c.x * c.x, c.y, c.z, step(g.y, 0.2));
		}
	}
}
#endif

#ifdef STEP_SPARKS      // the sparks go with the water
layout(set = 0, binding = 2) uniform sampler3D water;
layout(set = 0, binding = 4) uniform sampler3D dye;
layout(set = 0, binding = 6, std430) buffer Sparks { uint made; uint p0; uint p1; uint p2; Spark spark[]; };
layout(set = 0, binding = 3, rgba32f) uniform writeonly image2D to;      // two rows of texels a row of sparks: where it is and its light | its two chances, how long ago it was born, strong
void main() {
	uint i = gl_GlobalInvocationID.x; if (i >= uint(N.more.y)) return;
	vec4 a = spark[i].at, b = spark[i].is; float age = N.size_t.w - a.w; ivec2 q = ivec2(int(i % 128u), int(i / 128u) * 2); vec3 o = abs(a.xyz - N.mid_dt.xyz) / L;
	if (b.x <= 0.0 || age < 0.0 || age > b.x || max(o.x, max(o.y, o.z)) > 0.48 || a.y > N.more.x) { imageStore(to, q, vec4(0.0)); return; }
	vec3 v = textureLod(water, a.xyz / L, 0.0).xyz, sw = sin(vec3(1.7, 2.1, 1.3) * N.size_t.w + b.yzy * vec3(40.0, 31.0, 17.0)) * 0.012; a.xyz += (v + sw) * dt; spark[i].at = a;
	float torn = clamp(textureLod(dye, a.xyz / L, 0.0).g, 0.0, 1.0);
	// a quick flash as it is touched, then it glimmers on and goes out (v30: "linger slightly longer")
	float first = smoothstep(0.0, 0.03, age) * exp(-age / (0.16 + 0.14 * b.y)), glim = smoothstep(0.0, 0.08, age) * (1.0 - smoothstep(0.35 * b.x, b.x, age)) * (0.55 + 0.45 * sin(age * (5.0 + 5.0 * b.z) + 6.28 * b.y));
	float strong = b.w > 0.5 ? 6.0 : 1.0; imageStore(to, q, vec4(a.xyz, strong * first + glim * (0.35 + 0.65 * smoothstep(0.02, 0.4, torn)) * (b.w > 0.5 ? 1.0 : 0.35 + 0.65 * b.z)));
	imageStore(to, q + ivec2(0, 1), vec4(b.y, b.z, age, b.w));
}
#endif

#ifdef STEP_MAP      // the brightest of each 4 x 4 x 4 cells: where a look along a ray has something to see
layout(set = 0, binding = 2) uniform sampler3D dye;
layout(set = 0, binding = 3, r32f) uniform writeonly image3D to;
void main() {
	ivec3 p = ivec3(gl_GlobalInvocationID); float m = 0.0;
	for (int k = 0; k < 4; k++) for (int j = 0; j < 4; j++) for (int i = 0; i < 4; i++) { vec3 s = texelFetch(dye, p * 4 + ivec3(i, j, k), 0).rgb; m = max(m, max(s.r, max(s.g, s.b > 0.05 ? 0.0035 : 0.0))); }      // (under 0.004 the look passes it by)
	imageStore(to, p, vec4(m));
}
#endif

#ifdef STEP_NOISE      // once: a cube of chances for the wisps
layout(set = 0, binding = 3, r32f) uniform writeonly image3D to;
void main() { uvec3 v = gl_GlobalInvocationID * uvec3(1664525u, 22695477u, 1103515245u) + 1013904223u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; v ^= v >> 16u; v.x += v.y * v.z; v.y += v.z * v.x; imageStore(to, ivec3(gl_GlobalInvocationID), vec4(float(v.y) / 4294967296.0)); }
#endif
