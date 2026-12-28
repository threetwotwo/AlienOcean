// Before the light in the glass ball is drawn: only how near the ground is, nothing to see (28 Dec 2026, thread "Design and build the ships"; why: look/sea_ball.gdshaderinc).
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_always, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
#include "res://look/sea_ball.gdshaderinc"
void fragment() { float r = length(small_); if (r > 1.0 || r > open * 1.3 || small_.y * ball < lamp_y) discard; ALBEDO = vec3(0.0); ALPHA = 0.0; }
