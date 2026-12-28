// The light on a plain body in the water, 0.1.0 (water and light thread, 24 Dec 2026): stand-in fish and animals (fish/school_fish.gdshader, blockout/blockout_animal.gdshader). They took Godot's
// ambient and the sun as at the surface, so a school 20 m down or in a cave was white. Now: the water's light at their own depth and spot (look/reef_light.gdshaderinc), the sun through the water
// above them, a flash on a silver flank. Real fish have look/creature_light.gdshaderinc, rock and corals their own.
// Set bl_pos in vertex(); in fragment(), after ALBEDO and SPECULAR: bl_fr = body_fill(bl_pos, normal in the world); ALBEDO *= bl_fr; SPECULAR *= dot(bl_fr, vec3(0.33)). light() is here. Includes water_physics itself.
#include "res://look/water_physics.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_screen.gdshaderinc"
#include "res://look/sun_under.gdshaderinc"
varying vec3 bl_pos;
varying vec3 bl_fr;      // the share of Godot's ambient ALBEDO carries; light() takes it back out
vec3 body_fill(vec3 p, vec3 nw) { return water_fill_ao < 0.5 || p.y >= water_y ? vec3(1.0) : w_fill_here(p, nw, water_y - p.y, 0.5 + 0.5 * nw.y); }
void light() { float sun_att = SUN_ATT(bl_pos);
	vec3 k = vec3(1.0);
	if (bl_pos.y < water_y) {
		float px = sun_under_pixel_m(bl_pos, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE);
		k = LIGHT_IS_DIRECTIONAL ? sun_under(SUN_SCREEN(bl_pos), bl_pos, px, TIME, 1.0) : lamp_under(bl_pos, px, TIME, 1.0);
	}
	vec3 fr = max(bl_fr, vec3(1e-6)), li = sun_att * LIGHT_COLOR * k * clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += li / PI / fr;
	float a = max(ROUGHNESS * ROUGHNESS, 0.02), nh = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), q = nh * nh * (a * a - 1.0) + 1.0;      // GGX
	SPECULAR_LIGHT += li * mix(vec3(0.012), ALBEDO / fr, METALLIC) * a * a / (PI * q * q) * 0.25;
}
