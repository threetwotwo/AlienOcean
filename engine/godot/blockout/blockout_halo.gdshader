// Blockout halo 0.1.0 (ecosystem thread, 28 Dec 2026): the glow that the water itself takes on round a small living light: a soft disc that always faces the eye,
// as bright as INSTANCE_CUSTOM.r says (0 dark .. 1), in the camera's units: the same by day and in the dark.
// It is drawn after the underwater view (render_priority 2) and so takes the water's dimming here.
shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, depth_draw_never, cull_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
uniform vec3 cool : source_color = vec3(0.25, 0.80, 1.0);
uniform float strength = 0.8;      // at its middle, exposed units (1 = white)
varying flat float k;
void vertex() {
	k = INSTANCE_CUSTOM.r; float r = length(MODEL_MATRIX[0].xyz) * step(0.004, k);
	vec3 wp = MODEL_MATRIX[3].xyz + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * r;
	PORT_VIEW(wp);
}
void fragment() {
	float d = length(UV - 0.5) * 2.0; float f = max(0.0, 1.0 - d); float len = length(VERTEX); ALBEDO = cool * k * strength * 0.5 * f * f * exp(-w_c_eye() * len);      // (the light itself is the fish's own, creature_school organ_glow; an unshaded colour is in the camera's units already)
}
