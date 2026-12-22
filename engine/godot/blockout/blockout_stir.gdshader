// Blockout stirred light 0.1.0 (blockout kit, 22 Dec 2026): plankton that flashes where the water is sheared. One instance = one flash: INSTANCE_CUSTOM =
// (when it was stirred, its strength in cd/m2, how long it fades, a random number). The brightness is a real one (research/bioluminescence:
// 482 nm, up over 0.02 s, gone in a third of a second), so nothing switches it on at night: by day the light of the water drowns it.
shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://look/water_physics.gdshaderinc"
uniform float now = 0.0;
const vec3 HUE = vec3(0.0, 0.40, 1.0);        // #00AAFE, linear
varying flat float nits;
void vertex() {
	float a = now - INSTANCE_CUSTOM.r;
	nits = a < 0.0 || a > INSTANCE_CUSTOM.b * 5.0 ? 0.0 : INSTANCE_CUSTOM.g * (1.0 - exp(-a / 0.012)) * exp(-a / INSTANCE_CUSTOM.b);
	VERTEX *= nits > 0.004 ? 1.0 : 0.0;       // a spent one is no longer drawn
}
void fragment() { ALBEDO = (HUE + vec3(0.12, 0.12, 0.0)) * nits; }
