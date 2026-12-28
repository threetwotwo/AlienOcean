// Before the light in the right display is drawn: only how near the ground is, nothing to see (28 Dec 2026, thread "Design and build the ships"; why: look/small_sea.gdshaderinc).
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_always, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
#include "res://look/small_sea.gdshaderinc"
void fragment() { float r = length(small_); if (r > 1.0 || r > open * 1.3 || on_stage((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, INV_VIEW_MATRIX[3].xyz) < 0.45) discard; ALBEDO = vec3(0.0); ALPHA = 0.0; }
