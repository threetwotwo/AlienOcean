// WHAT HANDS MADE AND HANDS WORE in the small sub's cabin (26 Dec 2026, thread "Design and build the ships"): seams with their stitches, the weave of the cloth, edges and places polished by use.
// Drawn from where a point lies in the hull's own frame, so it costs no triangles and no pictures; every line fades before it gets finer than the screen's own dots. Used by look/painted_shell.gdshader where finish > 0.5.
instance uniform vec3 part_at = vec3(0.0);      // where a part that moves on its own has its middle, in the hull's frame
uniform vec4 worn[6];      // where hands and knees go: middle, m round it
float cf_line(float d, float w) { float f = max(fwidth(d), 1e-5); return clamp((w - abs(d)) / f + 0.5, 0.0, 1.0) * clamp(w * 2.0 / f, 0.0, 1.0); }
float cf_stitch(float d, float along, float len) { float k = abs(fract(along / len) - 0.5) * 2.0; float f = max(fwidth(along) / len * 2.0, 1e-4); return cf_line(d, 0.0011) * mix(0.62, clamp((0.62 - k) / f + 0.5, 0.0, 1.0), clamp(1.5 - f * 1.5, 0.0, 1.0)); }      // a thread seen from too far for its single stitches is one pale line
float cf_noise(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f); float s = 0.0; for (int k = 0; k < 8; k++) { vec3 o = vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2)); vec3 w = mix(1.0 - f, f, o); s += w.x * w.y * w.z * fract(sin(dot(i + o, vec3(12.99, 78.23, 37.72))) * 43758.55); } return s; }
void cabin_finish(vec3 p, vec3 n, float open, inout vec3 base, inout vec2 sur) {
	bool cloth = sur.x > 0.85 && sur.x < 0.97; bool dash = sur.x > 0.60 && sur.x < 0.70 && length(p.xz) > 0.50 && p.z < 0.05; if (!cloth && !dash) return;
	float q = length(vec2(p.x, p.z - 0.02)); float th = atan(p.x, -p.z); float seam = 0.0; float thread = 0.0; float use = 0.0;
	for (int i = 0; i < 6; i++) use = max(use, 1.0 - smoothstep(0.35, 1.0, length(p - worn[i].xyz) / max(worn[i].w, 1e-3)));
	float far = max(fwidth(p.x) + fwidth(p.y), fwidth(p.z));
	float grain = cf_noise(p * 26.0) * 0.65 + cf_noise(p * 71.0) * 0.35;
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
		// the dashboard: one calm soft black piece, no seam and no stitch (Gary, 28 Dec 2026: "too noisy with too many material", "unify everything"); a skin's fine grain close by, and the shine of use
		base *= 0.95 + 0.10 * grain;
		float rub = use * smoothstep(0.35, 0.75, grain + 0.25 * use); base = mix(base, base * 1.7 + vec3(0.003), rub * 0.5); sur.x = mix(sur.x, 0.52, use * 0.8);      // where hands and knees come by it is paler and shines
	}
}
