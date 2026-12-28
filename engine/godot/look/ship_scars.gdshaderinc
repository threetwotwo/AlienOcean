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
// kind: how rough the stuff is by nature, and that tells what it is: lacquer (under 0.44) over primer and metal; the dark frame (0.5), metal under a thin skin; rubber and the tail's fin (0.65), the same stuff all through, which only turns pale where it is torn
// open: how free the place lies (1 = free): a rock does not reach into a slot. seen, face: the point and its direction as the eye sees them; the step from lacquer to metal catches the light like any edge
void ship_scars(vec3 at, vec3 n, float open, float kind, vec3 seen, inout vec3 face, inout vec3 base, inout float rough, inout float metal) {
	vec4 s = textureLod(scar_box, (at - scar_lo) / scar_size + 0.5 / vec3(64.0, 44.0, 52.0), 0.0); float px = length(fwidth(at)); s.a *= smoothstep(0.30, 0.62, open); float high = 0.0;
	if (s.a > 0.01) {
		vec3 d = s.rgb * 2.0 - 1.0; float l = length(d); float drag = smoothstep(0.35, 0.8, l); d = l > 0.1 ? d / l : vec3(0.0, 0.0, 1.0);
		float g = mix(mix(scar_chip(at, n, 0.55), scar_chip(at + 0.4, n, 0.16), 0.30 * (1.0 - smoothstep(0.004, 0.012, px))), mix(scar_line(at, n, d, 3.2, 0.17), scar_line(at + 0.7, n, d, 1.9, 0.045), 0.36 * (1.0 - smoothstep(0.003, 0.009, px))), drag); float p = mix(0.10, 0.85, smoothstep(0.25, 0.75, g)); float deep = smoothstep(0.40, 0.74, s.a);      // light damage is soft and fine, heavy damage torn down to the metal
		float soft = max(fwidth(p), mix(0.035, 0.015, deep)); float a = s.a * 1.15;
		// (the finest of the lines only from near by: farther off they would crawl)
		float gone = clamp((a - p) / soft + 0.5, 0.0, 1.0); float bare = clamp((a - p - mix(mix(0.20, 0.12, drag), mix(0.17, 0.06, drag), deep)) / soft + 0.5, 0.0, 1.0);
		float far = smoothstep(0.006, 0.03, px); gone = mix(gone, smoothstep(0.1, 0.9, a), far); bare = mix(bare, mix(0.8, 1.0, deep) * smoothstep(0.2, 1.0, a), far);      // too far off to see single chips: their mean
		float scuff = smoothstep(0.02, 0.40, s.a);
		float gum = smoothstep(0.55, 0.61, kind) * (1.0 - metal); float frame = max(smoothstep(0.43, 0.47, kind) * (1.0 - gum), metal); vec3 under = mix(mix(base * 0.75, scar_primer, mix(0.55, 1.0, deep)), base * 1.25 + 0.03, frame); vec3 raw = scar_metal * (0.55 + 0.9 * g) * (1.0 + 0.35 * frame); under = mix(under, base * 0.85 + 0.13, gum); raw = mix(raw, base * 0.70 + mix(0.20, 0.30, deep), gum);
		base = mix(base, base * 0.80 + 0.04, scuff * 0.6 * (1.0 - frame)); rough = mix(rough, 0.62, scuff * 0.8);
		base = mix(base, under, gone); rough = mix(rough, 0.8, gone); base = mix(base, raw, bare * mix(0.85, 1.0, deep)); rough = mix(rough, mix(0.42, 0.8, gum), bare); metal = mix(metal, 0.6, bare * (1.0 - gum)); high = -(0.5 * gone + 0.5 * bare) * (1.0 - far);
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
