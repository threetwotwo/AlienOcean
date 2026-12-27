// Shell contact 0.1.1: the shade an animal of a few centimetres keeps between its belly, its feet and the ground. The place's light comes from all sides, so without it a shrimp in the shade floats.
// Drawn on a small net that lies on the ground (fish/shell_animal.gd _contact). COLOR.r = how much of the light is taken there.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying float dark;
// The net has a point every one or two centimetres and the ground bends between them: it is tested for depth as if it lay 8 mm nearer to the eye, or it vanishes in every fold (sand against a root).
void vertex() {
	dark = COLOR.r;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0); POSITION = PROJECTION_MATRIX * v;
	vec4 near = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - min(0.008 / length(v.xyz), 0.3)), 1.0); POSITION.z = near.z / near.w * POSITION.w;
}
void fragment() { ALBEDO = mix(vec3(1.0), vec3(0.20, 0.18, 0.26), clamp(dark, 0.0, 1.0)); }
