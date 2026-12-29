// THE PANE OVER THE RIGHT DISPLAY (28 Dec 2026, thread "Design and build the ships"): the light on its round edge and the faint blue of its water; what it covers is look/small_sea.gdshader.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/display_glass.gdshaderinc"
uniform vec2 size = vec2(0.410, 0.228);
uniform float glow = 0.0;      // the display is on: the water in it is dark blue, not black, or by day it is a hole beside the bright sea
varying vec3 w_;
void vertex() { w_ = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() { vec2 p = (vec2(UV.x, 1.0 - UV.y) - 0.5) * size; vec2 q = abs(p) - size * 0.5 + 0.052; float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.052; if (d > 0.0) discard; ALBEDO = mix(vec3(0.0030, 0.0150, 0.0300), vec3(0.0060, 0.0420, 0.0800), smoothstep(-0.5, 0.5, p.y / size.y)) * glow * smoothstep(-0.004, -0.020, d) + ground_edge(w_, normalize(INV_VIEW_MATRIX[3].xyz - w_), mat3(MODEL_MATRIX), p, size * 0.5, 0.052, d); ALPHA = 1.0; }
