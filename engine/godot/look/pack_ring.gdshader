// THE LIGHT ON HER BACKPACK (27 Dec 2026): a ring under thick glass that fills from its foot up both sides as she breathes in and empties as she breathes out. The same cyan as Atlas's eye and the ship's screens.
shader_type spatial;
render_mode blend_mix, cull_back, ambient_light_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
uniform float full = 0.5;      // 0 empty .. 1 full
uniform float push = 0.0;      // the jets at work: a little brighter
uniform vec3 tint = vec3(0.17, 0.93, 0.79);
varying vec3 v_at;
void vertex() { v_at = VERTEX; vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; PORT_VIEW(w); }
void fragment() {
	float a = abs(atan(v_at.x, -v_at.y)) / PI;      // 0 at its foot, 1 at its top
	float on = smoothstep(-0.05, 0.05, mix(0.06, 1.06, full) - a);
	ALBEDO = vec3(0.0); SPECULAR = 0.0; AO = 0.0; EMISSION = tint * mix(0.07, 0.75 + 0.35 * push, on) / max(water_exposure, 1e-12);      // as emission: only that goes through the camera's exposure, an unshaded colour burns white
}
void light() { }
