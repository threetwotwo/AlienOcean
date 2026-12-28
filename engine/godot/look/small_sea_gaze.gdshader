// WHERE ATLAS LOOKS, in the right display (28 Dec 2026, thread "Design and build the ships"): a soft cone of light from his eye; the picture on her left comes from there.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled, world_vertex_coords;
#include "res://look/small_sea_lens.gdshaderinc"
uniform float glow = 0.0;
varying float far;
void vertex() { far = UV.y * 2.0; VERTEX = into_case(VERTEX, INV_VIEW_MATRIX[3].xyz); }
void fragment() { float f = clamp(1.0 - far, 0.0, 1.0); ALBEDO = vec3(0.55, 0.90, 0.86) * glow * 0.30 * f * f; ALPHA = 1.0; }
