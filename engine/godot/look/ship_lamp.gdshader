// THE GLASS OF A SHIP'S LAMP (26 Dec 2026, thread "Design and build the ships"): dark glass when it is off, warm and brightest in the middle when it is on, so that anyone sees at once which. Unshaded = in the camera's units.
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float lit = 0.0;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float face = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), sky = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.5 + 0.5, 0.0, 1.0);
	vec3 off = mix(vec3(0.010, 0.018, 0.022), vec3(0.10, 0.17, 0.19), pow(1.0 - face, 3.0) * 0.7 + 0.25 * sky * sky);
	ALBEDO = off + vec3(1.0, 0.76, 0.42) * lit * (1.1 + 1.6 * pow(face, 4.0));
}
