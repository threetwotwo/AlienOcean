// Blockout animal 0.1.0 (blockout kit, 23 Dec 2026): a stand-in animal in plain colour. As blockout_grey.gdshader without the metre grid: a grid that stands still in the world crawls over whatever swims through it.
// COLOR.rgb of the mesh times "base": bars and fins.
shader_type spatial;
render_mode cull_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/screen_ao.gdshaderinc"

uniform vec3 base : source_color = vec3(0.55, 0.55, 0.55);

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	PORT_VIEW(wpos);
}

void fragment() {
	ALBEDO = base * COLOR.rgb * COLOR.rgb;   // the bars are written as they look, not as light adds up
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
	AO = min(AO, screen_ao(SCREEN_UV));
}
