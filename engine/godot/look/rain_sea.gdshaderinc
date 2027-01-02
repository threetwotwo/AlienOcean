// RAIN ON THE SEA 0.1.0 (1 Jan 2027, rain thread). Each drop leaves a ring: a short train of ripples two to four centimetres long that runs out at about .25 m/s and is gone in under half a second.
// Close by each ring is drawn; where a pixel is too wide for that the rings stay as roughness, and the mirror turns matt, as on photographs of a sea in rain.
// rain_rings(still, footprint m): xy = slope, z = the slope's variance that is not drawn. Sums only, no picture read.
#include "res://look/rain_air.gdshaderinc"
vec3 rain_rings(vec2 p, float fp) {
	if (rain_k.x <= 0.0) return vec3(0.0);
	vec3 o = vec3(0.0);
	for (int l = 0; l < RAIN_NETS; l++) {
		float s, life, age, own; vec2 ax, at; rain_net(l, s, life, ax); bool big = l > 3; float lam = big ? 0.042 : 0.020, far_ = smoothstep(0.55, 0.2, fp / lam); o.z += (big ? 0.0045 : 0.0070) * (1.0 - far_); if (far_ <= 0.0) continue;
		vec2 q = vec2(dot(p, ax), dot(p, vec2(-ax.y, ax.x))) / s; if (!rain_hit(l, ivec2(floor(q)), life, at, age, own)) continue;
		vec2 r = (fract(q) - 0.5 - at) * s; float m = length(r) + 1e-5, front = (0.03 + 0.34 * age) * s, x = (m - front) / lam, w = exp(-x * x * 1.1) * pow(1.0 - age, 1.4) * smoothstep(0.0, 0.08, age);
		o.xy += far_ * (big ? 0.34 : 0.36) * (0.45 + 0.75 * rain_h3(l, int(floor(q.x)), int(floor(q.y))).y) * w * sin(6.2832 * x) * (r.x * ax + r.y * vec2(-ax.y, ax.x)) / m;
	}
	o.z *= rain_k.x; return o;
}
