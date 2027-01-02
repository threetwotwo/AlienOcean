#version 450
// The fish school on the graphics chip 0.1.0 (thread "Fill the sea with huge fish schools", 2 Jan 2027). The rules are those of school_sim.gd, line for line (D1 to D12 there say why each is as it is): a change of a
// RULE there is carried over here, and tests/test_school_gpu.gd compares the two fish by fish. The passes are the Unreal era's (schools/plugin/SchoolWorld_v9: Graph, Think, Write, then Prep and Tier), the
// neighbours by a sorted grid instead of its tries. Each #define STEP_x is one pass (adapters/godot/school_gpu.gd):
//   COUNT, SUM, SUM2, SUM3, SORT    the grid: how many fish to a cell, where each cell begins, the fish in that order
//   THINK                           one fish looks round, decides, turns and swims
//   PUSH (twice), DONE              no two fish in one place, none in her; then the school's own numbers (its box, how many are startled)
// Not here (yet): rocks (D4) and the swept guard, food and seats (D12). Water without them: the floor is one height, the surface another.
// Units as there: body lengths from `origin`, seconds.
#if defined(STEP_SUM2)
layout(local_size_x = 1) in;
#elif defined(STEP_SUM) || defined(STEP_SUM3)
layout(local_size_x = 256) in;
#else
layout(local_size_x = 64) in;
#endif

struct Fish {
	vec4 pv;      // place, speed
	vec4 ep;      // heading, phase of its stride
	vec4 cs;      // where to it flees, how startled 0 .. 1
	vec4 tt;      // when it was startled, when it last had to flee an actor, calm 0 .. 1, hops of the wave from the cause
	vec4 own;     // its size, its own cruise, nerve, keenness
	vec4 aw;      // how aware it is of each of the first four actors
	vec4 was;     // where it was a step ago; how fast it turns about up
};
struct Actor { vec4 pr; vec4 vk; vec4 ah; vec4 s0; vec4 s1; };      // place, radius; velocity, kind (0 player, 1 predator, 2 observer, 3 ride); axis, half length; sight, side line, noise, threshold; cos half field, onset, ring or parting (m), strength

layout(set = 0, binding = 0, std140) uniform Now {
	uvec4 n;          // fish, cells - 1, k, far glimpses
	uvec4 n2;         // step number, actors, seed, test numbers given (1)
	uvec4 n3;         // leaders, journey places (0 = none), burst_hops + 1 (0 = all), flags: 1 senses, 2 lead path, 4 band_fit, 8 floor, 16 surface
	vec4 a;           // t, dt, light, bl
	vec4 b;           // cos half field, d0 (breathing in it), search_R, cell
	vec4 c;           // g_att, la, g_ali, lal
	vec4 d;           // eps, k_speed, alert_T, alert_ali
	vec4 e;           // g_far, alert_far, d0_scared_k, overlap
	vec4 f;           // startle_k, k_turn, tau_v, flee_tau
	vec4 g;           // wmax, burst_v, burst_turn (rad/s), vmin x v0
	vec4 h;           // v0, calm_T, turn noise (whole), pitch_max
	vec4 i_;          // depth_lo, depth_hi, surface_clear, R_home
	vec4 j;           // home, floor (BL)
	vec4 k;           // flow, surface (BL)
	vec4 l;           // pred_R, fid, calm_push, keep_out
	vec4 m;           // rush_speed, rush_ttc, touch_R, flee_v
	vec4 o;           // curious, calm_diver_v (m/s), curious r0, r1 (m)
	vec4 p;           // curious ring (m), origin y (m), together, pace
	vec4 q;           // journey: up, down (s), rate (rad/s), keeps
	vec4 r;           // where the leaders head for, lead_ahead
	vec4 s;           // g_lead, on_way, -, -
} u;

layout(set = 0, binding = 1, std430) restrict readonly buffer A { Fish was_[]; };
layout(set = 0, binding = 2, std430) restrict buffer B { Fish fish[]; };
layout(set = 0, binding = 3, std430) restrict buffer G { uint cell[]; };      // [0 .. H]: where each cell begins; [H+1 .. 2H+1]: how many are in it, counted down as they are laid
layout(set = 0, binding = 4, std430) restrict buffer S0 { vec4 sp[]; };      // in the grid's order: place, which fish (bits); then heading, size
layout(set = 0, binding = 5, std430) restrict buffer W { vec4 go_[]; };      // [0 .. N): where it swims to, pushed (0/1); [N .. 2N): after the first push
layout(set = 0, binding = 6, std430) restrict buffer C { uint near_[]; };    // the close ones of each fish (CLOSE + 1 each: how many, then who)
layout(set = 0, binding = 7, std430) restrict buffer T { uint sum[]; };      // the school's own numbers, see DONE
layout(set = 0, binding = 8, std430) restrict readonly buffer P { Actor actor[]; };
layout(set = 0, binding = 9, std430) restrict readonly buffer J { vec4 jr[]; };      // the journey's clock: speed, up (s; below 0 = the kind's), turn (rad/s), rise (BL/s)
layout(set = 0, binding = 10, std430) restrict readonly buffer R { float given[]; };      // (test) the numbers the other one drew: far glimpses, cascade, noise
layout(push_constant, std430) uniform Push { uint turn_; uint pad0; uint pad1; uint pad2; } pc;

const uint CLOSE = 12u; const uint KMAX = 12u;
const float LAT = 2.0 / 30.0, REFR = 3.0, AGITATED = 0.45, BIG = 1e9, TAU = 6.28318530718;
const float ALERT = 0.55, STARTLE_AWARE = 0.5;

uint pcg(inout uint h) { h = h * 747796405u + 2891336453u; uint w = ((h >> ((h >> 28u) + 4u)) ^ h) * 277803737u; return (w >> 22u) ^ w; }
float uni(inout uint h) { return float(pcg(h) >> 8u) * 5.9604644775390625e-8; }
float norm_(inout uint h) { float a = uni(h), b = uni(h); return sqrt(-2.0 * log(1.0 - a)) * cos(TAU * b); }
ivec3 key(vec3 x) { return ivec3(floor(x / u.b.w)); }
uint slot(ivec3 c) { uvec3 q = uvec3(c); uint h = q.x * 73856093u ^ q.y * 19349663u ^ q.z * 83492791u; h ^= h >> 15u; h *= 2246822519u; h ^= h >> 13u; return h & u.n.y; }
vec3 unit(vec3 v) { float l = length(v); return l > 1e-12 ? v / l : vec3(0.0); }

#ifdef STEP_COUNT
void main() {      // (turn_ 1: wipe the counters first, 64 at a time)
	uint i = gl_GlobalInvocationID.x;
	if (pc.turn_ == 1u) { if (i < 2u * (u.n.y + 2u)) cell[i] = 0u; return; }
	if (i < u.n.x) atomicAdd(cell[u.n.y + 2u + slot(key(was_[i].pv.xyz))], 1u);
}
#endif

// where each cell begins: blocks of 256 summed by themselves, then the blocks, then both together (up to 65,536 cells)
#ifdef STEP_SUM
shared uint x[256];
void main() {
	uint l = gl_LocalInvocationID.x, at = gl_WorkGroupID.x * 256u + l; x[l] = at <= u.n.y ? cell[u.n.y + 2u + at] : 0u; barrier();
	for (uint d = 1u; d < 256u; d <<= 1u) { uint v = l >= d ? x[l - d] : 0u; barrier(); x[l] += v; barrier(); }
	if (at <= u.n.y) cell[at + 1u] = x[l];      // (up to and with this cell)
}
#endif
#ifdef STEP_SUM2
void main() {      // the last of each block becomes the sum of all up to it
	uint blocks = (u.n.y + 1u) / 256u, all = 0u;
	for (uint b = 0u; b < blocks; b++) { uint e = b * 256u + 256u; all += cell[e]; go_[b] = vec4(uintBitsToFloat(all)); }
}
#endif
#ifdef STEP_SUM3
void main() {
	uint b = gl_WorkGroupID.x; if (b == 0u) return; uint at = b * 256u + gl_LocalInvocationID.x; if (at <= u.n.y) cell[at + 1u] += floatBitsToUint(go_[b - 1u].x);
}
#endif
#ifdef STEP_SORT
void main() {
	uint i = gl_GlobalInvocationID.x; if (i >= u.n.x) return; uint c = slot(key(was_[i].pv.xyz)); uint k = cell[c] + atomicAdd(cell[u.n.y + 2u + c], 0xFFFFFFFFu) - 1u;
	sp[2u * k] = vec4(was_[i].pv.xyz, uintBitsToFloat(i)); sp[2u * k + 1u] = vec4(was_[i].ep.xyz, was_[i].own.x);
}
#endif

#ifdef STEP_THINK
vec3 nearest(Actor a, vec3 q) { return a.ah.w <= 0.0 ? a.pr.xyz : a.pr.xyz + a.ah.xyz * clamp(dot(q - a.pr.xyz, a.ah.xyz), -a.ah.w, a.ah.w); }
float aware(float aw, Actor a, vec3 fwd, vec3 off, float dt) {      // fish_senses.gd update_fast (0.119: FOLLOW, who has seen her keeps an eye on her)
	float d = length(off), to = 0.0, rate = 0.0;
	if (a.s0.x > 0.0 && (d < 1e-4 || dot(fwd, off / max(d, 1e-9)) >= a.s1.x - 0.119 * smoothstep(0.05, 0.25, aw))) { float s = d >= 1e-4 ? clamp((a.s0.x - d) / (0.25 * a.s0.x), 0.0, 1.0) : 1.0; if (s > to) { to = s; rate = 6.0; } }
	if (a.s0.y > 0.0) { float s = clamp((a.s0.y - d) / (0.3 * a.s0.y), 0.0, 1.0); if (s > to) { to = s; rate = 8.0; } }
	if (a.s0.z > 0.0) { float s = min(clamp((a.s0.z - 20.0 * log(max(d, 1.0)) / log(10.0) - a.s0.w) / 20.0, 0.0, 1.0), ALERT); if (s > to) { to = s; rate = 4.0; } }
	if (to > aw) return to + (aw - to) * exp(-rate * dt);
	float less = aw * exp(-dt / 4.0); return to < less ? less : to;
}
void main() {
	uint i = gl_GlobalInvocationID.x, N = u.n.x; if (i >= N) return;
	Fish me = was_[i]; vec3 xi = me.pv.xyz, ei = me.ep.xyz; float vi = me.pv.w, t = u.a.x, dt = u.a.y, light = u.a.z, bl = u.a.w; int kk = int(u.n.z);
	float aT = u.d.z, al = aT > 0.0 ? clamp(1.0 - (t - max(me.tt.x, me.tt.y)) / aT, 0.0, 1.0) : 0.0;
	uint rnd = (i * 2654435761u) ^ (u.n2.x * 1597334677u) ^ (u.n2.z * 3812015801u); pcg(rnd); pcg(rnd); uint nf = u.n.w; uint g1 = N * nf, g2 = g1 + N * uint(kk);

	// the k nearest it sees, and all that are close
	float dk[KMAX]; uint idx[KMAX]; vec3 ek[KMAX], xk[KMAX]; float wk[KMAX]; int cnt = 0; float cd[CLOSE]; uint cj[CLOSE]; int c = 0;
	float R = u.b.z, cs = u.b.w, cosf = u.b.x, ovl2 = 2.0 * u.e.w; ivec3 kc = key(xi); int rmax = int(ceil(R / cs));
	for (int r = 0; r <= rmax; r++) {
		for (int gx = -r; gx <= r; gx++) for (int gy = -r; gy <= r; gy++) for (int gz = -r; gz <= r; gz += (abs(gx) == r || abs(gy) == r || r == 0) ? 1 : 2 * r) {
			ivec3 at = kc + ivec3(gx, gy, gz); uint s = slot(at);
			for (uint q = cell[s]; q < cell[s + 1u]; q++) {
				vec4 o = sp[2u * q]; uint j = floatBitsToUint(o.w); if (j == i || key(o.xyz) != at) continue;      // (two cells may share a slot)
				vec3 rv = o.xyz - xi; float d = length(rv);
				if (d < ovl2 && (c < int(CLOSE) || d < cd[CLOSE - 1u])) { int z = min(c, int(CLOSE) - 1); while (z > 0 && cd[z - 1] > d) { cd[z] = cd[z - 1]; cj[z] = cj[z - 1]; z--; } cd[z] = d; cj[z] = j; if (c < int(CLOSE)) c++; }
				if (d > R || (cnt == kk && d >= dk[kk - 1]) || dot(ei, rv) < cosf * d) continue;      // (blind straight behind)
				int z = min(cnt, kk - 1); while (z > 0 && dk[z - 1] > d) { dk[z] = dk[z - 1]; idx[z] = idx[z - 1]; ek[z] = ek[z - 1]; xk[z] = xk[z - 1]; wk[z] = wk[z - 1]; z--; }
				vec4 oe = sp[2u * q + 1u]; dk[z] = d; idx[z] = j; ek[z] = oe.xyz; xk[z] = rv; wk[z] = oe.w; if (cnt < kk) cnt++;
			}
		}
		if (cnt == kk && dk[kk - 1] <= float(r) * cs) break;
	}
	near_[i * (CLOSE + 1u)] = uint(c); for (int z = 0; z < c; z++) near_[i * (CLOSE + 1u) + 1u + uint(z)] = cj[z];

	float wsum = 0.0; for (int q = 0; q < cnt; q++) { float l = wk[q] / max(dk[q], 0.3); wk[q] = l * l; wsum += wk[q]; } wsum = max(wsum, 1e-9);
	vec3 Sv = vec3(0.0); float ali = u.c.z * (1.0 + u.d.w * al), d0 = u.b.y * mix(u.e.z, 1.0, me.tt.z);
	for (int q = 0; q < cnt; q++) {
		float d = dk[q]; vec3 rh = xk[q] / max(d, 1e-9); float cv = dot(ei, rh), dla = d / u.c.y, fa = u.c.x * (d - d0) / (1.0 + dla * dla) * (1.0 + u.d.x * cv); if (d < d0) fa *= 3.0;
		float dll = d / u.c.w, fl = ali * (d + 0.3) * exp(-dll * dll) * 0.5 * (1.0 + cv); Sv += (rh * fa + (ek[q] - ei * dot(ek[q], ei)) * fl) * (wk[q] / wsum * (d < 1.0 ? 1.0 : light));
	}
	if (nf > 0u) {      // a few far ones, by chance: they bring a parted school together again
		vec3 acc = vec3(0.0);
		for (uint q = 0u; q < nf; q++) {
			uint j = u.n2.w == 1u ? uint(given[i * nf + q]) : min(uint(uni(rnd) * float(N)), N - 1u); vec3 fr = was_[j].pv.xyz - xi; float fd = length(fr); vec3 fu = fr / max(fd, 1e-9);
			if (j == i || fd <= 3.0 || dot(ei, fu) < cosf) continue; acc += fu * (1.0 - exp(-(fd - 3.0) / 5.0));
		}
		Sv += acc * (u.e.x * (1.0 + u.e.y * al) * light / float(nf));
	}
	float par = dot(Sv, ei), dvv = u.d.y * par; vec3 Si = Sv - ei * par; bool trig = false; float hop = 1e6; vec3 cdir = me.cs.xyz; bool refr = t - me.tt.x > REFR;
	// the startle wave: a neighbour's start, seen after the eye's delay
	bool hit = false; float hmin = 1e6; vec3 away = vec3(0.0);
	for (int q = 0; q < cnt; q++) {
		vec4 tj = was_[idx[q]].tt; float age = t - tj.x; if (age < LAT - dt * 0.5 || age >= LAT + dt * 0.5) continue;
		int rank = 1; for (int z = 0; z < cnt; z++) if (wk[z] > wk[q]) rank++;
		float pr = 1.0 / (1.0 + exp(-0.302 + 1.421 * log(max(dk[q], 0.3)) + 0.126 * float(rank))) * light * u.f.x, cu = u.n2.w == 1u ? given[g1 + i * uint(kk) + uint(q)] : uni(rnd);
		if (cu < pr) { hit = true; hmin = min(hmin, tj.w); away -= xk[q] / max(dk[q], 1e-9); }
	}
	if (hit && refr) { trig = true; hop = min(hmin + 1.0, 1e6); cdir = length(away) > 1e-9 ? normalize(away) : ei; }

	bool lead = (u.n3.w & 2u) != 0u; float lk = 1.0, over_home = 0.0, homeward = 0.0, obs = 0.0; bool senses = (u.n3.w & 1u) != 0u; uint na = u.n2.y;
	// off the floor and the surface
	float y = xi.y, zlo = -BIG, zhi = BIG, mg = 2.0; bool fitted = false, fl_ = (u.n3.w & 8u) != 0u, su = (u.n3.w & 16u) != 0u;
	if (fl_) {
		zlo = u.j.w + u.i_.x; zhi = u.j.w + u.i_.y; float col = u.k.w - u.j.w, both = u.i_.x + u.i_.z;
		if ((u.n3.w & 4u) != 0u && su && both > 0.45 * col && col > 0.0) { float k = 0.45 * col / both; zlo = u.j.w + u.i_.x * k; zhi = min(zhi, u.k.w - u.i_.z * k); mg = clamp(0.25 * (zhi - zlo), 0.25, 2.0); fitted = true; }
	}
	if (!fitted && su) zhi = min(zhi, u.k.w - u.i_.z);
	Si.y += 1.5 * (max((zlo + mg - y) / mg, 0.0) - max((y - (zhi - mg)) / mg, 0.0)) - 0.8 * ei.y;
	for (uint a = 0u; a < na; a++) if (actor[a].vk.w == 2.0) { float s = clamp((66.0 - distance(xi, actor[a].pr.xyz) * bl) / 40.0, 0.0, 1.0); obs = max(obs, s * s * (3.0 - 2.0 * s) * actor[a].s1.w * (senses ? smoothstep(0.2, 0.6, me.aw[min(a, 3u)]) : 1.0)); }
	if (u.i_.w > 0.0 && obs < 0.99) {
		vec3 hv = u.j.xyz - xi; hv.y *= 0.3; float dh = length(hv.xz); vec3 pull = unit(hv) * clamp((dh - u.i_.w) / u.i_.w, 0.0, 3.0) * (1.0 - 0.92 * obs); Si += (pull - ei * dot(pull, ei)) * 0.9;
		if (u.n3.y > 0u) over_home = clamp((dh - u.i_.w) / u.i_.w, 0.0, 1.0) * (1.0 - obs); if (over_home > 0.0 && dot(ei, hv) < 0.0) homeward = over_home * (cross(ei, hv).y > 0.0 ? 1.0 : -1.0);
	}
	if (lead && i < u.n3.x) { vec3 lv = u.r.xyz - xi; float ld = length(lv); if (ld > 1e-6) { vec3 f = lv / ld * u.s.x; Si += f - ei * dot(f, ei); lk = clamp(ld / u.r.w, 0.7, 1.25); } }

	// whom it meets: the girl, a hunter, one who watches, a ridden giant
	bool direct = false; vec3 flee = vec3(0.0); float flee_v = 0.0, v0i = me.own.y, nerve = me.own.z;
	for (uint a = 0u; a < na; a++) {
		if (actor[a].vk.w == 4.0) continue;      // ("clear": a place nobody swims into, and nobody to react to. As one more diver, the line from the camera to her had the school close up round her)
		Actor ac = actor[a]; vec3 ap = nearest(ac, xi); float rf = 1.0, aw = 1.0; int kind = int(ac.vk.w);
		if (senses && a < 4u) {
			vec3 off = (ap - xi) * bl; aw = aware(me.aw[a], ac, ei, off, dt); me.aw[a] = aw; rf = smoothstep(0.2, 0.6, aw);
			if (ac.s1.y > 0.0 && ac.s0.z - 20.0 * log(max(length(off), 1.0)) / log(10.0) >= ac.s0.w + 30.0) { direct = true; flee = length(off) > 1e-6 ? -normalize(off) : -ei; }
			if (rf <= 0.0) continue;
		}
		vec3 av = ac.vk.xyz, pv = xi - ap; float dp = length(pv), ra = ac.pr.w, d_m = dp * bl, sp_m = length(av) * bl, R_ = kind == 1 ? u.l.x * nerve : u.l.y * nerve + ra; vec3 acc = vec3(0.0), off_m = pv * bl;
		float ay = ac.pr.y * bl - xi.y * bl;      // (how much higher it is, m)
		if (kind == 2) {
			float ring = ac.s1.z * (0.72 + float((i * 19u) % 7u) * 0.08), hl = max(length(off_m.xz), 1e-6); vec3 hz = vec3(off_m.x, 0.0, off_m.z), tang = vec3(-hz.z, 0.0, hz.x) / hl; float bob = sin(t * 0.44 + float(i) * 0.65) * 1.55;
			acc = (hz / hl * (ring - hl) * 0.92 + (tang * 1.55 - ei * vi * bl) * 0.68) * obs; acc.y += (ay + bob) * 0.85 * obs;
		} else if (kind == 3) {
			if (d_m >= ac.s1.z && d_m < 14.5) { acc = (av * bl - ei * vi * bl) * 0.38 + off_m / d_m * clamp((7.0 - d_m) * 0.14, -0.35, 0.35); acc.y = (ay + 0.35) * 0.28; }
		} else if (kind == 0 && u.o.x > 0.0 && sp_m < u.o.y && t - max(me.tt.x, me.tt.y) > aT * 0.7) {
			if (d_m > u.o.z * nerve && d_m < u.o.w) { float hl = max(length(off_m.xz), 1e-6); vec3 hz = vec3(off_m.x, 0.0, off_m.z), tang = vec3(-hz.z, 0.0, hz.x) / hl; acc = (tang * 1.05 + hz / hl * ((u.p.x * nerve - hl) * 0.28)) * u.o.x * me.own.w; acc.y = (ay + 0.25) * 0.25 * u.o.x * me.own.w; }
		}
		if (acc != vec3(0.0)) { vec3 ab = acc * rf / bl; float apar = dot(ab, ei); if (kind != 2 && kind != 3 && apar > 0.0) apar *= clamp((1.2 * v0i - vi) / (0.2 * v0i), 0.0, 1.0); Si += (ab - ei * apar) / max(vi * u.f.y, 0.3); dvv += apar; }
		if (kind == 2 || dp >= R_) continue;
		vec3 ph = length(av) > 1e-6 ? normalize(av) : -unit(pv), side = pv - ph * dot(pv, ph); if (length(side) <= 1e-6) { side = cross(ei, vec3(0, 1, 0)); side -= pv * (dot(side, pv) / max(dot(pv, pv), 1e-12)); }
		side = length(side) > 1e-6 ? normalize(side) : vec3(0.0); vec3 fv = unit(unit(pv) * 0.6 + side * 0.8), F; float gain = 1.0 - dp / R_, closing = max(dot(av, pv / max(dp, 1e-6)), 0.0);
		if (kind == 1) { F = fv * (6.0 * gain * rf); if (dp < 0.6 * R_ && aw >= STARTLE_AWARE) { direct = true; flee = fv; } }
		else {
			F = fv * (u.l.z * gain * (1.0 + closing / max(u.h.x, 0.1)) * rf); float ttc = (dp - ra) / max(closing, 1e-6); vec3 rv = av - ei * vi; float rr = dot(rv, rv); bool course = false;
			if (rr > 1e-4) { float tc = dot(pv, rv) / rr, miss = length(rv * tc - pv); course = tc > 0.0 && tc < max(2.5, 1.2 * R_ / sqrt(rr)) && miss < ra + ac.ah.w * 0.5 + 0.3; }
			if (kind != 3 && aw >= STARTLE_AWARE && ((closing > u.m.x && (ttc < u.m.y || course)) || (dp < ra + u.m.z && closing > 0.0))) { direct = true; flee = fv; }
		}
		Si += F - ei * dot(F, ei); dvv += u.d.y * dot(F, ei); float fu = gain * (1.0 + closing / max(u.h.x, 0.1)) * rf; flee_v = max(flee_v, min(u.m.w * fu, u.m.w)); if (fu > 0.5) me.tt.y = t;
	}
	if (direct && refr && !trig) { trig = true; hop = 0.0; cdir = flee; }
	int bh = int(u.n3.z) - 1; float lvl = 0.0;
	if (trig) { me.tt.x = t; me.tt.z = 0.0; me.tt.w = hop; lvl = (bh < 0 || hop <= float(bh)) ? 1.0 : AGITATED; }
	float s = max(me.cs.w * exp(-dt / 0.25), lvl); me.tt.z = min(me.tt.z + dt / u.h.y, 1.0); bool burst = s > 0.5, agit = !burst && s > 0.2 && bh >= 0 && me.tt.w > float(bh);
	if (burst || agit) { vec3 cd_ = cdir * (burst ? 6.0 : 2.0); Si += cd_ - ei * dot(cd_, ei); }
	// what it does of its own accord while nothing frightens it (journey.gd; the kind's clock runs on the processor)
	bool own = u.n3.y > 0u && s <= 0.2 && flee_v <= v0i; float wary = float(sum[14]) * 1e-6, ease = mix(me.tt.z, wary, u.p.z), rises = 0.0, stays = 0.0, yaw = 0.0; vec4 jo = u.n3.y > 0u ? jr[i % u.n3.y] : vec4(0.0);
	if (own) {
		float pull = cross(ei, Si).y; yaw = jo.z; if (yaw * pull < 0.0) yaw *= max(1.0 - 2.0 * abs(pull), 0.0); if (homeward != 0.0) yaw = mix(yaw, sign(homeward) * 0.6 * u.q.z, min(2.0 * abs(homeward), 1.0));
		rises = jo.w; stays = u.q.w; if (fl_) rises = max(rises, clamp((0.4 - (y - u.j.w)) / 0.28, 0.0, 0.8));
	}
	Si -= ei * dot(Si, ei); float w = min(length(Si) * u.f.y, burst ? u.g.z : u.g.x), ang = w * dt; vec3 en = length(Si) > 1e-12 ? normalize(ei * cos(ang) + normalize(Si) * sin(ang)) : ei;
	if (own && yaw != 0.0) { float a = yaw * u.s.y * ease * dt, ca = cos(a), sa = sin(a); en = vec3(ca * en.x + sa * en.z, en.y, ca * en.z - sa * en.x); }
	if (own && abs(vi) < 0.35) en.y *= 1.0 - min(4.0 * dt * (1.0 - abs(vi) / 0.35), 1.0);
	vec3 nz = u.n2.w == 1u ? vec3(given[g2 + 3u * i], given[g2 + 3u * i + 1u], given[g2 + 3u * i + 2u]) : vec3(norm_(rnd), norm_(rnd), norm_(rnd)); nz *= vec3(1.0, 0.35, 1.0) * u.h.z; nz -= en * dot(nz, en); en = normalize(en + nz);
	if (abs(en.y) > sin(u.h.w)) { vec2 hz = length(en.xz) < 1e-6 ? ei.xz : en.xz; hz = normalize(hz) * cos(u.h.w); en = vec3(hz.x, sign(en.y) * sin(u.h.w), hz.y); }
	me.was = vec4(xi, atan(cross(ei, en).y, dot(ei, en)) / dt); me.ep.xyz = en;
	float vt = burst ? u.g.y : max(v0i * (agit ? 1.35 : 1.0) * lk, flee_v), v;
	if (own && !agit) { float jv = jo.x * u.p.w, tau = jo.x > vi ? (jo.y > 0.0 ? jo.y : u.q.x) : u.q.y; vt = mix(max(jv, 1.0), jv, ease) * v0i * lk; dvv += (vt - vi) / max(tau, dt); float least = min(vt, u.g.w); if (vi < least) least = vi + (least - vi) * min(dt / max(vi < 0.0 ? min(tau, 0.1) : tau, dt), 1.0); v = clamp(vi + dvv * dt, least, u.g.y + 2.0); }      // (school_sim.gd: out of a hang or of backing it comes at its own pace; 0.1 is its HALT)
	else { dvv += (vt - vi) / (burst ? 0.12 : flee_v <= v0i ? u.f.z : u.f.w); v = clamp(vi + dvv * dt, u.g.w, u.g.y + 2.0); }
	me.pv.w = v; me.cs = vec4(cdir, s); me.ep.w = mod(me.ep.w + TAU * (4.0 * v / me.own.x + 4.0) / 3.0 * dt, TAU);
	fish[i] = me; go_[i] = vec4(xi + (en * v + u.k.xyz * (1.0 - stays)) * dt + vec3(0.0, rises * dt, 0.0), 0.0);
}
#endif

#ifdef STEP_PUSH
void main() {      // turn_ 0: from where they swim to; 1: from there once more, to the place itself
	uint i = gl_GlobalInvocationID.x, N = u.n.x; if (i >= N) return; uint from = pc.turn_ * N; vec3 x = go_[from + i].xyz, d = vec3(0.0); float o = u.e.w;
	for (uint q = 0u; q < near_[i * (CLOSE + 1u)]; q++) { vec3 a = x - go_[from + near_[i * (CLOSE + 1u) + 1u + q]].xyz; float l = length(a); if (l < o && l > 1e-9) d += a / l * ((o - l) * 0.5); }
	float l = length(d); if (l > 0.5 * o) d *= 0.5 * o / l; x += d; if (pc.turn_ == 0u) { go_[N + i] = vec4(x, 0.0); return; }
	for (uint a = 0u; a < u.n2.y; a++) if (actor[a].vk.w != 1.0) {      // (nobody in her)
		vec3 c = actor[a].ah.w <= 0.0 ? actor[a].pr.xyz : actor[a].pr.xyz + actor[a].ah.xyz * clamp(dot(x - actor[a].pr.xyz, actor[a].ah.xyz), -actor[a].ah.w, actor[a].ah.w), v = x - c; float r = length(v), k = actor[a].pr.w + u.l.w; if (r < k && r > 1e-6) x = c + v / r * k;
	}
	fish[i].pv.xyz = x;
}
#endif

// the school's own numbers, in whole numbers so that all can add to them: [0..2] sum of headings x 1024 (signed), [3..5] its least corner, [6..8] its greatest (BL x 64, + 2^30), [9] sum of speeds x 256, [10] bursting, [11] startled, [12] in two places at once (not a number), [14] the least calm x 1e6
#ifdef STEP_DONE
void main() {
	uint i = gl_GlobalInvocationID.x; if (pc.turn_ == 1u) { if (i == 0u) { for (uint q = 0u; q < 16u; q++) sum[q] = 0u; for (uint q = 3u; q < 6u; q++) sum[q] = 0xFFFFFFFFu; sum[14] = 1000000u; } return; }
	if (i >= u.n.x) return; Fish f = fish[i];
	if (any(isnan(f.pv)) || any(isnan(f.ep)) || any(greaterThan(abs(f.pv.xyz), vec3(1e5)))) { atomicAdd(sum[12], 1u); f.pv = vec4(u.j.xyz, 0.0); f.ep = vec4(1.0, 0.0, 0.0, 0.0); fish[i].pv = f.pv; fish[i].ep = f.ep; }
	for (uint q = 0u; q < 3u; q++) { atomicAdd(sum[q], uint(int(round(f.ep[q] * 1024.0)))); uint x = uint(int(f.pv[q] * 64.0) + 1073741824); atomicMin(sum[3u + q], x); atomicMax(sum[6u + q], x); }
	atomicAdd(sum[9], uint(f.pv.w * 256.0 + 0.5)); if (f.cs.w > 0.5) atomicAdd(sum[10], 1u); if (f.cs.w > 0.2) atomicAdd(sum[11], 1u); atomicMin(sum[14], uint(round(f.tt.z * 1e6)));
}
#endif
