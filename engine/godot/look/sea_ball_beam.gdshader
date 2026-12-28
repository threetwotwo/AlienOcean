// THE LIGHT THAT DRAWS THE SMALL SEA (28 Dec 2026, thread "Design and build the ships"): it rises from the cup, bright at its lamp, gone at half the ball's height.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
uniform float glow = 0.0;
varying float up_;
void vertex() { up_ = UV.y; }
void fragment() { float c = abs(dot(normalize(NORMAL), normalize(VIEW))); ALBEDO = vec3(0.10, 0.46, 0.46) * glow * 0.42 * pow(up_, 2.2) * c; }
