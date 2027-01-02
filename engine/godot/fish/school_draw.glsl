#version 450
// How a big school is drawn 0.1.0 (2 Jan 2027): every fish's pose, its level and its row in that level's list are worked out on the graphics chip, from the school that thinks there (core/m31_school/school_step.glsl).
// The pose is school_node.gd's _look and _pose with gait.gd's far(), line for line; the levels are its pick_level and pick_far; the lists are the Unreal era's Tier pass (schools/plugin/SchoolWorld_v8): a limit to each
// level, biggest on screen first. What is written are Godot's own MultiMesh rows, so the fish wear their own shader unchanged, and each row has where that same fish was a picture ago beside it: true motion for FSR.
//   CAST  the fish between her and the sun as a plain list for the sun's own shadow (turn 1: emptied), simple bodies, seen or not;  POSE  all fish;  CUT  the sizes from which each level is given, for the next picture;  LAY  one level's rows (turn 0 which half of the list is today's; 1 the rows; 2 how many)
#if defined(STEP_CUT)
layout(local_size_x = 1) in;
#else
layout(local_size_x = 64) in;
#endif
struct Fish { vec4 pv; vec4 ep; vec4 cs; vec4 tt; vec4 own; vec4 aw; vec4 was; };
struct Kind { vec4 a; vec4 w; vec4 ph; };      // size, pace of its beat, swing, boldness; how fast its pose wanders, and from where
struct Pose { vec4 f; vec4 m; vec4 g; vec4 l; };      // drawn heading, bank; turn, speed, bend, rear bend; need, tail, beat, wave's speed; level (-1 out), nose, -, -
struct Row { vec4 now[4]; vec4 old[4]; vec4 x; };      // the MultiMesh's own row, and the last picture's; level, place, px, startled

layout(set = 0, binding = 0, std140) uniform Now {
	uvec4 n;          // fish, kinds of build, journey places, first picture (1)
	vec4 a;           // alpha, dt, clock, bl
	vec4 o;           // origin, px of 1 m at 1 m
	vec4 eye;         // eye, air (m kept outside the picture)
	vec4 pl[6];       // the picture's planes
	vec4 k;           // head, yaw, speed, bank (easing)
	vec4 k2;          // bank when startled, need, tail, nose
	vec4 t;           // sharpest turn, most yaw, sway, bank
	vec4 b;           // most bank, slow_bend, bend, most bend
	vec4 b2;          // front, rear share of a bend, -, -
	vec4 s;           // tail: share slow, fast, from, to
	vec4 h;           // hz, amp, most, rest
	vec4 h2;          // rest_hz, f_rec, c, u_rec
	vec4 h3;          // u_min, near px, far px 1, far px 2
	vec4 v;           // level px 0, 1; their distances
	uvec4 cap;        // near, 0, 1, far 1
	uvec4 cap2;       // far 2, far 3, stamp, how many may throw a shadow of their own
	vec4 her;         // the one on whom the nearest fish throw their own shadows, how far round her way to the sun (m; 0 = nobody)
	vec4 sun;         // toward the sun under water, how far up (m)
} u;
layout(set = 0, binding = 1, std430) restrict readonly buffer A { Fish old_[]; };
layout(set = 0, binding = 2, std430) restrict readonly buffer B { Fish fish[]; };
layout(set = 0, binding = 3, std430) restrict readonly buffer K { Kind kind[]; };
layout(set = 0, binding = 4, std430) restrict buffer P { Pose pose[]; };
layout(set = 0, binding = 5, std430) restrict buffer R { Row row[]; };
layout(set = 0, binding = 6, std430) restrict buffer L { uint lev[]; };      // [0..5] asked for, [8..12] cut (px, bits) of the capped ones, [16..21] today's half, [32..287] how many fish of each size
layout(set = 0, binding = 7, std430) restrict buffer M { vec4 mm[]; };
layout(set = 0, binding = 8, std430) restrict buffer C { uint cmd[]; };
layout(set = 0, binding = 9, rgba32f) uniform restrict writeonly image2D heads;
layout(push_constant, std430) uniform Push { uint turn_; uint level; uint surfaces; uint places; } pc;
const float TAU = 6.28318530718, DRAG = 0.45, EASY = 0.65;

uint bin(float px) { return uint(clamp(log2(max(px, 1.0)) * 20.0, 0.0, 255.0)); }      // 3.5 % a step
float from_bin(uint b) { return exp2(float(b) / 20.0); }
uint cap_of(uint l) { return l < 4u ? u.cap[l] : u.cap2[l - 4u]; }
const int LAST = 5; const float LEAST_PX = 14.0;

#ifdef STEP_POSE
vec3 turn_about(vec3 v, vec3 a, float r) { float c = cos(r), s = sin(r); return v * c + cross(a, v) * s + a * dot(a, v) * (1.0 - c); }
void main() {
	uint i = gl_GlobalInvocationID.x; if (i >= u.n.x) return; Fish q = fish[i]; Kind kd = kind[i % u.n.y]; Pose p = pose[i]; float dt = u.a.y, t = u.a.z + float(i / u.n.y) * 3.7, st = q.cs.w, v = q.pv.w; bool first = u.n.w == 1u;
	vec3 raw = mix(old_[i].ep.xyz, q.ep.xyz, u.a.x); raw = dot(raw, raw) < 1e-12 ? q.ep.xyz : normalize(raw); if (first) { p.f = vec4(raw, 0.0); p.m = vec4(0.0, v, 0.0, 0.0); p.g = vec4(1.0, 0.3, q.ep.w, v); p.l = vec4(-1.0, 0.0, 0.0, 0.0); }
	// the heading follows softly: nothing twitches
	vec3 pf = p.f.xyz, f = pf; float ang = acos(clamp(dot(pf, raw), -1.0, 1.0)); if (ang > 1e-3) { float stp = min(ang * u.k.x, (u.t.x + 3.0 * st) * dt); vec3 ax = cross(pf, raw); f = length(ax) > 1e-6 ? normalize(turn_about(pf, normalize(ax), stp)) : pf; }
	float yi = p.m.x; if (dt > 0.0 && dot(pf.xz, pf.xz) > 1e-8 && dot(f.xz, f.xz) > 1e-8) yi = clamp(atan(pf.z * f.x - pf.x * f.z, pf.x * f.x + pf.z * f.z) / dt, -u.t.y, u.t.y);
	p.m.x += (yi - p.m.x) * u.k.y; float gain = (v - p.m.y) * u.k.z / max(dt, 1e-4); p.m.y += (v - p.m.y) * u.k.z; float vv = p.m.y, yaw = p.m.x;
	vec4 wander = sin(t * kd.w + kd.ph); float own = u.t.z, curl = own * 0.35 * wander.x, lean = own * 0.12 * wander.y, off_y = own * 0.26 * wander.z, off_p = own * 0.10 * wander.w;
	float bank = clamp(yaw * u.t.w, -u.b.x, u.b.x) + lean + (yaw >= 0.0 ? 1.05 : -1.05) * st; p.f = vec4(f, p.f.w + (bank - p.f.w) * (st > 0.2 ? u.k2.x : u.k.w));
	p.m.z = clamp(-yaw / max(vv, u.b.y) * u.b.z + curl, -u.b.w, u.b.w); p.m.w += (p.m.z - p.m.w) * min(dt * max(vv, 0.6) / 0.3, 1.0);
	// the tail works for what the water takes and the speed it gains (gait.gd far)
	float push = gain + DRAG * vv * abs(vv); p.g.x += (min(sqrt(max(push, 0.0) / EASY), 2.2) - p.g.x) * u.k2.y; float need = p.g.x, share = mix(mix(u.s.x, u.s.y, smoothstep(u.s.z, u.s.w, vv)), 1.0, min(2.0 * st, 1.0));
	p.g.y += (clamp(need * share * u.h.y * (1.0 + 0.5 * st), u.h.w, u.h.z) - p.g.y) * u.k2.z; float ta = p.g.y, U = clamp(max(vv, need * u.h2.w), u.h3.x, 6.0), fb = u.h2.y * (u.h2.z + U) / (u.h2.z + u.h2.w) * u.h.x * clamp(0.35 + 0.65 * need, 0.35, 1.15);
	p.g.z = mod(p.g.z + TAU * mix(u.h2.x, fb, smoothstep(u.h.w, u.h.w + 0.25, ta)) * kd.a.y * dt, TAU); p.g.w = U;

	vec3 x = u.o.xyz + mix(q.was.xyz, q.pv.xyz, u.a.x) * u.a.w; float r = u.a.w * q.own.x * kd.a.x;
	vec3 h = turn_about(f, vec3(0, 1, 0), off_y), side = cross(vec3(0, 1, 0), h); if (dot(side, side) > 1e-8) h = turn_about(h, normalize(side), off_p);
	side = cross(vec3(0, 1, 0), h); side = length(side) < 1e-4 ? vec3(0, 0, -1) : normalize(side); vec3 up = turn_about(normalize(cross(h, side)), h, -p.f.w), z = normalize(cross(h, up));
	for (int c = 0; c < 4; c++) row[i].old[c] = row[i].now[c];
	row[i].now[0] = vec4(h.x * r, up.x * r, z.x * r, x.x); row[i].now[1] = vec4(h.y * r, up.y * r, z.y * r, x.y); row[i].now[2] = vec4(h.z * r, up.z * r, z.z * r, x.z); row[i].now[3] = vec4(p.g.z, U, p.m.z * u.b2.x, ta * kd.a.z);
	if (first) for (int c = 0; c < 4; c++) row[i].old[c] = row[i].now[c];

	bool seen = true; for (int c = 0; c < 6; c++) if (dot(u.pl[c].xyz, x) - u.pl[c].w > r + u.eye.w) seen = false;
	float d = distance(x, u.eye.xyz), px = r * u.o.w / max(d, 1e-3); int was = int(p.l.x), l = -1;
	if (seen) {      // levels here: 0 near, 1 whole, 2 its second, 3 to 5 the simple fish. One that has a level gives it up only 10 % under what won it
		atomicAdd(lev[32u + bin(px)], 1u); float hy = 1.1; int by = d < u.v.z ? 1 : d < u.v.w ? 2 : 3;
		l = px * (was == 0 ? hy : 1.0) > max(u.h3.y, uintBitsToFloat(lev[8])) ? 0 : max(by, px * (was == 0 || was == 1 ? hy : 1.0) > max(u.v.x, uintBitsToFloat(lev[9])) ? 1 : px * (was >= 0 && was <= 2 ? hy : 1.0) > max(u.v.y, uintBitsToFloat(lev[10])) ? 2 : px * (was >= 0 && was <= 3 ? hy : 1.0) > u.h3.w ? 3 : px * (was >= 0 && was <= 4 ? hy : 1.0) > LEAST_PX ? 4 : LAST);
	}
	uint at = 0u; while (l >= 0 && l <= LAST) { at = atomicAdd(lev[l], 1u); if (at < cap_of(uint(l))) break; l++; }      // (a full list hands on to the next)
	if (l > LAST) l = -1;
	p.l.x = float(l); pose[i] = p; row[i].x = vec4(float(l), float(at), px, st);
}
#endif

#ifdef STEP_CUT
void main() {      // (turn 1: a new picture begins) the biggest fish first, until a level is full
	if (pc.turn_ == 1u) { for (uint q = 0u; q < 8u; q++) lev[q] = 0u; for (uint q = 32u; q < 288u; q++) lev[q] = 0u; return; }
	uint n = 0u, room = 0u, l = 0u; room = u.cap.x; lev[8] = lev[9] = lev[10] = 0u;
	for (int b = 255; b >= 0 && l < 3u; b--) { n += lev[32 + b]; while (l < 3u && n > room) { lev[8u + l] = floatBitsToUint(from_bin(uint(b) + 1u)); l++; if (l < 3u) room += cap_of(l); } }
}
#endif

#ifdef STEP_LAY
void main() {
	uint i = gl_GlobalInvocationID.x, l = pc.level; bool two = (pc.surfaces & 256u) != 0u;      // (told, not asked of the buffer's length: Metal cannot be asked)
	if (pc.turn_ == 0u) { if (i == 0u) lev[16u + l] = two && mm[4u * pc.places].x == float(u.cap2.z) ? pc.places : 0u; return; }
	if (pc.turn_ == 2u) { if (i == 0u) for (uint s = 0u; s < (pc.surfaces & 255u); s++) cmd[5u * s + 1u] = min(lev[l], cap_of(l)); return; }
	if (i >= u.n.x || row[i].x.x != float(l)) return;
	uint at = uint(row[i].x.y), here = lev[16u + l], there = pc.places - here;
	for (uint c = 0u; c < 4u; c++) { mm[4u * (here + at) + c] = row[i].now[c]; if (two) mm[4u * (there + at) + c] = row[i].old[c]; }
	if (int(at) >= imageSize(heads).x) return;      // what its head, fins and tail do (fish/head_motion.gd's picture): which fish it is, how its fins lie, how its tail leans, how its rear follows a turn
	Pose p = pose[i]; Kind kd = kind[i % u.n.y]; int y = l < 5u ? int(l) : 40; float v = p.m.y, w = clamp((v - 0.4) / 1.0, 0.0, 1.0), turn = smoothstep(0.1, 0.6, abs(p.m.z)); w = w * w * (3.0 - 2.0 * w);
	vec4 fold = mix(vec4(0.12, 0.0, 0.0, 0.4), vec4(0.6, 0.22, 0.3, 0.5), w); fold = mix(fold, vec4(0.95, 0.6, 0.65, 0.35), smoothstep(3.0, 6.0, v)); fold.x += 0.3 * (0.5 - kd.a.w); fold *= 1.0 - turn; fold = mix(fold, vec4(1.0, 1.0, 1.0, 0.8), row[i].x.w);
	float s = u.a.z * mix(0.82, 1.18, fract(kd.a.y * 91.7)), fan = 0.13 * (0.65 * sin(TAU * (s / 7.3 + fract(float(i) * 0.618034))) + 0.35 * sin(TAU * (s / 2.9 + fract(float(i) * 0.381966 + 0.2))));
	float belly = max(1.0 - smoothstep(0.4, 1.4, v), 0.55 * smoothstep(0.15, 0.6, abs(p.m.z))) * (1.0 - row[i].x.w);      // (head_motion.gd belly: laid back at a cruise, out in a turn)
	imageStore(heads, ivec2(at, y + 15), vec4(0.0, 0.0, belly, 0.0)); imageStore(heads, ivec2(at, y + 10), vec4(1.0, float(i % u.n.y), 0.0, 0.0)); imageStore(heads, ivec2(at, y + 20), fold); imageStore(heads, ivec2(at, y + 25), vec4(l <= 2u ? p.m.w * u.b2.y - p.m.z * u.b2.x : 0.0, fan, 0.0, 0.0));
}
#endif

#ifdef STEP_CAST
void main() {
	uint i = gl_GlobalInvocationID.x; if (pc.turn_ == 1u) { if (i < 4u * u.cap2.w) mm[i] = vec4(0.0); if (i == 0u) lev[6] = 0u; return; }      // (a row of noughts is a fish without size)
	if (i >= u.n.x || u.her.w <= 0.0) return; vec3 d = vec3(row[i].now[0].w, row[i].now[1].w, row[i].now[2].w) - u.her.xyz;
	if (distance(d, u.sun.xyz * clamp(dot(d, u.sun.xyz), 0.0, u.sun.w)) > u.her.w) return;
	uint at = atomicAdd(lev[6], 1u); if (at < u.cap2.w) for (uint c = 0u; c < 4u; c++) mm[4u * at + c] = row[i].now[c];
}
#endif
