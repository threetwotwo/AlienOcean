// Tube glass 0.1.0 (sandbox thread, 12 Dec 2026): the skin of a curved acrylic tunnel (adapters: sandboxes tank tunnels).
// Draws only what the skin adds: its reflection, which Fresnel makes strong where the eye grazes the curve (the bright
// edges that tell you a tunnel wall is there) and near nothing where it looks straight through. The water shader owns
// the refraction through the tube (look/water_volume.gdshader tube). Schlick with F0 from n (acrylic 1.49: 0.039).
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;

uniform float n_glass = 1.49;
uniform vec3 sheen = vec3(0.75, 0.85, 0.9);   // what the grazing reflection shows on average (the lit tank around)

void fragment() {
	float f0 = pow((n_glass - 1.0) / (n_glass + 1.0), 2.0);
	float cosv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float F = f0 + (1.0 - f0) * pow(1.0 - cosv, 5.0);
	ALBEDO = sheen; ROUGHNESS = 0.03; METALLIC = 0.0; SPECULAR = clamp(f0 / 0.08, 0.0, 1.0);
	ALPHA = clamp(F, 0.0, 0.85);
}
