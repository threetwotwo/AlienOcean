// Coral macro skin 0.6.0 (reef thread, 22 Dec 2026; Gary's macro mode: detail far beyond Abzu when you come close). The small cups a coral's
// polyps sit in, seen only inside about 1.5 m and gone by 3 m, so it never becomes noise (PR 352's grain lost because it was drawn far away).
// Opt-in per vertex: UV = (cup spacing in m, relief 0..1), written by tools/reef/kit; a mesh without UV has none. Cups are cells in the colony's own
// space (they ride a moving or scaled colony), each one round on the skin: a soft raised lip, a slightly deeper-coloured hollow. Moon coral
// (UV.y below 0) has septa instead: soft spokes from each head's middle to its groove; UV2 = where on its head a vertex lies (head widths).
// Relief is per vertex: full where the colony grows (pale tips), almost none on old trunks (lead, 22 Dec: "punched leather" when it was even).
// On corals with cups UV2.x = how near (m) the skin is full; it is gone at twice that. 0 = CM_NEAR.
// Pixel guard: a cup under 5 pixels fades, aslant counted, and is gone at 2.5; its lip and hollow never get narrower than a pixel, only shallower
// (0.3.0: a hollow half a pixel wide broke into square dots wherever the light grazed, garden swim 24 Dec). Gradients are analytic (no screen-space quads).
// Soft polyps (0.4.0, 25 Dec; Gary: "the assets look unfinished compared to a movie still"): UV.y above 1 = relief + 1. The skin is then not one smooth sheet with
// pits but many small round bodies side by side: each stands out of a deeper-coloured gap, has a paler ring and a small mouth. For bushes of thick arms.
// From where such a body gets under 5 pixels, bodies SOFT_FAR times as wide take over (0.4.1): the arm keeps its bumpy form out to 4 m, where the camera mostly is, instead of going smooth at 2. The packed cups do the same (0.5.1).
// Packed cups and combs (0.5.0, hero corals thread, 25 Dec; two critics beside the film stills: plates, dome and brain corals "are one and the same smooth material"):
//   UV.y 3 to 4 = relief + 3: a star coral's cups side by side, low round buttons with blades like the rays of a star, deeper colour between them (Favites, Goniastrea)
//   UV.y 5 to 6 = relief + 5: a brain coral's comb: fine blades that run up and down its walls, across the ridge; crest and valley floor stay smooth flesh
// Cups in the mesh (0.6.0, big corals thread, 27 Dec 2026; Gary: "Why don't you like the ringed coral. Does it not happen naturally"): the packed cups above are cut out of a grid in space, so where the skin
// passes between two of its points none stands: scattered rings, like stickers. A star coral made by tools/reef/kit/hero_star.py brings its own: UV.y 7 to 8 = relief + 7 (9 to 10: + 9, the cup's frame laid off x), UV.x = the cup's half width,
// UV2 = the way from its middle, length 1 at its corners. Drawn here: a mound out of a dark groove, a round rim, a dish with blades down to a small dark mouth.
#ifndef CORAL_FAR      // the corals farther off than this shows go without it, and without these five values a corner (ReefCell.far_program)
varying vec3 cm_p;            // colony space, metres as drawn
varying vec3 cm_n;
varying mat3 cm_m;            // colony -> world turn
#endif
uniform float coral_macro_k : hint_range(0.0, 2.0) = 1.0;
const float CM_NEAR = 1.5;
const float SOFT_FAR = 2.6;

#ifndef CORAL_FAR
vec3 cm_hash(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.xxy + p.yxx) * p.zyx); }

// jump = length(fwidth(UV2)), taken outside every branch (derivatives inside one are undefined)
// bends the view normal and tints the paint. dist = metres from the eye, px = metres per pixel there
void coral_macro(vec2 uv, vec2 uv2, float jump, float dist, float px, mat4 view, inout vec3 nrm, inout vec3 alb) {
	if (uv.y > 6.5) {
		bool x_ = uv.y > 8.5; float r = length(uv2), w = clamp(px / (uv.x * clamp(abs(nrm.z) * 1.6, 0.45, 1.0)), 0.0, 1.0), k = coral_macro_k * clamp(uv.y - (x_ ? 9.0 : 7.0), 0.0, 1.0), form = 1.0 - smoothstep(0.16, 0.55, w), blades = 1.0 - smoothstep(0.075, 0.17, w), s_ = 0.04 + 0.6 * w; vec2 h = uv2 / max(r, 0.02);
		vec3 n = normalize(cm_n), A = normalize(cross(x_ ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0), n) + vec3(1e-5)), B = cross(n, A), out_ = A * h.x + B * h.y, side = B * h.x - A * h.y;
		float mound = smoothstep(0.54 - s_, 0.62 + s_, r) * (1.0 - smoothstep(0.78, 0.98, r)), dish = smoothstep(0.14 - s_, 0.22 + s_, r) * (1.0 - smoothstep(0.42, 0.50 + s_, r));      // where the skin falls outward, where it rises outward
		float th = atan(uv2.y, uv2.x) * 13.0, star = smoothstep(0.16, 0.30, r) * (1.0 - 0.45 * smoothstep(0.60, 0.95, r));      // the blades run up out of the dish, over the rim and down between the cups
		nrm = normalize(nrm - (view * vec4(cm_m * ((out_ * (0.85 * dish - 0.75 * mound)) * form - side * (0.62 * star * sin(th) * blades)) * k, 0.0)).xyz);
		float mouth = 1.0 - smoothstep(0.05, 0.17 + s_, r), low = clamp(0.80 * mouth + 0.45 * (1.0 - smoothstep(0.24, 0.50, r)) + 0.38 * smoothstep(0.70 - s_, 0.98, r) + 0.50 * star * (0.5 - 0.5 * cos(th)) * blades, 0.0, 1.0), rim = smoothstep(0.38, 0.50, r) * (1.0 - smoothstep(0.56, 0.74, r));      // (between the cups lies ribbed skin, not a dark line: outlined cells are tissue under a microscope)
		low = mix(0.40, low, form); alb = mix(alb, alb * alb * 0.50, 0.90 * low * k) * (1.0 + 0.36 * rim * form * k); return;      // (far off the whole cup's mean, so nothing changes where it is no longer drawn)
	}
	float near = uv.y > 0.0 && uv2.x > 0.0 ? uv2.x : CM_NEAR;
	if (uv.x <= 0.0005 || dist > 2.0 * near || coral_macro_k <= 0.0) return;
	bool comb = uv.y > 4.5, pack = uv.y > 2.5 && !comb, soft = uv.y > 1.0 && uv.y < 2.5; uv.y -= comb ? 5.0 : pack ? 3.0 : soft ? 1.0 : 0.0; if (pack) near *= 1.5;
	float seen = clamp(abs(nrm.z) * 1.6, 0.15, 1.0) / max(px, 1e-6), k = coral_macro_k * abs(uv.y) * (1.0 - smoothstep(near, 2.0 * near, dist)), fine = smoothstep(2.5, 5.0, uv.x * seen);      // nrm.z: seen aslant a cup is that much narrower
	bool two = soft || pack; float wide_k = two ? k * (1.0 - fine) * smoothstep(2.5, 5.0, uv.x * SOFT_FAR * seen) : 0.0, k0 = k * fine;
	if (k0 <= 0.002 && wide_k <= 0.002) return;
	vec3 n = normalize(cm_n);
	if (uv.y < 0.0) {      // (uv2 jumping between two heads inside a triangle: no spokes there)
		float r = length(uv2), th = atan(uv2.y, uv2.x), w = smoothstep(0.10, 0.20, r) * (1.0 - smoothstep(0.36, 0.48, r)) * (1.0 - smoothstep(32.0, 55.0, jump / max(px, 1e-6))) * k0, c = cos(th * 18.0);
		vec3 A = normalize(cross(vec3(0.0, 0.0, 1.0), n) + vec3(1e-5)), B = cross(n, A);
		nrm = normalize(nrm - (view * vec4(cm_m * ((B * uv2.x - A * uv2.y) / max(r, 0.05) * (-sin(th * 18.0)) * 0.40 * w), 0.0)).xyz);
		alb = mix(alb, alb * alb * 0.95, (0.5 - 0.5 * c) * 0.55 * w); return;
	}
	for (int o_ = 0; o_ < (two ? 2 : 1); o_++) {      // near bodies, then the wide ones; both only in the short stretch where one hands over to the other
		if (o_ == 1) uv.x *= SOFT_FAR; k = o_ == 0 ? k0 : wide_k; if (k <= 0.002) continue;
		vec3 q = cm_p / uv.x, i = floor(q), f = q - i, bv = vec3(0.0), cell = i; float d1 = 9.0, d2 = 9.0;
		for (int z = -1; z <= 1; z++) for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
			vec3 o = vec3(float(x), float(y), float(z)), r = o + 0.5 + 0.55 * (cm_hash(i + o) - 0.5) - f; float d = dot(r, r);
			if (d < d1) { d2 = d1; d1 = d; bv = r; cell = i + o; } else if (d < d2) d2 = d; }
		k *= 0.55 + 0.45 * cm_hash(cell + 7.0).x;      // no two cups alike
		vec3 t = bv - n * dot(bv, n); float s = length(t), edge = smoothstep(0.02, 0.22, sqrt(d2) - sqrt(d1));      // distance on the skin to this cup's middle
		float wide = 0.7 * px / uv.x, wa = sqrt(0.0169 + wide * wide), wb = sqrt(0.0289 + wide * wide), ka = 0.13 / wa, kb = 0.0289 / (wb * wb);
		if (soft) {      // height = a round body to s 0.5, its mouth a dimple; slope along s, held where a pixel is wide
			float big = 0.85 + 0.30 * cm_hash(cell + 3.0).y, x = s / (0.46 * big), body = 1.0 - smoothstep(0.0, 1.0, x), b = s / wb, mouth = exp(-b * b * 2.2) * kb, rise = min(1.0, 0.10 / wide);
			float slope = (-1.75 * x * exp(-1.1 * x * x * x) + 0.55 * b * mouth) * rise;
			nrm = normalize(nrm - (view * vec4(cm_m * (-t / max(s, 1e-3) * slope * k), 0.0)).xyz);
			float gap = smoothstep(0.72, 1.20, x) * rise, ring = smoothstep(0.10, 0.45, x) * (1.0 - smoothstep(0.55, 0.95, x)) * rise;
			alb = mix(alb, alb * alb * 0.80, clamp((0.50 * gap + 0.22 * mouth) * k, 0.0, 1.0)) * (1.0 + (0.10 * ring + 0.12 * (cm_hash(cell + 11.0).z - 0.5)) * k); continue;
		}
		if (pack) {      // a low button in every cell the skin cuts near its middle: a round shoulder at s 0.46, a full rim at 0.30, inside it a shallow dish with blades that run to a small mouth. (Bowls sunk into the skin read as cheese.)
			float own = 1.0 - smoothstep(0.30, 0.52, abs(dot(bv, n))), big = 0.88 + 0.24 * cm_hash(cell + 3.0).y, x = s / big, hold = min(1.0, 0.09 / wide);
			float up_ = smoothstep(0.30, 0.41, x) * (1.0 - smoothstep(0.43, 0.54, x)), dish = smoothstep(0.05, 0.14, x) * (1.0 - smoothstep(0.20, 0.30, x));      // where the button falls away outward, where its dish rises outward
			vec3 A = normalize(cross(vec3(0.31, 0.90, 0.30), n)), B = cross(n, A); float th = atan(dot(t, B), dot(t, A)) * 12.0, star = smoothstep(0.07, 0.16, x) * (1.0 - smoothstep(0.30, 0.42, x)) * smoothstep(4.0, 9.0, uv.x / max(px, 1e-6) * 0.6);
			vec3 out_ = -t / max(s, 1e-3), side = cross(n, out_);
			nrm = normalize(nrm - (view * vec4(cm_m * ((out_ * (0.55 * dish - 1.05 * up_) - side * (0.30 * star * sin(th))) * own * hold * k), 0.0)).xyz);
			float low = clamp(smoothstep(0.42, 0.56, x) + 0.80 * (1.0 - smoothstep(0.03, 0.11, x)) + 0.60 * (1.0 - smoothstep(0.18, 0.31, x)) + 0.25 * star * (0.5 - 0.5 * cos(th)), 0.0, 1.0) * own; alb = mix(alb, alb * alb * 0.72, 0.80 * low * hold * k) * (1.0 + 0.10 * (cm_hash(cell + 11.0).z - 0.5) * k); continue;
		}
		if (comb) {      // across the ridge = where the skin leans away from the round head; the blades follow one direction inside a cell and end at its border
			vec3 u = normalize(cm_p + vec3(0.0, 0.10, 0.0)), a = n - u * dot(n, u); float lean = length(a), wall = smoothstep(0.18, 0.42, lean) * (1.0 - smoothstep(0.85, 0.97, lean)); a = cross(u, a / max(lean, 1e-3));
			float turn = 6.2832 * uv.x / 0.0085, w = wall * smoothstep(0.02, 0.20, sqrt(d2) - sqrt(d1)) * k * (1.0 - smoothstep(0.0020, 0.0042, px)), th = dot(bv, a) * turn;
			nrm = normalize(nrm + (view * vec4(cm_m * (a * sin(th) * 0.42 * w), 0.0)).xyz); alb = mix(alb, alb * alb * 0.80, clamp((0.5 - 0.5 * cos(th)) * 0.60 * w, 0.0, 1.0)); return;
		}
		float a = (s - 0.30) / wa, lip = exp(-a * a) * ka, b = s / wb, pit = exp(-b * b) * kb;
		float dh = (-2.0 * a / wa * lip + 2.0 * b / wb * pit) * 0.10 * edge;      // height = lip - pit, slope along s
		vec3 g = cm_m * (-t / max(s, 1e-3) * dh * k);
		nrm = normalize(nrm - (view * vec4(g, 0.0)).xyz);
		float dark = pit * edge * k, lit = lip * edge * k;
		alb = mix(alb, alb * alb * 0.9, clamp(0.42 * dark, 0.0, 1.0)); alb *= 1.0 + 0.10 * lit;
	}
}
#endif
