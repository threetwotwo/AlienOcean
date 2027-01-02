#version 450
// Hull wave 0.1.0 (30 Dec 2026, white water; Gary: "the sprays especially the ones in direct contact is still rough. Like ai coded. More natural. Use real life or film refs?"): the water a hull shoves aside, as ONE joined sheet.
// What photographs of ships in heavy seas show (plans/whitewater/refs/real_ships): no puffs. The bow throws a wall of water that hangs together, glassy and green where it leaves the hull, white above, that arches out, falls and strikes the sea in one piece.
// So here the water leaves the hull along its whole waterline, moment after moment, and every bit of it flies its own way; what was thrown side by side and one after the other stays joined (look/hull_wave.gdshader draws it as a skin, look/spray_parcels.glsl takes drops
// and mist off it).
//  STAGE 0, the ROOTS: where the hull meets the water this moment (its own form, a table of half widths; the sea of this very step), how hard it pushes there: w = (speed of the hull - speed of the water) along the hull's own normal. A bow that drops on a wave
//    pushes with its flare too. The water escapes the only way there is, up along the plate, at some JET x w (a wedge going into water sends up a jet of twice its own speed and more, the blunter the more: Wagner 1932), and keeps its way along the hull
//  And the RAILS: where the sea stood over the deck it leaves water on it, a metre at most, and as the ship lifts again that pours off over the side for some seconds, in falls between dry places, thinner and thinner. The same law from there on
//  STAGE 1, the SHEET: a new row every TAU s, laid between the last roots and these, so the picture rate does not show. Gravity, and air that pulls the harder the thinner the sheet has become. Where it falls on the sea it stops, and the sea is white there from then on
layout(local_size_x = 8, local_size_y = 1, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform image2D A;      // place (island m, z over the still level), water in it (m3; 0 = none)
layout(rgba32f, set = 0, binding = 1) uniform image2D B;      // speed m/s, age s (under 0: it has fallen on the sea, so long ago)
layout(rgba32f, set = 0, binding = 2) uniform image2D R;      // the roots, 7 rows: place + water, speed + push w, the same two a step ago, the water's rest place + (local height, -), its shift then, -
layout(rgba32f, set = 0, binding = 3) uniform readonly image2D H;      // half width at (along, height)
layout(rgba16f, set = 0, binding = 4) uniform restrict readonly image2D disp[4];
layout(rgba16f, set = 0, binding = 5) uniform image2D foam;
layout(set = 0, binding = 6, std140) uniform Ship {
	vec4 Clock;     // the newest row, how far into the next, dt s, rows born this step
	vec4 X; vec4 Y; vec4 Z; vec4 O;      // the ship's frame (Godot's axes; O.y over the still level); X.w = TAU s, Y.w = time for the unevenness, Z.w = 1 on the first step
	vec4 V; vec4 W;      // its speed, its turning
	vec4 Wind; vec4 Map; vec4 Patch;
	vec4 Hull;      // the table's ends: along (stern, bow), height (low, high)
	vec4 Jet;       // JET, how far it leans out, w where it begins, w where it is full
	vec4 More;      // how thick it leaves m, how uneven, -, -
} P;
layout(r32ui, set = 0, binding = 7) uniform uimage2D Add;      // the wake's map (look/wake_water.glsl): what falls on the water or is beaten white here goes on there. Its middle: More.zw, its size: Wind.w (0 = there is none)
layout(push_constant, std430) uniform Push { int stage; int a; int b; int c; } Q;
const int S = 96, AGES = 96;      // stations a side, rows. Columns: port and starboard bow wave, then the same stations of the two rails
const int HALF = 2 * S;
const float G = 9.81, N = 1024.0;

uint pcg(uint h) { h = h * 747796405u + 2891336453u; h = ((h >> ((h >> 28u) + 4u)) ^ h) * 277803737u; return (h >> 22u) ^ h; }
float h2(ivec2 i) { return float(pcg(uint(i.x + 4096) * 1597334677u ^ uint(i.y + 4096) * 3812015801u) & 0xFFFFu) / 32767.5 - 1.0; }
float n2(vec2 p) { ivec2 i = ivec2(floor(p)); vec2 f = p - vec2(i); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + ivec2(1, 0)), f.x), mix(h2(i + ivec2(0, 1)), h2(i + ivec2(1, 1)), f.x), f.y); }
vec3 tap(int c, vec2 X) {
	vec2 u = fract(X / P.Patch[c]) * 256.0 - 0.5; ivec2 i = ivec2(floor(u)); vec2 f = u - vec2(i); ivec2 a = (i + 256) & 255, b = (i + 257) & 255;
	return mix(mix(imageLoad(disp[c], a).xyz, imageLoad(disp[c], ivec2(b.x, a.y)).xyz, f.x), mix(imageLoad(disp[c], ivec2(a.x, b.y)).xyz, imageLoad(disp[c], b).xyz, f.x), f.y);
}
vec3 shift(vec2 X) { return tap(0, X) + tap(1, X) + tap(2, X); }
vec2 rest(vec2 x, out float z) { vec2 X = x; vec3 d = vec3(0.0); for (int i = 0; i < 3; i++) { d = shift(X); X = x - d.xy; } z = d.z; return X; }
vec3 isl(vec3 v) { return vec3(v.x, -v.z, v.y); }

float half_(vec2 q) {      // q: along, height (the ship's own m)
	ivec2 n = imageSize(H); vec2 u = clamp((q - P.Hull.xz) / (P.Hull.yw - P.Hull.xz), 0.0, 1.0) * vec2(n - 1); ivec2 i = min(ivec2(u), n - 2); vec2 f = u - vec2(i);
	return mix(mix(imageLoad(H, i).x, imageLoad(H, i + ivec2(1, 0)).x, f.x), mix(imageLoad(H, i + ivec2(0, 1)).x, imageLoad(H, i + ivec2(1, 1)).x, f.x), f.y);
}
float along(float s) { return mix(P.Hull.y, P.Hull.x, pow(1.0 - s, 1.5)); }      // stations stand closer toward the bow

bool laid(vec2 X, float much) {
	if (P.Wind.w <= 0.0) return false; ivec2 n = imageSize(Add); vec2 u = ((X - P.More.zw) / P.Wind.w + 0.5) * vec2(n); ivec2 c = ivec2(floor(u)); if (any(lessThan(c, ivec2(3))) || any(greaterThan(c, n - 4))) return true; float r = 0.62 * float(n.x) / P.Wind.w;      // (a patch some .6 m round)
	for (int i = -3; i <= 3; i++) for (int j = -3; j <= 3; j++) { vec2 d = vec2(c + ivec2(i, j)) + 0.5 - u; float w = much * exp(-dot(d, d) / (r * r)); if (w > 0.02) imageAtomicMax(Add, c + ivec2(i, j), uint(1000.0 * w)); }
	return true;
}
void whiten(vec2 X, float much, float runs) {
	if (laid(X, much)) return;
	ivec2 c = ivec2(((X - P.Map.xy) / P.Map.z + 0.5) * N); if (any(lessThan(c, ivec2(3))) || any(greaterThan(c, ivec2(N - 4.0)))) return;
	for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) { ivec2 q = c + ivec2(i, j); float w = much * (i == 0 && j == 0 ? 1.0 : 0.7); vec4 f = imageLoad(foam, q); if (w > f.r || w > f.g) imageStore(foam, q, vec4(max(f.r, w), max(f.g, 0.75 * w), min(f.b, 0.3), max(f.a, runs))); }
}

void churn(vec2 X, float much) {      // foam alone, no roller: water beaten white under a stern. It lies there, opens and fades as any foam does
	vec2 u = ((X - P.Map.xy) / P.Map.z + 0.5) * N; ivec2 c = ivec2(u); if (any(lessThan(c, ivec2(3))) || any(greaterThan(c, ivec2(N - 4.0)))) return;
	for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) { ivec2 q = c + ivec2(i, j); float w = much * exp(-0.6 * dot(vec2(q) + 0.5 - u, vec2(q) + 0.5 - u)); vec4 f = imageLoad(foam, q); if (w > f.r) imageStore(foam, q, vec4(w, f.g, min(f.b, 0.6), f.a)); }
}

void roots(int x) {
	float side = x < S ? -1.0 : 1.0, s = float(x % S) / float(S - 1), z = along(s), ds = abs(along(min(s + 0.5 / float(S - 1), 1.0)) - along(max(s - 0.5 / float(S - 1), 0.0)));
	vec4 r0 = imageLoad(R, ivec2(x, 0)), r1 = imageLoad(R, ivec2(x, 1)), was = imageLoad(R, ivec2(x, 4)), wd = imageLoad(R, ivec2(x, 5)); bool first = P.Z.w > 0.5; float y = first ? -P.O.y : was.z;
	mat3 M = mat3(P.X.xyz, P.Y.xyz, P.Z.xyz); vec3 l, w; float lev; vec2 X;
	for (int k = 0; k < 3; k++) { l = vec3(side * half_(vec2(z, y)), y, z); w = isl(M * l + P.O.xyz); X = rest(w.xy, lev); y = clamp(y + (lev - w.z) / max(P.Y.y, 0.3), P.Hull.z, P.Hull.w); }
	float hw = half_(vec2(z, y)); l = vec3(side * hw, y, z); w = isl(M * l + P.O.xyz);
	float e = 0.45, dz = (half_(vec2(z + e, y)) - half_(vec2(z - e, y))) / (2.0 * e), dy = (half_(vec2(z, y + 0.4)) - half_(vec2(z, y - 0.4))) / 0.8; vec3 n = normalize(isl(M * vec3(side, -dy, -dz)));      // outward
	vec3 dn = shift(was.xy), vw = first ? vec3(0.0) : (dn - wd.xyz) / max(P.Clock.z, 1e-4); if (length(vw) > 14.0) vw *= 14.0 / length(vw);
	vec3 vh = isl(P.V.xyz + cross(P.W.xyz, M * l)), rel = vh - vw; float push = dot(rel, n);
	// uneven, as water is: long tongues, and fingers in them. It moves along the hull with the water
	float T = P.Y.w, q = side * 37.0 + z; float un = 0.70 * n2(vec2(q / 3.4 + 0.8 * T, T / 0.60)) + 0.30 * n2(vec2(q / 1.2 + 1.3 * T, T / 0.30 + 7.0));
	float jet = mix(0.30, 1.0, smoothstep(0.0, 2.4, hw)) * min(P.Jet.x * max(push, 0.0) * sqrt(max(push, 0.0) / 5.0), min(1.9 * length(rel), 18.0)) * (1.0 + P.More.y * un);      // (harder than in step: a graze only wets the plate, a slam throws a wall. A flat flare sends its jet off at 2 to 3 times the speed it struck with)
	vec3 up = normalize(normalize(vec3(0.0, 0.0, 1.0) - n.z * n) + vec3(0.0, 0.0, 0.8)), out_ = normalize(vec3(n.xy, 0.0) + 1e-5), slip = rel - push * n; slip.z = 0.0;
	vec3 v = vw + 0.55 * push * out_ + 0.12 * slip + jet * (up + P.Jet.y * out_ * (1.0 + 0.6 * un));      // (seen from the shore: the water stays where the sea has it, is shouldered aside and shot up; the ship drives on past it)
	float on = smoothstep(P.Jet.z, P.Jet.w, push * (1.0 + 0.55 * un)) * smoothstep(0.03, 0.90, hw) * smoothstep(P.Hull.w + 0.01, P.Hull.w - 0.6, y);      // (no hull, or all of it under water: nothing to throw)
	if (!first && y < P.Hull.w - 0.05) whiten(X + 0.35 * out_.xy, 0.92 * smoothstep(0.35, 2.4, push * (1.0 + 0.4 * un)), 2.5 + 0.3 * length(rel));      // (churned white all along the line where hull and sea rub, from the stem back: with clean water at its foot the wall stood there like a thing set down)
	if (!first && x % S < 3 && P.Wind.w <= 0.0) {      // the WASH: across the stern, a little behind it, uneven as the eddies are that the hull and its screw leave
		for (int k = 0; k < 4; k++) { float g_ = (float(k) + 0.5) / 4.0, zz = P.Hull.x - 0.4 - 0.7 * float(x % S); vec3 b_ = isl(M * vec3(side * g_ * max(half_(vec2(P.Hull.x + 2.0, y)), 1.0), y, zz) + P.O.xyz); float lv; vec2 Xb = rest(b_.xy, lv); if (b_.z < lv + 1.2) churn(Xb, clamp(length(P.V.xyz) / 6.0, 0.0, 1.0) * (0.72 + 0.30 * n2(vec2(side * g_ * 3.0 + 11.0, T * 1.6)))); }
	}
	float vol = on * P.More.x * ds * max(jet, 0.5) * P.X.w;
	imageStore(R, ivec2(x, 2), first ? vec4(w, vol) : r0); imageStore(R, ivec2(x, 3), first ? vec4(v, push) : r1); imageStore(R, ivec2(x, 0), vec4(w + 0.02 * out_, vol)); imageStore(R, ivec2(x, 1), vec4(v, push));
	imageStore(R, ivec2(x, 4), vec4(X, y, hw)); imageStore(R, ivec2(x, 5), vec4(shift(X), ds)); imageStore(R, ivec2(x, 6), vec4(n, jet));
}

void rails(int x) {
	int i = x - HALF; float side = i < S ? -1.0 : 1.0, s = float(i % S) / float(S - 1), z = along(s), ds = abs(along(min(s + 0.5 / float(S - 1), 1.0)) - along(max(s - 0.5 / float(S - 1), 0.0))), dt = P.Clock.z; bool first = P.Z.w > 0.5;
	vec4 r0 = imageLoad(R, ivec2(x, 0)), r1 = imageLoad(R, ivec2(x, 1)), was = imageLoad(R, ivec2(x, 4)); mat3 M = mat3(P.X.xyz, P.Y.xyz, P.Z.xyz);
	ivec2 n = imageSize(H); float yd = imageLoad(H, ivec2(clamp((z - P.Hull.x) / (P.Hull.y - P.Hull.x), 0.0, 1.0) * float(n.x - 1) + 0.5, 0)).y, hw = half_(vec2(z, yd - 0.1)); vec3 l = vec3(side * hw, yd, z), w = isl(M * l + P.O.xyz), o = normalize(isl(M * vec3(side, 0.0, 0.0))); float lev; rest(w.xy, lev);
	float over = lev - w.z, D = first ? 0.0 : was.w, heel = clamp(1.0 - 3.0 * o.z, 0.2, 2.0);      // (the side that hangs lower sheds more)
	{ vec4 b0 = imageLoad(R, ivec2(i, 0)); float jet_ = imageLoad(R, ivec2(i, 6)).w; if (!first && b0.w > 0.0 && D < 0.45) D = min(D + dt * 0.55 * smoothstep(0.0, 4.0, b0.z + 0.5 * jet_ * jet_ / G - w.z), 0.45); }      // (what the hull throws higher than its rail comes down on the deck, too, bit by bit)
	D = max(D, clamp(over, 0.0, 1.0)); float T = P.Y.w, fall_ = 0.5 + 0.5 * n2(vec2(z / 2.4 + side * 9.0, T / 4.0)), few = smoothstep(0.32 - 0.30 * D, 0.95 - 0.30 * D, 0.55 * fall_ + 0.45 * (0.5 + 0.5 * n2(vec2(z / 0.8, T / 1.2)))), sp = (0.5 + 1.8 * sqrt(D)) * heel, q = 0.45 * D * sp * few;
	if (over < 0.0) D *= exp(-dt * (0.12 + 0.24 * few) * heel);
	vec3 v = isl(P.V.xyz + cross(P.W.xyz, M * l)) + o * sp; float vol = over < 0.0 && D > 0.02 ? q * ds * P.X.w * smoothstep(0.02, 0.10, D) * smoothstep(0.1, 0.5, hw) : 0.0;
	imageStore(R, ivec2(x, 2), first ? vec4(w, vol) : r0); imageStore(R, ivec2(x, 3), first ? vec4(v, 0.0) : r1); imageStore(R, ivec2(x, 0), vec4(w + 0.05 * o, vol)); imageStore(R, ivec2(x, 1), vec4(v, 0.0)); imageStore(R, ivec2(x, 4), vec4(0.0, 0.0, yd, D)); imageStore(R, ivec2(x, 6), vec4(o, sp));
}


void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy); if (at.x >= 2 * HALF) return;
	if (Q.stage == 0) { if (at.y == 0) { if (at.x < HALF) roots(at.x); else rails(at.x); } return; }
	if (at.y >= AGES) return;
	int back = (int(P.Clock.x) - at.y + 2 * AGES) % AGES; float age = (float(back) + P.Clock.y) * P.X.w, dt = P.Clock.z; vec4 a, b;
	if (back < int(P.Clock.w)) {      // born since the last step, at its own moment between the two
		float f = clamp(1.0 - age / max(dt, 1e-4), 0.0, 1.0); vec4 p0 = imageLoad(R, ivec2(at.x, 2)), v0 = imageLoad(R, ivec2(at.x, 3)), p1 = imageLoad(R, ivec2(at.x, 0)), v1 = imageLoad(R, ivec2(at.x, 1));
		a = mix(p0, p1, f); b = vec4(mix(v0.xyz, v1.xyz, f), 0.0); dt = age;
	} else { a = imageLoad(A, at); b = imageLoad(B, at); }
	float lev; vec2 X;
	if (b.w < 0.0) { b.w -= dt; a.xy += b.xy * dt; b.xy *= exp(-dt / 0.35); X = rest(a.xy, lev); a.z = lev; imageStore(A, at, a); imageStore(B, at, b); return; }
	float thin = 0.35 / (0.15 + 0.5 * age); vec3 w = vec3(P.Wind.xy * P.Wind.z * 0.8, 0.0); float r = 0.035 * length(w - b.xyz) / max(thin, 0.1) * 0.5;      // (air: hardly felt while the sheet is thick, more and more as it thins)
	vec3 v = (b.xyz + (w * r - vec3(0.0, 0.0, G)) * dt) / (1.0 + r * dt); a.xyz += 0.5 * (v + b.xyz) * dt; b = vec4(v, age);
	if (age < 1.5) {      // (a plate that flares out over it shoulders it aside: no water goes through a hull)
		mat3 M = mat3(P.X.xyz, P.Y.xyz, P.Z.xyz); vec3 l = transpose(M) * (vec3(a.x, a.z, -a.y) - P.O.xyz); float hw = half_(l.zy) + 0.10 + 0.35 * smoothstep(0.0, 0.5, age), in_ = hw - abs(l.x), sd_ = (at.x / S) % 2 == 0 ? -1.0 : 1.0;
		if (in_ > 0.0 && in_ < 3.0 && l.y < P.Hull.w && l.y > P.Hull.z && sd_ * l.x > 0.0) { vec3 o = isl(M * vec3(sd_, 0.0, 0.0)); a.xyz += o * in_; b.xyz += o * max(dot(isl(P.V.xyz), o) - dot(b.xyz, o), 0.0) + o * in_ / max(P.Clock.z, 0.016) * 0.15; }
	}
	X = rest(a.xy, lev);
	if (a.z < lev && age > 0.05 && v.z < 0.0) { if (a.w > 1e-5) whiten(X, clamp(a.w / (P.More.x * (at.x < HALF ? 0.12 : 0.03)) , 0.0, 1.0) * 0.95, length(v.xy)); a.z = lev; b.w = -1e-3; b.xy = 0.35 * v.xy; }
	imageStore(A, at, a); imageStore(B, at, b);
}
