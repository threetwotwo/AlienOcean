// Blockout stirred light 0.1.0 (blockout kit, 22 Dec 2026): plankton that flashes where the water is sheared. One instance = one flash: INSTANCE_CUSTOM =
// (when it was stirred, its strength in cd/m2, how long it fades, a random number). The brightness is a real one (research/bioluminescence:
// 482 nm, up over 0.02 s, gone in a third of a second), so nothing switches it on at night: by day the light of the water drowns it.
shader_type spatial;
// Soft and added on top, so it is drawn after the under-water view (render_priority 2) and takes the water's dimming here.
render_mode unshaded, shadows_disabled, blend_add, depth_draw_never;
#include "res://look/water_physics.gdshaderinc"
uniform float now = 0.0;
const vec3 HUE = vec3(0.02, 0.40, 1.0);        // #00AAFE, linear
varying flat float nits;
void vertex() {
	float a = now - INSTANCE_CUSTOM.r;
	nits = a < 0.0 || a > INSTANCE_CUSTOM.b * 5.0 ? 0.0 : INSTANCE_CUSTOM.g * (1.0 - exp(-a / 0.012)) * exp(-a / INSTANCE_CUSTOM.b);
	float r = length(MODEL_MATRIX[0].xyz), d = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	VERTEX *= nits > 0.004 ? max(1.0, 0.006 * d / r) : 0.0;       // a spent one is no longer drawn; a far one keeps the width of a point to the eye (0.006 rad), or it falls between the pixels
}
void fragment() {
	float edge = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = HUE * nits * exp(-0.08 * length(VERTEX));      // 0.08 1/m at blue: a guess for the clear night water
	ALPHA = edge * edge;
}
