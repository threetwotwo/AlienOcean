// The deep light net, pass 2 of 2: the sun is a disc and the finest ripples (too fine for pass 1's grid) spread each beam a little, both by depth: a soft edge of 3 cm at 8 m.
// One ring of 8 and the centre, for that spread. Drawn by adapters/godot/caustics_map.gd; the result is the global water_caus_deep.
shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://look/caus_deep.gdshaderinc"
uniform sampler2D src : repeat_enable, filter_linear;
uniform float tile = 21.4;                    // m
uniform float rad_k = 1.0;                    // the key body's disc, in sun radii (CausticsMap.source_rad_k)
const float SUN_RAD = 0.004651 / 1.333;       // the sun's radius, rad, as the water narrows it
const float RIPPLE = 0.0039;                  // rad: the slope of waves under 8 cm (root mean square .016) x BEND
void fragment() {
	float s = sqrt(0.25 * SUN_RAD * SUN_RAD * rad_k * rad_k + RIPPLE * RIPPLE);      // along one axis; a disc's is half its radius
	vec3 r = 1.5811 * s * CAUS_DEEP_M / tile;                                       // the ring that spreads as much, its centre holding a fifth
	vec3 acc = 2.0 * textureLod(src, UV, 0.0).rgb;
	for (int k = 0; k < 8; k++) {
		float an = 0.7853982 * (float(k) + 0.5);
		vec2 u = vec2(cos(an), sin(an));
		acc += vec3(textureLod(src, UV + u * r.r, 0.0).r, textureLod(src, UV + u * r.g, 0.0).g, textureLod(src, UV + u * r.b, 0.0).b);
	}
	COLOR = vec4(acc * 0.1, 1.0);
}
