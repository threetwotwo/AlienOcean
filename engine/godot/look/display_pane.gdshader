// THE PANE OVER THE RIGHT DISPLAY (28 Dec 2026, thread "Design and build the ships"): nothing but the light on its round edge; what it covers is look/small_sea.gdshader.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/display_glass.gdshaderinc"
uniform vec2 size = vec2(0.410, 0.228);
varying vec3 w_;
void vertex() { w_ = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() { vec2 p = (vec2(UV.x, 1.0 - UV.y) - 0.5) * size; vec2 q = abs(p) - size * 0.5 + 0.052; float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.052; if (d > 0.0 || d < -0.006) discard; ALBEDO = ground_edge(w_, normalize(INV_VIEW_MATRIX[3].xyz - w_), mat3(MODEL_MATRIX), p, size * 0.5, 0.052, d); ALPHA = 1.0; }
