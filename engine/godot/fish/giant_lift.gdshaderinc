// How a big swimmer's skin is bent (fish/giant.gdshader; look/plankton_skin.gdshader): the law of blockout/blockout_species.gd body_disp and wing_disp. Uniforms mode .. fin_amp belong to it.
uniform int mode = 0;                 // 0 = body wave up and down (whale), 1 = wing flap (manta)
uniform float len_m = 14.0;           // snout to tail (disc length for the manta)
uniform float half_span = 3.0;
uniform float amp = 0.09;
uniform float wave_k = 4.6;
uniform vec2 env_u = vec2(0.4, 1.0);
uniform float fin_u = 0.30;           // where a flipper is rooted: it rides the body there
uniform float fin_amp = 0.055;        // the flipper tip's slow stroke, in body lengths, at half the tail's beat
// how far the skin at object point p is lifted (m)
float lift_at(vec3 p, vec4 c, float ph) {
	float u = p.z / len_m + 0.5;
	if (mode == 1) {
		if (c.b < 0.5) return 0.0;
		float ax = min(abs(p.x) / half_span, 1.0);
		float fw = pow(clamp((ax - 0.067) / 0.933, 0.0, 1.0), 1.45);
		fw = fw * fw * (3.0 - 2.0 * fw);
		return sin(ph - 3.105 * ax - wave_k * (u - 0.5) * 2.6) * amp * half_span * fw;
	}
	if (c.r > 0.0) u = mix(fin_u, u, 0.35);
	float s = clamp((u - env_u.x) / (env_u.y - env_u.x), 0.0, 1.0);
	float y = amp * len_m * s * s * (3.0 - 2.0 * s) * sin(ph - wave_k * u - 0.5 * c.g * c.g);   // the fluke tips trail their root
	return y + fin_amp * len_m * c.r * c.r * sin(0.5 * ph - 1.2 * c.r);
}
