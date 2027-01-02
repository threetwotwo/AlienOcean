// WHAT HANDS MADE AND HANDS WORE in the small sub's cabin (26 Dec 2026, thread "Design and build the ships"): seams with their stitches, the weave of the cloth, edges and places polished by use.
// Drawn from where a point lies in the hull's own frame, so it costs no triangles and no pictures; every line fades before it gets finer than the screen's own dots. Used by look/painted_shell.gdshader where finish > 0.5.
instance uniform vec3 part_at = vec3(0.0);      // where a part that moves on its own has its middle, in the hull's frame
uniform vec4 worn[6];      // where hands and knees go: middle, m round it
float cf_line(float d, float w) { float f = max(fwidth(d), 1e-5); return clamp((w - abs(d)) / f + 0.5, 0.0, 1.0) * clamp(w * 2.0 / f, 0.0, 1.0); }
float cf_stitch(float d, float along, float len) { float k = abs(fract(along / len) - 0.5) * 2.0; float f = max(fwidth(along) / len * 2.0, 1e-4); return cf_line(d, 0.0011) * mix(0.62, clamp((0.62 - k) / f + 0.5, 0.0, 1.0), clamp(1.5 - f * 1.5, 0.0, 1.0)); }      // a thread seen from too far for its single stitches is one pale line
float cf_noise(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f); float s = 0.0; for (int k = 0; k < 8; k++) { vec3 o = vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2)); vec3 w = mix(1.0 - f, f, o); s += w.x * w.y * w.z * fract(sin(dot(i + o, vec3(12.99, 78.23, 37.72))) * 43758.55); } return s; }
// THE DASHBOARD'S HIDE (Gary, 28 Dec 2026: "Add back the nice leather with stitching for a more tactile feel"): black leather over padding, one long seam along the base and one round each display's face, sewn in the mission's yellow.
uniform mat4 face_of;      // the hull's frame seen in the left display's own axes: outward, up, toward her eye; the right one is its mirror
uniform vec4 face_seam = vec4(0.232, 0.1765, -0.0355, 0.060);      // the seam round a display and its keys: half as wide, half as high, how far its middle lies over the display's, how round its corners
const float STITCH = 0.0100;      // m from one stitch to the next
vec4 cf_hide(vec2 u) {      // the grain: small pebbles pressed close; xy how the skin leans, z how high it stands, w which pebble
	vec2 i = floor(u), f = u - i, to = vec2(0.0); float d1 = 9.0, d2 = 9.0, id = 0.0;
	for (int k = 0; k < 9; k++) { vec2 o = vec2(float(k % 3) - 1.0, float(k / 3) - 1.0), c = i + o; vec3 h = fract(vec3(c.xyx) * vec3(0.1031, 0.1030, 0.0973)); h += dot(h, h.yzx + 33.33); vec2 q = o + 0.15 + 0.70 * fract((h.xx + h.yz) * h.zy) - f; float d = dot(q, q); if (d < d1) { d2 = d1; d1 = d; to = q; id = fract(h.x * 7.31); } else d2 = min(d2, d); }
	float edge = smoothstep(0.0, 0.42, sqrt(d2) - sqrt(d1)); return vec4(-to * (1.0 - 0.55 * edge), edge, id);
}
void cf_sewn(float d, float along, vec3 across, vec3 on, float rows, inout vec3 base, inout vec3 lean, inout float hide) {      // d: m from the seam; across, on: which way d and along grow; rows: 1 = a row of stitches on its far side, 2 = on both
	float px = max(fwidth(d), 1e-5); if (abs(d) > 0.030) return;
	float pull = 0.5 + 0.5 * cos(along / STITCH * TAU); float w = 0.0075; lean -= across * d / (w * w) * 0.0052 * exp(-d * d / (w * w)) * mix(0.75, 1.25, pull);      // the padding draws in toward the seam, most at each stitch
	base *= 1.0 - 0.80 * cf_line(d, 0.0009); hide *= smoothstep(0.0015, 0.0060, abs(abs(d) - 0.0062));
	float v = (rows > 1.5 ? abs(d) : d) - 0.0062, u = (fract(along / STITCH + 0.5) - 0.5) * STITCH; v += u * 0.10; float R = 0.00125, L = 0.0031; vec2 q = vec2(max(abs(u) - L, 0.0), v); float t = length(q) - R, on_ = clamp(0.5 - t / px, 0.0, 1.0) * clamp(R * 3.0 / px, 0.35, 1.0);
	base *= 1.0 - 0.55 * clamp(1.0 - abs(t) / 0.0012, 0.0, 1.0) * (1.0 - on_);      // it lies in its own small dent
	base = mix(base, vec3(0.78, 0.40, 0.055) * (0.86 + 0.14 * sin((u + v * 1.6) * 6200.0) * clamp(0.0004 / px, 0.0, 1.0)), on_); lean = mix(lean, across * (rows > 1.5 ? sign(d) : 1.0) * v / R * 0.9 + on * sign(u) * q.x / R * 0.9, on_);
}
// Where a display's case grows out of the base, two hides are sewn together: the skin is drawn in along that line. root = m from it, over 0 on the base (the model carries it in UV.y of the hide: tools/small_sub/cabin.py root_of), g = which way it grows
void cf_joined(float root, vec3 g, inout vec3 base, inout vec3 lean, inout float hide) {
	float w = 0.0060; lean -= g * root / (w * w) * 0.0046 * exp(-root * root / (w * w)); base *= 1.0 - 0.72 * cf_line(root, 0.0010); hide *= smoothstep(0.0010, 0.0045, abs(root));
}
void cabin_finish(vec3 p, vec3 n, float open, inout vec3 base, inout vec2 sur, inout vec3 lean) {
	float root = (sur.y - 0.5) * 0.25; if (sur.x > 0.601) sur.y = 0.0;      // nothing as dull as cloth and hide glows
	vec3 px = dFdx(p), py = dFdy(p), up_ = cross(py, n), g_root = up_ * dFdx(root) + cross(n, px) * dFdy(root); g_root *= sign(dot(px, up_)) / max(length(g_root), 1e-9);
	bool cloth = sur.x > 0.85 && sur.x < 0.97; bool dash = sur.x > 0.610 && sur.x < 0.630; if (!cloth && !dash) return;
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
		vec3 m = vec3(p.x > 0.0 ? -1.0 : 1.0, 1.0, 1.0), k = (face_of * vec4(p * m, 1.0)).xyz, kn = mat3(face_of) * (n * m); mat3 back = transpose(mat3(face_of)); float hide = 1.0; vec3 sewn = vec3(0.0);
		// round the display and its keys: one face, let into the padding; over the display it lies on the brow's front (tools/small_sub/cabin.py browed); on the side of the way ahead it draws in under the display, as the case does. Everywhere on it the hide faces her: over a round edge a seam drawn from the front breaks up
		vec2 e = k.xy - vec2(0.0, face_seam.z), q = abs(e) - face_seam.xy + face_seam.w; float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - face_seam.w + 0.0205 * clamp((k.y + 0.17) / 0.27, 0.0, 1.1) + smoothstep(0.09, 0.20, -e.x) * (0.004 + 0.008 * smoothstep(0.02, 0.13, -k.y)); vec2 g = q.x > 0.0 && q.y > 0.0 ? normalize(q) : q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
		float along = q.x <= 0.0 ? abs(e.x) : face_seam.x - face_seam.w + (q.y > 0.0 ? atan(q.x, q.y) * face_seam.w : 1.5708 * face_seam.w - q.y); g *= vec2(e.x < 0.0 ? -1.0 : 1.0, e.y < 0.0 ? -1.0 : 1.0);
		if (kn.z > 0.30 && k.z > -0.09 && root < 0.0 && abs(d) < 0.030) cf_sewn(d / sqrt(max(1.0 - pow(dot(kn.xy, g), 2.0), 0.12)), along, back * vec3(g, 0.0) * m, back * vec3(-g.y, g.x, 0.0) * m, 1.0, base, sewn, hide);
		// along the base, a hand behind its inner edge, from the way ahead to the armrests and round their ends; where a case grows out of the base it ends in the seam that joins them
		else if (root > 0.0) { float r = length(p.xz), side = smoothstep(0.279, 1.047, abs(th)), at = 0.930 + 0.035 * side; cf_sewn(r - at, th * at, vec3(p.x, 0.0, p.z) / r, vec3(-p.z, 0.0, p.x) / r, 2.0, base, sewn, hide); }
		cf_joined(root, g_root, base, sewn, hide);
		// THE SIDE TOWARD THE SEA (2 Jan 2027, the catalogue's judges: "The dark desk lies across the glass ball as one flat, near-black shape and hides her"): the hide was darkened until it was right from her seat, and every seam faced her, so from outside nothing told case from base. Out there it is the same black hide as light as such hide is,
		// and it wears the same seams: where a case grows out of the base, and one long one along the front under its upper edge
		float sea = smoothstep(0.05, 0.45, dot(n, normalize(vec3(p.x, 0.0, p.z)))) * (1.0 - smoothstep(0.15, 0.35, kn.z));
		if (sea > 0.01) {
			vec3 b0 = base, l0 = sewn; float r = length(p.xz), side = smoothstep(0.279, 1.047, abs(th)), d2 = p.y - (-0.345 + 0.085 * side); base *= mix(1.0, 2.2, sea);
			if (abs(root) < 0.030) { vec3 on = normalize(cross(n, g_root) + 1e-5); cf_sewn(-root, abs(on.y) > 0.75 ? p.y : th * r, -g_root, on, 1.0, base, sewn, hide); }
			else if (root > 0.0) cf_sewn(d2, th * r, vec3(0.0, 1.0, 0.0), vec3(-p.z, 0.0, p.x) / r, 2.0, base, sewn, hide);
			base = mix(b0, base, sea); sewn = mix(l0, sewn, sea);
		}
		// its grain, seen from close by; from further off only that light breaks on it
		vec3 a = abs(n); vec2 w = kn.z > 0.55 ? k.xy : a.y > a.x ? p.xz : p.zy; float near = 1.0 - smoothstep(0.0009, 0.0024, far); vec4 h = near > 0.0 ? cf_hide(w / 0.0042) : vec4(0.0, 0.0, 0.7, 0.5);
		vec3 tilt = kn.z > 0.55 ? back * vec3(h.xy, 0.0) * m : a.y > a.x ? vec3(h.x, 0.0, h.y) : vec3(0.0, h.y, h.x); lean += sewn + tilt * 0.34 * near * hide;
		base *= mix(1.0, 0.62 + 0.42 * h.z + 0.10 * h.w, near * hide) * (0.92 + 0.16 * grain); sur.x = 0.52;
	}
}
