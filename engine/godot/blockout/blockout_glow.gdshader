// Blockout glow 0.1.0 (blockout kit, 22 Dec 2026): a point of living light, as bright as INSTANCE_CUSTOM.r says (0 dark .. 1). Its
// brightness is set against the eye's exposure (water_exposure: buffer units per nit), so it reads the same at any depth.
shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
uniform vec3 base : source_color = vec3(1.0);
uniform vec3 cool : source_color = vec3(0.25, 0.85, 1.0);
uniform vec3 warm : source_color = vec3(0.45, 1.0, 0.70);
varying flat vec2 k;
void vertex() {
	k = INSTANCE_CUSTOM.rg; VERTEX *= step(0.004, k.x);      // one that is out is not there: no black speck on the rock
	PORT_VIEW((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);        // (seen from the air: where its bent light shows it)
}
void fragment() {
	ALBEDO = mix(cool, warm, step(0.8, k.y)) * base * k.x * 3.0 / max(water_exposure, 1e-9);
}
