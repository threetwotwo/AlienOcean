// Fill one 0.3.0 (r4: the floor a face sees spans a few times its height)
// Fill one 0.2.0 (r2: undersides map, tunnels and ledges open sideways)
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
// the share of the floor a face looks down / out at that the sun reaches: for floor points it follows the refracted sun's ray up past
// the point's own height and asks whether the map stands above the ray there (soft over 0.35 m: no binary edges).
// r4 (gfill3, 20 Dec: the arch roof's underside went near black): a face h m over the floor sees the floor out to a few h, not the
// patch under it (a disc of radius R gives R^2 / (R^2 + h^2) of its irradiance): centre 0.2, a ring at 0.6 h 0.4, a ring at 1.5 h 0.4,
// so a roof over shaded sand still takes the sunlit sand at the tunnel's ends
float bc_lit(vec2 sand, float h1, float fy, vec2 slope) {   // the sand point's sun ray checked just over the floor and at the face's height
	float h2 = max(h1, fy + 0.9); h1 = fy + 0.3;
	float b1 = smoothstep(-0.1, 0.25, bc_top(sand + slope * max(h1 - fy, 0.0)) - h1);
	float b2 = smoothstep(-0.1, 0.25, bc_top(sand + slope * max(h2 - fy, 0.0)) - h2);
	return 1.0 - max(b1, b2);
}
float bounce_sun_share(vec3 p, vec3 n) {
	if (water_floor_cover_org.w < 0.5 || n.y > 0.5) return 1.0;
	float fy = water_floor_y;
	vec3 s = normalize(water_sun_w);
	vec2 slope = s.xz / max(s.y, 0.2);        // metres sideways per metre up along the sun's ray
	float h = max(p.y - fy, 0.3);
	vec2 c = p.xz + n.xz * 0.5 * h;           // the floor the face looks at: under it, or out from it for a wall
	float h1 = max(p.y, fy) + 0.05;
	float lit = 0.2 * bc_lit(c, h1, fy, slope);
	for (int k = 0; k < 8; k++) {
		float a = float(k) * 0.785398 + 0.39;
		vec2 d = vec2(cos(a), sin(a));
		lit += 0.05 * bc_lit(c + d * 0.6 * h, h1, fy, slope) + 0.05 * bc_lit(c + d * 1.5 * h, h1, fy, slope);
	}
	return lit;
}
// r2: the undersides seen from just over the floor looking up (water_floor_under, same square, u mirrored): where a roof stands
// over open water (the gate's tunnel, a ledge), rays under it still reach the sky sideways. -1e4 = nothing seen above (open sand,
// or the inside of a rock standing on the floor: then the rock fills from the floor up)
global uniform sampler2D water_floor_under : filter_linear;
float bc_bot(vec2 xz) {
	vec2 uv = (xz - water_floor_cover_org.xy) / water_floor_cover_org.z + 0.5;
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) return -1e4;
	vec4 h = textureLod(water_floor_under, vec2(1.0 - uv.x, uv.y), 0.0);
	return h.a > 0.5 ? h.r / max(h.g, 1e-4) : -1e4;
}
// the share of the sky (cosine weighted for the normal n) a point sees past the shapes in the maps: in 8 directions, the band of
// elevations the shapes at 0.6 / 1.5 / 3 m block (from an underside's elevation, or 0 for a solid column, up to a top's), and
// overhead (a roof over the point, sampled just out from the face so a wall does not see its own top) closes the zenith
float fill_f(float e, float ny) { return pow(sin(e), 1.0 + max(ny, 0.0)); }   // share of a face's sky below elevation e
float fill_sky_vis(vec3 p, vec3 n) {
	if (water_floor_cover_org.w < 0.5) return 1.0;
	vec2 q = p.xz + n.xz * 0.3;
	float tq = bc_top(q), bq = bc_bot(q);
	float roof = smoothstep(0.1, 0.5, tq - p.y) * (bq > p.y + 0.05 ? 1.0 : 0.0);   // a roof over open water above the point
	float sw = 0.0, vsum = 0.0;
	for (int k = 0; k < 8; k++) {
		float a = float(k) * 0.785398;
		vec2 d = vec2(cos(a), sin(a));
		float eL = 1.5708, eH = 0.0;
		for (int m = 0; m < 3; m++) {
			float r = m == 0 ? 0.6 : (m == 1 ? 1.5 : 3.0);
			vec2 s = q + d * r;
			float t = bc_top(s) - p.y;
			if (t <= 0.0) continue;
			float b = bc_bot(s) - p.y;
			eL = min(eL, b > 0.05 && b < t ? atan(b, r) : 0.0);
			eH = max(eH, atan(t, r));
		}
		eH = mix(eH, 1.5708, roof);   // under a roof: only the band under its edge stays open
		float v = eH <= 0.0 ? 1.0 : fill_f(min(eL, eH), n.y) + 1.0 - fill_f(eH, n.y);
		float w = max(0.0, 0.35 + dot(d, n.xz));
		vsum += w * v; sw += w;
	}
	return max(vsum / max(sw, 1e-4), 0.03);
}
vec3 fill_one_vis(vec3 p, vec3 n) {           // (sky, floor seen, floor's sunlit share) for water_physics w_fill_ratio_vis
	return vec3(fill_sky_vis(p, n), 1.0, bounce_sun_share(p, n));
}
