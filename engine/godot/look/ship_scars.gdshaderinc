// THE SHIP'S SCARS (27 Dec 2026, thread "Design and build the ships"): core/m09_vessel/ship_scars.gd says where paint was taken, how much, and which way the rock went; here the lacquer breaks along its own grain.
// In the order it was laid on: scuffed lacquer (matt, paler), then the pale primer as a thin rim, then bare metal. One look into the box for every point of the hull, and nothing more where nothing happened.
uniform float scar_k = 0.0;          // 0: it never touched anything
uniform sampler3D scar_box : filter_linear, repeat_disable;      // rgb = the way it was dragged (its length: 1 dragged, 0 a straight blow), a = how much paint is gone
uniform vec3 scar_lo = vec3(-2.24, -1.54, -0.56);
uniform vec3 scar_size = vec3(4.48, 3.08, 3.64);
uniform sampler2D scar_grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 lime_at[4];          // xyz, m: where the reef's lime sits; w = its radius
uniform vec4 lime_way[4];         // xyz = the way it was rubbed on, w = how much is left
uniform vec3 scar_primer : source_color = vec3(0.86, 0.84, 0.76);
uniform vec3 scar_metal : source_color = vec3(0.38, 0.40, 0.42);
// the grain on a body with any shape, without a seam and without bending: seen from three sides, or from two along a scratch, as the teeth of a rock cut straight through every bulge
float scar_chip(vec3 at, vec3 n, float tile) {
	vec3 w = pow(abs(n), vec3(6.0)); w /= w.x + w.y + w.z; at /= tile;
	return texture(scar_grain, at.yz).r * w.x + texture(scar_grain, at.zx + 0.31).r * w.y + texture(scar_grain, at.xy + 0.67).r * w.z;
}
float scar_line(vec3 at, vec3 n, vec3 d, float far, float tile) {
	vec3 a = normalize(cross(d, abs(d.y) < 0.8 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))); vec3 b = cross(d, a); float u = dot(at, d) / far; float k = smoothstep(0.35, 0.65, abs(dot(n, b)) / (abs(dot(n, a)) + abs(dot(n, b)) + 1e-4));
	return mix(texture(scar_grain, vec2(u, dot(at, b) / tile + 0.37)).r, texture(scar_grain, vec2(u, dot(at, a) / tile)).r, k);
}
// open: how free the place lies (1 = free): a rock does not reach into a slot. seen, face: the point and its direction as the eye sees them; the step from lacquer to metal catches the light like any edge
void ship_scars(vec3 at, vec3 n, float open, vec3 seen, inout vec3 face, inout vec3 base, inout float rough, inout float metal) {
	vec4 s = textureLod(scar_box, (at - scar_lo) / scar_size + 0.5 / vec3(64.0, 44.0, 52.0), 0.0); float px = length(fwidth(at)); s.a *= smoothstep(0.30, 0.62, open); float high = 0.0;
	if (s.a > 0.01) {
		vec3 d = s.rgb * 2.0 - 1.0; float l = length(d); float drag = smoothstep(0.35, 0.8, l); d = l > 0.1 ? d / l : vec3(0.0, 0.0, 1.0);
		float g = mix(scar_chip(at, n, 0.55), mix(scar_line(at, n, d, 3.2, 0.17), scar_line(at + 0.7, n, d, 1.9, 0.045), 0.36 * (1.0 - smoothstep(0.003, 0.009, px))), drag); float p = mix(0.10, 0.85, smoothstep(0.25, 0.75, g)); float soft = max(fwidth(p), 0.035); float a = s.a * 1.15;
		// (the finest of the lines only from near by: farther off they would crawl)
		float gone = clamp((a - p) / soft + 0.5, 0.0, 1.0); float bare = clamp((a - p - mix(0.20, 0.12, drag)) / soft + 0.5, 0.0, 1.0);
		float far = smoothstep(0.006, 0.03, px); gone = mix(gone, smoothstep(0.1, 0.9, a), far); bare = mix(bare, 0.8 * smoothstep(0.25, 1.0, a), far);      // too far off to see single chips: their mean
		float scuff = smoothstep(0.02, 0.40, s.a);
		base = mix(base, base * 0.80 + 0.04, scuff * 0.6); rough = mix(rough, 0.62, scuff * 0.8);
		base = mix(base, mix(base * 0.75, scar_primer, 0.55), gone); rough = mix(rough, 0.8, gone); base = mix(base, scar_metal * (0.55 + 0.9 * g), bare * 0.85); rough = mix(rough, 0.42, bare); metal = mix(metal, 0.6, bare); high = -(0.5 * gone + 0.5 * bare) * (1.0 - far);
	}
	{      // (after Mikkelsen, bumps without a map: only from how the height changes from point to point of the screen; near by only, farther off the edge would sparkle like a string of beads)
		vec3 x = dFdx(seen); vec3 y = dFdy(seen); vec3 a = cross(y, face); vec3 b = cross(face, x); float k = dot(x, a); vec3 up = sign(k) * (dFdx(high) * a + dFdy(high) * b) * min(px * 0.3, 0.002) * (1.0 - smoothstep(0.0015, 0.004, px));
		face = normalize(abs(k) * face - up);
	}
	for (int i = 0; i < 4; i++) if (lime_way[i].w > 0.01) {
		vec3 d = at - lime_at[i].xyz; float u = dot(d, lime_way[i].xyz); float l2 = dot(lime_way[i].xyz, lime_way[i].xyz); float k = sqrt(max(dot(d, d) - u * u, 0.0) + u * u / (1.0 + 11.0 * l2)) / lime_at[i].w; if (k >= 1.0) continue;
		float g = mix(scar_chip(at, n, 0.40), scar_line(at, n, normalize(lime_way[i].xyz + vec3(0.0, 0.0, 1e-3)), 2.2, 0.30), smoothstep(0.1, 0.6, l2)); float m = smoothstep(0.35, 0.65, g + 0.22 - 0.40 * k * k) * lime_way[i].w * (1.0 - k * k) * smoothstep(0.30, 0.62, open);
		base = mix(base, vec3(0.66, 0.65, 0.58), m * 0.8); rough = mix(rough, 0.9, m); metal *= 1.0 - m;
	}
}
