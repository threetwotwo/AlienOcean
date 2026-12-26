// THE FACE OF THE DEPTH GAUGE (26 Dec 2026, thread "Design and build the ships"): figures painted with paint that holds light. By day the sea lights them, by night they glow a little; nothing of it is a screen.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
uniform sampler2D page : source_color, filter_linear_mipmap;
uniform vec2 part = vec2(0.605, 0.29);      // where its share of the page begins (x) and how wide it is
uniform float glow = 0.0;      // 0 = nobody aboard
varying vec3 w_at;
void vertex() { w_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float r = length(UV - 0.5) * 2.0; if (r > 1.0) discard;
	vec3 day = w_fill_at(max(water_y - w_at.y, 0.0), 0.6) * water_exposure; float well = 1.0 - 0.45 * smoothstep(0.80, 1.0, r);      // the rim shades it
	ALBEDO = texture(page, vec2(part.x + UV.x * part.y, UV.y)).rgb * (day * well + 0.55 * glow);      // unshaded = in the camera's units
}
