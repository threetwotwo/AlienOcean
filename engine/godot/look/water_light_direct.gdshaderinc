// The water's light on a thing and in its mirror, worked out in full (from look/creature_light, 28 Nov to 23 Dec 2026). Only look/water_light_table.gdshader and
// its test run this: a near fish asked for it seven times a pixel, 40,000 of its 55,000 instructions on the M1. The materials read the table (look/water_light_read).
// the sand's radiance as seen from depth z looking along d (d.y < 0) and the water between: the view quad's own model
// under a roof of rock (WorldRoot.roof_light, 1 = open water) no noon sun lies on the sand below: its bounce goes down with the sky's light.
// Without this a fish in a dark cave was lit from below as over the lagoon's sand, a pale belly at white (23 Dec, flashlight fish)
global uniform float water_roof;
// THE WATER BEHIND A THING IS THE WATER ITS MIRROR SHOWS (2 Jan 2027, school thread; Gary: "10/10 silver fish"). look/underwater_view draws the lagoon's glow where the sand lies near and the open sea's where
// it has fallen away, and a level's even haze over both ("sun": {"haze"}, look/god_rays). Creatures knew only the lagoon, with its floor at the level's own depth wherever they swam: over the drop-off a silver side
// was a quarter darker than the water it hung in above the level line and two thirds too bright under it, and a far fish never melted into the blue. Now both ask the same sums. (tests/run_fish_in_water.sh)
global uniform float god_haze;
global uniform vec4 god_beam_k;
vec3 wd_haze(float z, float dy, float L) {      // as look/god_rays god_light_from, in full sun
	if (god_haze <= 0.0) return vec3(0.0);
	if (dy > 1e-3) L = min(L, z / dy);
	vec3 kt = w_c_obj() - w_kd_at(z) * dy; kt.r -= 0.5 * (w_c_obj().r - w_c_eye().r); float k = max(kt.g, 0.04);
	return water_glow_k * water_fog_k / max(god_beam_k.z, 0.02) * water_es0 * w_Td(z) / max(water_sun_w.y, 0.05) * pow(w_direct_share(z), 1.0 - DE_F) * max(water_b - water_silt.x, vec3(0.0)) * 0.107 * god_haze
		* (1.0 - smoothstep(8.0, 20.0, water_eye_floor)) * (1.0 - exp(-k * L)) / k * exp(-(kt - kt.g) * min(0.5 * L, 0.8 / k));
}
// the water's own light along L m of d (L under 0: no floor there) as the picture draws it; sea: the open sea's share; side: w_sky_side
vec3 wd_water(vec3 d, float z, float L, vec3 ph, float sea, vec3 side) {
	if (L < 0.0) L = 1e4; float ocean = smoothstep(20.0, 120.0, water_eye_floor), uw = w_unified_w(z); WEye e = w_eye(z, ocean, ocean); e.deep *= side; e.deep_u *= side; vec3 g = vec3(0.0);
	if (sea < 1.0) g = w_glow_from(e.sun, e.sky * side, d, z, L, ph);
	if (sea > 0.0) g = mix(g, w_deep_from(e, d, L, ph), sea);
	if (uw > 0.0) g = mix(g, w_unified_from(e, d, L, ph), uw);
	return g + wd_haze(z, d.y, L);
}
// how much of that is the open sea's: by the depth there, and by how far the ground this way has fallen away
float wd_sea(vec3 d, float z, float L) { float none = w_no_floor(z, water_eye_floor); return L < 0.0 ? max(w_open(d), none) : w_sea_share(d, z, L, none); }
// the floor lies as low as the seabed under the eye (as w_fill has it), or lower where the ground falls away on that side
float wd_H() { return max(max(water_y - water_floor_y, 0.05), water_eye_floor); }
float wd_floor_dist(vec3 d, float z, float fell) { return w_floor_dist_at(d, z, max(fell, water_eye_floor - (water_y - water_floor_y))); }
float wd_sand_there(float z) { return 1.0 - smoothstep(-0.05, 4.0, z - wd_H()); }      // (under that floor a ray down meets none)
vec3 wd_sand() { float H = wd_H(); return (water_es0 * water_sun_in * water_bounce_tint * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H)) * water_sand.rgb * water_sand_k / PI; }
// the same sand as it is DRAWN there, its relief, its stones and its paint (the floor map's mean, as look/water_physics w_bounce_src has it): what a mirror shows. Of plain sand in full sun a silver belly was pinker than the floor under it
vec3 wd_sand_drawn() { float H = wd_H(); return water_floor_mean.w > 0.5 ? w_bounce_src(water_es0 * water_sun_in * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H)) / PI : wd_sand(); }
vec3 wd_seen_floor(vec3 d, float z, vec3 ph, vec3 c, vec3 sand) {      // ph: the sun's lobe (w_sun_phase at depth z along d); c: what the water takes of the sand (w_c_obj the light itself, w_c_eye as the eye sees a thing)
	float L = wd_floor_dist(d, z, w_fell(d)); vec3 g = wd_water(d, z, L, ph, wd_sea(d, z, L), w_sky_side(d));
	return L < 0.0 ? g : sand * wd_sand_there(z) * exp(-c * L) + g;
}
// the water's light on a surface at depth z with up = 0.5 + 0.5 n.y as w_fill; veil 1 = the bounce from below through the water between (cl_veil_bounce)
vec3 wd_fill(float z, float up, float veil) {
	vec3 f = w_fill(z, up);
	float H = max(water_eye_floor > 0.0 ? max(water_eye_floor, water_y - water_floor_y) : water_y - water_floor_y, 0.05);   // as w_fill
	vec3 eu_raw = (water_es0 * water_sun_in * water_bounce_tint * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H)) * water_sand.rgb * w_Tu_ratio(max(H, z), z);
	vec3 dn = normalize(vec3(0.35, -1.0, 0.0)); vec3 eu_v = PI * wd_seen_floor(dn, z, w_sun_phase(z, dot(dn, water_sun_w), max(water_sun_w.y, 0.05)), w_c_obj(), wd_sand());   // the lower hemisphere's mean ray (~70 deg down)
	// only the sand's part of the fill changes; the deep water's upwelling past the floor (w_fill's eu_deep) stays
	float k = veil * (1.0 - smoothstep(H, H + 10.0, z));
	vec3 sky = water_ek0 * water_sky_hue * w_Tu(z) * up / PI;      // (dimmed by the roof already)
	return sky + (f + (eu_v - eu_raw) * k * (1.0 - up) / PI - sky) * water_roof;
}
// The water's light arriving along direction r (world, y up) at depth z (nits): what a mirror there reflects. Down and
// level: the floor and the water's glow as the view quad draws them (so a silver flank mirrors the set's own veil, Denton's
// camouflage); up: the glow to the surface plus the sky through Snell's window (48.6 deg half-angle: irradiance Ek over the cone,
// radiance Ek / (pi sin^2 48.6)); outside the window the surface mirrors the water below, as the level glow. ph: w_sun_phase(z, r)
vec3 wd_env(vec3 r, float z, vec3 ph) {
	if (r.y < -0.02) return wd_seen_floor(r, z, ph, w_c_eye(), wd_sand_drawn()) * water_roof;
	vec3 a = normalize(vec3(r.x, max(r.y, 0.0), r.z) + vec3(0.0, 1e-3, 0.0)); return wd_water(a, z, -1.0, ph, wd_sea(a, z, -1.0), w_sky_side(a)) + water_ek0 * water_sky_hue * w_Tu(z) / (PI * 0.5625) * smoothstep(0.62, 0.70, r.y);
}
// round A12 (fish thread, 18 Dec): outside Snell's window the surface is a total-internal-reflection mirror of the water
// below (without it rays 10-38 deg up were darker than the level ray: a hole in the field). What the surface mirrors: the floor and
// glow seen from the surface along the mirrored ray, carried back down the path (exp(-(a + b) L), L = z / r.y). ph: w_sun_phase(0, the mirrored ray)
vec3 wd_env_tir(vec3 r, float z, vec3 ph) {
	if (r.y <= 1e-3) return vec3(0.0);
	return (1.0 - smoothstep(0.62, 0.70, r.y)) * wd_seen_floor(vec3(r.x, -r.y, r.z), 0.0, ph, w_c_obj(), wd_sand_drawn()) * exp(-w_c_obj() * z / r.y);
}
