// Ribbon leaf 0.5.0 (thread "Rebuild the seagrass", 22 Dec 2026): where a leaf of tape seagrass is. One place for its curve, the water's
// push, what it lies against and what swims through it, used by what draws it (look/ribbon_grass.gdshader) and by what shades the sand under
// it (look/ribbon_shade.gdshader). The includer brings look/water_sway.gdshaderinc first. CPU copy for the checks: GrassField.leaf_curve
// (tests/test_grass_jitter.gd holds the two together, tests/test_grass_clip.gd lays it against the lagoon's rocks).
// One instance a leaf (adapters/godot/grass_field.gd leaf_frame), no matrix: basis x = (width, rise of the sand toward x, toward z), basis y =
// (wall x, length, wall z), basis z = (slope of the bed's top x, 0, z). COLOR = the lean of its foot (xy) and of its tip (zw), a turn from
// upright in radians toward world x and z; INSTANCE_CUSTOM = phase, age 0..1, canopy height (m), tone.
// The wall (adapters/godot/leaf_room.gd): the way to the rock or coral beside the leaf, its length = 1 + the furthest the tip may lean that way (rad).
// Mesh: UV = across, height share; UV2 = width share, how far short of the end in leaf widths (the rows that round the tip, so a short
// leaf and a long one end in the same half circle).
#define MOVERS 64
uniform vec4 mover_a[MOVERS];         // what moves through the meadow, as round cones: the front end (world), its radius (m; 0 = unused)
uniform vec4 mover_b[MOVERS];         // the back end, its radius
uniform vec4 mover_c[MOVERS];         // x, y: how long ago it was at the two ends (0 = now .. 1 = the leaves are at rest again); z = how much it counts (0..1), minus = its wake, plus = its body, which no leaf may be inside; w = half its whole length (m)
uniform vec2 mover_run[MOVERS];       // the way it goes (0..1 long), or lies when it stands still
uniform vec4 mover_bound = vec4(0.0, -1e6, 0.0, 0.0);
uniform int movers = 0;
uniform float thin_start = 6.0;       // m: beyond this fewer, wider leaves
uniform float thin_end = 26.0;
uniform float thin_min = 0.125;        // the share of leaves left at thin_end
uniform float thin_pow = 0.0;         // above 0 (the big outer beds, adapters/godot/meadow_beds.gd): (thin_start / distance) ^ this instead, so there are as many leaves on the same piece of screen however far off; a lens that looks closer brings them nearer
uniform float edge_share = 0.35;      // a leaf is a shallow channel, not a sheet: seen edge-on it still shows this share of its width
uniform float min_px = 1.5;           // no leaf is drawn thinner than this many pixels, also seen edge-on
uniform float foot_share = 0.14;       // the share of its lean a leaf already has where it leaves the sand
uniform float twist = 0.85;           // rad: how far a leaf turns about itself, root to tip (each its own share)
uniform float stiff_lo = 0.6;         // s: the foot's answer to the water
uniform float push_soft = 0.32;       // m: how far off the leaves already make way for what swims by
uniform float skin_soft = 0.08;       // m: how far off its skin a leaf begins to bend round it
uniform float bend_m = 0.08;          // m: the stretch of a leaf that is lifted off a body together, so it bends round it and never turns a corner

// how far the water turns a leaf (rad per m the water moved): a short leaf is stiff for its length and hardly turns, a long one is held only by
// how much it wants to float, and turns the same however long it is.
float give(float L) { return 2.4 * L * L / (L * L + 0.2); }

float ribbon_h(mat4 mm, vec2 uv, vec2 uv2) { return uv.y - uv2.y * min(mm[0].x / mm[1].y, 0.12); }
float hash11(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float rank_of(float phase) { return fract(phase * (61.8034 / 6.28318530718)); }   // GrassField.rank (same sum)
vec3 dir_of(vec2 b) { float m = length(b); return vec3(m > 1e-5 ? b.x * sin(m) / m : 0.0, cos(m), m > 1e-5 ? b.y * sin(m) / m : 0.0); }
vec2 soft_cap(vec2 b, float a, float c) { float m = length(b); return m > a ? b * ((a + (c - a) * tanh((m - a) / (c - a))) / m) : b; }

// the water's push on this leaf: how far a quick and a slow part of it have been carried (m)
void sway2(vec2 at, float ago, float t0, float t1, out vec2 d0, out vec2 d1) {   // ago: sway_ago(TIME)
	d0 = sway_mean * t0; d1 = sway_mean * t1;
	float a0 = 1.0 / (t0 * t0), a1 = 1.0 / (t1 * t1);
	for (int i = 0; i < SWAY_WAVES; i++) {
		float w = sway_k[i].z, th = dot(sway_k[i].xy, at) + sway_k[i].w - w * ago, c = cos(th), s = sin(th), w2 = w * w;
		d0 += sway_u[i].xy * ((c / t0 - w * s) / (a0 + w2));
		d1 += sway_u[i].xy * ((c / t1 - w * s) / (a1 + w2));
	}
}

struct Pose { vec2 foot; vec2 tip; vec2 d0; vec2 d1; vec2 push; vec2 wall; float L; };   // push: how far what swims by turns its tip (rad)

vec2 lean(float h, Pose q) {   // the turn from upright at height share h, as a vector (rad)
	float s = mix(foot_share, 1.0, h * h * h * (4.0 - 3.0 * h));     // it rises for half its length, then rolls over once; its free end is straight, as nothing pulls beyond it
	vec2 b = soft_cap(mix(q.foot, q.tip, s) + (q.d0 * (1.0 - h) + q.d1 * h) * (h * give(q.L)), 1.0, 1.5);      // a leaf floats: the water lays it level at most, its end never hangs
	b = soft_cap(b + q.push * (1.12 * h / (h + 0.12)), 1.45, 1.9);                            // what swims over it can press it lower
	float w = length(q.wall);
	if (w > 0.0) { vec2 n = q.wall / w; float over = dot(b, n) - (w - 1.0) * s; b -= n * 0.5 * (over + sqrt(over * over + 0.004)); }   // it lies against the rock, never in it
	return b;
}
vec3 curve(float h, Pose q) {   // the sum of its directions from the foot up (4-point Gauss), m
	return h * q.L * (0.173927 * (dir_of(lean(h * 0.069432, q)) + dir_of(lean(h * 0.930568, q))) + 0.326073 * (dir_of(lean(h * 0.330009, q)) + dir_of(lean(h * 0.669991, q))));
}

// how a leaf comes back after something has passed (0 = it is there now, 1 = at rest): it swings back, a little past its rest, and settles
float settle(float s) { return exp(-2.6 * s) * cos(3.9 * s) * (1.0 - s * s * s); }

// the point of a mover's axis nearest to p: xyz and how far along it (0 front .. 1 back; one shorter than a centimetre, as the wake of
// something that stands still, is all front)
vec4 nearest(vec3 a, vec3 b, vec3 p) { vec3 v = b - a; float t = clamp(dot(p - a, v) / (dot(v, v) + 1e-4), 0.0, 1.0); return vec4(a + v * t, t); }

struct Leaf { vec3 p; vec3 up; vec3 across; float y; float far; };   // place, upper face, across it, height over its foot (m), 0 near .. 1 far

Leaf ribbon_leaf(mat4 mm, vec4 leans, float ph, float h, float u, float profile, vec3 eye, mat4 proj, float vh, float time) {
	Leaf o;
	vec3 root = mm[3].xyz;
	float W = mm[0].x, L = mm[1].y; vec2 rise = mm[0].yz;
	bool ortho = proj[3][3] > 0.5;                                 // the sea floor map's and the shade map's cameras: no distance
	float dist = length(root - eye);
	o.far = ortho ? 0.0 : smoothstep(thin_start, thin_end, dist);
	float k = thin_pow > 0.0 && !ortho ? clamp(pow(thin_start * max(0.7 * abs(proj[1][1]), 1.0) / max(dist, 0.01), thin_pow), thin_min, 1.0) : mix(1.0, thin_min, o.far);
	float rank = rank_of(ph), slim = thin_pow > 0.0 ? clamp(6.0 - 5.0 * rank / k, 0.0, 1.0) : 1.0;      // the next ones to go grow narrow first (over the last fifth), so none blinks out
	float keep = thin_pow > 0.0 ? step(1e-3, slim) : step(rank, k);
	vec2 foot = leans.xy, tip = leans.zw, d0 = vec2(0.0), d1 = vec2(0.0);
	float stiff = 0.75 + 0.5 * hash11(ph * 2.71);
	if (sway_tau > 0.0) sway2(root.xz, sway_ago(time), stiff_lo / stiff, sway_tau / stiff, d0, d1);
	Pose q = Pose(foot, tip, d0, d1, vec2(0.0), mm[1].xz, L);
	bool met = keep > 0.5 && movers > 0 && length(root - mover_bound.xyz) < mover_bound.w + L;
	int near[16], bodies = 0;                                      // the bodies close enough to touch it
	if (met) {                                                     // what swims by: the whole leaf turns out of its way
		met = false; vec3 mid[3], o0 = root + vec3(0.0, 0.5 * L, 0.0); vec2 sum = vec2(0.0); float much = 1e-4;
		for (int i = 0; i < movers; i++) {
			vec4 A = mover_a[i], B = mover_b[i], C = mover_c[i];
			if (length(o0 - 0.5 * (A.xyz + B.xyz)) > C.w + 0.75 * L + push_soft) continue;
			if (C.z > 0.0 && bodies < 16) near[bodies++] = i;
			if (!met) { met = true; for (int k = 0; k < 3; k++) mid[k] = root + curve(0.4 + 0.3 * float(k), q); }
			vec2 run = mover_run[i], turn = vec2(0.0);
			for (int k = 0; k < 3; k++) {
				vec4 o_ = nearest(A.xyz, B.xyz, mid[k]); vec3 v = mid[k] - o_.xyz; float r = mix(A.w, B.w, o_.w);
				float e = clamp(1.0 - (length(v) - r) / push_soft, 0.0, 2.5);     // 0 a hand away .. 1 touching .. more inside
				vec2 side = v.xz / sqrt(dot(v.xz, v.xz) + r * r + 0.0025); side += run * (0.5 + max(-dot(side, run), 0.0)); side /= length(side) + 0.05;   // out of its way in front and to the sides, along with it under it and behind it: what passes never pushes a leaf back
				turn += side * (e * e * (3.0 - min(e, 1.5)) * 0.5 * push_soft / ((0.4 + 0.3 * float(k)) * L)) * settle(mix(C.x, C.y, o_.w));
			}
			turn *= abs(C.z); float m = length(turn); sum += turn * m; much += m;      // one body is many cones: the nearest leads, they do not add up
		}
		q.push = soft_cap(sum / much, 1.1, 1.7);
	}
	vec3 c = curve(h, q);
	vec3 t = dir_of(lean(h, q));
	vec3 way = vec3(q.push.x, -0.4, q.push.y) / (length(q.push) + 1.0);          // the way it already goes, and down: every part of a leaf leaves a body on the same side
	if (bodies > 0) {                                              // and what is left of it inside a body is laid against its skin
		float d = bend_m / L, h0 = max(h - d, 0.0), h1 = min(h + d, 1.0), sum = 1e-6; vec3 up = vec3(0.0), turn = vec3(0.0);
		for (int k = 0; k < 4; k++) {                              // what the places further down and up need, what this one needs, and then once more close to the skin: what leaves an arm may not end in the chest
			float hh = k == 0 ? h0 : (k == 1 ? h1 : h), soft = k < 3 ? skin_soft : 0.02; vec3 at = k < 2 ? curve(hh, q) : (k == 2 ? c : c + up / sum), p = at;
			for (int n = 0; n < bodies; n++) {
				int i = near[n]; vec4 o_ = nearest(mover_a[i].xyz, mover_b[i].xyz, root + p); vec3 v = root + p - o_.xyz;
				float R = mix(mover_a[i].w, mover_b[i].w, o_.w) + 0.35 * W + 0.004, m = length(v);
				if (m >= R + soft) continue;                        // it is lifted a little before it touches, so it drapes over the body in a curve
				vec3 ax = (mover_b[i].xyz - mover_a[i].xyz) / max(length(mover_b[i].xyz - mover_a[i].xyz), 1e-4), n_ = normalize(v + R * (way - ax * dot(way, ax)));
				float b = dot(v, n_), near_ = soft - min(abs(m - R), soft), T = max(m, R) + near_ * near_ / (4.0 * soft);
				p += n_ * (sqrt(b * b + T * T - m * m) - b) * mover_c[i].z * smoothstep(0.0, 0.15, hh);
			}
			vec3 off = p - at; float w = (k == 2 ? 2.0 : 1.0) * (length(off) + 1e-6);
			if (k == 3) c = p; else { up += off * w; sum += w; turn += off * (k == 0 ? -1.0 : (k == 1 ? 1.0 : 0.0)); }
		}
		t = normalize(t + turn / ((h1 - h0) * L) + vec3(0.0, 1e-4, 0.0));      // its faces turn with it
	}
	float rest = 0.02 * smoothstep(0.0, 0.2, h) + dot(rise, c.xz), dy = c.y - rest;           // a leaf that hangs that low lies on the sand, uphill as well
	c.y = rest + 0.5 * (dy + sqrt(dy * dy + 0.0025 * h * h));
	// across the leaf: level where it hangs over, so its broad side faces up; it turns about its own length a little
	vec2 bt = tip + d1 * give(L) + q.push;
	vec3 a0 = normalize(vec3(-bt.y, 0.0, bt.x) + vec3(1e-4, 0.0, 0.0));
	a0 = normalize(a0 - t * dot(a0, t));
	float tw = (hash11(ph * 5.71) - 0.5) * 2.0 * twist * (0.35 + 0.65 * h) + (hash11(ph * 3.3) - 0.5) * 0.6 * (1.0 - h);
	vec3 n0 = cross(a0, t);
	o.across = a0 * cos(tw) + n0 * sin(tw);
	o.up = cross(o.across, t);
	float px = (ortho ? 1.0 : dist) * 2.0 / (abs(proj[1][1]) * vh);
	float hw = 0.5 * W * profile * pow(k, -0.75) * slim;
	vec3 wp = root + c + o.across * (u * hw);
	// never thinner than min_px, also edge-on: pushed out along the screen
	vec3 sp = cross(t, ortho ? vec3(0.0, -1.0, 0.0) : normalize(wp - eye)); float sl = length(sp);
	if (sl > 1e-3) { sp /= sl; float pr = dot(o.across, sp) * hw, need = max(0.5 * min_px * px * min(profile * 1.5, 1.0) * slim, edge_share * hw); wp += sp * (sign(pr) * max(need - abs(pr), 0.0)) * u; }
	o.p = keep < 0.5 ? root : wp;
	o.y = c.y;
	return o;
}
