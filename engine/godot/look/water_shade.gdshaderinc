// Water in a rock's shadow 0.1.0 (water and light thread, 22 Dec 2026). The haze along a view ray took the sun at full strength everywhere, also in
// the water under an arch or a ledge, so an opening showed no beam: lit and shaded water looked the same (lead's gap 3, light shafts).
// Here a point in the water asks the floor map (adapters/godot/sea_floor_map.gd: the height of what stands there, seen from above) whether
// rock stands between it and the sun. The shafts' sum along each view ray (look/god_rays.gdshaderinc, GOD_LIT) asks it at every step, so
// beams between rocks draw themselves, anywhere, from the rocks that are there; nothing is placed. Limits: one height per 0.19 m column (an arch counts as solid down to the sand only for the
// sun, which comes from above, so its shadow is right), still things only (the map skips movers), 96 m round the eye.
// Include after water_physics and before god_rays; the includer declares water_floor_height and water_floor_org.
global uniform float water_rock_shade;   // 1 = rock shades the water's haze, 0 = off (WorldRoot.ROCK_SHADE)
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
// the shafts' sum asks it per step (look/god_rays.gdshaderinc GOD_LIT)
#define GOD_LIT(q) (water_rock_shade > 0.5 ? w_sun_at(q) : 1.0)
