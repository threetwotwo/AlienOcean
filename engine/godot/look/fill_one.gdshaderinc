// Fill one 0.1.0 (look thread, 20 Dec; engine-gap step 2, lever AO_FILL_ONE=1, off by default): the water's diffuse light (sky from
// above, the floor's bounce from below: water_physics w_fill) through the shapes that block it, from the floor map's top heights
// (adapters/godot/sea_floor_map.gd; a copy, water_floor_cover: the rocks are drawn into the capture and a shader can't bind the
// viewport it is drawn into). Replaces SDFGI's ambient (one field at z_ref, ~0.5 m cells) for the world's static surfaces.
// Measured gap it closes (engine_gap_dec19 step 0, Blender r7ap): the game's sky share of the light is ~2x Blender's on rock and
// sand, and Blender's shade is mostly the sun's own bounce; critics gaoalb/gaoalb2: contact darkening (rock on sand, under ledges)
// wanted, not crease darkening. The map's texel (~19 cm) is the scale of the occlusion: forms, not grain.
// Include after water_physics.gdshaderinc.
global uniform sampler2D water_floor_cover : filter_linear;
global uniform vec4 water_floor_cover_org;   // centre x, centre z (Godot), size m, 1 = valid
float bc_top(vec2 xz) {                       // the map's top height (world y) at Godot x, z; -1e4 = nothing / off the map
	vec2 uv = (xz - water_floor_cover_org.xy) / water_floor_cover_org.z + 0.5;
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) return -1e4;
	vec4 h = textureLod(water_floor_cover, uv, 0.0);
	return h.a > 0.5 ? h.r / max(h.g, 1e-4) : -1e4;
}
// the share of the floor patch a face looks down / out at that the sun reaches: for 5 floor points it follows the refracted sun's
// ray up past the point's own height and asks whether the map stands above the ray there (soft over 0.35 m: no binary edges)
float bounce_sun_share(vec3 p, vec3 n) {
	if (water_floor_cover_org.w < 0.5 || n.y > 0.5) return 1.0;
	float fy = water_floor_y;
	vec3 s = normalize(water_sun_w);
	vec2 slope = s.xz / max(s.y, 0.2);        // metres sideways per metre up along the sun's ray
	vec2 c = p.xz + n.xz * 0.5 * max(p.y - fy, 0.3);   // the floor the face looks at: under it, or out from it for a wall
	float lit = 0.0;
	for (int i = 0; i < 5; i++) {
		vec2 o = i == 0 ? vec2(0.0) : 0.35 * vec2(i == 1 ? 1.0 : i == 2 ? -1.0 : 0.0, i == 3 ? 1.0 : i == 4 ? -1.0 : 0.0);
		vec2 sand = c + o;
		float h1 = max(p.y, fy) + 0.05, h2 = h1 + 0.55;
		float b1 = smoothstep(-0.1, 0.25, bc_top(sand + slope * max(h1 - fy, 0.0)) - h1);
		float b2 = smoothstep(-0.1, 0.25, bc_top(sand + slope * max(h2 - fy, 0.0)) - h2);
		lit += 1.0 - max(b1, b2);
	}
	return lit / 5.0;
}
// the share of the sky (cosine weighted for the normal n) a point sees past the map's tops: overhead (something above the point,
// sampled just out from the face so a wall does not see its own top) and the horizon in 8 directions at 0.6 / 1.5 / 3 m
float fill_sky_vis(vec3 p, vec3 n) {
	if (water_floor_cover_org.w < 0.5) return 1.0;
	vec2 q = p.xz + n.xz * 0.3;
	float over = smoothstep(0.1, 0.5, bc_top(q) - p.y);
	float sw = 0.0, vsum = 0.0;
	for (int k = 0; k < 8; k++) {
		float a = float(k) * 0.785398;
		vec2 d = vec2(cos(a), sin(a));
		float t = 0.0;
		t = max(t, (bc_top(q + d * 0.6) - p.y) / 0.6);
		t = max(t, (bc_top(q + d * 1.5) - p.y) / 1.5);
		t = max(t, (bc_top(q + d * 3.0) - p.y) / 3.0);
		float sh = t / sqrt(1.0 + t * t);     // sine of the horizon's elevation
		// a level face loses sin^2 of its sky to a horizon all round, an upright one ~sin in the directions it faces
		float v = 1.0 - pow(sh, 1.0 + max(n.y, 0.0));
		float w = max(0.0, 0.35 + dot(d, n.xz));
		vsum += w * v; sw += w;
	}
	return max((1.0 - over) * vsum / max(sw, 1e-4), 0.03);
}
vec3 fill_one_vis(vec3 p, vec3 n) {           // (sky, floor seen, floor's sunlit share) for water_physics w_fill_ratio_vis
	return vec3(fill_sky_vis(p, n), 1.0, bounce_sun_share(p, n));
}
