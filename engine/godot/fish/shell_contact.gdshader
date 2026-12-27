// Shell contact 0.1.0: the shade an animal of a few centimetres keeps between its belly, its feet and the ground. The place's light comes from all sides, so without it a shrimp in the shade floats.
// Drawn on a small net that lies on the ground (fish/shell_animal.gd _contact). COLOR.r = how much of the light is taken there.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying float dark;
void vertex() { dark = COLOR.r; }
void fragment() { ALBEDO = mix(vec3(1.0), vec3(0.20, 0.18, 0.26), clamp(dark, 0.0, 1.0)); }
