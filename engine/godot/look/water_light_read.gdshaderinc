// Reads the water's light out of the table (look/water_light_table.gdshader: what it is, look/water_light_direct). For creatures: a point under the open water at depth z.
#include "res://look/water_light_map.gdshaderinc"
global uniform float water_roof;      // WorldRoot.roof_light, 1 = open water
vec3 wl_Td(float z) { return wl_col(WL_TD, wl_v(z)); }
// the water's glow along r from depth z (v = wl_v(z)), over the share of light that ray loses on its L m to the floor (L under 0: it meets none)
vec3 wl_glow(vec3 r, float z, float v, float L) {
	float u = 0.5 + 0.5 * sign(r.y) * sqrt(abs(r.y)), o = w_open(r); vec4 g = wl_at4(u, v, 0.0), s = wl_at4(u, v, 1.0); vec3 sun = s.rgb;
	if (o > 0.0) {      // the ground has fallen away on this side: the open sea's water (look/water_light_direct wd_sea)
		vec4 k = wl_at4(WL_ONCE / (WL_W - 1.0), 0.5, 3.0); float a = s.a; o = max(L < 0.0 ? o : o * min(L * k.a, 1.0), a);
		g = mix(g, wl_at4(u, v, 5.0), (o - a) / max(1.0 - a, 1e-4)); sun *= mix(vec3(1.0), k.rgb, o) / mix(vec3(1.0), k.rgb, a);
	}
	return g.rgb * mix(vec3(1.0), w_sky_side(r), g.a) + sun * wl_at(sqrt(clamp(0.5 - 0.5 * dot(r, water_sun_w), 0.0, 1.0)), v, 2.0);
}
// what the surface's underside mirrors along r (up): the water and the floor below, as seen from the surface
vec3 wl_under(vec3 r) { vec2 p = 0.5 + 0.5 * r.xz / sqrt(1.0 + max(r.y, 0.0)); return wl_at(p.x, p.y, 6.0); }
// the water's light on a surface facing up = 0.5 + 0.5 n.y; veil: the bounce from below through the water between (its own share where one surface is of two kinds, a fin's web and the skin on its foot)
vec3 creature_fill_open(float z, float up, float veil) {
	float v = wl_v(z);
	return max(mix(wl_col(WL_FILL0, v) + veil * wl_col(WL_VEIL, v), wl_col(WL_FILL1, v), up) / max(water_exposure, 1e-12), vec3(1e-9));
}
// the water's light arriving along direction r (world, y up) at a point: what a mirror there reflects; env_tir: how much of the surface's own mirror comes with it
vec3 creature_water_open(vec3 wpos, vec3 r, float env_tir, vec3 kw) {
	// inside an enclosed water (an aquarium tank, above the world's water) the mirror sees that tank's light, not the lagoon's:
	// this returned 0 there, so silver flanks in a tank reflected nothing and read black (19 Dec, aquarium vs Blender pair)
	r = normalize(r);
	vec3 bx = w_box_radiance(wpos, r);
	if (bx.x >= 0.0) return bx;
	if (wpos.y >= water_y) return vec3(0.0);
	// One text for a ray down and a ray up (0.4.0, 2 Jan 2027): written out for each, with the surface's mirror a third time, the water's glow stood thirty times in a near fish's program
	float z = water_y - wpos.y, v = wl_v(z), L = -1.0; bool down = r.y < -0.02; vec3 T = vec3(0.0); if (!down) r.y = max(r.y, 0.0);
	// (sand is a thing, so a silver side shows it as the eye sees it beside the fish, its red given back (w_c_eye, 22 Dec). With the true loss every silver belly over pale warm sand was mint green, 2 Jan)
	if (down) { L = max(w_floor_dist_at(r, z, max(w_fell(r), water_eye_floor - (water_y - water_floor_y))), 0.0); T = exp(-w_c_eye() * L); }
	vec3 c = wl_glow(r, z, v, L) * kw * (1.0 - T);      // (kw: x the water's own part, w_behind; 1 in a mirror)
	if (down) c = (c + wl_col(WL_SAND, 0.5) * T * (1.0 - smoothstep(-0.05, 4.0, z - max(water_y - water_floor_y, water_eye_floor)))) * water_roof;      // (an eye under that floor: no sand below)
	else {
		float win = smoothstep(0.62, 0.70, r.y);      // Snell's window: in it the sky, outside it the surface's mirror
		c += win / 0.5625 * wl_col(WL_FILL1, v) + env_tir * (1.0 - win) * step(1e-3, r.y) * wl_under(r) * exp(-w_c_obj() * z / max(r.y, 1e-3));
	}
	return c / max(water_exposure, 1e-12);      // (the table keeps light in the camera's units)
}
vec3 creature_water_env_open(vec3 wpos, vec3 r, float env_tir) { return creature_water_open(wpos, r, env_tir, vec3(1.0)); }
