// What the skins of the giant corals share (look/coral_tree.gdshader, look/giant_coral.gdshader): calm noise in the coral's own metres, and sparse lights on its wood.
float ct_h(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
const mat3 TURN = mat3(vec3(0.00, 0.80, 0.60), vec3(-0.80, 0.36, -0.48), vec3(-0.60, -0.48, 0.64));      // (its lattice lies askew: no grid shows on a limb)
vec4 ct_noise(vec3 x) {      // value noise and its slope
	x = TURN * x; vec3 i = floor(x), f = fract(x), u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0), du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	float a = ct_h(i), b = ct_h(i + vec3(1, 0, 0)), c = ct_h(i + vec3(0, 1, 0)), d = ct_h(i + vec3(1, 1, 0)), e = ct_h(i + vec3(0, 0, 1)), g = ct_h(i + vec3(1, 0, 1)), h = ct_h(i + vec3(0, 1, 1)), k = ct_h(i + vec3(1));
	float k1 = b - a, k2 = c - a, k3 = e - a, k4 = a - b - c + d, k5 = a - c - e + h, k6 = a - b - e + g, k7 = -a + b + c - d + e - g - h + k;
	return vec4(a + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z,
		(du * vec3(k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z, k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x, k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y)) * TURN);
}

// Sparse lights on the wood: single polyps in loose families with dark wood between, never an even dusting. Smaller than a pixel they keep their light, not their size.
float ct_specks(vec3 p, float px, float many, float CELL, float big) {      // many = the share of the places in a family that hold one, CELL = m from place to place, big = the largest (m)
	float fam = smoothstep(0.48, 0.70, ct_noise(p * 0.8 + 31.0).x); if (fam <= 0.0) return 0.0;
	vec3 q = p / CELL, i0 = floor(q - 0.5); float sum = 0.0;
	for (int k = 0; k < 8; k++) {
		vec3 i = i0 + vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2)); float h = ct_h(i + 5.3); if (h > many * fam) continue;
		vec3 c = (i + 0.3 + 0.4 * vec3(ct_h(i + 1.7), ct_h(i + 11.1), ct_h(i + 23.9))) * CELL;
		float r = big * mix(0.33, 1.0, pow(fract(h * 37.0), 2.0)), r1 = max(r, 0.9 * px); float d = length(p - c);
		sum += (r * r) / (r1 * r1) * (1.0 - smoothstep(0.35 * r1, r1, d));
	}
	return min(sum, 1.0);
}

// The closed ones: low warts, touching here, apart there. x = height, yzw = slope
vec4 warts(vec3 p, float cell, float fat) {
	vec3 q = TURN * p / cell, i0 = floor(q - 0.5); vec4 best = vec4(0.0);
	for (int k = 0; k < 8; k++) { vec3 i = i0 + vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2)); float h = ct_h(i + 3.1); vec3 c = q - (i + 0.10 + 0.80 * vec3(h, fract(h * 17.3), fract(h * 91.7))); float r = (0.42 + 0.34 * fract(h * 37.0)) * fat, e = max(1.0 - dot(c, c) / (r * r), 0.0); e *= e; if (e > best.x) best = vec4(e, -4.0 * c / r * sqrt(e)); }
	return vec4(best.x, best.yzw * TURN);
}
// Open polyps lying on the skin: x = the flower (arms and rim), y = its dark mouth, zw = the way out from its middle in the skin's two directions (A, B). many = the share of the places that hold one.
vec4 open_polyps(vec3 p, vec3 n, vec3 A, vec3 B, float many, float cell, out float round_) {      // round_ = the shade in which each of them stands
	round_ = 0.0;
	vec3 q = TURN * p / cell, i0 = floor(q - 0.5), nq = TURN * n; vec4 best = vec4(0.0); float top = -1.0;
	for (int k = 0; k < 8; k++) {
		vec3 i = i0 + vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2)); float h = ct_h(i + 7.7); if (h > many) continue;
		vec3 v = q - (i + 0.22 + 0.56 * vec3(ct_h(i + 1.3), ct_h(i + 12.9), ct_h(i + 27.1))); float off = dot(v, nq); v -= nq * off; float here = 1.0 - smoothstep(0.42, 0.62, abs(off)); if (here <= 0.0) continue;
		float R = mix(0.15, 0.47, pow(fract(h * 53.0), 1.4)) * (0.6 + 0.4 * smoothstep(0.0, 0.25, many - h)) * mix(0.55, 1.12, smoothstep(0.10, 0.75, many)), r = length(v) / R; if (r > 1.45) continue; round_ = max(round_, (1.0 - smoothstep(0.75, 1.45, r)) * here); if (r > 1.0) continue;
		vec3 w = v * TURN; vec2 e = vec2(dot(w, A), dot(w, B)); float arm = 0.5 + 0.5 * cos(8.0 * atan(e.y, e.x) + h * 40.0), edge = mix(0.60, 1.0, arm); float f = (1.0 - smoothstep(edge - 0.16, edge, r)) * here; if (f * (1.0 - 0.3 * r) <= top) continue;
		top = f * (1.0 - 0.3 * r); best = vec4(f * mix(0.72, 1.0, arm) * mix(0.45, 1.0, fract(h * 91.0)), f * (1.0 - smoothstep(0.16, 0.30, r)), e / max(length(e), 1e-4) * f * smoothstep(0.1, 0.8, r));
	}
	return best;
}
// How much light the pigment in a giant coral's flesh gives back of the little blue (its paint times this, times its tone)
float ct_pigment(vec3 blue, float z, float d) { return mix(0.85, 1.55, smoothstep(2.0, 16.0, d)) * smoothstep(5.0, 20.0, z) * dot(blue, vec3(0.0, 0.3, 0.7)); }
// The whole canopy's faint light at night on flesh that faces up so much
vec3 ct_canopy(vec3 alb, float up) { return 0.60 * (alb + 0.02) * min(1.0, 0.13 / max(max(alb.r, max(alb.g, alb.b)), 1e-3)) * vec3(0.95, 0.75, 1.0) * (0.35 + 0.65 * max(up, 0.0)); }
