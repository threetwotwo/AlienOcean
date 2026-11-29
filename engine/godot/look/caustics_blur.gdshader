// Caustic map, pass 3 of 3 (engine thread): v98 CAUS_BLUR_HLSL as it was. The sun is a disc, so each depth's net is
// softened over depth x the sun's radius: 8 taps on a ring at 0.7 of it and the centre.
// Drawn by adapters/godot/caustics_map.gd; the result is the global water_caus_map.
shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://look/caustic_waves.gdshaderinc"
uniform sampler2D src : repeat_enable, filter_linear;
// 0.2.0 (look thread, 29 Nov): the key body's disc, in sun radii (CausticsMap.source_rad_k: 1 by day; at night the drawn moons,
// 2.25-2.75 deg against the sun's 0.53, so the moon's net is softer, silver rather than sunny). Past 1, an inner ring at 0.35
// fills the disc so the wide ring does not print offset copies. At 1 it is v98's 9 taps exactly.
uniform float rad_k = 1.0;
void fragment() {
	vec3 r = vec3(CAUS_DEPTHS[0], CAUS_DEPTHS[1], CAUS_DEPTHS[2]) * CAUS_SUN_RAD * rad_k / CAUS_TILE;   // the key body's radius from each depth, in tiles
	vec3 acc = textureLod(src, UV, 0.0).rgb;
	float w2 = clamp(rad_k - 1.0, 0.0, 1.0);
	for (int k = 0; k < 8; k++) {
		float an = 0.7853982 * (float(k) + 0.5);
		vec2 u = 0.7 * vec2(cos(an), sin(an));
		acc.r += textureLod(src, UV + u * r.r, 0.0).r;
		acc.g += textureLod(src, UV + u * r.g, 0.0).g;
		acc.b += textureLod(src, UV + u * r.b, 0.0).b;
		if (w2 > 0.0) {
			vec2 v = 0.35 * vec2(cos(an + 0.3927), sin(an + 0.3927));
			acc.r += w2 * textureLod(src, UV + v * r.r, 0.0).r;
			acc.g += w2 * textureLod(src, UV + v * r.g, 0.0).g;
			acc.b += w2 * textureLod(src, UV + v * r.b, 0.0).b;
		}
	}
	COLOR = vec4(acc / (9.0 + 8.0 * w2), 1.0);
}
