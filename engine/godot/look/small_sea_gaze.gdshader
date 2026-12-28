// WHERE ATLAS LOOKS, in the right display (28 Dec 2026, thread "Design and build the ships"): a soft cone of light from his eye; the picture on her left comes from there.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
uniform float glow = 0.0;
varying float far;
void vertex() { far = 0.5 - VERTEX.y; }
void fragment() { ALBEDO = vec3(0.55, 0.90, 0.86) * glow * 0.30 * (1.0 - far) * (1.0 - far); ALPHA = 1.0; }
