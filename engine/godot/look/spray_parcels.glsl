#version 450
// Spray parcels 0.1.0 (29 Dec 2026, white water; Gary: "Focus on the physics / math first", "The foam work we are pretty good, but struggled with sprays"): what a gale tears off breaking crests, as so many parcels of drops, each thrown and flown by itself.
// No card with a painted cloud on it: a sheet of spray is what many parcels off one lip make together.
//  BORN where the roller runs (look/sea_white.glsl: g), most at the lip, with the speed of the crest (c = the roller's / .8) and a throw upward of a part of it, seldom much (drops off breaking waves leave at .1 to .5 c). The harder it blows, the more (spume: from
//    some 12 m/s on, steeply rising)
//  SIZE: half are mist (some .1 mm: it falls at .2 to .5 m/s and goes where the air goes), half drops of .3 to 3 mm (they fall at 1 to 8 m/s and keep their own way). vt: how fast it falls in still air
//  AIR: the wind over the sea grows with the logarithm of the height (z0 = 3 mm), and behind a steep crest it leaves the water: in the lee, under a line that sinks from the crest by one in six, there is hardly any. So spray goes out level from the lip and then drops
//    into the trough. Drag: small drops linear, large ones with the square of the speed. Gusts: eddies of 3 to 12 m that go with the wind and braid the sheet
//  Over 8.05 it is a CLOT: water a hand wide that still hangs together. Those are what one sees fly off a bow against a dark hull. Heavy as it is it falls with the water it came from (13 to 26 m/s in still air); flown like single drops the gale took them aft, level, a flock of white dashes along the hull; single drops are finer than the eye
//  DIES where it meets the water
// 0.2.0 (29 Dec; Gary: "one unified splash/wake/foam system"): what a ship's bow throws up is the same water in the same air. A row of adapters/godot/sea_touch.gd (where, how wide, how fast, how steep) gives parcels too. They leave as LUMPS of water, heavy, on
//  their own way (vt over 10); within half a second the air has torn each to drops or to mist, and from there on it is spray like any other
// 0.3.0 (29 Dec): bodies of every size. A parcel off a ship or a wave is of the first kind, off an animal of the second, off a swimmer of the third: 50 or 100 are added to its number (away from 0). Small water is torn sooner, into finer stuff, and is gone sooner
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform restrict image2D A;      // place (island m, z over the still level), age s (< 0: not there)
layout(rgba32f, set = 0, binding = 1) uniform restrict image2D B;      // speed m/s; how fast it falls in still air m/s: under 0 it is mist, over 10 a lump
layout(rgba16f, set = 0, binding = 2) uniform restrict readonly image2D disp[4];
layout(rgba16f, set = 0, binding = 3) uniform restrict readonly image2D foam;
layout(set = 0, binding = 4, std140) uniform Air {
	vec4 Map;      // the foam map: centre x, y, size m, dt s
	vec4 Wind;     // way x, y, U10 m/s, time s
	vec4 Eye;      // x, y, how far round it spray is made m, how much
	vec4 Patch;
	vec4 Thrown;      // how many rows, parcels they ask for, how many are free
	vec4 Sheet;       // a ship's sheet of water (look/hull_wave.glsl): its newest row, how far into the next, bits looked at this step, s a row
	vec4 Wash;        // the pool round a rock in the surf (look/rock_wash.glsl): its middle x, y, size m, spots looked at this step (0 = none)
	vec4 Row[72];     // three each: place over the still level, ring m / speed m/s, throw m/s / rise, way it leans rad, how much, parcels
} P;
layout(rgba32f, set = 0, binding = 5) uniform restrict readonly image2D sheet_at;      // place, water in it m3
layout(rgba32f, set = 0, binding = 6) uniform restrict readonly image2D sheet_v;       // speed, age (under 0: it has just struck the sea)
layout(rgba16f, set = 0, binding = 7) uniform restrict writeonly image2D C;      // how high the sea lies under it m, how it slopes there x, y (the drawing lets a puff thin out where it meets the water)
layout(rgba16f, set = 0, binding = 8) uniform restrict readonly image2D wash_flow;      // the water there: how high it reaches over the still sea m, how it runs x, y, how fast it shoots up m/s
layout(set = 0, binding = 9, std430) restrict coherent buffer Land { uint land[]; };      // what falls back into the pool round a rock: thousandths of a square metre of foam a spot (256 x 256; look/foam_grains.glsl takes it and wipes it)
const float G = 9.81, N = 1024.0;

uint pcg(uint h) { h = h * 747796405u + 2891336453u; h = ((h >> ((h >> 28u) + 4u)) ^ h) * 277803737u; return (h >> 22u) ^ h; }
float rnd(inout uint s) { s = pcg(s); return float(s & 0xFFFFFFu) / 16777216.0; }
vec3 tap(int c, vec2 X) {
	vec2 u = fract(X / P.Patch[c]) * 256.0 - 0.5; ivec2 i = ivec2(floor(u)); vec2 f = u - vec2(i); ivec2 a = (i + 256) & 255, b = (i + 257) & 255;
	return mix(mix(imageLoad(disp[c], a).xyz, imageLoad(disp[c], ivec2(b.x, a.y)).xyz, f.x), mix(imageLoad(disp[c], ivec2(a.x, b.y)).xyz, imageLoad(disp[c], b).xyz, f.x), f.y);
}
vec3 push(vec2 X) { return tap(0, X) + tap(1, X) + tap(2, X); }
float sea_height(vec2 x) { vec2 X = x; vec3 d = vec3(0.0); for (int i = 0; i < 2; i++) { d = tap(0, X) + tap(1, X); X = x - d.xy; } return d.z; }      // the sea's height over a place in the world
float hash3(ivec3 i) { uint h = pcg(uint(i.x + 8192) * 1597334677u ^ uint(i.y + 8192) * 3812015801u ^ uint(i.z + 8192) * 2798796415u); return float(h & 0xFFFFu) / 32767.5 - 1.0; }
float noise(vec3 p) {
	ivec3 i = ivec3(floor(p)); vec3 f = p - vec3(i); f = f * f * (3.0 - 2.0 * f); float r = 0.0;
	for (int k = 0; k < 8; k++) { ivec3 o = ivec3(k & 1, (k >> 1) & 1, k >> 2); r += hash3(i + o) * (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y) * (o.z == 1 ? f.z : 1.0 - f.z); } return r;
}
vec3 gust(vec3 p) { return vec3(noise(p), noise(p + vec3(31.7, 5.1, 9.3)), noise(p + vec3(7.9, 57.3, 21.1))); }

const float KIND[3] = float[](1.0, 0.42, 0.20);      // how large its parcels are beside a ship's (look/spray_parcels.gdshader has the same)
float ring(float a, float n, uint who) { float x = fract(a / 6.2831853) * n, i = floor(x), f = x - i; f = f * f * (3.0 - 2.0 * f); uint q = who * 977u, k = uint(i), l = uint(mod(i + 1.0, n)); return mix(float(pcg(q + k) & 0xFFFFu), float(pcg(q + l) & 0xFFFFu), f) / 65535.0; }      // a smooth uneven line round a ring

void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy); vec4 a = imageLoad(A, at), b = imageLoad(B, at); float dt = P.Map.w; vec2 wd = P.Wind.xy; if (dt <= 0.0) return;
	uint s = pcg(pcg(uint(at.x) + uint(at.y) * 4096u) ^ pcg(floatBitsToUint(P.Wind.w) * 2654435761u));      // (index and time each stirred first: added raw, one parcel drew the next one's spots a step later, and spray stood in rows of dots)
	if (a.w >= 0.0) {
		int kd = clamp(int(abs(b.w) / 50.0), 0, 2); float far50 = 50.0 * float(kd), sz = KIND[kd]; b.w -= sign(b.w) * far50;
		uint own = pcg(uint(at.x) * 7919u + uint(at.y) * 104729u + 17u), who = own; bool lump = b.w > 10.0; if (lump && a.w > (0.12 + 0.5 * rnd(who)) * sqrt(sz)) { lump = false; b.w = rnd(who) < (kd == 1 ? 0.45 : 0.62) ? -2.4 : (rnd(who) < (kd == 1 ? 0.8 : 0.5) ? 8.1 + 1.85 * rnd(who) * rnd(who) : 1.0 + 6.0 * rnd(who) * rnd(who)); }      // (torn)
		vec3 p = a.xyz, v = b.xyz; float vt = abs(b.w); if (b.w > 8.05 && !lump) vt = 13.0 + 7.0 * (b.w - 8.05); if (b.w < 0.0) { vt = max(vt * exp(-dt / 0.35), min(vt, 0.18 + 0.37 * float(own & 255u) / 255.0)); b.w = -vt; } float here = sea_height(p.xy), lee = here, back = here;
		for (int k = 1; k < 4; k++) { float up = k == 1 ? 4.0 : (k == 2 ? 10.0 : 20.0); float h_ = sea_height(p.xy - wd * up); lee = max(lee, h_ - up / 6.0); back = k == 1 ? h_ : back; }      // the line that sinks from the crest upwind
		{ float sd = sea_height(p.xy + 2.0 * vec2(-wd.y, wd.x)); imageStore(C, at, vec4(here, wd * (here - back) / 4.0 + vec2(-wd.y, wd.x) * (sd - here) / 2.0, 0.0)); }
		float z = p.z - lee, U = P.Wind.z * (z > 0.0 ? 0.10 + 0.90 * clamp(log(max(z, 0.004) / 0.003) / 8.11, 0.0, 1.2) : 0.10);
		vec3 q = vec3((p.xy - wd * 0.75 * P.Wind.z * P.Wind.w), p.z * 1.6), w = vec3(wd * U, 0.0) + (0.65 * gust(q / 9.0) + 0.45 * gust(q / 2.7 + 3.3)) * vec3(1.0, 1.0, 0.55) * 0.24 * (0.35 * P.Wind.z + 0.65 * U);
		w += (vec3(rnd(own), rnd(own), rnd(own)) + vec3(rnd(own), rnd(own), rnd(own)) - 1.0) * vec3(1.0, 1.0, 0.6) * 0.13 * (0.3 * P.Wind.z + 0.7 * U);      // (the eddies smaller than a puff pull its drops apart, some twentieth of the wind each its own way: without them one gust's spray stayed together as a ball)
		float r = G / vt * max(1.0, vt > 1.0 ? length(w - v) / vt : 1.0);
		v = (v + (w * r - vec3(0.0, 0.0, G)) * dt) / (1.0 + r * dt); p += v * dt; a.w += dt;
		if (P.Wash.w > 0.0 && p.z < sea_height(p.xy) - 0.10 * sz && v.z < -0.8) { ivec2 q_ = ivec2(((p.xy - P.Wash.xy) / P.Wash.z + 0.5) * 256.0); if (all(greaterThanEqual(q_, ivec2(0))) && all(lessThan(q_, ivec2(256)))) atomicAdd(land[q_.y * 256 + q_.x], uint(1000.0 * sz * sz * (b.w < 0.0 ? 0.02 : 0.20) * smoothstep(0.8, 3.0, -v.z))); }      // (2 Jan 2027: what comes down is foam where it falls. One system: the sea throws it up, it flies, it lies on the sea again)
		if (p.z < sea_height(p.xy) - 0.10 * sz && !(lump && v.z > 0.0) || a.w > 7.0 || length(p.xy - P.Eye.xy) > P.Eye.z * 1.4) a.w = -1.0;
		imageStore(A, at, vec4(p, a.w)); imageStore(B, at, vec4(v, b.w + (b.w < 0.0 ? -far50 : far50))); return;
	}
	imageStore(C, at, vec4(-1000.0, 0.0, 0.0, 0.0));
	// not in the air. Has a body thrown water up since the last step? Then some go up there
	if (P.Thrown.x > 0.0 && rnd(s) * P.Thrown.z < P.Thrown.y) {
		float pick = rnd(s) * P.Thrown.y; int i = 0; for (; i < int(P.Thrown.x) - 1; i++) { pick -= P.Row[i * 3 + 2].w; if (pick < 0.0) break; }
		vec4 A0 = P.Row[i * 3], B0 = P.Row[i * 3 + 1], C0 = P.Row[i * 3 + 2]; uint w_ = floatBitsToUint(A0.x + A0.y) >> 8u; float a_ = 6.2831853 * rnd(s), f = 0.0;
		for (int k = 0; k < 3; k++) { float big = ring(a_, 5.0, w_), few = ring(a_ + 0.7, 13.0, w_ + 77u); f = (0.30 + 0.95 * big * big * big + 0.45 * few * few) * (1.0 + C0.z * cos(a_ - C0.y)); if (rnd(s) * 1.6 < f) break; a_ = 6.2831853 * rnd(s); }      // (a few strong tongues lead, and most of it goes there)
		float el = C0.x + (rnd(s) - 0.5) * 0.55, sp = B0.w * min(f, 1.5) * mix(0.30, 1.0, rnd(s)), late = rnd(s) * dt; vec3 d_ = vec3(cos(a_), sin(a_), 0.0), v_ = 0.4 * B0.xyz + sp * vec3(cos(el) * d_.xy, sin(el)), p_ = A0.xyz + d_ * A0.w * mix(0.75, 1.05, rnd(s)) + v_ * late;
		imageStore(A, at, vec4(p_, 0.0)); imageStore(B, at, vec4(v_, 12.0 + (A0.w > 1.0 ? 0.0 : A0.w > 0.17 ? 50.0 : 100.0))); return;
	}
	// Is there a ship's sheet of water in the air? It frays: the older and thinner it is the more, most at its rim. What leaves it goes on as it went: drops keep their way, mist is taken by the wind. Where it strikes the sea, drops leap up again
	if (P.Sheet.z > 0.0 && rnd(s) * P.Thrown.z < P.Sheet.z) {
		ivec2 q = min(ivec2(rnd(s) * 384.0, rnd(s) * 96.0), ivec2(383, 95)); vec4 c = imageLoad(sheet_at, q), v = imageLoad(sheet_v, q); if (c.w < 1e-4) return;
		int sd = q.x / 96, l = max(q.x - 1, sd * 96), r = min(q.x + 1, sd * 96 + 95), u = (q.y + 95) % 96; vec4 cl = imageLoad(sheet_at, ivec2(l, q.y)), cr = imageLoad(sheet_at, ivec2(r, q.y)), cu = imageLoad(sheet_at, ivec2(q.x, u)); if (distance(cu.xyz, c.xyz) > 3.0) cu = c;
		float round_ = min(min(imageLoad(sheet_at, ivec2(max(q.x - 3, sd * 96), q.y)).w, imageLoad(sheet_at, ivec2(min(q.x + 3, sd * 96 + 95), q.y)).w), min(imageLoad(sheet_at, ivec2(q.x, (q.y + 92) % 96)).w, cu.w));
		float much = smoothstep(1e-4, q.x < 192 ? 0.006 : 0.002, c.w), rim = 1.0 - smoothstep(0.0, 0.7, round_ / max(c.w, 1e-6)); bool fell = v.w < 0.0;
		if (v.w < -0.12 || rnd(s) > P.Thrown.w * much * (fell ? 0.8 : 0.015 + 0.42 * smoothstep(0.35, 1.3, v.w) + 0.8 * rim + 0.30 * smoothstep(0.15, 0.4, v.w) * (1.0 - smoothstep(0.5, 3.0, abs(v.z))))) return;
		vec3 e = vec3(rnd(s), rnd(s), rnd(s)) + vec3(rnd(s), rnd(s), rnd(s)) - 1.0, w = v.xyz * mix(1.0, mix(0.96, 1.10, rnd(s)), rim) + e * (0.8 + 0.09 * length(v.xyz)), at_ = c.xyz + (rnd(s) - 0.5) * (rnd(s) < 0.5 ? cr.xyz - cl.xyz : cu.xyz - c.xyz) + e * (0.12 + 0.35 * max(v.w, 0.0)); bool mist_ = rnd(s) < (q.x >= 192 ? 0.0 : fell ? 0.40 : 0.50);      // (what pours off a deck hardly makes mist)
		if (!fell && q.x < 192 && rnd(s) < 0.38 + 0.15 * rim) { imageStore(A, at, vec4(at_, 0.0)); imageStore(B, at, vec4(w, 12.0)); return; }      // (strings and drops still close together: torn in half a second, look above)
		if (fell) { float h = rnd(s); w = vec3(1.2 * v.xy, 1.0 + 5.0 * h * h) + e * vec3(2.2, 2.2, 0.8); at_.z += 0.1; }
		imageStore(A, at, vec4(at_, mist_ ? 0.30 * rnd(s) : 0.0)); imageStore(B, at, vec4(w, mist_ ? -mix(1.0, 3.0, rnd(s)) : (rnd(s) < (q.x >= 192 ? 0.3 : 0.6) ? 8.1 + 1.85 * pow(rnd(s), 2.0) : 1.0 + 6.0 * pow(rnd(s), 2.0)))); return;
	}
	// Is there a rock in the surf? Where the sea is stopped by the stone its water shoots up: that is where spray is born, as fast as the water itself comes up and somewhat faster (a jet up a wall outruns the wave that made it), leaning back to sea
	if (P.Wash.w > 0.0 && rnd(s) * P.Thrown.z < P.Wash.w) {
		ivec2 q = ivec2(0); vec4 c = vec4(0.0); float hard = 0.0; bool up_ = false;      // (eight looks: only one spot in fifty shoots up)
		for (int k = 0; k < 8; k++) { ivec2 q_ = ivec2(rnd(s) * 256.0, rnd(s) * 256.0); vec4 c_ = imageLoad(wash_flow, q_); float h_ = smoothstep(0.7, 2.3, c_.w), luck = rnd(s); if (!up_ && luck < h_) { up_ = true; q = q_; c = c_; hard = h_; } }
		if (!up_) return;
		vec2 x = P.Wash.xy + ((vec2(q) + vec2(rnd(s), rnd(s))) / 256.0 - 0.5) * P.Wash.z; float u = min(c.w, 9.0), f = rnd(s); vec3 e = vec3(rnd(s), rnd(s), rnd(s)) + vec3(rnd(s), rnd(s), rnd(s)) - 1.0;
		uint w_ = pcg(uint(floor(P.Wind.w * 2.5)) * 31u + uint(int(floor(x.x / 0.7)) + 4096) * 977u + uint(int(floor(x.y / 0.7)) + 4096) * 7919u); float tongue = float(w_ & 255u) / 255.0;      // (a few tongues lead)
		vec3 v = vec3(-0.25 * c.yz + e.xy * 0.22 * u, u * mix(0.45, 1.05 + 2.1 * tongue * tongue * tongue, f) ); float kd = rnd(s) < 0.65 * smoothstep(3.0, 6.0, u) ? 0.0 : 50.0, k = rnd(s);      // (2 Jan 2027, by a photo of surf on rock: a strike throws a connected white body, which tears into strings and drops within half a second and leaves a thin veil. Of single drops alone it was scattered salt, of mist alone a puff of smoke)
		// (the storm's metre-wide clouds only where the sea is thrown up as in a storm: off a rock in a fair sea they crossed the picture as a fan of strokes)
		imageStore(A, at, vec4(x, c.x + 0.05 + v.z * rnd(s) * dt, 0.0)); imageStore(B, at, vec4(v, k < mix(0.10, 0.36, smoothstep(0.2, 0.8, hard)) ? 12.0 + kd : k < 0.76 ? 8.06 + 1.7 * pow(rnd(s), 2.5) + kd : k < 0.90 ? -mix(0.35, 2.2, rnd(s)) - kd : 1.0 + 7.0 * pow(rnd(s), 2.0) + kd)); return;
	}
	// else look at one spot of the sea; is it breaking there, this one may go up
	vec2 X; vec4 f = vec4(0.0);      // (three looks: only one spot in twenty-five is breaking)
	for (int k = 0; k < 3 && f.g < 0.15; k++) { float far_ = P.Eye.z * pow(rnd(s), 0.72), th = 6.2831853 * rnd(s); X = P.Eye.xy + far_ * vec2(cos(th), sin(th)); vec2 uv = (X - P.Map.xy) / P.Map.z + 0.5; if (all(greaterThan(uv, vec2(0.01))) && all(lessThan(uv, vec2(0.99)))) f = imageLoad(foam, ivec2(uv * N)); }
	if (f.g < 0.15) return;
	vec3 d = push(X), e = push(X + wd * 0.8); float falls = clamp((d.z - e.z) / 0.8, 0.0, 1.0), c = f.a / 0.8, blow = clamp((P.Wind.z - 12.0) / 14.0, 0.0, 1.4);      // (falls: how steep the water goes down from here. Most is torn off the lip, where it is still level)
	if (rnd(s) > P.Sheet.y * P.Eye.w * dt * 60.0 * f.g * f.g * mix(1.0, 0.22, smoothstep(0.05, 0.4, falls)) * blow * blow * clamp(c / 9.0, 0.1, 1.3)) return;
	float mist = rnd(s) < 0.75 ? 1.0 : 0.0, q = rnd(s), up = rnd(s);
	imageStore(A, at, vec4(X + d.xy + wd * dt * c * rnd(s), d.z + 0.05 + 0.25 * rnd(s), 0.0));
	imageStore(B, at, vec4(wd * c * mix(0.85, 1.15, rnd(s)) + vec2(-wd.y, wd.x) * (rnd(s) - 0.5) * 0.25 * c, c * (0.03 + 0.42 * up * up * up) , mist > 0.5 ? -mix(0.18, 0.55, q) : exp(mix(0.0, 2.08, q * q))));
}
