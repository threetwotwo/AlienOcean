// Port wall 0.1.0 (sandbox thread, 18 Dec 2026): a plain painted surface inside an enclosed water (a tank's own walls)
// that is drawn through the window's port view like everything else in the water (look/port_view.gdshaderinc). Same paint
// as the StandardMaterial3D it replaces (albedo, roughness, a little specular). The mesh must be subdivided (the apparent
// position is not linear across a face): adapters build it with edges under ~0.5 m.
shader_type spatial;
render_mode cull_back;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/screen_ao.gdshaderinc"

uniform vec3 albedo = vec3(0.03, 0.07, 0.10);
uniform float roughness_v : hint_range(0.0, 1.0) = 1.0;
uniform float specular_v : hint_range(0.0, 1.0) = 0.1;

void vertex() {
	PORT_VIEW((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	ALBEDO = albedo; ROUGHNESS = roughness_v; SPECULAR = specular_v;
	AO = min(AO, screen_ao(SCREEN_UV));
}
