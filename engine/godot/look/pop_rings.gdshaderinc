#ifndef POP_RINGS
#define POP_RINGS
// The ring a bubble leaves on the water as it opens (bubble thread, 27 Dec 2026). Up to eight at a time, set by adapters/godot/bubbles.gd: x, z, when (s), how hard (0 = none).
// A short train of ripples about 4 cm long runs out at the speed such ripples have (.23 m/s), lower the wider it is, gone in a second and a half.
global uniform float bub_now;
global uniform vec4 bub_ring0; global uniform vec4 bub_ring1; global uniform vec4 bub_ring2; global uniform vec4 bub_ring3;
global uniform vec4 bub_ring4; global uniform vec4 bub_ring5; global uniform vec4 bub_ring6; global uniform vec4 bub_ring7;
vec2 pop_one(vec2 at, vec4 q, float px) {      // the slope it adds at a spot (world x, z)
	float age = bub_now - q.z; if (q.w <= 0.0 || age < 0.0 || age > 1.5) return vec2(0.0);
	vec2 d = at - q.xy; float r = length(d), far = 0.02 + 0.23 * age, w = 0.020 + 0.030 * age, x = (r - far) / w; if (abs(x) > 3.0) return vec2(0.0);
	float own = fract(q.z * 7.31), k = mix(115.0, 205.0, own); r += 0.006 * sin(3.0 * atan(d.y, d.x) + own * 40.0) * min(age * 3.0, 1.0);      // no two alike, none a perfect circle
	return d / max(r, 1e-3) * q.w * 0.42 * exp(-x * x - age / 0.55) / (1.0 + far / 0.10) * sin(k * (r - far)) * exp(-0.5 * k * k * px * px * 0.1);
}
vec2 pop_slope(vec2 at, float px) {      // px: m a pixel covers there
	return pop_one(at, bub_ring0, px) + pop_one(at, bub_ring1, px) + pop_one(at, bub_ring2, px) + pop_one(at, bub_ring3, px) + pop_one(at, bub_ring4, px) + pop_one(at, bub_ring5, px) + pop_one(at, bub_ring6, px) + pop_one(at, bub_ring7, px);
}
#endif
