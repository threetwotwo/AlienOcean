// Reef mask/depth material (reef life 20 Dec): coherence_shots' mask and depth passes swap every drawn piece to a flat class colour or
// a depth grey; reef colonies are RenderingServer instances (world_dress/reef_cell.gd), not nodes, so the pass swaps them through
// ReefCell.set_override with this shader, which keeps the game's detail window (look/reef_window.gdshaderinc): the mask shows exactly the
// colonies and levels the beauty frame draws. Before this the reef kept its lit material in the mask (no class colour: coral share undercounted).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
#include "res://look/reef_window.gdshaderinc"
#include "res://look/coral_own.gdshaderinc"
uniform vec3 morph_eye = vec3(0.0);
uniform vec2 morph_band = vec2(0.0);
uniform vec3 c = vec3(0.0, 0.0, 1.0);   // linear class colour (mode 0)
uniform int mode = 0;                     // 0 flat class colour, 1 depth grey (byte = distance / depth_m)
uniform float depth_m = 64.0;
void vertex() {
	if (reef_tier >= 0 && own_k > 0.0) coral_own(VERTEX, NORMAL, MODEL_MATRIX, INSTANCE_CUSTOM.x);
	if (reef_tier >= 0) VERTEX = reef_window(VERTEX, MODEL_MATRIX, INSTANCE_CUSTOM, morph_eye, morph_band);
}
void fragment() {
	if (mode == 1) { float v = clamp(length(VERTEX) / depth_m, 0.0, 1.0); float l = v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4); ALBEDO = vec3(l); }
	else ALBEDO = c;
}
