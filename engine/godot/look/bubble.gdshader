// Bubbles 0.1.0 (bubbles thread, 28 Nov 2026): air bubbles under water, the look of the Unreal-era bubbles v4
// (M_SL_Bubble in seeplab v4; numpy twin /mnt/project-files/bubbles/tools/look_v4/optics.py bubble_optics_T, shapes.py)
// drawn for Thalassa's bubble sources (adapters/godot/bubbles.gd). One quad per bubble (a MultiMesh slot), turned to face
// the eye and sized to the bubble; each pixel traces its own ray through the bubble:
//  - shape: an ellipsoid {x : |x Tm| = 1}: Moore's flattening chi = 1 + 9/64 We from the rise speed (capped 2.5), the
//    let-go ring (15 %, Lamb n = 2, Lamb damping), the wobble of bubbles over 2 mm (up to 20 % as Eo passes 4) with the
//    n = 2, m = 2 equator ellipse, all averaged over a 1/60 s exposure (a pearl's 100 Hz ring fades to a shimmer, big
//    bubbles wobble visibly); the axis tilts with the wake's zigzag. Bubbles resting under the surface or a ceiling flatten.
//  - light: the exact front hit, Fresnel water -> air with total internal reflection (the silver rim beyond ~0.75 r),
//    the ray refracted through the air lens and out the back (two refractions, the world seen through it upside down),
//    each ray's end lit by the water's own light field (look/water_physics.gdshaderinc w_glow, the sand under it, Snell's
//    window of sky above with the deep's mirror outside it, the refracted sun as a lobe) at the bubble's depth.
//  - small bubbles (under 1.5 px): the light averaged over the disc (4 golden-angle rays) and spread over a soft footprint
//    whose total equals the bubble's true area: no twinkle as it shrinks below a pixel (v4's baked disc did the same).
//  - the water between the eye and the bubble: x exp(-c d) + the glow along it (as underwater_view), so a bubble sits in
//    the fog exactly as the scene behind it does. What passes through both walls is the frame already drawn behind it
//    (alpha = coverage x (1 - transmitted share)): a bubble shows the sand under it, not a model colour. Drawn after the
//    underwater view (render_priority 2).
// Motion: core/m34_bubbles/bubble_motion.gd, mirrored here line for line (base, eddy, wake, grown); per-slot record:
//   MODEL_MATRIX[3] p0, [0] v0, [1] drift at birth, [2] (t0, a0 m, cap_y); INSTANCE_CUSTOM (t_cap, t_end, w, tau)
//   COLOR (seed, kind 0 surface / 1 ceiling, -, -). now / drift_now: adapters/godot/bubbles.gd every drawn frame.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/place_glow.gdshaderinc"
#include "res://look/place_lit.gdshaderinc"
#include "res://look/port_view.gdshaderinc"       // sea_seen: where a level sea's bent light shows a thing to an eye in the air
#include "res://look/still_lens.gdshaderinc"      // before the water overhead no smoothing over time evens out TAA's little moves

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
global uniform vec3 sea_air_white; global uniform float sea_air_true;
uniform float now = 0.0;           // s since the bubbles' epoch, at render time (interpolated between physics ticks)
uniform vec3 drift_now = vec3(0.0);// m: the water's displacement since start (current + swell orbit), as motes
uniform vec4 ball = vec4(0.0);      // m: middle and radius of a ship's glass ball. The water parts round it and takes the bubbles along; a hand's breadth away nothing is felt of it
uniform float bright_k = 1.0;      // art lever, 1 = physical
uniform float near_fade_m = 0.12;  // bubbles closer than this fade out (the lens is inside the head in first person)

const float NW = 1.333;
const float COS_C = 0.6614;        // Snell's window edge (48.6 deg from straight up)
const float NU = 1.05e-6;
const float POP_S = 0.04;          // s: a bubble's pop (swells 30 % and is gone)
const float CHI_MAX = 2.0;
const float WOB_MIN_MM = 2.0;
const float WOB_A = 0.2;
const float RING_A = 0.15;
const float EXPO = 1.0 / 60.0;
const float TILT = 0.2094;

// Handed from corner to pixel in nine lots: an Apple chip takes 31 in all, the engine's own among them (tests/test_shader_slots.gd)
varying flat vec4 p_c;      // centre; A
varying flat vec4 p_t0; varying flat vec4 p_t1; varying flat vec4 p_t2;      // the shape's three columns; px across its radius, depth, the sun's width in it
varying flat vec4 p_tr;     // the water between; how much it is there
varying flat vec4 p_gl;     // that water's own light; how much flatter its base is than its dome (froth: how little haze)
varying flat vec4 p_ax;     // its axis (froth: which way it was thrown in the picture, how drawn out); 0 a bead .. 1 a big bubble, -1 froth, -2 sand
varying flat vec4 v_lump;   // a bubble: how far its skin swells (share of its radius), how far it ripples, its own moment (s), its seed's angle; froth: m radius, how thick, its age (s), seed
varying vec3 v_wp;
varying flat vec4 p_eye;    // the eye that looks at it: the lens, or for a lens in the air the place in the water it seems to look from; how far off it is drawn on the depth, 0 = the lens is in the water
#define v_c p_c.xyz
#define v_A p_c.w
#define v_T0 p_t0.xyz
#define v_T1 p_t1.xyz
#define v_T2 p_t2.xyz
#define v_rpx p_t0.w
#define v_z p_t1.w
#define v_sig p_t2.w
#define v_tr p_tr.xyz
#define v_alpha p_tr.w
#define v_glow p_gl.xyz
#define v_dchi p_gl.w
#define v_ax p_ax.xyz
#define big_v p_ax.w
#define v_way p_ax
#define v_froth v_lump
// 0.2.0 (27 Dec 2026): the skin of a big bubble is never still
uniform float belly_k = 0.40;      // the sand's light on a bubble's underside: lit from above, a bubble reads as one round thing; at 1 it is two bands of equal white
uniform float crown_k = 2.2;        // the sky in a bubble's crown: the lens of a camera makes the brightest thing in the picture glow, ours is held back by the film curve
uniform float silver_k = 0.70;
uniform float rim_k = 0.55;        // how dark its outline is: there the skin mirrors deep water, never the sky, and over bright sand that dark line is what shows a bubble
uniform float glint_k = 2.8;       // the sun and the bright sky near it, small on the shoulder that faces them, from wherever you look
uniform float froth_k = 0.62;      // how white froth is
uniform float air_grey = 0.15;
uniform float top_k = 1.75;        // how bright froth is from the air
const float DRAFT_S = 1.2;
float shiny() { return big_v > 1.0 && big_v < 2.5 ? clamp(big_v - 1.0, 0.0, 1.0) : 0.0; }      // 0.5.0: a jet's bubbles. They tumble, and a skin that tumbles throws the daylight about from every side: more silver, less dark at the outline. Over white sand a clear one is a grey glass bead, this one is a pearl

// ---- motion (bubble_motion.gd) ----
vec3 eddy(vec3 p0, float w, float t) {
	vec3 d = vec3(0.0);
	float gold = PI * (3.0 - sqrt(5.0));
	float us[4]; vec3 ks[4]; vec3 es[4];
	float s2 = 0.0;
	for (int i = 0; i < 4; i++) {
		float kmag = TAU / 0.3 * pow(1.7, float(i));
		float th = acos(1.0 - 2.0 * ((float(i) + 0.5) / 4.0));
		float ph = float(i) * gold + 3.0;
		vec3 kh = vec3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph));
		ks[i] = kh * kmag; es[i] = normalize(cross(kh, vec3(0.3, 0.81, 0.5)));
		us[i] = pow(kmag, -1.0 / 3.0); s2 += us[i] * us[i];
	}
	float kk = 0.01 / sqrt(0.5 * s2);
	float pp[4] = float[](1.3, 4.1, 2.2, 5.9);
	for (int i = 0; i < 4; i++) {
		float u = us[i] * kk;
		float wi = u * length(ks[i]);
		float om = ks[i].y * w - wi;
		float ph0 = dot(ks[i], p0) + pp[i];
		float x = 0.5 * om * t;
		float sinc = abs(x) < 1e-4 ? 1.0 : sin(x) / x;
		d += es[i] * u * t * cos(ph0 + x) * sinc;
	}
	return d;
}
vec3 wake(float a, float w, float t, float ph, bool spiral, float tau) {
	float re = w * 2.0 * a / NU;
	if (re <= 275.0) return vec3(0.0);
	float al = TILT * sqrt(clamp((re - 275.0) / 125.0, 0.0, 1.0));
	float fz = 0.087 * w / (2.0 * a);
	float amp = w * tan(al) / (TAU * fz) * (1.0 - exp(-t / tau));
	vec2 dz = vec2(cos(1.7 * ph), sin(1.7 * ph)); vec2 dq = vec2(-dz.y, dz.x);
	float u = clamp((t - 0.5) / 1.0, 0.0, 1.0);
	float sp = spiral ? u * u * (3.0 - 2.0 * u) : 0.0;
	float x = TAU * fz * t + ph;
	vec2 o = amp * (sin(x) * dz - sp * cos(x) * dq);
	return vec3(o.x, 0.0, o.y);
}
// the wake's path tilt (the bubble's axis leans with its zigzag), as shapes.py
vec2 wake_tilt(float a, float w, float t, float ph, bool spiral) {
	float re = w * 2.0 * a / NU;
	if (re <= 275.0) return vec2(0.0);
	float al = TILT * sqrt(clamp((re - 275.0) / 125.0, 0.0, 1.0));
	float fz = 0.087 * w / (2.0 * a);
	vec2 dz = vec2(cos(1.7 * ph), sin(1.7 * ph)); vec2 dq = vec2(-dz.y, dz.x);
	float u = clamp((t - 0.5) / 1.0, 0.0, 1.0);
	float sp = spiral ? u * u * (3.0 - 2.0 * u) : 0.0;
	float x = TAU * fz * t + ph;
	return tan(al) * (cos(x) * dz + sp * sin(x) * dq);
}
float grown(float a0, float z0, float z) { return a0 * pow((10.3 + max(z0, 0.0)) / (10.3 + max(z, 0.0)), 1.0 / 3.0); }

// ---- optics (look_v4/optics.py) ----
float fresnel(float ci, float eta) {
	ci = clamp(ci, 0.0, 1.0);
	float s2 = eta * eta * (1.0 - ci * ci);
	if (s2 >= 1.0) return 1.0;
	float ct = sqrt(1.0 - s2);
	float rs = (eta * ci - ct) / (eta * ci + ct + 1e-12);
	float rp = (eta * ct - ci) / (eta * ct + ci + 1e-12);
	return 0.5 * (rs * rs + rp * rp);
}
// the water's light seen along d from depth z (nits): haze along the ray + what ends it (sky window / deep mirror above,
// the sand below) + the refracted sun as a lobe of width sig
vec3 bub_env(vec3 d, float z, float sig) {
	vec3 c = w_c_obj();
	vec3 L;
	if (d.y > 1e-3) {
		float s = min(z / d.y, 400.0);
		float win = smoothstep(-0.07, 0.07, d.y - COS_C);      // (the waves overhead blur the window's edge)
		vec3 sky = vec3(water_ek0 / (PI * 0.5628));
		vec3 mir = w_glow(vec3(d.x, -d.y, d.z), 0.02, 400.0);
		L = w_glow(d, z, s) + exp(-c * s) * mix(mir, sky * crown_k, win);
		float muw = max(water_sun_w.y, 0.05);
		vec3 Es = water_es0 * water_sun_in * w_Td(z) / muw;
		float ang = acos(clamp(dot(d, water_sun_w), -1.0, 1.0));
		L += Es * exp(-ang * ang / (2.0 * sig * sig)) / (TAU * sig * sig);
	} else if (d.y < -1e-3) {
		float fd = w_floor_dist(d, z);
		fd = fd < 0.0 ? 400.0 : min(fd, 400.0);
		L = w_glow(d, z, fd) + exp(-c * fd) * mix(vec3(dot(w_floor_nits(), vec3(0.2126, 0.7152, 0.0722))) * vec3(0.72, 1.04, 1.10), w_floor_nits(), 0.4) * (p_eye.w > 0.0 ? 0.9 : mix(belly_k, 0.95, shiny()));      // (from the air its outline mirrors the lit bottom all round)
	} else {
		L = w_glow(d, z, 400.0);
	}
	return L;
}
// ray / ellipsoid {x : |T x| = 1} (x in units of the equatorial radius, centre at 0): the near hit's ray parameter s, and
// the hit's impact radius rn in the ellipsoid's own unit-sphere space (1 = the silhouette, for the edge's coverage)
float near_s(mat3 T, vec3 o, vec3 v, out float rn) {
	vec3 vy = T * v; float vl = length(vy); vec3 vyh = vy / vl;
	vec3 oy = T * o;
	vec3 imp = oy - dot(oy, vyh) * vyh;
	rn = length(imp);
	return (-dot(oy, vyh) - sqrt(1.0 - min(rn * rn, 0.9999))) / vl;
}
float far_s(mat3 T, vec3 x, vec3 d) {
	vec3 a3 = T * d, b3 = T * x;
	float a = dot(a3, a3), b = dot(b3, a3), c = dot(b3, b3) - 1.0;
	return (-b + sqrt(max(b * b - a * c, 0.0))) / a;
}
// THE SKIN. A bubble over 2 mm is never a clean ellipsoid: slow swells run round it (Lamb's modes n = 2 to 4) and small ripples run down it, most of all at its
// torn underside. One field says how far the skin stands out along u (unit), and its slope there, so the outline, the mirror and the lens all follow the same skin.
float skin(vec3 u, out vec3 g) {
	float r = 0.0; g = vec3(0.0); float under = smoothstep(0.45, -0.55, u.y), q = v_lump.w, tm = v_lump.z;
	vec3 w = vec3(u.x * cos(q) - u.z * sin(q), u.y, u.x * sin(q) + u.z * cos(q));
	const vec3 K[7] = vec3[](vec3(2.3, 1.1, 0.7), vec3(-1.2, 2.6, 1.9), vec3(0.8, -1.7, 3.1), vec3(6.1, 3.2, -2.7), vec3(-3.9, 6.7, 4.4), vec3(4.6, -5.8, 7.3), vec3(-9.7, 7.9, -6.1));
	const float A[7] = float[](0.55, 0.45, 0.35, 0.42, 0.34, 0.28, 0.20);
	const float W[7] = float[](1.0, 1.5, 2.1, 2.9, -3.4, 4.1, 5.2);
	for (int i = 0; i < 7; i++) {
		float a = A[i] * (i < 3 ? v_lump.x : v_lump.y * (0.22 + 0.78 * under)), p = dot(K[i], w) + W[i] * tm + q * (1.7 + float(i));
		r += a * sin(p); g += a * cos(p) * K[i];
	}
	g = vec3(g.x * cos(q) + g.z * sin(q), g.y, -g.x * sin(q) + g.z * cos(q)); g -= dot(g, u) * u;
	return r;
}
// ART: silver. The daylight comes from the whole surface overhead, not from its window alone, and a wobbling skin gathers some of it from every side: a faint pale veil,
// strongest toward the outline and the top, so a big bubble keeps its form against the blue
vec3 veil(vec3 v, vec3 N, float z) {
	float e = 1.0 - clamp(-dot(v, N), 0.0, 1.0);
	return silver_k * (1.0 + 1.3 * shiny()) * (p_eye.w > 0.0 ? 1.8 : 1.0) * (p_eye.w > 0.0 ? vec3(0.96, 0.98, 0.98) : mix(vec3(0.80, 0.95, 1.0), vec3(0.97, 1.0, 1.0), shiny())) * dot(water_ek0 * w_Tu(z), vec3(0.2126, 0.7152, 0.0722)) / PI * (0.25 + 0.75 * e * e) * (big_v > 2.5 ? mix(0.05, 1.5, smoothstep(0.15, 0.95, N.y)) : 0.35 + 0.65 * smoothstep(-0.6, 0.9, N.y));      // (a bead on her: silver on top, below it the colour of what it sits on)
}
float glint(vec3 v, vec3 N, float z) {
	float c = max(dot(N, normalize(normalize(water_sun_w + vec3(0.0, 0.9, 0.0)) - v)), 0.0);
	float near = smoothstep(2.5, 9.0, v_rpx);      // close to the lens it is a small hard point: as wide as on a far one it is a yolk in an egg
	return glint_k * (1.0 + 1.2 * shiny()) * (p_eye.w > 0.0 ? 2.2 : 1.0) * mix(1.0, 0.45, near) * smoothstep(mix(0.93, 0.9930, near), mix(0.992, 0.9992, near), c) * dot(water_ek0 * w_Tu(z) + water_es0 * water_sun_in * w_Td(z) * 0.5, vec3(0.2126, 0.7152, 0.0722)) / PI;
}
// The light along v from o (both in equatorial radii) and how much passes straight through (tr). miss: how far past the outline the ray went (radii; under 0 = hit).
// Two half ellipsoids share the equator: the dome Tt above, the flatter base Tb below; the skin swells on both.
vec3 optics(vec3 o, vec3 v, mat3 Tt, mat3 Tb, vec3 ax, float z, float sig, out float miss, out float tr) {
	bool live = v_lump.x + v_lump.y > 0.0; tr = 0.0; vec3 g = vec3(0.0); float rn;
	float s = near_s(Tt, o, v, rn); mat3 T = Tt;
	if (dot(o + s * v, ax) < 0.0) { s = near_s(Tb, o, v, rn); T = Tb; }
	miss = rn - 1.0;
	if (live) {
		s -= 0.35; miss = 1e3;
		for (int i = 0; i < 9; i++) {
			vec3 x = o + s * v; T = dot(x, ax) < 0.0 ? Tb : Tt; vec3 y = T * x; float l = length(y);
			float f = l - 1.0 - skin(y / l, g); miss = min(miss, f);
			s += f * 0.72 / max(length(T * v), 1.0);
		}
	}
	vec3 x1 = o + s * v, y1 = normalize(T * x1); vec3 N = normalize(T * normalize(y1 - g));
	float ci = -dot(v, N);
	if (ci < 0.02) { N = normalize(N - v * (ci - 0.02)); ci = 0.02; }      // a fold turned away from the eye: seen edge on
	float F1 = fresnel(ci, NW); vec3 R = v + 2.0 * ci * N, Lr = bub_env(R, z, sig) + (big_v > 0.0 ? big_v * veil(v, N, z) : vec3(0.0)), t1 = refract(v, N, NW);
	float rim = 1.0 - rim_k * (1.0 - 0.85 * shiny()) * smoothstep(0.62, 0.95, 1.0 - ci) * (1.0 - 0.75 * smoothstep(0.1, 0.8, N.y));
	vec3 gl = vec3(glint(v, N, z)) * smoothstep(1.5, 9.0, v_rpx) * (big_v > 2.5 ? vec3(3.0, 2.8, 2.4) : vec3(1.0)); Lr *= rim;
	if (F1 >= 1.0 || dot(t1, t1) < 1e-6) return Lr + gl;
	float s2 = far_s(Tt, x1, t1); mat3 T2 = Tt;
	if (dot(x1 + s2 * t1, ax) < 0.0) { s2 = far_s(Tb, x1, t1); T2 = Tb; }
	vec3 y2 = normalize(T2 * (x1 + s2 * t1)), g2 = vec3(0.0); if (live) skin(y2, g2);
	vec3 N2 = normalize(T2 * normalize(y2 - g2)); float F2 = fresnel(clamp(dot(t1, N2), 0.0, 1.0), 1.0 / NW);
	// what passes through both walls is the world behind the bubble: it is let through from the frame already drawn
	// (alpha), not re-made from the water's light model, so a bubble over sand shows that sand, caustics and all
	// (Gary 28 Nov: seen from above, bubbles read as opaque discs of the model's mean floor colour)
	tr = (1.0 - F1) * (1.0 - F2) * rim;
	vec3 in_ = reflect(t1, -N2);                 // the far wall's own mirror: a second, softer glint low in the dome
	vec3 vl = big_v > 0.0 ? big_v * veil(v, N, z) : vec3(0.0); tr *= 1.0 - (big_v > 1.0 && big_v < 2.5 ? 0.18 + 0.40 * (big_v - 1.0) : 0.18 * big_v);      // (a jet's own are more silver than clear)
	return F1 * max(Lr - vl, vec3(0.0)) + vl * rim + gl + (1.0 - F1) * F2 * bub_env(in_, z, sig * 1.5) * rim;
}

// FROTH: air too fine to draw bubble by bubble. A soft ball of it, thick in its middle, torn at its edge, that thins as its bubbles leave; near the eye it is
// seen for what it is, beads of a few mm, each with its lit crown.
float h1(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) {
	vec3 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h1(i), h1(i + vec3(1, 0, 0)), f.x), mix(h1(i + vec3(0, 1, 0)), h1(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h1(i + vec3(0, 0, 1)), h1(i + vec3(1, 0, 1)), f.x), mix(h1(i + vec3(0, 1, 1)), h1(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
vec2 beads(vec2 p, float cell, float t, float sd, float px, float full) {      // x: how much of the pixel they cover, y: how lit
	float an = sd * 40.0 + cell * 700.0; vec2 up = vec2(sin(an), cos(an));      // each ball's beads stand in rows of its own slant, or many balls together show one grid
	p.y -= t * (0.10 + cell * 6.0); p = vec2(p.x * up.y - p.y * up.x, p.x * up.x + p.y * up.y); p.x += 0.12 * cell * sin(p.y / cell * 0.8 + t * 5.0 + sd * 9.0);
	p.x += h1(vec3(floor(p.y / cell), cell * 77.0, sd)) * cell * 3.0; vec2 c = floor(p / cell);
	float even = smoothstep(0.42, 0.95, px / cell);                          // under two pixels a cell the beads run together
	vec3 k = vec3(c, sd * 61.0 + cell * 900.0); float has = step(h1(k), full);
	vec2 at = (c + 0.5 + 0.80 * (vec2(h1(k + 7.0), h1(k + 13.0)) - 0.5)) * cell; float r = cell * mix(0.09, 0.27, h1(k + 23.0) * h1(k + 31.0) * 1.6);
	vec2 d = p - at; float hi = dot(d, up); float l = length(d); float on = clamp((r - l) / max(px, 1e-5) + 0.5, 0.0, 1.0) * has;
	float ring = mix(0.55, 1.0, smoothstep(0.45, 0.9, l / r)), crown = smoothstep(-0.5, 0.9, hi / r);
	return mix(vec2(on * ring, crown), vec2(full * 0.16, 0.6), even);
}

float drawn_out(float clear, float way, float t) { return 1.0 + 1.3 * clear * way * smoothstep(0.0, 0.30, t); }      // loose beads are strewn along the way they were thrown: a torn streak, never a ball

void vertex() {
	vec3 p0 = MODEL_MATRIX[3].xyz;
	vec3 v0 = MODEL_MATRIX[0].xyz;
	vec3 D0 = MODEL_MATRIX[1].xyz;
	float t0 = MODEL_MATRIX[2].x, a0 = MODEL_MATRIX[2].y, cap_y = MODEL_MATRIX[2].z;
	float t_cap = INSTANCE_CUSTOM.x, t_end = INSTANCE_CUSTOM.y, w = INSTANCE_CUSTOM.z, tau = INSTANCE_CUSTOM.w;
	float seed = COLOR.x; float kind = COLOR.y;
	bool clings = kind > 1.35 && kind < 1.5; vec3 wall = v0;      // kind 1.4 (adapters/godot/held_air.gd): a bead that sits on her suit or hair, with five small ones round it. v0 is then the way out of the cloth, COLOR.a how far its pop has got, COLOR.b 0: it shrinks away instead
	float skin_k = 1.0, flash = 0.0;
	if (clings) {
		v0 = vec3(0.0); float k = UV2.x, h = fract(seed * 17.3 + k * 0.618), g = fract(seed * 91.7 + k * 0.7549);
		float pop = COLOR.a, fly = 1.0 - exp(-9.0 * max(pop - 0.3, 0.0)), a1 = a0; vec3 e = normalize(cross(wall, vec3(0.31, 0.2, 0.93)));      // pop: it swells, at .3 it bursts, and its skin flies off as five droplets
		if (k > 0.5 && pop <= 0.3) {      // its company: a big one has two, a small one one, beside it and never grown into it
			float an = TAU * h, d = a0 * mix(1.5, 2.1, g); p0 += (e * cos(an) + cross(wall, e) * sin(an)) * d - wall * a0 * 0.4; a0 *= k > (a0 > 0.012 ? 2.5 : 1.5) ? 0.0 : mix(0.42, 0.26, g); seed = h;
		} else if (COLOR.b < 0.5) a0 *= k < 0.5 ? 1.0 - smoothstep(0.1, 0.8, pop) : 0.0;
		else {      // the show of a pop is that of a bead of 9 mm at least: a small one must still be seen to go from 2 m away
			float b1 = max(a1, 0.009);
			if (k < 0.5) { a0 = pop > 0.3 ? b1 * (1.6 + 2.0 * fly) : mix(a1, b1 * 1.6, smoothstep(0.0, 0.3, pop)); skin_k = pop > 0.3 ? 1.0 - smoothstep(0.42, 0.68, pop) : 1.0; flash = pop > 0.3 ? 1.1 : smoothstep(0.1, 0.3, pop); p0 += wall * a0 * 0.3 * flash; }      // it swells and brightens, then its skin goes out as a ring
			else { float an = TAU * (k / 5.0 + seed) + 1.9 * h; p0 += (e * cos(an) + cross(wall, e) * sin(an)) * b1 * (1.0 + 7.5 * fly * mix(0.5, 1.4, g)) + wall * b1 * 4.0 * fly; a0 = b1 * mix(0.46, 0.92, h * h) * (1.0 - smoothstep(0.45, 1.0, pop)); flash = 1.0; }
		}
	}
	float shine = kind < 1.1 ? clamp(COLOR.a - 1.0, 0.0, 1.0) : 0.0;      // 0.5.0 (28 Dec 2026): a bubble of a jet (adapters/godot/bubbles.gd SHINE) flies with five smaller ones round it, each on its own way; every other bubble is alone
	vec3 stray = vec3(0.0);
	if (!clings && UV2.x > 0.5) {
		if (shine <= 0.0) a0 = 0.0;
		else {
			float k = UV2.x, h = fract(seed * 17.3 + k * 0.618), g = fract(seed * 91.7 + k * 0.7549), q = fract(seed * 47.9 + k * 0.5698), an = TAU * h, lo = 2.0 * g - 1.0, sp = length(v0), wide = sqrt(1.0 - lo * lo);
			vec3 o = vec3(wide * cos(an), lo, wide * sin(an)); p0 += o * (a0 * 2.0 + 0.12 * q); stray = o * vec3(1.0, 0.6, 1.0) * mix(0.08, 0.24, q);      // (they part the longer they fly: a handful that kept together was a dandelion)
			 v0 = v0 * mix(0.55, 1.15, q) + o * 0.10 * sp;
			a0 *= mix(0.30, 0.95, g * g); w *= mix(0.62, 1.0, g); seed = h;
		}
	}
	float t = now - t0;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	v_alpha = 0.0; big_v = 0.0; v_lump = vec4(0.0);
	bool froth = kind > 1.5; float draft = clings ? 0.0 : COLOR.b;
	p_c = p_t0 = p_t1 = p_t2 = p_gl = vec4(0.0); p_tr = vec4(0.0); p_ax = vec4(0.0, 1.0, 0.0, 0.0);
	POSITION = vec4(0.0, 0.0, 2.0, 1.0);          // dead / hidden slot: a point outside the view
	if (a0 > 0.0 && t >= 0.0 && t < t_end + POP_S && (cam.y < water_y || p0.y < water_y)) {
		float tc = t;
		float ph = seed * TAU;
		bool spiral = fract(seed * 7.31) < 0.5;
		float z0 = water_y - p0.y;
		float a_cap = grown(a0, z0, water_y - cap_y); if (froth) draft = 0.0;
		vec3 up = vec3(0.0, w, 0.0);
		vec3 c = p0 + up * tc + (v0 - up) * (tau * (1.0 - exp(-tc / tau))) + vec3(0.0, draft * DRAFT_S * (1.0 - exp(-tc / DRAFT_S)), 0.0);
		if (froth) a_cap = a0 * 0.35;
		c += eddy(p0, w, tc) + stray * sqrt(tc);
		float y_max = cap_y - a_cap;
		float q = y_max - c.y;
		float wk = smoothstep(0.0, 4.0 * a_cap, q);    // the wake dies as it comes to rest
		if (!froth) c += wake(a0, w, tc, ph, spiral, tau) * wk;
		float xq = q / a_cap;                         // soft landing (BubbleMotion.soft_cap)
		c.y = y_max - a_cap * (max(xq, 0.0) + log(1.0 + exp(-abs(xq))));
		c += drift_now - D0;                         // it rides the water (current, swell orbit), as the motes
		bool slips = kind > 1.1 && kind < 1.5; vec3 su = vec3(0.0, 1.0, 0.0);      // slipping along under rock: straight on, pressed against it, swaying a little (the same sway from leg to leg)
		if (slips) { float sp = max(length(v0), 0.02); vec3 fw = v0 / sp; su = normalize(su - fw * fw.y + vec3(0.0, 0.001, 0.0)); c = p0 + v0 * t + cross(su, fw) * a0 * (clings ? 0.0 : 0.45) * sin(now * 6.0 + ph); q = 0.0; wk = 0.0; if (clings) su = wall; }
		if (ball.w > 0.0) { vec3 o = c - ball.xyz; float far = max(length(o), 0.001) / ball.w; if (far < 1.8) c = ball.xyz + o / far * pow(1.0 + pow(far, 8.0), 0.125); }
		float z = max(water_y - c.y, 0.0);
		float a = grown(a0, z0, z);
		// shape (shapes.py): Moore's flattening, the let-go ring, the wobble over 2 mm, the axis tilting with the wake
		float om2 = sqrt(0.876 / (1023.0 * a * a * a));
		float xb = 0.5 * om2 * EXPO;
		float bl = abs(sin(xb) / xb);
		float bo = 1023.0 * 9.81 * a * a / 0.073;
		float we = 1023.0 * w * w * 2.0 * a / 0.073;
		// Moore (small We) and, for big bubbles, Wellek's contaminated-water fit E = 1 / (1 + 0.163 Eo^0.757), whichever is rounder
		float eo = 1023.0 * 9.81 * 4.0 * a * a / 0.073;
		float chi = min(min(1.0 + 0.140625 * we, 1.0 + 0.163 * pow(eo, 0.757)), CHI_MAX);
		chi = 1.0 + (chi - 1.0) * (1.0 - exp(-tc / tau));
		chi *= 1.0 + RING_A * exp(-tc / (a * a / (5.0 * NU))) * bl * cos(om2 * tc);
		vec2 ee = vec2(0.0);
		if (a * 1000.0 > WOB_MIN_MM) {
			float fz = 0.087 * w / (2.0 * a);
			float wa = WOB_A * clamp((4.0 * bo - 1.0) / 3.0, 0.0, 1.0) * bl * (0.6 + 0.4 * sin(TAU * fz * t + 3.0 * ph));
			chi *= 1.0 + wa * sin(om2 * t + ph);
			float x2 = 1.13 * om2 * t + 2.0 * ph;
			ee = 0.8 * wa * vec2(cos(x2), sin(x2));
		}
		vec2 tl = wake_tilt(a0, w, tc, ph, spiral) * wk + shine * (0.16 + 0.5 * exp(-tc / 1.2)) * wk * vec2(sin(5.3 * t + 2.0 * ph), cos(4.1 * t + 5.0 * ph));      // (a jet tumbles them: no two lie alike)
		float rest = 1.0 - smoothstep(0.0, 2.0 * a_cap, q);   // resting under its cap: pressed flat against it
		chi = mix(chi, kind > 0.5 ? 1.9 : 1.5, rest);
		float pop = clamp((t - t_end) / POP_S, 0.0, 1.0);
		a *= 1.0 + 0.3 * pop;
		vec3 ax = slips ? su : normalize(vec3(tl.x, 1.0, tl.y));
		vec3 e1 = normalize(cross(ax, vec3(0.0, 0.0, 1.0)) + vec3(1e-4, 0.0, 0.0));
		vec3 e2 = cross(ax, e1);
		mat3 Tm = mat3(1.0) + (chi - 1.0) * outerProduct(ax, ax)
			+ ee.x * (outerProduct(e1, e1) - outerProduct(e2, e2)) + ee.y * (outerProduct(e1, e2) + outerProduct(e2, e1));
		// big bubbles are spherical caps: a rounder dome over a flatter base (same volume kept by the mean flattening)
		float cap_k = smoothstep(4.0, 9.0, a * 1000.0);
		float chi_t = 1.0 + (chi - 1.0) * (1.0 - 0.72 * cap_k);
		float chi_b = 1.0 + (chi - 1.0) * (1.0 + 0.6 * cap_k);
		Tm += (chi_t - chi) * outerProduct(ax, ax);
		v_ax = ax; v_dchi = chi_b - chi_t;
		float A = a * pow(chi, 1.0 / 3.0);
		float kq = max(1.0, 1.0 / min(chi_t, chi)) * (1.0 + length(ee));
		// the quad: square to the eye's line to the bubble, wide enough for the silhouette (+ the cone's growth up close)
		// 0.4.0 (28 Dec 2026) SEEN FROM THE AIR. Its light bends once, at the level sea, as that of everything under there (look/port_view sea_seen). The whole bubble is worked out for an
		// eye in the water on that bent ray, as near as the bend makes it look, and is then laid on the ray that reaches the lens, over the water that is drawn there already
		bool over = cam.y > water_y; float path = 0.0, through = 1.0, front = 1.0; vec3 lens = cam, ray = vec3(0.0); p_eye = vec4(cam, 0.0);
		if (over) {
			vec3 ap = sea_seen(vec3(c.x, min(c.y, water_y - 0.002), c.z), lens) - lens; float n = sea_n(lens.y - water_y - sea_bend.y); p_eye.w = length(ap); ray = ap / p_eye.w;
			float air = min((lens.y - water_y) / max(-ray.y, 1e-3), p_eye.w); path = p_eye.w - air;
			through = 1.0 - fresnel(clamp(-ray.y, 0.0, 1.0), 1.0 / n);
			vec3 d = refract(ray, vec3(0.0, 1.0, 0.0), 1.0 / n); cam = c - d * (air + path / n); p_eye.xyz = cam; front = max(0.5 * air, 0.05);
		}
		vec3 to = c - cam;
		float dist = length(to);
		vec3 f = to / max(dist, 1e-5);
		float pix = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		float rpx = A / (max(dist, 1e-4) * pix);
		float R = A * kq * 1.20;
		R *= dist / sqrt(max(dist * dist - R * R, 1e-6));
		float rq = max(R, 2.4 * pix * dist);          // at least 2.4 px across the footprint
		vec3 rt = normalize(cross(f, abs(f.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		vec3 uq = cross(rt, f);
		vec3 wp = c + (rt * VERTEX.x + uq * VERTEX.y) * 2.0 * rq;
		float zc = over ? 0.0 : max(water_y - cam.y, 0.0); if (!over) path = dist;
		vec3 cw = w_c_eye();
		v_tr = exp(-cw * path) * pow(place_lit(c), vec3(0.65));      // under rock a bubble mirrors the bright mouth of the cave as well as the dark round it, so it is never as dark as the wall beside it
		v_glow = w_glow(f, zc, path); if (over) {      // the diver's white (look/sea_top) is rosy on a thing that is white itself: air keeps its brightness alone. The water between takes its colours, as from all that lies there
			v_tr *= dot(sea_air_white, vec3(0.2126, 0.7152, 0.0722)) * exp(-sea_air_true * smoothstep(0.0, 0.5, lens.y - water_y) * (water_kd_true - water_kd) * clamp(z, 0.0, water_neutral_z)); v_glow *= sea_air_white; }
		if (froth) {      // it spreads as it slows
			float R1 = a0 * (mix(0.55, 0.95, COLOR.b) + mix(0.75, 0.45, COLOR.b) * (1.0 - exp(-tc / 0.35)) + mix(0.35, 0.80, COLOR.b) * tc); v_froth = vec4(R1, smoothstep(0.0, mix(0.05, 0.004, COLOR.b), tc) * mix(1.0, smoothstep(-0.10, 0.16, tc), COLOR.b) * pow(1.0 - clamp(tc / t_end, 0.0, 1.0), 1.4) * COLOR.a, tc, seed);
			A = R1; rpx = A / (max(dist, 1e-4) * pix);
			vec2 wy = vec2(dot(v0, rt), dot(v0, uq)); float wl = length(wy); v_dchi = COLOR.b; v_way = vec4(wl > 0.05 ? wy / wl : vec2(0.0, 1.0), smoothstep(0.1, 1.2, length(v0)) * mix(1.0, wl / max(length(v0), 1e-3), v_dchi) * (over ? 0.25 : 1.0), kind > 2.5 ? (kind > 3.2 ? -3.0 : -2.0) : 1.0 - kind);
			vec3 al = rt * v_way.x + uq * v_way.y, ac = uq * v_way.x - rt * v_way.y; wp = c + (al * VERTEX.x * drawn_out(v_dchi, v_way.z, tc) + ac * VERTEX.y) * 2.0 * R1;
		} else {
			float mm = a * 1000.0, big = smoothstep(1.8, 7.0, mm); big_v = clings ? 3.0 + 1.9 * flash : mix(big, 1.2 + 1.2 * big, shine);      // (kind 1.4: a bead that sits on cloth or hair. Its back is the dry side of the cloth, a mirror: silver, less seen through)
			v_lump = vec4(0.090 * big, 0.060 * smoothstep(2.5, 9.0, mm), t * min(om2 * 0.55, 13.0), ph) * vec4(vec2((1.0 - 0.6 * rest) * smoothstep(2.5, 5.0, rpx)), 1.0, 1.0);
		}
		v_c = c; v_A = A; v_T0 = Tm[0]; v_T1 = Tm[1]; v_T2 = Tm[2];
		v_rpx = rpx; v_z = z; v_wp = wp;
		v_sig = clamp(2.0 / max(rpx, 1e-3), 0.0524, 0.35);
		float born = froth || slips ? 1.0 : clamp(t / 0.03, 0.0, 1.0);
		v_alpha = through * skin_k * born * (1.0 - pop) * smoothstep(0.5 * near_fade_m, near_fade_m, dist) * (clings || froth ? 1.0 : 1.0 - smoothstep(0.020, 0.040, a / dist)) * (1.0 - smoothstep(30.0, 45.0, dist));      // one that brushes past the lens is out of any camera's focus: it melts away instead of standing there as a white pebble
		if (over) { vec3 o = wp - c, r1 = normalize(cross(ray, abs(ray.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))); wp = lens + (ray * dist + r1 * dot(o, rt) + cross(r1, ray) * dot(o, uq)) * (front / dist); }
		if (v_alpha > 0.0) POSITION = still_lens(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(wp, 1.0)).xyz);
	}
}

void fragment() {
	if (v_alpha <= 0.0) discard;
	vec3 cam = p_eye.xyz;
	if (p_eye.w > 0.0) {      // from the air it is drawn over the water, so what stands before it (her head, a rock, a coral) is looked up
		float d = textureLod(depth_tex, SCREEN_UV, 0.0).r; vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
		if (d > 1e-7 && length(q.xyz / q.w) < p_eye.w - 0.02) discard;
	}
	vec3 v = normalize(v_wp - cam);
	if (big_v < -0.5) {
		vec2 e = (UV - 0.5) * vec2(2.0, -2.0), al = v_way.xy, ac = vec2(-al.y, al.x), q = al * e.x * drawn_out(v_dchi, v_way.z, v_froth.z) + ac * e.y; float R = v_froth.x, t = v_froth.z, sd = v_froth.w, px = 1.0 / v_rpx * R;
		float r2 = dot(e, e); if (r2 >= 1.0) discard;
		// its billows are a hand wide or less, whatever the size of the ball, and drawn out along the way it was thrown
		float st = 1.0 + 1.6 * v_way.z;
		vec3 p = vec3(dot(q, al) / st, dot(q, ac), sd * 17.0) * (R / mix(0.060, 0.030, v_dchi)); p.z += t * 0.7; p.x -= t * 0.9;
		float n = 0.56 * n3(p * 0.8) + 0.29 * n3(p * 1.9 + 5.0) + 0.15 * n3(p * 4.3 + 9.0);
		float h = sqrt(max(1.0 - r2 * (1.0 + 1.5 * max(0.62 - n, 0.0) * 2.0), 0.0));
		float body = h * h * smoothstep(0.16, 0.86, n + 0.30 * h - 0.10 - 0.36 * (1.0 - min(v_froth.y, 1.0)));
		body = mix(body, (1.0 - r2) * (1.0 - r2) * smoothstep(0.30, 0.66, n), v_dchi); float thick = body * v_froth.y;      // loose beads thin out to nothing: no outline
		if (big_v < -1.5) {      // not air but sand in the water: the bottom's own light, no beads (kind 3.5, a touch: over its own sand only its bright crown and shaded belly show it)
			ALBEDO = max((w_floor_nits() * (big_v < -2.5 ? vec3(1.10, 1.0, 0.82) : vec3(1.0)) * mix(big_v < -2.5 ? 0.64 : 0.72, big_v < -2.5 ? 1.16 : 1.06, smoothstep(-0.8, 0.8, q.y + (big_v < -2.5 ? 1.7 : 1.0) * (n - 0.5))) * v_tr + v_glow * place_speck(v_c)) * water_exposure, vec3(0.0)); ALPHA = (1.0 - exp(-(big_v < -2.5 ? 2.0 : 0.8) * thick)) * v_alpha; if (ALPHA < 0.004) discard;
		} else {
		float cs = mix(1.0, clamp(R / 0.075, 0.42, 1.25), v_dchi);      // loose beads part as they go: a fine silver stream at the jet, single beads a metre on
		vec2 b0 = beads(q * R, 0.0055 * cs, t, sd, px, clamp(thick * 1.3, 0.0, 0.9)), b1 = beads(q * R + 0.31, 0.0105 * cs, t, sd + 0.37, px, clamp(thick * 1.0, 0.0, 0.7)), b2 = beads(q * R + 0.77, 0.019 * cs, t, sd + 0.71, px, clamp(thick * 0.5, 0.0, 0.35));
		{ float dl = length(v_wp - cam); b0.x *= smoothstep(0.07, 0.13, dl); b1.x *= smoothstep(0.13, 0.26, dl); b2.x *= smoothstep(0.24, 0.48, dl); }      // its beads too melt away where the lens goes through them (a cloud of white pebbles hung before it in a dive); the haze stays
		float haze = max(1.0 - v_dchi, 0.45 * (1.0 - smoothstep(0.04, 0.34, t))) * (1.0 - exp(-0.66 * thick * mix(0.45, 1.0, smoothstep(0.25, 0.8, thick)))), a = 1.0 - (1.0 - haze) * (1.0 - 0.75 * b0.x * (1.0 - 0.6 * v_dchi)) * (1.0 - 0.8 * b1.x) * (1.0 - 0.8 * b2.x);
		if (p_eye.w <= 0.0) a *= smoothstep(0.0, mix(0.09, 0.015, min(v_froth.y, 1.0)), water_y - v_wp.y + 0.05 * (n - 0.6));      // where it meets the surface it frays out, or the water cuts it off in a straight line
		// lit from above and thick: its crown is white, its belly and its thin edge take the water's blue
		float crown = smoothstep(-0.9, 0.8, q.y + 1.1 * (n - 0.5)), glit = (b0.x * b0.y + b1.x * b1.y + b2.x * b2.y) / max(b0.x + b1.x + b2.x, 0.05);
		float Ed = dot((water_es0 * water_sun_in * w_Td(v_z) * 0.75 + water_ek0 * w_Tu(v_z)) / PI, vec3(0.2126, 0.7152, 0.0722));           // what falls on it from above
		vec3 col = mix(vec3(0.34, 0.86, 0.96), vec3(0.94, 0.99, 1.0), clamp(0.25 + 0.75 * crown * smoothstep(0.0, 0.7, thick) + 0.3 * glit * (b1.x + b2.x), 0.0, 1.0)) * mix(mix(0.55, 1.0, crown) * (0.80 + 0.30 * glit), mix(0.16, 1.55, smoothstep(0.15, 0.95, glit)), v_dchi);      // loose beads are lit one by one: a bright crown, a dark belly, so they show over bright sand too
		float milk = clamp((-big_v - 1.0) * 2.5, 0.0, 1.0);      // kind 2.4: churned hard by a big propeller, so fine that it sends back all the light there is: whiter than the sand it passes over, never a stain on it
		col = mix(col, vec3(1.52, 1.55, 1.52) * mix(0.84, 1.0, crown), milk * mix(1.0, 0.65, v_dchi));
		if (p_eye.w > 0.0) col = mix(vec3(0.30, 0.88, 0.95), vec3(0.96, 1.0, 1.0), clamp(max(smoothstep(0.25, 0.95, a), 0.8 * min(b0.x + b1.x + b2.x, 1.0) * smoothstep(-0.05, 0.5, thick)), 0.0, 1.0)) * mix(0.95, 1.30, clamp(0.6 * thick + 0.6 * glit, 0.0, 1.0)) * top_k;      // from the air you look at the side the sky lights: white, and pale as shallow water where it is thin
		if (p_eye.w > 0.0) { float deep = 1.0 - exp(-max(v_z, 0.0) / 0.50); col *= mix(vec3(1.0), vec3(0.42, 0.74, 0.86), deep); a *= 1.0 - 0.65 * deep; }      // the foam on top is the white one; the air under it is dimmer and bluer the deeper it hangs
		ALBEDO = max((Ed * froth_k * col * v_tr + v_glow * place_speck(v_c)) * water_exposure, vec3(0.0)); ALPHA = a * v_alpha;
		if (ALPHA < 0.004) discard;
		}
	} else {
		mat3 Tt = mat3(v_T0, v_T1, v_T2);
		mat3 Tb = Tt + v_dchi * outerProduct(v_ax, v_ax);
		vec3 o = (cam - v_c) / v_A;
		vec3 L = vec3(0.0); float cov = 0.0; float miss; float tr = 0.0;
		if (v_rpx >= 1.5) {
			// under 9 px across its radius the bright and dark bands are finer than a pixel: four looks inside each pixel, or it twinkles in black and white
			int N = v_rpx < 9.0 ? 4 : 1; vec3 dx = dFdx(v_wp), dy = dFdy(v_wp); float px = v_rpx * sqrt(float(N)); float sum = 0.0;
			for (int k = 0; k < N; k++) {
				vec2 j = N == 1 ? vec2(0.0) : vec2(k == 0 ? -0.125 : k == 1 ? 0.375 : k == 2 ? 0.125 : -0.375, k == 0 ? -0.375 : k == 1 ? -0.125 : k == 2 ? 0.375 : 0.125);
				float tk; vec3 Lk = optics(o, normalize(v_wp + j.x * dx + j.y * dy - cam), Tt, Tb, v_ax, v_z, v_sig, miss, tk);
				float ck = clamp(0.5 - miss * px, 0.0, 1.0); L += Lk * ck; tr += tk * ck; sum += ck;
			}
			if (sum <= 0.001) discard;
			L /= sum; tr /= sum; cov = sum / float(N);
		} else {
			// under 1.5 px: the disc's mean light (4 parallel rays across it), spread over a soft footprint holding the
			// bubble's true area (no twinkle as it shrinks below a pixel)
			vec3 vc = normalize(v_c - cam);
			vec3 oc = (cam - v_c) / v_A;
			vec3 e1 = normalize(cross(vc, abs(vc.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
			vec3 e2 = cross(vc, e1);
			float sc = 1.0 / max(v_T1.y, 1.0);             // the flattened disc's vertical reach
			for (int k = 0; k < 4; k++) {
				float fk = float(k) + 0.5;
				float rho = 0.95 * sqrt(fk / 4.0);
				float an = fk * 2.39996;
				float tk;
				L += optics(oc + rho * (cos(an) * e1 + sin(an) * e2 * sc), vc, Tt, Tb, v_ax, v_z, v_sig, miss, tk);
				tr += tk;
			}
			L *= 0.25; tr *= 0.25;
			vec3 ow = cam + dot(v_c - cam, v) * v - v_c;     // this pixel's ray's miss distance from the centre
			float rpx = length(ow) / v_A * v_rpx;
			float sg = 0.7;
			cov = min(v_rpx * v_rpx / (2.0 * sg * sg) * exp(-rpx * rpx / (2.0 * sg * sg)), 1.0);
			if (cov < 1e-3) discard;
		}
		// frame behind = glow in front + v_tr * world behind; over the bubble that becomes glow + v_tr * (reflected + tr *
		// world behind) = tr * frame + v_tr * reflected + (1 - tr) * glow: a mix blend with alpha (1 - tr) (cov cancels)
		float op = max(1.0 - tr, 1e-3);
		if (p_eye.w > 0.0) L = mix(L, vec3(0.97, 1.0, 1.0) * dot(L, vec3(0.2126, 0.7152, 0.0722)), air_grey);      // from the air a bubble is silver: the white sky and the bright bottom, hardly any of the water's own colour
		ALBEDO = max((L * bright_k * v_tr / op + v_glow * place_speck(v_c)) * water_exposure, vec3(0.0));
		if (big_v > 5.0) {      // a bead that has just burst (kind 1.4): only the ring of its skin is left, as bright as the crown of a bubble
			vec3 out_ = (cam + dot(v_c - cam, v) * v - v_c) / v_A, sx = normalize(cross(v, vec3(0.13, 0.98, 0.15))); float edge = length(out_), an = atan(dot(out_, cross(sx, v)), dot(out_, sx)) + v_lump.w;
			float torn = 0.5 + 0.32 * sin(2.0 * an) + 0.26 * sin(3.0 * an + 1.7) + 0.16 * sin(7.0 * an);      // the skin tears: rags of it, thick here and gone there, never a drawn circle
			float ring = smoothstep(mix(0.90, 0.52, clamp(torn, 0.0, 1.0)), 0.92, edge) * (1.0 - smoothstep(0.95, 1.0, edge)) * smoothstep(0.30, 0.52, torn);
			ALBEDO = max((veil(v, vec3(0.0, 1.0, 0.0), v_z) * bright_k * 8.0 * v_tr + v_glow * place_speck(v_c)) * water_exposure, vec3(0.0)); ALPHA = cov * v_alpha * ring; if (ALPHA < 0.004) discard;
		} else ALPHA = cov * v_alpha * op;
	}
}
