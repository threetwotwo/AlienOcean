// THE BEAM OF A SHIP'S LAMP IN THE WATER (26 Dec 2026, thread "Design and build the ships"): a soft cone, brightest at the glass, gone after a few metres because the water takes it. Two draws, no depth read, nothing drawn while the lamp is out.
// UV.y = 0 at the glass .. 1 at its end. Unshaded = in the camera's units: as strong to the eye by night as by day, so by day the bright water nearly hides it, as it does with a real lamp. After the underwater layer: render_priority 3.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float lit = 0.0; uniform float strength = 0.16;
void fragment() {
	float edge = abs(dot(normalize(NORMAL), VIEW)), far = -VERTEX.z;
	float along = exp(-2.8 * UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y)) * smoothstep(0.0, 0.02, UV.y);
	ALBEDO = vec3(1.0, 0.90, 0.68) * lit * strength * edge * edge * along * smoothstep(0.25, 1.4, far) * exp(-0.045 * far);
}
