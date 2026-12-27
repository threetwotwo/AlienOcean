// The water's soft light at a depth, read from the table (60 fps thread, 24 Dec 2026). Every lit surface asks for it at every pixel, and worked out in full
// (look/water_physics w_fill, w_fill_ratio, w_nemo_bounce, w_Td: some 15 powers of e for three colours) it was half of a rock's program on the M1: 11,900
// instructions with it, 5,500 without. Same numbers (tests/test_water_light_table.gd W6 to W9). z: metres under the surface; up: 0.5 + 0.5 n.y.
#ifndef WL_FILL_READ
#define WL_FILL_READ
#include "res://look/water_light_map.gdshaderinc"
vec3 w_fill_at(float z, float up) { float v = wl_v(z); return mix(wl_col(WL_DOWN, v), wl_col(WL_UP, v), up) / max(water_exposure, 1e-12); }      // = w_fill (the table keeps light in the camera's units)
vec3 w_ratio_at(float z, float up) { return max(wl_at(clamp(up, 0.0, 1.0), wl_v(z), 4.0), vec3(2e-4)); }      // = w_fill_ratio
// 0.5 + 0.5 x how far a face looks to where the water's soft light comes from: straight up, or leaning to the sun by a level's "fill_form"
float w_up(vec3 n) { return reef_fill_form > 0.0 ? clamp(0.5 + 0.5 * dot(n, normalize(mix(vec3(0.0, 1.0, 0.0), water_sun_w, reef_fill_form))), 0.0, 1.0) : 0.5 + 0.5 * n.y; }
vec3 w_sun_at(float z) { return wl_col(WL_SUN, wl_v(z)); }      // = w_Td(z) / w_Td(water_zref)
vec3 w_bounce_at(float z, float ny) {      // = w_nemo_bounce
	if (water_style < 0.5 || water_style > 1.5) return vec3(0.0);
	float over = max(water_eye_floor, water_y - water_floor_y) - z;      // m over the floor
	return wl_col(WL_BOUNCE, wl_v(z)) / max(water_exposure, 1e-12) * (smoothstep(0.1, 1.0, -ny) * smoothstep(0.2, 1.4, over));
}
#endif
