// Kept sun shade 0.1.0 (speed thread, 28 Dec 2026): the shade of what stands still, read from pictures along the sun's beam that are drawn once and kept (adapters/godot/kept_shade.gd, where the why and the
// lay-out stand). Four rings round the eye, each a torus of KEPT_N x KEPT_N texels, layer 0 the finest; layer 4 = what sways, drawn each frame, layer 5 = a quarter of its width once more, finer, while a fish is close to the eye. A texel holds how far along the beam the first thing stands.
// look/sun_screen.glsl reads it softly once a pixel and hands it on in sun_kept_tex; a material asks with SUN_ATT(wpos) in its light(), in place of ATTENUATION. While nothing is kept (kept_v.w 0) Godot's
// own shadow map is drawn and SUN_ATT is ATTENUATION as ever.
const float KEPT_N = 2048.0;
const float KEPT_DEEP = 160.0;      // m along the beam a texel can tell, kept_u.w its beginning
const vec4 KEPT_SIZE = vec4(10.24, 25.6, 64.0, 160.0);      // m, a ring's whole width
const float KEPT_CLOSE = 4.0;      // how much narrower layer 5 is than layer 4
#ifndef KEPT_PASS
global uniform highp sampler2DArray kept_tex : filter_nearest, repeat_enable;
global uniform vec4 kept_u;      // across the beam, and where along it a texel's depth begins
global uniform vec4 kept_v;      // the other way across, 1 = kept, 2 = and layer 5 is drawn
global uniform vec4 kept_t;      // the way of the beam, tan of half the sun's width
global uniform vec4 kept_a; global uniform vec4 kept_b; global uniform vec4 kept_c; global uniform vec4 kept_d;      // what of each ring stands ready: from (x, y) to (z, w), m across the beam
global uniform vec4 kept_s;      // the swaying things' picture: its middle, half its width (0 = none), the shade's strength
global uniform sampler2D sun_kept_tex : filter_nearest, repeat_disable;
#endif
float kept_gap(vec4 b, vec2 p) { return min(min(p.x - b.x, b.z - p.x), min(p.y - b.y, b.w - p.y)); }
#ifdef KEPT_PASS
// is the beam cut on its way to depth s at p? (1 = yes)
float kept_cut(int ring, float size, vec2 p, float s, out float at) {
	at = textureLod(kept_tex, vec3(p / size, float(ring)), 0.0).r * KEPT_DEEP;
	if (kept_s.z > 0.0) { vec2 q = (p - kept_s.xy) / (2.0 * kept_s.z) + 0.5; 
		vec2 c = (q - 0.5) * KEPT_CLOSE + 0.5; bool near = kept_v.w > 1.5 && all(greaterThan(c, vec2(0.0))) && all(lessThan(c, vec2(0.999)));      // (one look either way: what throws is the same in both)
		if (near || (all(greaterThan(q, vec2(0.0))) && all(lessThan(q, vec2(0.999))))) at = min(at, textureLod(kept_tex, near ? vec3(c, 5.0) : vec3(q, 4.0), 0.0).r * KEPT_DEEP); }
	return at < s ? 1.0 : 0.0;
}
vec2 kept_turn(int i, int n, float rot) { float r = sqrt((float(i) + 0.5) / float(n)), a = float(i) * 2.39996 + rot; return vec2(cos(a), sin(a)) * r; }
// how much of the sun is left at w (n = its normal, 0 = not known). rnd: 0 to 1, another one each pixel and frame. soft: looks for the way to what throws
float kept_shade(vec3 w, vec3 n, float rnd, int soft, int looks) {
	vec2 p = vec2(dot(w, kept_u.xyz), dot(w, kept_v.xyz)); int ring = -1; float size = 0.0;
	float rim = 0.012 + 0.04 * rnd;      // (a ring gives way to the next one over a twentieth of its width, pixel by pixel)
	if (kept_gap(kept_a, p) > rim * KEPT_SIZE.x) { ring = 0; size = KEPT_SIZE.x; }
	else if (kept_gap(kept_b, p) > rim * KEPT_SIZE.y) { ring = 1; size = KEPT_SIZE.y; }
	else if (kept_gap(kept_c, p) > rim * KEPT_SIZE.z) { ring = 2; size = KEPT_SIZE.z; }
	else if (kept_gap(kept_d, p) > rim * KEPT_SIZE.w) { ring = 3; size = KEPT_SIZE.w; }
	if (ring < 0) return 1.0;
	float tx = size / KEPT_N; w += n * (1.5 * tx);
	p = vec2(dot(w, kept_u.xyz), dot(w, kept_v.xyz)); float s = dot(w, kept_t.xyz) - kept_u.w - (tx + 0.002), at, rot = 6.2832 * rnd, r = 1.0 * tx;
	vec2 up = -vec2(dot(n, kept_u.xyz), dot(n, kept_v.xyz)) / min(dot(n, kept_t.xyz), -0.2);      // the ground itself goes on along its slope: what is looked at beside p is asked at the ground's height there, or a slope shades itself
	if (soft > 0) {
		float far = 5.0 * kept_t.w, sum = 0.0, n_ = 0.0;      // (what hangs up to 5 m over a place is looked for, the near things first)
		vec2 e = abs(p - kept_s.xy); bool small = kept_v.w > 1.5 && max(e.x, e.y) * KEPT_CLOSE < kept_s.z;      // a fish is close: most of ten looks spread over 25 cm go past a fish of 3 cm, so every other one stays near
		for (int i = 0; i < soft; i++) { vec2 v = kept_turn(i, soft, rot); v *= length(v) * max(small && (i & 1) == 1 ? far * 0.15 : far, 2.0 * tx); if (kept_cut(ring, size, p + v, s + dot(up, v), at) > 0.5) { sum += at; n_ += 1.0; } }
		if (n_ < 0.5) return 1.0;
		r = max((s - sum / n_) * kept_t.w, r);
	}
	float cut = 0.0; for (int i = 0; i < looks; i++) { vec2 v = kept_turn(i, looks, rot + 1.7) * r; cut += kept_cut(ring, size, p + v, s + dot(up, v), at); }
	return 1.0 - kept_s.w * cut / float(looks);
}
#else
float kept_plain(vec3 w) {      // (short on purpose: it is carried by every lit program)
	vec2 p = vec2(dot(w, kept_u.xyz), dot(w, kept_v.xyz)); int ring = kept_gap(kept_b, p) > 0.1 ? 1 : 2; float size = ring == 1 ? KEPT_SIZE.y : KEPT_SIZE.z;
	if (ring == 2 && kept_gap(kept_c, p) < 0.1) return 1.0;
	return 1.0 - kept_s.w * step(textureLod(kept_tex, vec3(p / size, float(ring)), 0.0).r * KEPT_DEEP, dot(w, kept_t.xyz) - kept_u.w - 0.06);
}
// what the pass worked out for this pixel; where it is not this thing's own (another camera, something see-through in front) one plain look
float kept_seen(vec4 seen, vec2 frag, vec3 w) {
	if (kept_v.w < 0.5) return 1.0;
	return seen.a > 0.5 ? texelFetch(sun_kept_tex, ivec2(frag), 0).r : kept_plain(w);
}
// how much of the sun reaches w, asked where no picture was worked out: soft life asks at the outside of its own crown, so that what it throws itself does not count. Four looks round w, r metres wide, turned from pixel to pixel and from frame to frame (frame8 = sea_god.y)
float kept_free(vec3 w, float r, vec2 frag, float frame8) {
	vec2 p = vec2(dot(w, kept_u.xyz), dot(w, kept_v.xyz)); int ring = kept_gap(kept_a, p) > 0.2 ? 0 : kept_gap(kept_b, p) > 0.1 ? 1 : 2; float size = KEPT_SIZE[ring], s = dot(w, kept_t.xyz) - kept_u.w - 0.03, cut = 0.0;
	if (ring == 2 && kept_gap(kept_c, p) < 0.1) return 1.0;
	float a = 6.2832 * fract(52.9829189 * fract(dot(frag + 5.588 * frame8, vec2(0.06711056, 0.00583715)))); vec2 v = vec2(cos(a), sin(a)) * r;
	for (int i = 0; i < 4; i++) {
		vec2 o = p + v * (0.35 + 0.2 * float(i)); v = vec2(-v.y, v.x); float at = textureLod(kept_tex, vec3(o / size, float(ring)), 0.0).r;
		if (kept_s.z > 0.0) { vec2 q = (o - kept_s.xy) / (2.0 * kept_s.z) + 0.5; if (all(greaterThan(q, vec2(0.0))) && all(lessThan(q, vec2(0.999)))) at = min(at, textureLod(kept_tex, vec3(q, 4.0), 0.0).r); }
		cut += step(at * KEPT_DEEP, s);
	}
	return 1.0 - kept_s.w * 0.25 * cut;
}
#include "res://look/school_shade.gdshaderinc"      // what a school of thousands takes of the sun
// How much sun reaches the water round w past what stands still, 0 to 1; the one who asks (the girl, Atlas) is not in that picture. For vertex(): a mean of five looks a hand or two apart, soft at a beam's edge.
// Our looks give a side that turns from the sun a fixed share of it, so a body's own shadow does not count twice; in the shade of a rock the rims of her folds wore sun that never came, and the
// rest stood beside them as brown-black blotches (the First Cave's way out, Gary, 2 Jan 2027: "Girl looks weirdly shaded"). 1 while nothing is kept
float sun_round(vec3 w) {
	float sc = school_left(w).r; if (kept_v.w < 0.5) return sc;      // (a school of thousands over her shades her as a rock does)
	float r = 0.18; return sc * 0.2 * (kept_plain(w) + kept_plain(w + kept_u.xyz * r) + kept_plain(w - kept_u.xyz * r) + kept_plain(w + kept_v.xyz * r) + kept_plain(w - kept_v.xyz * r));
}
#ifdef SCHOOL_BY_CORNER      // (the includer asks it at its corners: look/creature_light.gdshaderinc)
#define SUN_ATT(wpos) (LIGHT_IS_DIRECTIONAL ? ATTENUATION * kept_seen(SUN_SCREEN(wpos), FRAGCOORD.xy, wpos) : ATTENUATION)
#else
#define SUN_ATT(wpos) (LIGHT_IS_DIRECTIONAL ? ATTENUATION * kept_seen(SUN_SCREEN(wpos), FRAGCOORD.xy, wpos) * school_left(wpos).r : ATTENUATION)
#endif
#endif
