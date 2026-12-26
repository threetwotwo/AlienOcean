// The deep light net, passes 2 and 3 of 3: the sun is a disc and the finest ripples (too fine for pass 1's grid) spread each beam a little, both by depth: a soft edge of 3 cm at 8 m.
// A true bell curve, across (axis 1, 0) and then down (0, 1). One ring of 9 looks printed every line two and three times side by side where it was thinner than the ring
// (open sand 13 m down, 24 Dec). Drawn by adapters/godot/caustics_map.gd; the result is the global water_caus_deep.
shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://look/caus_deep.gdshaderinc"
uniform sampler2D src : repeat_enable, filter_linear;
uniform vec2 axis = vec2(1.0, 0.0);
uniform float tile = 21.4;                    // m
uniform float soft = 1.0;                     // x the width of the soft edge (a level's "net_soft", an art lever: the films' lines are broader than clear water draws them)
uniform float rad_k = 1.0;                    // the key body's disc, in sun radii (CausticsMap.source_rad_k)
const float SUN_RAD = 0.004651 / 1.333;       // the sun's radius, rad, as the water narrows it
const float RIPPLE = 0.0039;                  // rad: the slope of waves under 8 cm (root mean square .016) x BEND
void fragment() {
	float px = float(textureSize(src, 0).x);
	vec3 s = sqrt(0.25 * SUN_RAD * SUN_RAD * rad_k * rad_k + RIPPLE * RIPPLE) * soft * CAUS_DEEP_M / tile * px;      // texels along one axis; a disc's is half its radius
	vec3 h = 0.5 / max(s * s, vec3(0.05)), sum = vec3(1.0), acc = textureLod(src, UV, 0.0).rgb;
	for (int k = 0; k < (soft > 1.0 ? 5 : 3); k++) {             // two texels in one look, between them by their weights
		float a = float(2 * k + 1); vec3 wa = exp(-h * a * a), wb = exp(-h * (a + 1.0) * (a + 1.0)), w = wa + wb, at = (a + wb / max(w, vec3(1e-9))) / px;
		sum += 2.0 * w;
		acc.r += w.r * (textureLod(src, UV + axis * at.r, 0.0).r + textureLod(src, UV - axis * at.r, 0.0).r);
		acc.g += w.g * (textureLod(src, UV + axis * at.g, 0.0).g + textureLod(src, UV - axis * at.g, 0.0).g);
		acc.b += w.b * (textureLod(src, UV + axis * at.b, 0.0).b + textureLod(src, UV - axis * at.b, 0.0).b);
	}
	COLOR = vec4(acc / sum, 1.0);
}
