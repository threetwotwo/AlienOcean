// WHAT HANDS MADE AND HANDS WORE in the small sub's cabin (26 Dec 2026, thread "Design and build the ships"): seams with their stitches, the weave of the cloth, edges and places polished by use.
// Drawn from where a point lies in the hull's own frame, so it costs no triangles and no pictures; every line fades before it gets finer than the screen's own dots. Used by look/painted_shell.gdshader where finish > 0.5.
instance uniform vec3 part_at = vec3(0.0);      // where a part that moves on its own has its middle, in the hull's frame
uniform vec4 worn[6];      // where hands and knees go: middle, m round it
float cf_line(float d, float w) { float f = max(fwidth(d), 1e-5); return clamp((w - abs(d)) / f + 0.5, 0.0, 1.0) * clamp(w * 2.0 / f, 0.0, 1.0); }
float cf_stitch(float d, float along, float len) { float k = abs(fract(along / len) - 0.5) * 2.0; float f = max(fwidth(along) / len * 2.0, 1e-4); return cf_line(d, 0.0011) * mix(0.62, clamp((0.62 - k) / f + 0.5, 0.0, 1.0), clamp(1.5 - f * 1.5, 0.0, 1.0)); }      // a thread seen from too far for its single stitches is one pale line
float cf_noise(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f); float s = 0.0; for (int k = 0; k < 8; k++) { vec3 o = vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2)); vec3 w = mix(1.0 - f, f, o); s += w.x * w.y * w.z * fract(sin(dot(i + o, vec3(12.99, 78.23, 37.72))) * 43758.55); } return s; }
// WOOD (Gary, 28 Dec 2026: "make it feel like home"): long grain that runs the way the piece was cut or bent, darker year rings here and there, dull where hands keep it open. at = the place with its long side along x, m.
float cf_wood(vec3 at, float far) {
	float wave = cf_noise(at * vec3(2.6, 9.0, 9.0)); vec2 q = at.yz + 0.012 * wave; float ring = cf_noise(vec3(at.x * 1.7, q * 46.0)); float fine = cf_noise(vec3(at.x * 7.0, q * 240.0)); float near = 1.0 - smoothstep(0.0010, 0.0032, far);
	return 0.86 + 0.26 * smoothstep(0.25, 0.75, ring) + near * 0.16 * (fine - 0.5);
}
void cabin_finish(vec3 p, vec3 n, float open, inout vec3 base, inout vec2 sur) {
	bool cloth = sur.x > 0.85; bool knit = sur.x > 0.76 && sur.x < 0.84; bool wood = sur.x > 0.53 && sur.x < 0.57; bool dash = sur.x > 0.60 && sur.x < 0.70 && length(p.xz) > 0.50 && p.z < 0.05; if (!cloth && !dash && !knit && !wood) return;
	float q = length(vec2(p.x, p.z - 0.02)); float th = atan(p.x, -p.z); float seam = 0.0; float thread = 0.0; float use = 0.0;
	for (int i = 0; i < 6; i++) use = max(use, 1.0 - smoothstep(0.35, 1.0, length(p - worn[i].xyz) / max(worn[i].w, 1e-3)));
	float far = max(fwidth(p.x) + fwidth(p.y), fwidth(p.z));
	if (wood) {
		float r = length(p.xz); vec3 at = p.y < -0.70 ? vec3(p.z, p.x, 0.0) : r > 0.80 ? vec3(th * r, r, p.y) : vec3(p.z + p.y * 0.35, p.x, p.y * 0.12);      // the floor's boards run ahead, the sill goes round, seat and console lie the way she looks
		if (p.y < -0.70) { float k = p.x / 0.105; float d = (fract(k) - 0.5) * 0.105; at.x += floor(k) * 0.77; seam = cf_line(0.0525 - abs(d), 0.0014); base *= 0.94 + 0.12 * fract(sin(floor(k) * 12.99) * 43758.5); }
		base *= mix(1.0, cf_wood(at, far), 1.0 - smoothstep(0.006, 0.020, far)); base = mix(base, base * 0.35, seam); sur.x = mix(sur.x, 0.44, use * 0.8); return;
	}
	float grain = cf_noise(p * 26.0) * 0.65 + cf_noise(p * 71.0) * 0.35;
	if (knit) {      // rows of loops 5 mm wide: each a little v, light where the wool stands up
		vec3 a = abs(n); vec2 w = (a.y > 0.6 ? p.xz : a.x > a.z ? p.zy : p.xy) / vec2(0.0052, 0.0040); float near = 1.0 - smoothstep(0.0006, 0.0022, far); float v = abs(fract(w.x) - 0.5) * 2.0; float loop = sin(6.2832 * (w.y + v * 0.55)) * (1.0 - 0.6 * smoothstep(0.75, 1.0, v)); base *= 0.98 + 0.05 * grain + near * 0.17 * loop; return;
	}
	if (cloth) {
		// the weave: threads 2.4 mm apart, seen only from close by
		vec3 a = abs(n); vec2 w = a.y > 0.6 ? p.xz : a.x > a.z ? p.zy : p.xy; w = w * 6.2832 / 0.0024; float near = 1.0 - smoothstep(0.0003, 0.0011, far);
		base *= 1.0 + near * 0.16 * sin(w.x) * sin(w.y); base *= 0.96 + 0.08 * grain;
		// seams: along the front of the seats, over the backs a hand under their upper edge, and down the middle of each place
		bool pilot = abs(p.x) < 0.36 && p.z < 0.16 && q < 0.62; bool pad = pilot && abs(p.x) > 0.245;
		if (pad) seam = 0.0;
		else if (pilot) {      // her chair is sewn down where its cushions are drawn in (tools/small_sub/cabin.py groove): two seams across the seat, three across the back
			bool flat_ = a.y > 0.6; float d = flat_ ? min(abs(p.z + 0.215), abs(p.z + 0.310)) : min(abs(p.y + 0.290), min(abs(p.y + 0.180), abs(p.y + 0.070))); float ok = step(0.35, a.y + a.z); seam = cf_line(d, 0.0013) * ok; thread = cf_stitch(d - 0.0065, p.x, 0.0085) * ok;
		}
		else {
			float up = p.y + 0.395; float d = a.y > 0.75 ? q - 0.700 : up - 0.085; float along = th * (a.y > 0.75 ? 0.70 : 0.90); float ok = a.y > 0.75 && up > 0.05 ? 0.0 : 1.0;
			seam = cf_line(d, 0.0018) * ok; thread = max(cf_stitch(d - 0.008, along, 0.0095), cf_stitch(d + 0.008, along, 0.0095)) * ok;
		}
		base = mix(base, base * 0.35, seam * 0.85); base = mix(base, vec3(0.80, 0.44, 0.10), thread * 0.80);      // ochre thread: the mission's colour for what hands touch
		base *= mix(1.0, 0.80, use * (0.6 + 0.4 * grain)); sur.x = mix(sur.x, 0.70, use);
	} else {
		// the dashboard: a soft skin sewn along the driver's edge, its two halves joined in the middle of each side
		float r = length(p.xz); float side = smoothstep(0.49, 1.08, abs(th)); float edge = 0.880 + 0.055 * side; bool top = n.y > 0.45 && p.y < -0.12 + 0.06 * side && abs(p.x) > 0.135;
		if (top) { float d = r - edge; seam = cf_line(d, 0.0016); thread = max(cf_stitch(d - 0.008, th * edge, 0.0095), cf_stitch(d + 0.008, th * edge, 0.0095)); }
		float j = (abs(th) - 0.98) * r; if (n.y > 0.25 && p.y < 0.02) { seam = max(seam, cf_line(j, 0.0014)); }
		base *= 0.95 + 0.10 * grain; base = mix(base, base * 0.25, seam); base = mix(base, vec3(0.72, 0.40, 0.09), thread * 0.75);
		float rub = use * smoothstep(0.35, 0.75, grain + 0.25 * use); base = mix(base, base * 1.7 + vec3(0.003), rub * 0.5); sur.x = mix(sur.x, 0.52, use * 0.8);      // where hands and knees come by it is paler and shines
	}
}
