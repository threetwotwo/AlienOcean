// look/giant_coral.gdshader and look/giant_polyps.gdshader: one flesh, one light, once as the skin of the wood and once as the bodies that stand on it.

#include "res://look/water_physics.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
varying float v_sand;
varying vec3 v_fr;
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_under.gdshaderinc"
#include "res://look/style_light.gdshaderinc"


varying vec3 cm_p;            // the coral's own space, metres as drawn
varying vec3 cm_n;
varying mat3 cm_m;            // from there to the world
varying vec4 own_p;           // CUSTOM0: the point in the measure of its own strand: across, across, along (m), and in one number where the strand's lines begin (whole) and how far from its neighbours (0 to .98 = 16 cm)
uniform float line_k : hint_range(0.0, 3.0) = 0.40;        // the soft ribs in which a strand grew, along it: a hand wide, their valleys darker (a finger wide they looked combed)
uniform float body_k : hint_range(0.0, 1.5) = 0.70;       // the flesh under the polyps against its paint
uniform float polyp_m : hint_range(0.01, 0.2) = 0.044;    // from one open polyp to the next, m
uniform float polyp_pale : hint_range(0.0, 1.0) = 0.50;   // how far their arms go from the coral's paint to its palest
uniform vec3 pale_c : source_color = vec3(1.0, 0.80, 0.68);
uniform float velvet_k : hint_range(0.0, 0.5) = 0.10;     // the coat of fine hairs: pale along every outline
uniform float velvet_max : hint_range(0.0, 1.0) = 0.55;   // and never more of it than this: a limb seen along its length was covered with it from end to end, a pale smooth sausage without skin or polyps, on which the grid's last steps showed as ripples
uniform float wart_k : hint_range(0.0, 1.0) = 0.17;       // how high the closed ones stand
uniform float bead_k : hint_range(0.0, 1.0) = 0.30;       // and the small beads between them, seen from an arm's length
uniform float swell_k : hint_range(0.0, 1.0) = 0.22;
uniform float fluor_k : hint_range(0.0, 16.0) = 1.6;      // (as in look/coral_tree.gdshader; half of it: light that comes from everywhere alike made the wood look like plastic up close)
uniform float shade_k : hint_range(0.0, 1.0) = 0.2;
uniform vec3 glow_c : source_color = vec3(0.0, 0.88, 0.68);
uniform float glow_nits = 0.0;
uniform float far_glow : hint_range(0.0, 6.0) = 2.3;      // her night light seen from 20 m on, against up close
uniform float pale_night : hint_range(0.0, 1.0) = 0.7;    // how much of a young head's paint the night takes: its light is what one sees then
uniform float cave_k : hint_range(0.0, 20.0) = 8.0;
uniform float speck_k : hint_range(0.0, 2.0) = 0.8;
uniform float knob_k : hint_range(0.0, 2.0) = 1.7;        // where the coral crowds: drifts of soft swellings of every size, from a thumb to a hand, their polyps thick on them, the skin between a shade deeper; big backs stay bare and calm. 0 = without
uniform float fine_k : hint_range(0.0, 2.0) = 1.7;        // the finer ribs, two fingers wide, that run out after a forearm's length, only in the hollows between the strands and round the drifts
instance uniform vec4 tree_hue : source_color = vec4(1.0);
instance uniform float glow_mood : hint_range(0.0, 1.0) = 0.3;
varying vec3 wpos;
varying vec3 wnorm;
#include "res://look/coral_tree_noise.gdshaderinc"
uniform float bodies_m = 0.0;                             // within this many m of the eye the polyps stand as bodies (look/giant_polyps.gdshader), and the ones drawn on the skin make way
#ifdef POLYPS
#endif

// Her own light at night, 0 to about 1: the living tips and heads all over, on old wood families of polyps with dark wood between. It breathes, and slow waves of it climb from the roots into the crown, as in a sea pen.
float night_light(vec3 w, float living, float crowd) {
	float fam = smoothstep(0.50, 0.72, ct_noise(w * 0.55 + 31.0).x), soft = ct_noise(w * 1.3 + 3.0).x, wave = 0.5 + 0.5 * sin(TIME * 0.55 - w.y * 0.75 + 5.0 * ct_noise(w * 0.16 + 9.0).x); wave *= wave * wave;
	return clamp(living * mix(0.45, 1.0, soft) + 0.75 * fam * crowd, 0.0, 1.2) * mix(0.55, 1.35, wave);
}
vec3 night_tone(vec3 w) { return mix(glow_c, vec3(0.0, 0.50, 1.0), 0.70 * smoothstep(0.52, 0.78, ct_noise(w * 0.35 + 77.0).x)); }      // blue-green, here and there a deeper blue

// Open polyps lying on the skin: x = the flower (arms and rim), y = its dark mouth, zw = the way out from its middle in the skin's two directions (A, B). many = the share of the places that hold one.
vec4 open_polyps(vec3 p, vec3 n, vec3 A, vec3 B, float many, float cell, out float round_) {      // round_ = the shade in which each of them stands
	round_ = 0.0;
	vec3 q = TURN * p / cell, i0 = floor(q - 0.5), nq = TURN * n; vec4 best = vec4(0.0); float top = -1.0;
	for (int k = 0; k < 8; k++) {
		vec3 i = i0 + vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2)); float h = ct_h(i + 7.7); if (h > many) continue;
		vec3 v = q - (i + 0.22 + 0.56 * vec3(ct_h(i + 1.3), ct_h(i + 12.9), ct_h(i + 27.1))); float off = dot(v, nq); v -= nq * off; float here = 1.0 - smoothstep(0.42, 0.62, abs(off)); if (here <= 0.0) continue;
		float R = mix(0.15, 0.47, pow(fract(h * 53.0), 1.4)) * (0.6 + 0.4 * smoothstep(0.0, 0.25, many - h)) * mix(0.55, 1.12, smoothstep(0.10, 0.75, many)), r = length(v) / R; if (r > 1.45) continue; round_ = max(round_, (1.0 - smoothstep(0.75, 1.45, r)) * here); if (r > 1.0) continue;
		vec3 w = v * TURN; vec2 e = vec2(dot(w, A), dot(w, B)); float arm = 0.5 + 0.5 * cos(8.0 * atan(e.y, e.x) + h * 40.0), edge = mix(0.60, 1.0, arm); float f = (1.0 - smoothstep(edge - 0.16, edge, r)) * here; if (f * (1.0 - 0.3 * r) <= top) continue;
		top = f * (1.0 - 0.3 * r); best = vec4(f * mix(0.72, 1.0, arm) * mix(0.45, 1.0, fract(h * 91.0)), f * (1.0 - smoothstep(0.16, 0.30, r)), e / max(length(e), 1e-4) * f * smoothstep(0.1, 0.8, r));
	}
	return best;
}
// How the skin leans where something h (0..1, times its height in m) stands on it. How fast h grows from pixel to pixel (hx, hy) is taken from the noise's own slope: read off pairs of pixels, a groove two pixels wide comes out as a row of stitches.
vec3 lean(float hx, float hy, vec3 at, vec3 nn, float most) { vec3 dx = dFdx(at), dy = dFdy(at), c = cross(dx, dy), fn = c / max(length(c), 1e-12), g = (hx * cross(dy, fn) + hy * cross(fn, dx)) / max(length(c), 1e-9); g -= nn * dot(g, nn); return g * min(1.0, most / max(length(g), 1e-6)); }
// A rib where the noise passes its middle: x = 1 on its back, 0 in the valley, yzw = its slope
vec4 rib(vec4 k, float a) { float h = 1.0 - abs(2.0 * k.x - 1.0), t = clamp((h - a) / (1.0 - a), 0.0, 1.0); return vec4(t * t * (3.0 - 2.0 * t), k.yzw * (-2.0 * sign(k.x - 0.5)) * 6.0 * t * (1.0 - t) / (1.0 - a)); }
// The closed ones: low warts, touching here, apart there. x = height, yzw = slope
vec4 warts(vec3 p, float cell, float fat) {
	vec3 q = TURN * p / cell, i0 = floor(q - 0.5); vec4 best = vec4(0.0);
	for (int k = 0; k < 8; k++) { vec3 i = i0 + vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2)); float h = ct_h(i + 3.1); vec3 c = q - (i + 0.10 + 0.80 * vec3(h, fract(h * 17.3), fract(h * 91.7))); float r = (0.42 + 0.34 * fract(h * 37.0)) * fat, e = max(1.0 - dot(c, c) / (r * r), 0.0); e *= e; if (e > best.x) best = vec4(e, -4.0 * c / r * sqrt(e)); }
	return vec4(best.x, best.yzw * TURN);
}

#ifdef POLYPS
// The open polyps within an arm's length or two, as bodies (adapters/godot/giant_polyps.gd): eight soft arms on a short stem. They open and close slowly, each in its own time, and nod in the water's one current.
#include "res://look/water_sway.gdshaderinc"
uniform float reach_m = 3.4;                              // from the eye: from here on they are only drawn on the skin
varying vec3 v_paint; varying float v_deep; varying vec3 v_arm;                 // x: along the arm, y: how open, z: its own number
void vertex() {
	v_deep = step(1.0, COLOR.a); float own = fract(COLOR.a), u = UV.x, a = UV2.x, s = length(MODEL_MATRIX[1].xyz); vec3 foot = MODEL_MATRIX[3].xyz, up = MODEL_MATRIX[1].xyz / s; float grown = smoothstep(reach_m, reach_m * 0.62, distance(foot, CAMERA_POSITION_WORLD) + 0.5 * own);
	float open_ = 0.62 + 0.38 * sin(TIME * mix(0.5, 1.1, fract(own * 7.0)) + own * 40.0); open_ *= smoothstep(0.02, 0.2, fract(own * 13.0) + 0.05); float lean = mix(0.12, 1.15 + 0.45 * u, open_), L = 0.95;
	vec3 rad = vec3(cos(a), 0.0, sin(a)), side = vec3(-sin(a), 0.0, cos(a)), p, nn;
	if (UV2.y > 0.5) { p = rad * mix(0.40, 0.24, u) + vec3(0.0, 0.62 * u, 0.0); nn = normalize(rad + vec3(0.0, 0.3, 0.0)); u = 0.0; }
	else { p = rad * (0.20 + L * u * sin(lean)) + vec3(0.0, 0.58 + L * u * cos(lean) - 0.10 * u * u * open_, 0.0) + side * UV.y * mix(0.10, 0.075, u) * (1.0 + 1.4 * u * (1.0 - u)); nn = normalize(vec3(0.0, sin(lean), 0.0) - rad * cos(lean)); }
	vec2 w = water_sway_ago(foot.xz, 0.35, sway_ago(TIME)); vec3 nod = vec3(w.x, 0.0, w.y); nod -= up * dot(nod, up); nod = nod / (1.0 + 12.0 * length(nod)) * 1.4 + 0.10 * s * vec3(sin(TIME * 0.9 + own * 50.0), 0.0, cos(TIME * 0.7 + own * 31.0)); float hgt = max(p.y, 0.0);
	wpos = foot + mat3(MODEL_MATRIX) * (p * grown) + nod * hgt * hgt * 0.5 * grown; wnorm = normalize(mix(up, normalize(mat3(MODEL_MATRIX) * nn), 0.45)); cm_p = wpos; cm_n = wnorm; cm_m = mat3(1.0); own_p = vec4(0.0);
	v_paint = COLOR.rgb * COLOR.rgb; v_arm = vec3(u, open_, own); VERTEX = (inverse(MODEL_MATRIX) * vec4(wpos, 1.0)).xyz; NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * wnorm);
}
void fragment() {
	float d = length(wpos - CAMERA_POSITION_WORLD), px = 2.0 * d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), old = 1.0, deep = 0.0; vec3 paint = v_paint * tree_hue.rgb, n = normalize((VIEW_MATRIX * vec4(wnorm, 0.0)).xyz), pale = mix(paint, dot(paint, vec3(0.3, 0.5, 0.2)) * 0.5 + pale_c * 0.55, polyp_pale);
	v_sand = 0.0; vec3 alb = mix(paint * 0.70, pale * 1.05, smoothstep(0.05, 0.9, v_arm.x)) * (0.86 + 0.28 * fract(v_arm.z * 17.0));
#else
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz); cm_p = VERTEX * s; cm_n = NORMAL; cm_m = mat3(MODEL_MATRIX) / s;
	own_p = CUSTOM0;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float d = length(wpos - CAMERA_POSITION_WORLD), px = 2.0 * d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), grow = clamp(COLOR.a, 0.0, 1.0), old = 1.0 - clamp(grow * 3.0, 0.0, 1.0), deep = UV.y;
	vec3 paint = COLOR.rgb * COLOR.rgb * tree_hue.rgb, n = NORMAL, cn = normalize(cm_n), A = normalize(cross(cn, abs(cn.y) < 0.8 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))), B = cross(cn, A);
	v_sand = smoothstep(0.78, 0.94, paint.g / max(paint.r, 1e-3)) * smoothstep(1.3, 1.8, paint.g / max(paint.b, 1e-3));      // where sand lies on her roots: the only yellow-green in her paint
	float d1 = ct_noise(cm_p * 0.42 + 40.0).x, fine = ct_noise(cm_p * 5.0).x;
	paint = mix(paint, dot(paint, vec3(0.3, 0.5, 0.2)) * vec3(1.75, 0.62, 1.30), 0.35 * old * smoothstep(0.45, 0.80, d1) * (1.0 - v_sand));      // broad drifts of plum over the strands' own tones
	vec4 sw = ct_noise(cm_p * vec3(3.4, 2.0, 3.4)); vec3 g = sw.yzw * vec3(1.0, 0.6, 1.0); g -= cn * dot(g, cn); n = normalize(n - (VIEW_MATRIX * vec4(cm_m * g, 0.0)).xyz * swell_k * old * (1.0 - smoothstep(12.0, 25.0, d)));
	float many = clamp(UV.x, 0.0, 0.95);
	vec3 flesh = paint * mix(body_k, 1.0, 0.75 * grow) * (1.0 + 0.16 * (sw.x - 0.5)), alb = flesh, pale = mix(paint, dot(paint, vec3(0.3, 0.5, 0.2)) * 0.5 + pale_c * 0.55, polyp_pale);
	float wart = (1.0 - smoothstep(0.25, 0.7, px / 0.022)) * (1.0 - 0.6 * deep), bead = 1.0 - smoothstep(0.20, 0.55, px / 0.009);
	if (wart > 0.0) { vec4 c = warts(cm_p, 0.034, mix(0.75, 1.10, smoothstep(0.3, 0.7, fine))); vec3 s = c.yzw - cn * dot(c.yzw, cn); n = normalize(n - (VIEW_MATRIX * vec4(cm_m * s, 0.0)).xyz * wart_k * wart); alb *= 1.0 + wart * (0.44 * c.x - 0.18); }
	if (bead > 0.0) {      // the skin itself, an arm's length away: closed polyps like small beads, a dark mouth in each, touching here, worn off there; between them a grain of a few mm
		vec4 c = warts(cm_p + 3.7, 0.0135, mix(0.35, 1.05, smoothstep(0.30, 0.62, ct_noise(cm_p * 4.1 + 21.0).x))); vec3 s = c.yzw - cn * dot(c.yzw, cn); vec4 gr = ct_noise(cm_p * 170.0); vec3 q = gr.yzw - cn * dot(gr.yzw, cn);
		n = normalize(n - (VIEW_MATRIX * vec4(cm_m * (s * bead_k + q * 0.16), 0.0)).xyz * bead); alb *= 1.0 + bead * (0.85 * smoothstep(0.0, 0.5, c.x) - 0.42 - 0.55 * smoothstep(0.86, 0.97, c.x) + 0.30 * (gr.x - 0.5));
	}
	float lines = line_k * smoothstep(0.02, 0.85, fract(own_p.w)) * mix(0.25, 1.0, smoothstep(0.35, 0.65, ct_noise(cm_p * 0.9 + 55.0).x)) * old * (1.0 - smoothstep(0.25, 0.9, px / 0.070)) * (1.0 - v_sand);
	if (lines > 0.0) {      // ridges along the strand, each running out after an arm's length and beginning elsewhere
		vec3 s = vec3(own_p.xy, own_p.z * 0.10 + floor(own_p.w)); float h = ct_noise(s * vec3(6.5, 6.5, 5.0)).x; h = 1.0 - abs(2.0 * h - 1.0); h = smoothstep(0.30, 1.0, h);
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX), fn = normalize(NORMAL), r1 = cross(dy, fn), r2 = cross(fn, dx); float det = dot(dx, r1); vec3 sg = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) / max(abs(det), 1e-9);
		n = normalize(n - lines * 0.060 * clamp(sg, vec3(-30.0), vec3(30.0))); float l0 = dot(alb, vec3(0.3, 0.5, 0.2)); alb = mix(alb, l0 * vec3(1.35, 0.62, 1.30) * 0.72, 0.62 * lines * (1.0 - h)); alb = mix(alb, mix(paint, pale, 0.35), 0.22 * lines * h); many = clamp(many * (0.55 + 0.9 * h), 0.0, 0.95);
	}
	float near_ = 1.0 - smoothstep(0.30, 0.95, px / 0.055), drift = 0.0;
	if (near_ > 0.0 && knob_k > 0.0) {      // a coral does not grow alike all over: where it feeds well it swells and flowers, and beside that it is smooth
		float a = ct_noise(cm_p * 0.62 + 13.0).x, b = ct_noise(cm_p * 1.9 + 3.0).x; drift = smoothstep(0.50, 0.66, 0.66 * a + 0.34 * b + 0.10 * (1.0 - smoothstep(0.1, 0.9, fract(own_p.w)))) * (1.0 - v_sand) * (1.0 - smoothstep(0.35, 0.8, deep));
		if (drift > 0.0) {
			vec4 q = ct_noise(cm_p * 7.5 + 31.0), r = ct_noise(cm_p * 15.0 + 7.0); float t = clamp((q.x + 0.28 * r.x - 0.46) / 0.56, 0.0, 1.0); vec4 c = vec4(t * t * (3.0 - 2.0 * t), (q.yzw * 7.5 + 0.28 * r.yzw * 15.0) * 6.0 * t * (1.0 - t) / 0.56 * 0.020);      // swellings of every size, some run together, some alone: heads side by side, all alike, were a skin of scales
			vec3 s = c.yzw - cn * dot(c.yzw, cn); float k = knob_k * near_ * drift;
			n = normalize(n - (VIEW_MATRIX * vec4(cm_m * s, 0.0)).xyz * 0.8 * k); float l1 = max(max(alb.r, max(alb.g, alb.b)), 1e-3); alb = mix(alb, alb * alb / l1 * 0.86, 0.34 * k * (1.0 - smoothstep(0.0, 0.6, c.x))); alb = mix(alb, mix(paint, pale, 0.30) * 1.05, 0.12 * k * c.x * c.x); many = clamp(mix(many, 0.34 + 0.40 * c.x, 0.6 * k), 0.0, 0.95);      // (it is the shape that tells, not a paint: pale tops read as spots of camouflage from eight metres off)
		}
	}
	float fine_ = fine_k * smoothstep(0.02, 0.30, fract(own_p.w)) * (1.0 - smoothstep(0.45, 0.95, fract(own_p.w)) * 0.75) * smoothstep(0.42, 0.62, ct_noise(cm_p * 1.3 + 71.0).x) * old * (1.0 - smoothstep(0.25, 0.8, px / 0.030)) * (1.0 - v_sand) * (1.0 - drift);
	if (fine_ > 0.0) {
		vec3 q = vec3(own_p.xy + 0.05 * (sw.x - 0.5), own_p.z * 0.16 + 3.0 * floor(own_p.w)) * vec3(15.0, 15.0, 9.0); vec4 r = rib(ct_noise(q), 0.35);
		n = normalize(n - lean(dot(r.yzw, dFdx(q)), dot(r.yzw, dFdy(q)), VERTEX, n, 0.45) * 0.010 * fine_); float l1 = max(max(alb.r, max(alb.g, alb.b)), 1e-3); alb = mix(alb, alb * alb / l1 * 0.80, 0.50 * fine_ * (1.0 - r.x));
	}
	float R = 0.35 * polyp_m, seen = 1.0 - smoothstep(0.30, 0.90, px / R); float round_ = 0.0; vec4 f = vec4(0.0); if (seen > 0.0 && many > 0.0) f = open_polyps(cm_p, cn, A, B, many, polyp_m, round_); float part = 0.26 * many;      // (a polyp fills some .3 of its place)
	if (bodies_m > 0.0) f *= smoothstep(0.62 * bodies_m, bodies_m, d + 0.35);
	alb *= 1.0 - 0.45 * round_ * seen * (1.0 - f.x); alb = mix(alb, pale, mix(part, f.x, seen)); alb = mix(alb, flesh * 0.45, f.y * seen * 0.85); n = normalize(n + (VIEW_MATRIX * vec4(cm_m * (A * f.z + B * f.w), 0.0)).xyz * 0.65 * seen);
	float nv = clamp(dot(normalize(NORMAL), VIEW), 0.3, 1.0), fz = mix(1.0 - exp(-velvet_k / (nv * nv * nv)), min(2.0 * velvet_k, 0.5), smoothstep(0.4, 1.0, fwidth(nv))); fz = velvet_max * (1.0 - exp(-fz / velvet_max)); alb = mix(alb, mix(paint, pale, 0.45) * 1.05, fz * (1.0 - 0.7 * deep));
#endif
	NORMAL = n; ALBEDO = alb; ROUGHNESS = 0.92;
	float z = max(water_y - wpos.y, 0.0), up = 0.5 + 0.5 * wnorm.y;
	vec3 bounce = ALBEDO * w_bounce_at(z, 2.0 * up - 1.0);
	if (water_fill_ao > 0.5) { v_fr = w_fill_here(wpos, wnorm, z, up); AO = ao_reef(min(AO, screen_ao(SCREEN_UV)), v_fr, z, up); ALBEDO *= v_fr; }
	else { EMISSION = ALBEDO * w_fill_at(z, up); AO = 0.0; }
	EMISSION += bounce * screen_ao(SCREEN_UV);
	vec3 blue = water_fill_ao > 0.5 ? w_fill_pigment(v_fr, z, up, shade_k) : w_fill_at(z, up);      // the water's light here, under this crown
	EMISSION += fluor_k * (1.0 - 0.85 * v_sand) * mix(0.85, 1.55, smoothstep(2.0, 16.0, d)) * smoothstep(5.0, 20.0, z) * dot(blue, vec3(0.0, 0.3, 0.7)) * alb * mix(vec3(1.06, 0.72, 0.52), vec3(1.0, 0.86, 1.05), deep) * mix(0.55, 1.0, screen_ao(SCREEN_UV)) * (1.0 + 2.2 * deep);
#ifdef POLYPS
	EMISSION += cave_k * v_deep * dot(blue, vec3(0.0, 0.4, 0.6)) * night_tone(wpos) * (0.1 + v_arm.x);
#else
	EMISSION += cave_k * smoothstep(0.5, 0.85, deep) * dot(blue, vec3(0.0, 0.4, 0.6)) * night_tone(wpos) * (mix(0.25 * many, f.x, seen) + 1.5 * ct_specks(cm_p, px, 0.42, 0.11, 0.022));      // in the dark of her room the polyps give back the little blue light as green, as deep corals do: small lights by day too
#endif
	if (glow_nits > 0.0) EMISSION += glow_nits * 0.60 * (alb + 0.02) * min(1.0, 0.13 / max(max(alb.r, max(alb.g, alb.b)), 1e-3)) * (1.0 - 0.75 * v_sand) * vec3(0.95, 0.75, 1.0) * (0.35 + 0.65 * max(wnorm.y, 0.0)) * screen_ao(SCREEN_UV);      // the whole canopy's faint light on the wood under it: trunks keep their shape in the dark (a pale strand or the sand on a root takes no more of it than the dark wood: they stood there white as bone)
	if (glow_nits > 0.0) {
#ifdef POLYPS
		float night_own = 0.0;
		float shine = night_light(wpos, smoothstep(0.20, 0.42, dot(v_paint, vec3(0.3, 0.5, 0.2))), 0.9) * (0.08 + 2.6 * v_arm.x * v_arm.x);
#else
		float night_own = pale_night * smoothstep(0.12, 0.7, grow) * smoothstep(3.0, 14.0, d);
		float grain = 1.0, dots = 0.0;
		if (seen < 1.0) {      // from afar: single polyps run together into grains of many sizes (one size alone, cut off sharply, lay on the wood as square patches), and on old wood the largest of them still show as points
			grain = 0.42 * ct_noise(cm_p * 6.1).x + 0.33 * ct_noise(cm_p * 13.7 + 5.1).x + 0.25 * mix(ct_noise(cm_p * 31.0 + 9.7).x, 0.5, smoothstep(0.25, 1.0, px * 31.0)); grain = 0.45 + 1.05 * smoothstep(0.34, 0.66, grain);
			dots = old * ct_specks(cm_p + 17.0, px, 0.85, 0.075, 0.030);
		}
		float L = night_light(wpos, smoothstep(0.12, 0.95, grow), many), shine = L * mix(mix(0.22, 0.95, smoothstep(0.1, 0.6, grow)), 0.10 + 2.6 * f.x * (1.0 - 0.6 * f.y), seen) * mix((0.22 + 0.78 * smoothstep(-0.5, 0.9, wnorm.y)) * grain, 1.0, seen) + 1.4 * L * dots * (1.0 - seen) + speck_k * old * smoothstep(0.25, 0.6, deep) * ct_specks(cm_p, px, 0.42, 0.11, 0.022);      // from afar a head glows on its upper side and in grains, else it is a flat white cut-out, like snow; up close the light sits in the single polyps; in her dark room small lamps far apart, like stars
#endif
		float own_k = 1.0 - 0.9 * clamp(1.6 * shine + night_own, 0.0, 1.0) * clamp(glow_nits * 8.0, 0.0, 1.0); ALBEDO *= own_k; EMISSION *= own_k;      // where it shines, its pink stays out of it: pink and blue-green together are grey, and a pale head without light of its own reads as snow
		EMISSION += night_tone(wpos) * glow_nits * mix(0.50, far_glow, smoothstep(3.0, 22.0, d)) * (0.35 + 2.2 * glow_mood) * shine;
	}
	if (water_fill_ao > 0.5) { vec3 own = ao_own(AO, alb, 1.0); ALBEDO *= own; v_fr *= own; }      // and what its own folds and twigs throw at each other
}

void light() { float sun_att = SUN_ATT(wpos);
	vec3 sun_k = LIGHT_UNDER(wpos, sun_under_pixel_m(wpos, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE), TIME, 1.0), fr = water_fill_ao > 0.5 ? v_fr : vec3(1.0);
	float att = LIGHT_IS_DIRECTIONAL ? sun_att : min(sun_att, 0.35);      // a lamp stands for a whole crown: no single branch beside it burns
	DIFFUSE_LIGHT += style_nl(dot(NORMAL, LIGHT)) * att * LIGHT_COLOR / PI * sun_k / fr;
	if (!LIGHT_IS_DIRECTIONAL && glow_nits > 0.0) DIFFUSE_LIGHT += 1.7 * style_nl(dot(NORMAL, LIGHT)) * att * dot(LIGHT_COLOR, vec3(0.0, 0.4, 0.6)) / PI * vec3(1.0, 0.7, 0.75) * (1.0 - v_sand) / fr;      // the tips' blue-green wakes the same pink at night
}
