// Shell contact 0.2.0: the shade an animal of a few centimetres keeps between its belly, its feet and the ground. The place's light comes from all sides, so without it a shrimp in the shade floats.
// Drawn on a small net that lies on the ground (fish/shell_animal.gd _contact). Belly and feet are drawn at each pixel: between the net's points a foot's shade got lost. COLOR.r fades the net's edge out.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 feet[10];      // where each stands, and how much it stands
uniform float unit = 0.03;
uniform vec3 mid;
uniform vec3 side;          // across and along the belly, each over its half width
uniform vec3 ahead;
varying float edge;
varying vec3 at;
// The net has a point every one or two centimetres and the ground bends between them: it is tested for depth as if it lay 8 mm nearer to the eye, or it vanishes in every fold (sand against a root).
void vertex() {
	edge = COLOR.r; at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0); POSITION = PROJECTION_MATRIX * v;
	vec4 near = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - min(0.008 / length(v.xyz), 0.3)), 1.0); POSITION.z = near.z / near.w * POSITION.w;
}
void fragment() {
	vec3 d = at - mid; float a = dot(d, side), b = dot(d, ahead), light = 1.0 - 0.62 * exp(-(a * a + b * b) * 0.7);
	for (int i = 0; i < 10; i++) {
		vec3 f = at - feet[i].xyz; float q = dot(f, f) / (unit * unit);
		light *= 1.0 - feet[i].w * (0.55 * exp(-q * 90.0) + 0.25 * exp(-q * 14.0));
	}
	ALBEDO = mix(vec3(1.0), vec3(0.20, 0.18, 0.26), (1.0 - light) * edge);
}
