// Blockout animal 0.1.0 (blockout kit, 23 Dec 2026): a stand-in animal in plain colour. As blockout_grey.gdshader without the metre grid: a grid that stands still in the world crawls over whatever swims through it.
// COLOR.rgb of the mesh times "base": bars and fins.
shader_type spatial;
render_mode cull_disabled;
#include "res://look/plain_body_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/screen_ao.gdshaderinc"

uniform vec3 base : source_color = vec3(0.55, 0.55, 0.55);

uniform float spots = 0.0;                       // m from one dark spot to the next on its sides, 0 = none
uniform float tail_z = 9.0;                      // m behind its middle: from here on (the tail fin) it is dark
varying vec3 own;

void vertex() {
	own = VERTEX;
	bl_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	PORT_VIEW(bl_pos);
}

void fragment() {
	ALBEDO = base * COLOR.rgb * COLOR.rgb;   // the bars are written as they look, not as light adds up
	if (spots > 0.0) {
		vec2 p = own.zy / spots; p.x += 0.5 * floor(mod(p.y, 2.0)); float d = length(fract(p) - 0.5);
		ALBEDO *= mix(0.22, 1.0, smoothstep(0.24, 0.32, d));
	}
	ALBEDO *= mix(1.0, 0.35, smoothstep(tail_z - 0.01, tail_z + 0.01, own.z));
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
	AO = min(AO, screen_ao(SCREEN_UV));
	bl_fr = body_fill(bl_pos, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz)); ALBEDO *= bl_fr; SPECULAR *= clamp(dot(bl_fr, vec3(0.33)), 0.0, 1.0);
}
