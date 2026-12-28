// WHAT THE LINE OF LIGHT THROWS ON THE PADDING ROUND IT (28 Dec 2026, thread "Design and build the ships"): a soft band of its own colour on the dashboard's black, so that the light belongs to the cabin; where rock is near it glows warm on that side.
// The same colours and the same directions as look/sub_line.gdshader; the line's height is the builder's (tools/small_sub/cabin.py thread).
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, blend_add, depth_draw_never, fog_disabled;
uniform float near[24]; uniform float glow = 0.0; uniform float quiet = 0.0;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float th = atan(at.x, -at.z), deg = abs(degrees(th)), way = th / TAU * 24.0, w = way < 0.0 ? way + 24.0 : way; int a = int(floor(w)) % 24; float n = mix(near[a], near[(a + 1) % 24], fract(w));
	float d = at.y + 0.345 - 0.060 * smoothstep(16.0, 60.0, deg), k = 1.0 / (1.0 + d * d / 0.00022) - 0.095;      // a line of light on a wall: it falls off with the square of the way
	vec3 calm = mix(vec3(0.18, 0.62, 0.58) * 0.16, vec3(1.0, 0.24, 0.012) * 0.70, quiet); ALBEDO = mix(calm, vec3(1.0, 0.36, 0.03) * 0.60, smoothstep(0.0, 0.55, n)) * max(k, 0.0) * glow * (1.0 - smoothstep(35.0, 40.0, deg)); ALPHA = 1.0;
}
