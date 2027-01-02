// Water light table 0.4.0 (60 fps thread, 24 Dec 2026): the water's light as every creature needs it, worked out once a frame for 96 slopes and 96 depths
// (adapters/godot/water_light_table.gd draws it into an RGBA16F picture) instead of anew in every pixel. Same maths, look/water_light_direct.
shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_light_direct.gdshaderinc"
#include "res://look/water_light_layout.gdshaderinc"
void fragment() {
	vec2 px = UV * vec2(WL_W, WL_BLOCKS * WL_H); float block = floor(px.y / WL_H);
	float v = clamp((px.y - block * WL_H - 0.5) / (WL_H - 1.0), 0.0, 1.0), u = clamp((px.x - 0.5) / (WL_W - 1.0), 0.0, 1.0);
	float z = WL_Z * v / max(1.0 - v, 4e-3), ex = water_exposure, sky = 1.0; vec3 c;
	if (block > 5.5) {      // (the corners outside the rim hold the rim's own light)
		vec2 p = 2.0 * vec2(u, v) - 1.0; float o = dot(p, p); if (o > 1.0) { p /= sqrt(o); o = 1.0; }
		vec3 r = vec3(p.x * sqrt(2.0 - o), -max(1.0 - o, 2e-3), p.y * sqrt(2.0 - o)); c = wd_seen_floor(r, 0.0, w_sun_phase(0.0, dot(r, water_sun_w), max(water_sun_w.y, 0.05)), w_c_obj(), wd_sand_drawn());
	} else if (block < 1.5 || block > 4.5) {
		float s = 2.0 * u - 1.0, y = s * abs(s); vec3 r = vec3(sqrt(max(1.0 - y * y, 0.0)), y, 0.0);
		float L = wd_floor_dist(r, z, 0.0), none = w_no_floor(z, water_eye_floor); vec3 lost = vec3(1.0);
		if (L < 0.0) r = normalize(vec3(r.x, max(y, 0.0) + 1e-3, 0.0)); else lost = 1.0 - exp(-w_c_obj() * L);
		float sea = block > 4.5 ? 1.0 : L < 0.0 ? none : w_sea_depth(r, z, L, none);      // (the ground that has fallen away to one side: the reader asks for it)
		c = wd_water(r, z, L, vec3(0.0), sea, vec3(1.0));
		if (block == 1.0) c = wd_water(r, z, L, vec3(1.0), sea, vec3(1.0)) - c; if (block == 1.0) sky = sea; else sky = dot(wd_water(r, z, L, vec3(0.0), sea, vec3(2.0)) - c, vec3(1.0)) / max(dot(c, vec3(1.0)), 1e-12);
		c /= lost;
	} else if (block < 2.5) { ex = 1.0; c = w_sun_phase(z, 1.0 - 2.0 * u * u, max(water_sun_w.y, 0.05)); }
	else if (block > 3.5) { ex = 1.0; c = w_fill_ratio(z, u); }
	else {
		float k = floor(px.x); if (k == WL_TD || k == WL_SUN) ex = 1.0;
		if (k == WL_ONCE) { ex = 1.0; sky = 1.0 / w_glow_reach(); }
		c = k < WL_FILL1 ? wd_fill(z, 0.0, 0.0) : k < WL_VEIL ? wd_fill(z, 1.0, 0.0) : k < WL_TD ? wd_fill(z, 0.0, 1.0) - wd_fill(z, 0.0, 0.0) : k < WL_SAND ? w_Td(z) : k < WL_DOWN ? wd_sand_drawn()
			: k < WL_UP ? w_fill(z, 0.0) : k < WL_BOUNCE ? w_fill(z, 1.0) : k < WL_SUN ? w_bounce_deep(z) : k < WL_ONCE ? w_Td(z) / max(w_Td(water_zref), vec3(1e-9)) : 1.0 / w_glow_again(w_ch());
	}
	COLOR = vec4(c * ex, sky);      // (light in the camera's units: at night it is a thousandth of a nit, below what the picture's half floats hold)
}
