// Coral grain 0.1.0 (coral shapes thread, 18 Dec 2026; in-game critic 18 Dec gap 8: "corals read as smooth blobs, no fine surface detail").
// Port of the colony maker's centimetre surface layer (life/colony_maker/colony.js surfH type3 "lumps" / "tips", KIND_SURF per kind,
// v9c: the layer that still reads at 1-6 m) as a procedural object-space height whose gradient bends the normal, plus a cavity term
// that darkens the lows. One shared include for every coral material (dress pieces: seabed_surface and rock_surface).
// Pixel-footprint fade (colony.js fade(): 2 -> 5 px per feature) so it never turns into sub-pixel stipple (R10: noise is not detail).
// Analytic gradients (no screen-space dFdx of the height: the 2x2 quad moire of 11 Dec).
// Kinds and sizes: dress_cell.CORAL_GRAIN (from KIND_SURF type3, sizes x CG_STYLE for the stylised read at game distance).
uniform int cg_type = 0;          // 0 off, 1 lumps (massive: brain, boulder, finger, cathedral), 2 tips (branch/plate: table, staghorn, cup, fan)
uniform float cg_size = 0.04;     // feature spacing (m)
uniform float cg_depth = 0.004;   // relief (m): the normal bend is depth / size
uniform float cg_cav = 0.35;      // how much the lows darken the paint
uniform float cg_k = 1.0;         // master strength (A/B: AO_CORAL_GRAIN=0 sets 0)

vec3 cg_hash3(vec3 p) {           // integer-free float hash (Dave Hoskins hash33): no repeat inside a colony
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}
float cg_hash1(vec3 p) { return cg_hash3(p).x; }

// value noise with its analytic gradient (quintic fade): returns (value 0..1, d/dx, d/dy, d/dz)
vec4 cg_vnoise(vec3 x) {
	vec3 i = floor(x), f = fract(x);
	vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0), du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	float a = cg_hash1(i), b = cg_hash1(i + vec3(1, 0, 0)), c = cg_hash1(i + vec3(0, 1, 0)), d = cg_hash1(i + vec3(1, 1, 0));
	float e = cg_hash1(i + vec3(0, 0, 1)), g = cg_hash1(i + vec3(1, 0, 1)), h = cg_hash1(i + vec3(0, 1, 1)), k = cg_hash1(i + vec3(1, 1, 1));
	float k0 = a, k1 = b - a, k2 = c - a, k3 = e - a, k4 = a - b - c + d, k5 = a - c - e + h, k6 = a - b - e + g, k7 = -a + b + c - d + e - g - h + k;
	float v = k0 + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z;
	vec3 dv = du * vec3(k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z, k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x, k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y);
	return vec4(v, dv);
}

// nearest feature point (Worley F1) and the vector to it: one bump per cell, gradient = radial
vec4 cg_worley(vec3 x) {
	vec3 i = floor(x), f = fract(x); float best = 8.0; vec3 bv = vec3(0.0);
	for (int kz = -1; kz <= 1; kz++) for (int ky = -1; ky <= 1; ky++) for (int kx = -1; kx <= 1; kx++) {
		vec3 o = vec3(float(kx), float(ky), float(kz)); vec3 r = o + 0.15 + 0.7 * cg_hash3(i + o) - f; float dd = dot(r, r);
		if (dd < best) { best = dd; bv = r; } }
	return vec4(sqrt(best), bv);
}

// height gradient (object space, per metre; tangent part only is used) and cavity 0..1 at object point p (m), object normal n, px_m = m per pixel
vec4 coral_grain(vec3 p, vec3 n, float px_m) {
	if (cg_type == 0 || cg_k <= 0.0) return vec4(0.0);
	float s = cg_size, fade = smoothstep(2.0, 5.0, s / max(px_m, 1e-6)) * cg_k;
	if (fade <= 0.001) return vec4(0.0);
	vec3 q = p / s; vec3 g = vec3(0.0); float cav = 0.0;
	if (cg_type == 1) {
		// lumps (colony.js type3 lumps): rounded hummocks of smooth noise (two octaves), dark lows between
		vec4 a1 = cg_vnoise(q), a2 = cg_vnoise(2.0 * q + vec3(5.3, 0.0, 0.0));
		float a = (a1.x + 0.5 * a2.x) / 1.5; vec3 da = (a1.yzw + a2.yzw) / 1.5;       // d/dq (the 2x of octave 2 folded in)
		float t = clamp((a - 0.2) / 0.55, 0.0, 1.0), dk = 6.0 * t * (1.0 - t) / 0.55;   // smoothstep(0.2, 0.75, a) and its slope
		g = cg_depth * dk * da / s;
		cav = (1.0 - smoothstep(0.15, 0.5, a));
	} else {
		// tips (colony.js type3 tips: branchlet/corallite tips with dark gaps): one rounded bump per cell, the gaps dark
		vec4 w = cg_worley(q); float r0 = 0.45, t = clamp(1.0 - w.x / r0, 0.0, 1.0);
		float hb = t * t * (3.0 - 2.0 * t), dh = -6.0 * t * (1.0 - t) / r0;            // dh/dF1
		g = cg_depth * dh * (-w.yzw / max(w.x, 1e-4)) / s;                             // dF1/dq = -(r)/|r| (r points to the feature)
		cav = 1.0 - hb;
	}
	g -= n * dot(g, n);
	return vec4(g * fade, cav * fade);
}

// bend a view-space normal by an object-space height gradient (surface gradient: n' = normalize(n - grad))
vec3 coral_grain_normal(vec3 nrm_view, vec3 g_obj, mat4 modelview) {
	vec3 gv = (modelview * vec4(g_obj, 0.0)).xyz;
	gv -= nrm_view * dot(gv, nrm_view);
	return normalize(nrm_view - gv);
}
