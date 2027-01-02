// The water's light on a thing and in its mirror, worked out in full (from look/creature_light, 28 Nov to 23 Dec 2026). Only look/water_light_table.gdshader and
// its test run this: a near fish asked for it seven times a pixel, 40,000 of its 55,000 instructions on the M1. The materials read the table (look/water_light_read).
// the sand's radiance as seen from depth z looking along d (d.y < 0) and the water between: the view quad's own model
// under a roof of rock (WorldRoot.roof_light, 1 = open water) no noon sun lies on the sand below: its bounce goes down with the sky's light.
// Without this a fish in a dark cave was lit from below as over the lagoon's sand, a pale belly at white (23 Dec, flashlight fish)
global uniform float water_roof;
vec3 wd_seen_floor(vec3 d, float z, vec3 ph, vec3 c) {      // ph: the sun's lobe (w_sun_phase at depth z along d); c: what the water takes of the sand (w_c_obj the light itself, w_c_eye as the eye sees a thing)
	float L = w_floor_dist(d, z);
	if (L < 0.0) return w_glow_by(d, z, 1e4, ph);
	return w_floor_nits_by(water_bounce_tint) * exp(-c * L) + w_glow_by(d, z, L, ph);
}
// the water's light on a surface at depth z with up = 0.5 + 0.5 n.y as w_fill; veil 1 = the bounce from below through the water between (cl_veil_bounce)
vec3 wd_fill(float z, float up, float veil) {
	vec3 f = w_fill(z, up);
	float H = max(water_eye_floor > 0.0 ? max(water_eye_floor, water_y - water_floor_y) : water_y - water_floor_y, 0.05);   // as w_fill
	vec3 eu_raw = (water_es0 * water_sun_in * water_bounce_tint * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H)) * water_sand.rgb * w_Tu_ratio(max(H, z), z);
	vec3 dn = normalize(vec3(0.35, -1.0, 0.0)); vec3 eu_v = PI * wd_seen_floor(dn, z, w_sun_phase(z, dot(dn, water_sun_w), max(water_sun_w.y, 0.05)), w_c_obj());   // the lower hemisphere's mean ray (~70 deg down)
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
	if (r.y < -0.02) return wd_seen_floor(r, z, ph, w_c_eye()) * water_roof;
	return w_glow_by(normalize(vec3(r.x, max(r.y, 0.0), r.z) + vec3(0.0, 1e-3, 0.0)), z, 1e4, ph) + water_ek0 * water_sky_hue * w_Tu(z) / (PI * 0.5625) * smoothstep(0.62, 0.70, r.y);
}
// round A12 (fish thread, 18 Dec): outside Snell's window the surface is a total-internal-reflection mirror of the water
// below (without it rays 10-38 deg up were darker than the level ray: a hole in the field). What the surface mirrors: the floor and
// glow seen from the surface along the mirrored ray, carried back down the path (exp(-(a + b) L), L = z / r.y). ph: w_sun_phase(0, the mirrored ray)
vec3 wd_env_tir(vec3 r, float z, vec3 ph) {
	if (r.y <= 1e-3) return vec3(0.0);
	return (1.0 - smoothstep(0.62, 0.70, r.y)) * wd_seen_floor(vec3(r.x, -r.y, r.z), 0.0, ph, w_c_obj()) * exp(-w_c_obj() * z / r.y);
}
