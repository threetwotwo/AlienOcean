// Reef light 0.1.0 (water and light thread, 22 Dec 2026): the fill at a point of the lagoon as it really stands there: under a ledge, in an
// arch, beside a wall. Read from the grid of light points adapters/godot/reef_light.gd keeps round the eye (look/reef_light.glsl: rays
// through the real shapes, checked against path tracing in tests/test_reef_light.gd). It takes the place of Godot's SDFGI under water and
// of style A's explicit sand bounce (w_nemo_bounce, a stand-in for a GI bounce that was too weak). Past the grid, above water and with
// the switch off (AO_REEF_LIGHT=0) this is w_fill_ratio, the fill of open water. Include after water_physics.
global uniform sampler3D reef_light_tex : filter_linear, repeat_disable;   // six facings (+x -x +y -y +z -z) as slices; irradiance / pi, nits; a = open
global uniform vec4 reef_light_org;   // grid centre x, z, m between points, 1 = on
global uniform vec4 reef_light_lay;   // lowest layer's y, m between layers, layers, points across
// the ratio ALBEDO carries (light() divides the same number back out: keep it in a varying). p, n: world position and normal
vec3 w_fill_here(vec3 p, vec3 n, float z, float up) {
	vec3 fr = w_fill_ratio(z, up);
	if (reef_light_org.w < 0.5 || z <= 0.0) return fr;
	float sp = reef_light_org.z, dy = reef_light_lay.y, nl = reef_light_lay.z, nx = reef_light_lay.w;
	vec3 q = p + n * vec3(0.4 * sp, 0.25 * dy, 0.4 * sp);   // off the face, into the water it looks at
	vec3 g = vec3((q.xz - reef_light_org.xy) / sp + 0.5 * nx, (q.y - reef_light_lay.x) / dy + 0.5);
	vec2 e = min(g.xy, nx - g.xy);
	float k = smoothstep(1.5, 6.0, min(e.x, e.y)) * smoothstep(-2.0, -0.7, q.y - reef_light_lay.x) * smoothstep(0.0, 0.1, z);
	if (k <= 0.0) return fr;
	g.z = clamp(g.z, 0.5, nl - 0.5);
	vec3 w = n * n, El = vec3(0.0), dark = 0.35 * w_fill(z, up);   // dark: no open point near (a crack narrower than the grid)
	for (int a = 0; a < 3; a++) {
		float f = float(a * 2) + (n[a] < 0.0 ? 1.0 : 0.0);
		vec4 t = textureLod(reef_light_tex, vec3(g.xy / nx, (g.z + f * nl) / (6.0 * nl)), 0.0);
		El += w[a] * mix(dark, t.rgb / max(t.a, 1e-3), smoothstep(0.0, 0.08, t.a));
	}
	return max(mix(fr, El / max(water_amb_ref, vec3(1e-9)), k), vec3(2e-4));
}
// The screen AO beside the grid (22 Dec). The grid knows every hollow taller than its layers (0.35 m, look/reef_shape.glsl); what is smaller only
// the screen AO sees. Both count the same rock, so they are not multiplied: the darker of the two stands (share k; the rest keeps the contact
// shade inside what the grid has already darkened). fr: what w_fill_here gave
global uniform float reef_ao_share;
float ao_reef(float ao, vec3 fr, float z, float up) {
	if (reef_light_org.w < 0.5 || reef_ao_share <= 0.0) return ao;
	const vec3 Y = vec3(0.2126, 0.7152, 0.0722);
	float vis = clamp(dot(fr, Y) / max(dot(w_fill_ratio(z, up), Y), 1e-6), 0.02, 1.0);
	return min(ao / mix(1.0, vis, reef_ao_share), 1.0);
}
