// Reads the water's light out of the table (look/water_light_table.gdshader: what it is, look/water_light_direct). For creatures: a point under the open water at depth z.
#include "res://look/water_light_layout.gdshaderinc"
global uniform sampler2D water_light_map : filter_linear, repeat_disable;
global uniform float water_roof;      // WorldRoot.roof_light, 1 = open water
vec3 wl_at(float u, float v, float block) {      // (texel centres: a block never bleeds into the next)
	return textureLod(water_light_map, vec2((u * (WL_W - 1.0) + 0.5) / WL_W, (block * WL_H + v * (WL_H - 1.0) + 0.5) / (4.0 * WL_H)), 0.0).rgb;
}
float wl_v(float z) { return z / (z + WL_Z); }
vec3 wl_col(float k, float v) { return wl_at(k / (WL_W - 1.0), v, 3.0); }
vec3 wl_Td(float z) { return wl_col(WL_TD, wl_v(z)); }
// the water's glow along r from the depth of row v, over the share of light that ray loses
vec3 wl_glow(vec3 r, float v) {
	float u = 0.5 + 0.5 * sign(r.y) * sqrt(abs(r.y));
	return wl_at(u, v, 0.0) + wl_at(u, v, 1.0) * wl_at(sqrt(clamp(0.5 - 0.5 * dot(r, water_sun_w), 0.0, 1.0)), v, 2.0);
}
// what one sees along r (down) from depth z: the sunlit sand through the water between, and that water's glow
vec3 wl_seen_floor(vec3 r, float z, float v) {
	vec3 T = exp(-w_c_obj() * max(w_floor_dist(r, z), 0.0));
	return mix(wl_glow(r, v), wl_col(WL_SAND, 0.5), T);
}
// the water's light on a surface facing up = 0.5 + 0.5 n.y; veil: the bounce from below through the water between (its own share where one surface is of two kinds, a fin's web and the skin on its foot)
vec3 creature_fill_veiled_by(float z, float up, float veil) {
	float v = wl_v(z);
	return max(mix(wl_col(WL_FILL0, v) + veil * wl_col(WL_VEIL, v), wl_col(WL_FILL1, v), up) / max(water_exposure, 1e-12), vec3(1e-9));
}
// the water's light arriving along direction r (world, y up) at a point: what a mirror there reflects; env_tir: how much of the surface's own mirror comes with it
vec3 creature_water_env_by(vec3 wpos, vec3 r, float env_tir) {
	// inside an enclosed water (an aquarium tank, above the world's water) the mirror sees that tank's light, not the lagoon's:
	// this returned 0 there, so silver flanks in a tank reflected nothing and read black (19 Dec, aquarium vs Blender pair)
	r = normalize(r);
	vec3 bx = w_box_radiance(wpos, r);
	if (bx.x >= 0.0) return bx;
	if (wpos.y >= water_y) return vec3(0.0);
	float z = water_y - wpos.y, v = wl_v(z); vec3 c;
	if (r.y < -0.02) c = wl_seen_floor(r, z, v) * water_roof;
	else {
		float win = smoothstep(0.62, 0.70, r.y);      // Snell's window: in it the sky, outside it the surface's mirror
		c = wl_glow(vec3(r.x, max(r.y, 0.0), r.z), v) + win / 0.5625 * wl_col(WL_FILL1, v);
		if (env_tir > 0.0 && r.y > 1e-3 && win < 1.0) c += env_tir * (1.0 - win) * wl_seen_floor(vec3(r.x, -r.y, r.z), 0.0, 0.0) * exp(-w_c_obj() * z / r.y);
	}
	return c / max(water_exposure, 1e-12);      // (the table keeps light in the camera's units)
}
