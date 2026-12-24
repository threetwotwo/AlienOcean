// Water sway table 0.1.0 (60 fps thread, 24 Dec 2026): how far the lagoon's current has carried a rooted plant, for every metre round the eye and SWAY_L softnesses, worked out
// once a frame (adapters/godot/water_sway_table.gd draws it into an RGBA16F picture). The same sum as PlantSway.tip, without the mean flow. Read by look/water_sway.gdshaderinc,
// which used to add up the 28 waves for every corner of every leaf, three times a frame. xy = now, zw = a frame ago (what the smoothing over frames looks back at).
shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "res://look/water_sway_layout.gdshaderinc"
#define SWAY_WAVES 28
uniform vec4 sway_k[SWAY_WAVES];   // kx, kz (rad/m), w (rad/s), phase now (rad)
uniform vec4 sway_u[SWAY_WAVES];   // the wave's water speed at the plants' height: x, z (m/s)
uniform vec2 at0;                  // the world place (x, z) of the first texel's middle
uniform float ago;                 // s: the last frame's time from now (0 or less)
void fragment() {
	vec2 px = floor(UV * vec2(SWAY_N, SWAY_N * SWAY_L)); float layer = floor(px.y / SWAY_N), x = 1.0 / sway_tau_of(layer);
	vec2 at = at0 + vec2(px.x, px.y - layer * SWAY_N) * SWAY_M; vec4 d = vec4(0.0);
	for (int i = 0; i < SWAY_WAVES; i++) {
		float w = sway_k[i].z, th = dot(sway_k[i].xy, at) + sway_k[i].w, was = th - w * ago;
		d += sway_u[i].xyxy * vec2(cos(th) * x - w * sin(th), cos(was) * x - w * sin(was)).xxyy / (x * x + w * w);
	}
	COLOR = d;
}
