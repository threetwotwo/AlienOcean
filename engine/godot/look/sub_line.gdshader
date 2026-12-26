// THE LINE OF LIGHT UNDER THE DASHBOARD'S EDGE (26 Dec 2026, thread "Design and build the ships"; Gary: "diegetic design ... Tactile"): it lies round the driver like the water round the sub, and glows
// ochre on the side where rock is close. near = 24 directions from ahead clockwise, 0 free .. 1 close. whole > 0: one light for all of it (the ring round the sonar plunger).
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float near[24]; uniform float glow = 0.0; uniform float whole = 0.0;
varying float way;
void vertex() { way = atan(VERTEX.x, -VERTEX.z) / TAU * 24.0; }
void fragment() {
	float w = way < 0.0 ? way + 24.0 : way; int a = int(floor(w)) % 24; float n = whole > 0.0 ? 0.0 : mix(near[a], near[(a + 1) % 24], fract(w));
	vec3 calm = vec3(0.18, 0.62, 0.58); ALBEDO = (mix(calm, vec3(1.0, 0.36, 0.03), smoothstep(0.0, 0.55, n)) * (1.0 + 1.6 * n)) * (0.06 + glow) + vec3(0.004, 0.012, 0.012);      // unshaded = already in the camera's units
}
