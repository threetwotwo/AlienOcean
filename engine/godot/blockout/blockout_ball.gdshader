// The clear ball of blockout_sampler.gd (a stand-in): nearly nothing in its middle, bright at its rim, so that the animal in it stays as it is.
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back;
uniform float k = 1.0;
void fragment() { float e = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0); ALBEDO = vec3(0.80, 0.95, 1.0); ALPHA = k * (0.03 + 0.75 * pow(e, 4.0)); }
