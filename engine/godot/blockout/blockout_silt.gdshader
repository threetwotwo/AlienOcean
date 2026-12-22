// Blockout silt 0.1.0 (22 Dec 2026): one soft ball of stirred sand. INSTANCE_CUSTOM.x = how thick it is, 0..1.
shader_type spatial;
render_mode depth_draw_never, cull_back, shadows_disabled, specular_disabled;
varying float thick;
void vertex() { thick = INSTANCE_CUSTOM.x; }
void fragment() {
	float through = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);   // the way through a ball is longest in its middle
	ALBEDO = vec3(0.80, 0.76, 0.66);
	ALPHA = 0.34 * thick * through * through;
}
