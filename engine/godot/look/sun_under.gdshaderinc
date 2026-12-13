// The sun under water at a lit point 0.1.0 (look thread, 28 Nov 2026): one copy for every surface the sun lights under water
// (seabed, ground, creatures). The key light arrives pre-attenuated to water_zref (WorldRoot); this corrects its beam to the point's
// own depth (exp(-Kd (z - z_ref))) and lays the light net on it (look/caustics.gdshaderinc, Unreal lagoonwater v98: mean ~1, by
// depth, slid by the refracted sun). Needs water_physics.gdshaderinc and caustics.gdshaderinc included first.
// the size of a screen pixel on a surface at wpos, m (the net's reader widens its taps over it)
float sun_under_pixel_m(vec3 wpos, mat4 inv_view, mat4 proj, vec2 viewport) {
	return length(wpos - inv_view[3].xyz) * 2.0 / (abs(proj[1][1]) * viewport.y);
}
// a light's factor at a lit point: the sky's key (directional) as sun_under, any local light as w_lamp_k
// The net's contrast fades on faces the sun grazes (walls, cave sides): the pattern stretches by 1 / N.L there and the sun's
// spread smears it into streaks, so a near-vertical wall gets the soft mean light, not hard drips (level tool caves, 12 Dec).
float caus_face(float ndl) { return water_style > 0.5 && water_style < 1.5 ? smoothstep(0.0, 0.35, ndl) : smoothstep(0.05, 0.6, ndl); }   // style A: the net shows on rock faces too (critic A3)
// style A (round A1): the net fades with distance from the eye, a quarter left by 20 m (v7c: crisp at the feet, calm beyond)
float caus_far(float dist) { return water_style > 0.5 && water_style < 1.5 ? 1.0 - 0.85 * smoothstep(3.0, 14.0, dist) : 1.0; }
#define LIGHT_UNDER(wpos, px, t, k) (LIGHT_IS_DIRECTIONAL ? sun_under(wpos, px, t, (k) * caus_face(dot(NORMAL, LIGHT)) * caus_far(length((wpos) - INV_VIEW_MATRIX[3].xyz))) : w_lamp_k(wpos))
vec3 sun_under(vec3 wpos, float pixel_m, float time_s, float net_k) {
	float z = max(water_y - wpos.y, 0.0);
	vec3 corr = (w_Td(z) / w_Td(water_zref));
	return corr * caustic_sun(wpos, water_y - wpos.y, water_sun_w, pixel_m, time_s, net_k);
}
