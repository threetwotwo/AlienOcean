// The sun under water at a lit point 0.1.0 (look thread, 28 Nov 2026): one copy for every surface the sun lights under water
// (seabed, ground, creatures). The key light arrives pre-attenuated to water_zref (WorldRoot); this corrects its beam to the point's
// own depth (exp(-Kd (z - z_ref))) and lays the light net on it (look/caustics.gdshaderinc, Unreal lagoonwater v98: mean ~1, by
// depth, slid by the refracted sun). Needs water_physics.gdshaderinc and caustics.gdshaderinc included first.
// the size of a screen pixel on a surface at wpos, m (the net's reader widens its taps over it)
float sun_under_pixel_m(vec3 wpos, mat4 inv_view, mat4 proj, vec2 viewport) {
	return length(wpos - inv_view[3].xyz) * 2.0 / (abs(proj[1][1]) * viewport.y);
}
// a light's factor at a lit point: the sky's key (directional) as sun_under, any local light as w_lamp_k
#define LIGHT_UNDER(wpos, px, t, k) (LIGHT_IS_DIRECTIONAL ? sun_under(wpos, px, t, k) : lamp_under(wpos, px, t, k))
// a local light (sandbox thread, 11 Dec): over an enclosed water (an aquarium's lamps over its tank) it comes down through the
// still surface like the sun: dimmed by Kd with depth and carrying the light net under that surface; anywhere else w_lamp_k
vec3 lamp_under(vec3 wpos, float pixel_m, float time_s, float net_k) {
	float lv = w_box_level(wpos);
	if (lv < -1e8) return w_lamp_k(wpos);
	float z = max(lv - wpos.y, 0.0);
	return w_Td(z) * caustic_sun(wpos, z, vec3(0.0, 1.0, 0.0), pixel_m, time_s, net_k);
}
vec3 sun_under(vec3 wpos, float pixel_m, float time_s, float net_k) {
	float z = max(water_y - wpos.y, 0.0);
	vec3 corr = (w_Td(z) / w_Td(water_zref));
	return corr * caustic_sun(wpos, water_y - wpos.y, water_sun_w, pixel_m, time_s, net_k);
}
