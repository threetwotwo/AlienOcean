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

