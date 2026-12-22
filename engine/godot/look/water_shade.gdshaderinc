// Water in a rock's shadow 0.1.0 (water and light thread, 22 Dec 2026). The haze along a view ray took the sun at full strength everywhere, also in
// the water under an arch or a ledge, so an opening showed no beam: lit and shaded water looked the same (lead's gap 3, light shafts).
// Here the ray is walked in WSO_N steps and each point asks the floor map (adapters/godot/sea_floor_map.gd: the height of what stands
// there, seen from above) whether rock stands between it and the sun. The share of the ray's haze that does get the beam scales the
// sun's part of the haze (w_glow_sun) and the caustic shafts (god_rays). Beams between rocks then draw themselves, anywhere, from the
// rocks that are there; nothing is placed. Limits: one height per 0.19 m column (an arch counts as solid down to the sand only for the
// sun, which comes from above, so its shadow is right), still things only (the map skips movers), 96 m round the eye.
// Include after water_physics; the includer declares water_floor_height and water_floor_org.
global uniform float water_rock_shade;   // 1 = rock shades the water's haze, 0 = off (WorldRoot.ROCK_SHADE)
const int WSO_N = 10;
float w_rock_top(vec2 xz) {
	vec2 uv = (xz - water_floor_org.xy) / water_floor_org.z + 0.5;
	if (water_floor_org.w < 0.5 || any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) return -1e9;
	vec4 h = textureLod(water_floor_height, uv, 0.0);
	return h.a > 0.5 ? h.r / max(h.g, 1e-4) : -1e9;
}
// 1 = the refracted sun reaches p. The sun stands high (refraction keeps it within 48 deg of straight up), so three looks up its path do
float w_sun_at(vec3 p) {
	vec3 s = water_sun_w / max(water_sun_w.y, 0.25);
	float up = max(water_y - p.y, 0.0), lit = 1.0;
	for (int k = 0; k < 3; k++) {
		vec3 q = p + s * up * (float(k) * 0.4 + 0.06);
		lit = min(lit, 1.0 - smoothstep(0.0, 0.25, w_rock_top(q.xz) - q.y));
	}
	return lit;
}
// the share of the ray's haze whose water the sun reaches, each point weighted by how much of its light gets to the eye
float w_sun_open(vec3 cam, vec3 d, float L, vec2 frag, float frame8) {
	float zc = water_y - cam.y;
	if (zc <= 0.0 || zc > 12.0 || water_floor_org.w < 0.5) return 1.0;
	float c = w_c_obj().g;
	float Lm = min(min(L, d.y > 1e-3 ? zc / d.y : L), 30.0);
	float j = fract(52.9829189 * fract(dot(frag, vec2(0.06711056, 0.00583715))) + frame8 * 0.618034);   // as god_acc: a new start per pixel and frame
	float acc = 0.0, ws = 0.0, t0 = 0.0;
	for (int i = 0; i < WSO_N; i++) {   // steps grow with distance: fine near the eye, where a beam is seen
		float u = (float(i) + 1.0) / float(WSO_N), t1 = Lm * u * u;
		float t = mix(t0, t1, j), w = (t1 - t0) * exp(-c * t);
		acc += w * w_sun_at(cam + d * t); ws += w; t0 = t1;
	}
	float far = exp(-c * Lm) / c * (1.0 - exp(-c * max(L - Lm, 0.0)));   // past the walk: open water
	return (acc + far) / max(ws + far, 1e-6);
}
