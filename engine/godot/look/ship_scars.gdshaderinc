// THE SHIP'S SCARS (27 Dec 2026, thread "Design and build the ships"): core/m09_vessel/ship_scars.gd says where paint was taken, how much, and which way the rock went; here the lacquer breaks along its own grain.
// In the order it was laid on: scuffed lacquer (matt, paler), then the pale primer as a thin rim, then bare metal. One look into the box for every point of the hull, and nothing more where nothing happened.
// 29 Dec 2026 (the catalogue: "Damage looks like flat grey stickers."): the metal gives way under a hard blow, a smooth dent with a raised rim that bends every reflection; the edge of the paint stands up and catches the light from every distance at which one sees the chip;
// what lies bare is bright brushed metal, not grey paint.
uniform float scar_k = 0.0;          // 0: it never touched anything
uniform sampler3D scar_box : filter_linear, repeat_disable;      // rgb = the way it was dragged (its length: 1 dragged, 0 a straight blow), a = how much paint is gone
uniform sampler3D scar_side : filter_linear, repeat_disable;      // which way the hull looks where the rock pressed on it
uniform vec3 scar_lo = vec3(-2.24, -1.54, -0.56);
uniform vec3 scar_size = vec3(4.48, 3.08, 3.64);
uniform sampler2D scar_grain : filter_linear_mipmap_anisotropic, repeat_enable;      // r = how fast the paint holds there; gb = which way it holds faster (0.5 = level)
uniform vec4 dent_at[6];          // xyz, m: the worst places; w = how far the dent reaches, 0 = none
uniform vec4 dent_way[6];         // xyz = the way it was dragged (0 = a straight blow), w = how steep its sides are
uniform vec4 lime_at[4];          // xyz, m: where the reef's lime sits; w = its radius
uniform vec4 lime_way[4];         // xyz = the way it was rubbed on, w = how much is left
uniform vec3 scar_primer : source_color = vec3(0.86, 0.84, 0.76);
uniform vec3 scar_metal = vec3(0.56, 0.58, 0.60);      // linear: aluminium of the sea, brushed bare
// the grain on a body with any shape, without a seam and without bending: seen from three sides, or from two along a scratch, as the teeth of a rock cut straight through every bulge. xyz = which way the paint holds faster, w = how fast it holds
vec2 scar_lean(vec4 t) { return t.gb * 2.0 - 1.0; }
vec4 scar_chip(vec3 at, vec3 n, float tile) {
	vec3 w = pow(abs(n), vec3(6.0)); w /= w.x + w.y + w.z; at /= tile;
	vec4 a = texture(scar_grain, at.yz), b = texture(scar_grain, at.zx + 0.31), c = texture(scar_grain, at.xy + 0.67); vec2 i = scar_lean(a), j = scar_lean(b), k = scar_lean(c);
	return vec4(vec3(0.0, i.x, i.y) * w.x + vec3(j.y, 0.0, j.x) * w.y + vec3(k.x, k.y, 0.0) * w.z, a.r * w.x + b.r * w.y + c.r * w.z);
}
// along a scratch: the teeth of the rock cut planes that hold the way it went (d) and the way it pressed (side), straight through every bulge, seam and bend
vec4 scar_line(vec3 at, vec3 d, vec3 side, float far, float tile) {
	vec3 b = normalize(cross(d, side)); vec4 p = texture(scar_grain, vec2(dot(at, d) / far, dot(at, b) / tile + 0.37)); return vec4(b * scar_lean(p).y, p.r);
}
// how the metal gave way: the slope of a smooth hollow with a raised rim, its outline a little uneven, in the hull's own axes
vec3 scar_dents(vec3 at, float uneven) {
	vec3 g = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		float r = dent_at[i].w; if (r <= 0.0) continue; vec3 d = at - dent_at[i].xyz, w = dent_way[i].xyz; float u = dot(d, w), far = r * (1.0 + 1.6 * dot(w, w)); vec3 e = (d - w * u) / r + w * u / far; float k2 = dot(e, e) * (0.78 + 0.44 * uneven); if (k2 >= 2.0) continue;
		vec3 up = (d - w * u) / r + w * u * r / (far * far);      // straight out of the hollow
		g += up * dent_way[i].w * (k2 < 1.0 ? 2.6 * (1.0 - k2) : -0.9 * sin((k2 - 1.0) * PI) * (2.0 - k2));
	}
	return g;
}
// kind: how rough the stuff is by nature, and that tells what it is: lacquer (under 0.44) over primer and metal; the dark frame (0.5), metal under a thin skin; rubber and the tail's fin (0.65), the same stuff all through, which only turns pale where it is torn
// open: how free the place lies (1 = free): a rock does not reach into a slot. to_eye: from the hull's own axes to the eye's; face: the point's direction as the eye sees it
void ship_scars(vec3 at, vec3 n, float open, float kind, mat3 to_eye, inout vec3 face, inout vec3 base, inout float rough, inout float metal) {
	vec4 s = textureLod(scar_box, (at - scar_lo) / scar_size + 0.5 / vec3(64.0, 44.0, 52.0), 0.0); s.a *= smoothstep(0.30, 0.62, open);
	vec3 side = n;
	if (s.a > 0.01) { side = textureLod(scar_side, (at - scar_lo) / scar_size + 0.5 / vec3(64.0, 44.0, 52.0), 0.0).xyz * 2.0 - 1.0; float l = length(side); side = l > 0.15 ? side / l : n; s.a *= smoothstep(-0.05, 0.40, dot(n, side)); }      // a side that the rock never saw keeps its paint
	if (s.a > 0.01) {
		float px = length(fwidth(at)); vec3 d = s.rgb * 2.0 - 1.0; float l = length(d); float drag = smoothstep(0.35, 0.8, l); d = l > 0.1 ? d / l : vec3(0.0, 0.0, 1.0); d -= side * dot(d, side); d = dot(d, d) > 0.01 ? normalize(d) : normalize(cross(side, vec3(0.31, 0.93, 0.17)));
		vec4 gc = scar_chip(at, n, 0.62), gl = scar_line(at, d, side, 3.2, 0.17); vec4 g4 = mix(mix(gc, scar_chip(at + 0.4, n, 0.17), 0.30 * (1.0 - smoothstep(0.004, 0.012, px))), mix(gl, scar_line(at + 0.7, d, side, 1.9, 0.045), 0.36 * (1.0 - smoothstep(0.003, 0.009, px))), drag); float g = g4.w;
		float p = mix(0.10, 0.85, smoothstep(0.25, 0.75, g)); float deep = smoothstep(0.40, 0.74, s.a);      // light damage is soft and fine, heavy damage torn down to the metal
		float soft = max(fwidth(p), 0.012); float a = s.a * 1.15, wide = mix(mix(0.12, 0.09, drag), mix(0.075, 0.045, drag), deep);      // wide: how broad the primer shows round the metal
		float gone = clamp((a - p) / soft + 0.5, 0.0, 1.0); float bare = clamp((a - p - wide) / soft + 0.5, 0.0, 1.0);
		float far = smoothstep(0.008, 0.035, px); gone = mix(gone, smoothstep(0.1, 0.9, a), far); bare = mix(bare, mix(0.7, 0.95, deep) * smoothstep(0.2, 1.0, a), far);      // too far off to see single chips: their mean
		float scuff = smoothstep(0.02, 0.40, s.a);
		float gum = smoothstep(0.55, 0.61, kind) * (1.0 - metal); float frame = max(smoothstep(0.43, 0.47, kind) * (1.0 - gum), metal);
		float brush = scar_line(at + 0.2, drag > 0.5 ? d : normalize(cross(side, vec3(0.31, 0.93, 0.17))), side, 0.55, 0.030).w; brush = mix(brush, 0.5, smoothstep(0.003, 0.010, px));      // the metal is brushed the way it was dragged; under a blow the way it was ground at the yard
		vec3 under = mix(mix(base * 0.75, scar_primer, mix(0.55, 1.0, deep)), base * 1.25 + 0.03, frame); vec3 raw = scar_metal * (1.0 + mix(0.40, 0.76, drag) * (brush - 0.5)); under = mix(under, base * 0.85 + 0.13, gum); raw = mix(raw, base * 0.70 + mix(0.20, 0.30, deep), gum);
		base = mix(base, base * 0.80 + 0.04, scuff * 0.6 * (1.0 - frame)); rough = mix(rough, 0.60, scuff * 0.7);
		// the torn edge: outside it the lacquer has lifted a little, inside it drops to the primer and again to the metal. The lip is 3 to 4 mm wide, never thinner than a dot of the screen, and gone where the eye cannot see it any more
		float sl = fwidth(p); float w1 = clamp(sl * 0.0035 / max(px, 1e-5), sl * 1.1 + 0.003, 0.05), lift = exp(-pow((p - a - w1 * 1.3) / w1, 2.0)), fall = exp(-pow((a - p) / w1, 2.0)), step2 = exp(-pow((a - p - wide) / w1, 2.0)); float near = 1.0 - far; vec3 hold = g4.xyz - n * dot(g4.xyz, n); hold /= max(length(hold), 0.08);
		vec3 tilt = hold * (1.15 * fall + 0.35 * step2 - 0.80 * lift) * (1.0 - smoothstep(0.004, 0.014, px)) * smoothstep(0.12, 0.55, s.a) * (1.0 - 0.6 * gum);
		tilt += scar_dents(at, texture(scar_grain, at.zy / 0.9 + at.x * 0.7).r) * (1.0 - gum);
		base = mix(base, under, gone); rough = mix(rough, 0.8, gone); base = mix(base, raw, bare); rough = mix(rough, mix(mix(0.42, 0.30, deep), 0.8, gum), bare); metal = mix(metal, 0.95, bare * (1.0 - gum));
		base *= 1.0 - 0.45 * fall * near * (1.0 - bare) * mix(0.4, 1.0, deep);      // what the light does not reach under the lifted edge
		face = normalize(to_eye * normalize(n - tilt));
	}
	for (int i = 0; i < 4; i++) if (lime_way[i].w > 0.01) {
		vec3 d = at - lime_at[i].xyz; float u = dot(d, lime_way[i].xyz); float l2 = dot(lime_way[i].xyz, lime_way[i].xyz); float k = sqrt(max(dot(d, d) - u * u, 0.0) + u * u / (1.0 + 11.0 * l2)) / lime_at[i].w; if (k >= 1.0) continue;
		float g = mix(scar_chip(at, n, 0.40).w, scar_line(at, normalize(lime_way[i].xyz + vec3(0.0, 0.0, 1e-3)), normalize(n + vec3(1e-3)), 2.2, 0.30).w, smoothstep(0.1, 0.6, l2)); float m = smoothstep(0.35, 0.65, g + 0.22 - 0.40 * k * k) * lime_way[i].w * (1.0 - k * k) * smoothstep(0.30, 0.62, open);
		base = mix(base, vec3(0.66, 0.65, 0.58), m * 0.8); rough = mix(rough, 0.9, m); metal *= 1.0 - m;
	}
}
