// look/giant_coral.gdshader, look/giant_polyps.gdshader and look/giant_flora.gdshader: one light on the skin of the wood, on the bodies that stand on it and on the plants that live there.

#include "res://look/water_physics.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
#ifdef FLORA
#define PIGMENT 0.45
#else
#define PIGMENT 1.0
#endif
varying float v_sand;
varying vec3 v_fr;
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_under.gdshaderinc"
#include "res://look/style_light.gdshaderinc"


varying vec3 cm_p;            // the coral's own space, metres as drawn
varying vec3 cm_n;
varying mat3 cm_m;            // from there to the world
varying vec4 own_p;           // CUSTOM0: the point in the measure of its own strand: across, across, along (m), and in one number where the strand's lines begin (whole) and how far from its neighbours (0 to .98 = 16 cm)
uniform float line_k : hint_range(0.0, 3.0) = 0.55;        // the soft ribs in which a strand grew, along it: a hand wide, their valleys darker (a finger wide they looked combed)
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
uniform float far_own : hint_range(0.5, 6.0) = 2.6;      // how much of her own colour she keeps from afar: the water between takes the red first, and a giant is known by her colour before one sees her shape
uniform float shade_k : hint_range(0.0, 1.0) = 0.2;
uniform vec3 glow_c : source_color = vec3(0.0, 0.88, 0.68);
uniform float glow_nits = 0.0;
uniform float far_glow : hint_range(0.0, 6.0) = 2.3;      // her night light seen from 20 m on, against up close
uniform float pale_night : hint_range(0.0, 1.0) = 0.7;    // how much of a young head's paint the night takes: its light is what one sees then
uniform float cave_k : hint_range(0.0, 20.0) = 8.0;
uniform float speck_k : hint_range(0.0, 2.0) = 0.8;
instance uniform vec4 tree_hue : source_color = vec4(1.0);
instance uniform float glow_mood : hint_range(0.0, 1.0) = 0.3;
varying vec2 v_more;          // x: how much crust has settled there, y: wood without living skin (rubbed, torn, dead)
uniform float crust_k : hint_range(0.0, 1.0) = 1.0;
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
#if !defined(POLYPS) && !defined(FLORA)
float bare_wood() { return v_more.y < 0.02 ? 0.0 : smoothstep(0.34, 0.52, v_more.y + 0.30 * (ct_noise(cm_p * 11.0).x - 0.5)); }      // where the skin ends it ends with an edge (as her paint gives it, over a hand's width, dead wood was furry)
#endif
// How the skin leans where something h (0..1) stands on it; times its height in m
// It takes how fast h grows from pixel to pixel (x, y) from the noise's own slope, not from its neighbours: read off pairs of pixels, a furrow's wall two pixels wide came out as a row of stitches wherever one looks along the wood in the sun.
vec3 lean(float hx, float hy, vec3 at, vec3 nn, float most) { vec3 dx = dFdx(at), dy = dFdy(at), c = cross(dx, dy), fn = c / max(length(c), 1e-12), g = (hx * cross(dy, fn) + hy * cross(fn, dx)) / max(length(c), 1e-9); g -= nn * dot(g, nn); return g * min(1.0, most / max(length(g), 1e-6)); }
float rise(float a, float b, float x) { float t = clamp((x - a) / (b - a), 0.0, 1.0); return 6.0 * t * (1.0 - t) / (b - a); }      // the slope of smoothstep
vec4 crack(vec4 k, float a, float b) { float x = k.x - 0.5; return vec4(smoothstep(a, b, abs(x)), rise(a, b, abs(x)) * sign(x) * k.yzw); }      // a furrow where the noise passes its middle: 0 in it, 1 on the plates; and its slope
// Stony red algae: thin crusts that have crept over old wood for years, wide patches with a lobed edge that fill its hollows and leave its backs. (As round plates, each with a pale rim, they were cells under a microscope.)
// x = here is crust (its edge soft over a pixel), y = its youngest edge, z = its kind, w = how far in
vec4 crusts(vec3 p, float many, float px) {
	vec3 q = p + 0.05 * (vec3(ct_noise(p * 5.0).x, ct_noise(p * 5.0 + 9.0).x, ct_noise(p * 5.0 + 23.0).x) - 0.5); float h = 0.60 * ct_noise(q * 1.5 + 60.0).x + 0.30 * ct_noise(q * 4.3 + 7.0).x + 0.10 * ct_noise(q * 11.0 + 31.0).x, best = h - mix(0.70, 0.40, many), e = max(px * 0.6, 0.010);
	float in_ = smoothstep(-e, e, best); return vec4(in_, in_ * (1.0 - smoothstep(0.004 + e, 0.030 + e, best)), smoothstep(0.42, 0.58, ct_noise(p * 0.6 + 19.0).x), best);
}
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
#elif defined(FLORA)
// The plants on a giant (tools/reef/kit/giants/flora.py, adapters/godot/giant_flora.gd): soft, held at the foot, moved by the water's one current. UV: along the hair or the chain, its own number in the tuft; INSTANCE_CUSTOM.x: the tuft's own number.
#include "res://look/water_sway.gdshaderinc"
uniform float give = 0.05;                                // m: the furthest an end is carried off
uniform float from_m = 0.0;                               // this level is drawn from here
uniform float to_m = 7.0;                                 // to here, each plant by itself
uniform float gone_m = 1000.0;                            // and shrinks into its seat from .8 of this on
varying vec3 v_paint; varying float v_deep; varying vec3 v_arm;
void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz; float own = fract(INSTANCE_CUSTOM.x), u = UV.x, d = distance(foot, CAMERA_POSITION_WORLD) * (0.92 + 0.16 * fract(own * 7.3)), here = d >= from_m && d < to_m ? smoothstep(gone_m, 0.8 * gone_m, d) : 0.0;
	vec2 w = water_sway_ago(foot.xz, 0.45, sway_ago(TIME)); vec3 nod = vec3(w.x, 0.0, w.y); nod *= give / (give + length(nod)); float ph = UV.y * 6.283 + own * 40.0, k = pow(u, 1.6);
	nod += give * 0.16 * vec3(sin(TIME * 1.3 + ph), 0.35 * sin(TIME * 1.7 + ph * 1.7), cos(TIME * 1.1 + ph * 1.3)); wpos = foot + mat3(MODEL_MATRIX) * (VERTEX * here) + (nod - vec3(0.0, dot(nod, nod) / (3.0 * give), 0.0)) * k * here;
	wnorm = normalize(mat3(MODEL_MATRIX) * NORMAL); cm_p = wpos; cm_n = wnorm; cm_m = mat3(1.0); own_p = vec4(0.0); v_more = vec2(0.0); v_deep = 0.0; v_arm = vec3(u, 0.0, own);
	v_paint = COLOR.rgb * COLOR.rgb * mix(vec3(0.82, 0.86, 0.95), vec3(1.16, 1.10, 0.90), fract(own * 13.7)); VERTEX = (inverse(MODEL_MATRIX) * vec4(wpos, 1.0)).xyz;
}
void fragment() {
	float d = length(wpos - CAMERA_POSITION_WORLD), px = 2.0 * d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), old = 1.0, deep = 0.0; vec3 n = normalize((VIEW_MATRIX * vec4(wnorm, 0.0)).xyz), alb = v_paint; v_sand = 0.0;
#else
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz); cm_p = VERTEX * s; cm_n = NORMAL; cm_m = mat3(MODEL_MATRIX) / s;
	own_p = CUSTOM0; v_more = UV2;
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
	float skinless = bare_wood(), rim = 4.0 * skinless * (1.0 - skinless); paint = mix(paint, dot(paint, vec3(0.33, 0.40, 0.27)) * vec3(1.05, 0.98, 0.92), skinless) * (1.0 - 0.45 * rim * step(0.0, v_more.y)); float bark = clamp(-v_more.y, 0.0, 1.0) * old * (1.0 - v_sand); vec4 cr = v_more.x > 0.02 ? crusts(cm_p, v_more.x * crust_k, px) : vec4(0.0); float hard = max(cr.x, skinless); many *= 1.0 - hard;
	if (cr.x > 0.0) {      // dusty rose, here and there mauve: matt and stony, knobbly up close
		vec4 kn = ct_noise(cm_p * 34.0); vec3 c0 = mix(vec3(0.34, 0.120, 0.160), vec3(0.25, 0.125, 0.23), cr.z) * (0.80 + 0.40 * kn.x) * (0.88 + 0.24 * ct_noise(cm_p * 9.0).x); c0 = mix(c0, c0 * 1.10 + 0.01, cr.y); vec3 s = kn.yzw - cn * dot(kn.yzw, cn);
		n = normalize(n - (VIEW_MATRIX * vec4(cm_m * s, 0.0)).xyz * 0.30 * cr.x * (1.0 - smoothstep(3.0, 7.0, d)));
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX), fn = normalize(NORMAL), r1 = cross(dy, fn), r2 = cross(fn, dx); float det = dot(dx, r1), h = smoothstep(-0.01, 0.045, cr.w); vec3 sg = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) / max(abs(det), 1e-9);      // it lies on the wood, a finger thick (without its edge it was paint)
		n = normalize(n - 0.014 * clamp(sg, vec3(-40.0), vec3(40.0)) * (1.0 - smoothstep(5.0, 12.0, d))); flesh = mix(flesh, c0 * (1.0 - 0.45 * deep), 0.60 * cr.x); alb = flesh; pale = mix(pale, flesh, cr.x);
	}
	vec3 ox = dFdx(own_p.xyz), oy = dFdy(own_p.xyz), px3 = dFdx(cm_p), py3 = dFdy(cm_p), vn = normalize(NORMAL); float foot = min(0.5 * max(length(px3), length(py3)), 0.02);      // how long a pixel lies on the wood
	if (skinless > 0.0) {      // bare wood, dry for a lifetime: fibres along it, long cracks that opened as it dried, silver where the light falls, dark in the grain
		vec3 s = vec3(own_p.xy * 15.0, own_p.z * 1.1 + 7.1 * floor(own_p.w)); vec4 w0 = ct_noise(cm_p * 6.0), gk = ct_noise(vec3(own_p.xy * 34.0, own_p.z * 2.0)), ck = crack(ct_noise(s + 0.5 * w0.x), 0.0, 0.13 + 16.0 * foot); float gr = gk.x, fl = ct_noise(vec3(own_p.xy * 95.0, own_p.z * 6.0) + 5.0).x, near = 1.0 - smoothstep(0.25, 0.9, px / 0.024), edge = smoothstep(-0.02, 0.14, fract(own_p.w));
		float torn = clamp(-v_more.x, 0.0, 1.0);      // where the wood broke across its grain it shows the ends of its fibres and no cracks: drawn on there too, they closed to cells, and the torn end was a wall of paving stones (told by finish.py for each point: read off the screen it differed from triangle to triangle)
		float ends = torn * (1.0 - smoothstep(0.25, 0.9, px / 0.020)), pit = ends > 0.0 ? smoothstep(0.36, 0.60, ct_noise(vec3(own_p.xy * 52.0, own_p.z * 3.0) + 9.0).x) : 1.0, c1 = mix(ck.x, 1.0, torn) * edge, h = 0.55 + 0.45 * smoothstep(0.30, 0.62, gr);
		vec2 up = c1 < h ? (1.0 - torn) * edge * vec2(dot(ck.yzw, ox * vec3(15.0, 15.0, 1.1) + 3.0 * dot(w0.yzw, px3)), dot(ck.yzw, oy * vec3(15.0, 15.0, 1.1) + 3.0 * dot(w0.yzw, py3))) : 0.45 * (1.0 + 2.0 * torn) * rise(0.30, 0.62, gr) * (1.0 - smoothstep(0.25, 0.9, foot / 0.008)) * vec2(dot(gk.yzw, ox * vec3(34.0, 34.0, 2.0)), dot(gk.yzw, oy * vec3(34.0, 34.0, 2.0)));
		alb = mix(alb, paint * mix(1.0 - 0.22 * torn, 0.42 + 0.62 * pit, ends) * mix(0.80, (0.50 + 0.52 * gr + 0.34 * fl) * mix(0.36, 1.06, c1), near), skinless); flesh = mix(flesh, alb, skinless); n = normalize(n - 0.020 * skinless * near * smoothstep(0.03, 0.25, fract(own_p.w)) * lean(up.x, up.y, VERTEX, vn, 45.0));
	}
	if (bark > 0.0) {      // the bark of an old strand: it could not grow as fast as the wood under it and tore open along the strand, again and again: long plates, worn and grey on top, dark deep furrows between them that meet and part; finer ones on the plates
		vec3 s = vec3(own_p.xy * 8.0, own_p.z * 1.35 + 3.7 * floor(own_p.w)); vec4 wv = ct_noise(cm_p * 7.0); s += 0.30 * wv.x; vec4 k1 = crack(ct_noise(s), 0.010, 0.095 + 9.0 * foot), k2 = crack(ct_noise(s * vec3(2.4, 2.4, 2.9) + 11.0), 0.0, 0.10 + 20.0 * foot), k0 = crack(ct_noise(vec3(own_p.xy * 3.6, own_p.z * 0.62 + 5.3 * floor(own_p.w)) + 0.22 * wv.x), 0.012, 0.11 + 4.0 * foot); float near = 1.0 - smoothstep(0.25, 0.9, px / 0.030), h = min(k1.x, 0.50 + 0.50 * k2.x), wide = 1.0 - smoothstep(0.25, 0.9, px / 0.11), f0 = k0.x; float crease = smoothstep(-0.03, 0.15, fract(own_p.w)); vec3 dh = k1.x < 0.50 + 0.50 * k2.x ? k1.yzw : 0.50 * k2.yzw * vec3(2.4, 2.4, 2.9); vec2 wd = 7.0 * vec2(dot(wv.yzw, px3), dot(wv.yzw, py3)), up1 = bark * crease * vec2(dot(dh, ox * vec3(8.0, 8.0, 1.35) + 0.30 * wd.x), dot(dh, oy * vec3(8.0, 8.0, 1.35) + 0.30 * wd.y)), up0 = bark * crease * vec2(dot(k0.yzw, ox * vec3(3.6, 3.6, 0.62) + 0.22 * wd.x), dot(k0.yzw, oy * vec3(3.6, 3.6, 0.62) + 0.22 * wd.y)); h = mix(1.0, h * crease, bark); f0 = mix(1.0, f0 * crease, bark);      // (where two strands meet the furrows of the one do not fit the other's: a dark crease)
		
		float l0 = dot(alb, vec3(0.3, 0.5, 0.2)); vec3 worn = mix(alb, l0 * vec3(1.38, 1.04, 1.34), 0.44 * bark); alb = mix(worn * mix(0.90, 0.74, bark), worn * mix(0.34, 1.10, h), near) * mix(1.0, mix(0.42, 1.06, f0), wide); flesh = alb; pale = mix(pale, alb * 1.5, 0.35 * bark); many *= mix(1.0, 0.25 + 0.75 * h, near) * (1.0 - 0.45 * bark);
		float seam = smoothstep(0.03, 0.25, fract(own_p.w)); n = normalize(n - 0.026 * near * seam * lean(up1.x, up1.y, VERTEX, vn, 45.0) - 0.045 * wide * seam * lean(up0.x, up0.y, VERTEX, vn, 25.0));
	}
	float wart = (1.0 - smoothstep(0.25, 0.7, px / 0.022)) * (1.0 - 0.6 * deep) * (1.0 - 0.85 * cr.x) * (1.0 - skinless), bead = (1.0 - smoothstep(0.20, 0.55, px / 0.009)) * (1.0 - 0.7 * cr.x) * (1.0 - skinless) * (1.0 - 0.5 * bark);
	if (wart > 0.0) { vec4 c = warts(cm_p, 0.034, mix(0.75, 1.10, smoothstep(0.3, 0.7, fine))); vec3 s = c.yzw - cn * dot(c.yzw, cn); n = normalize(n - (VIEW_MATRIX * vec4(cm_m * s, 0.0)).xyz * wart_k * wart); alb *= 1.0 + wart * (0.25 * c.x - 0.10); }
	if (bead > 0.0) {      // the skin itself, an arm's length away: closed polyps like small beads, a dark mouth in each, touching here, worn off there; between them a grain of a few mm
		vec4 c = warts(cm_p + 3.7, 0.0135, mix(0.35, 1.05, smoothstep(0.30, 0.62, ct_noise(cm_p * 4.1 + 21.0).x))); vec3 s = c.yzw - cn * dot(c.yzw, cn); vec4 gr = ct_noise(cm_p * 170.0); vec3 q = gr.yzw - cn * dot(gr.yzw, cn);
		n = normalize(n - (VIEW_MATRIX * vec4(cm_m * (s * bead_k + q * 0.16), 0.0)).xyz * bead); alb *= 1.0 + bead * (0.62 * smoothstep(0.0, 0.8, c.x) - 0.30 - 0.40 * smoothstep(0.86, 0.97, c.x) + 0.30 * (gr.x - 0.5));
	}
	float lines = line_k * smoothstep(0.02, 0.85, fract(own_p.w)) * mix(0.25, 1.0, smoothstep(0.35, 0.65, ct_noise(cm_p * 0.9 + 55.0).x)) * old * (1.0 - smoothstep(0.25, 0.9, px / 0.070)) * (1.0 - v_sand);
	if (lines > 0.0) {      // ridges along the strand, each running out after an arm's length and beginning elsewhere
		vec3 s = vec3(own_p.xy, own_p.z * 0.10 + floor(own_p.w)); float h = ct_noise(s * vec3(6.5, 6.5, 5.0)).x; h = 1.0 - abs(2.0 * h - 1.0); h = smoothstep(0.30, 1.0, h);
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX), fn = normalize(NORMAL), r1 = cross(dy, fn), r2 = cross(fn, dx); float det = dot(dx, r1); vec3 sg = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) / max(abs(det), 1e-9);
		n = normalize(n - lines * 0.060 * clamp(sg, vec3(-30.0), vec3(30.0))); float l0 = dot(alb, vec3(0.3, 0.5, 0.2)); alb = mix(alb, l0 * vec3(1.35, 0.62, 1.30) * 0.72, 0.62 * lines * (1.0 - h)); alb = mix(alb, mix(paint, pale, 0.35), 0.22 * lines * h); many = clamp(many * (0.55 + 0.9 * h), 0.0, 0.95);
	}
	float R = 0.35 * polyp_m, seen = 1.0 - smoothstep(0.30, 0.90, px / R); float round_ = 0.0; vec4 f = vec4(0.0); if (seen > 0.0 && many > 0.0) f = open_polyps(cm_p, cn, A, B, many, polyp_m, round_); float part = 0.26 * many;      // (a polyp fills some .3 of its place)
	if (bodies_m > 0.0) f *= smoothstep(0.62 * bodies_m, bodies_m, d + 0.35);
	alb *= 1.0 - 0.45 * round_ * seen * (1.0 - f.x); alb = mix(alb, pale, mix(part, f.x, seen)); alb = mix(alb, flesh * 0.45, f.y * seen * 0.85); n = normalize(n + (VIEW_MATRIX * vec4(cm_m * (A * f.z + B * f.w), 0.0)).xyz * 0.65 * seen);
	float nv = clamp(dot(normalize(NORMAL), VIEW), 0.3, 1.0), fz = mix(1.0 - exp(-velvet_k / (nv * nv * nv)), min(2.0 * velvet_k, 0.5), smoothstep(0.4, 1.0, fwidth(nv))); fz = velvet_max * (1.0 - exp(-fz / velvet_max)); alb = mix(alb, mix(paint, pale, 0.45) * 1.05, fz * (1.0 - 0.7 * deep));
#endif
#if defined(POLYPS) || defined(FLORA)
	float dry = 0.0;
#else
	float dry = skinless;
#endif
	NORMAL = n; ALBEDO = alb; ROUGHNESS = 0.92;
	float z = max(water_y - wpos.y, 0.0), up = 0.5 + 0.5 * wnorm.y;
	vec3 bounce = ALBEDO * w_bounce_at(z, 2.0 * up - 1.0);
	if (water_fill_ao > 0.5) { v_fr = w_fill_here(wpos, wnorm, z, up); AO = ao_reef(min(AO, screen_ao(SCREEN_UV)), v_fr, z, up); ALBEDO *= v_fr; }
	else { EMISSION = ALBEDO * w_fill_at(z, up); AO = 0.0; }
	EMISSION += bounce * screen_ao(SCREEN_UV);
	vec3 blue = water_fill_ao > 0.5 ? w_fill_pigment(v_fr, z, up, shade_k) : w_fill_at(z, up);      // the water's light here, under this crown
	EMISSION += fluor_k * PIGMENT * (1.0 - 0.85 * v_sand) * mix(0.85, far_own, smoothstep(2.0, 20.0, d)) * smoothstep(5.0, 20.0, z) * dot(blue, vec3(0.0, 0.3, 0.7)) * alb * mix(mix(mix(vec3(1.06, 0.72, 0.52), vec3(1.85, 0.62, 0.36), smoothstep(6.0, 24.0, d)), vec3(1.0, 0.86, 1.05), deep), vec3(0.98, 0.92, 0.84), dry) * mix(0.55, 1.0, screen_ao(SCREEN_UV)) * (1.0 + 2.2 * deep * (1.0 - dry)) * (1.0 - 0.75 * dry * deep);
#ifdef FLORA
#elif defined(POLYPS)
	EMISSION += cave_k * v_deep * dot(blue, vec3(0.0, 0.4, 0.6)) * night_tone(wpos) * (0.1 + v_arm.x);
#else
	EMISSION += cave_k * (1.0 - dry) * smoothstep(0.5, 0.85, deep) * dot(blue, vec3(0.0, 0.4, 0.6)) * night_tone(wpos) * (mix(0.25 * many, f.x, seen) + 1.5 * ct_specks(cm_p, px, 0.42, 0.11, 0.022));      // in the dark of her room the polyps give back the little blue light as green, as deep corals do: small lights by day too
#endif
	if (glow_nits > 0.0) EMISSION += glow_nits * 0.60 * (alb + 0.02) * min(1.0, 0.13 / max(max(alb.r, max(alb.g, alb.b)), 1e-3)) * (1.0 - 0.75 * v_sand) * vec3(0.95, 0.75, 1.0) * (0.35 + 0.65 * max(wnorm.y, 0.0)) * screen_ao(SCREEN_UV);      // the whole canopy's faint light on the wood under it: trunks keep their shape in the dark (a pale strand or the sand on a root takes no more of it than the dark wood: they stood there white as bone)
	if (glow_nits > 0.0) {
#ifdef FLORA
		float night_own = 0.0, shine = 0.0;
#elif defined(POLYPS)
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

void light() {
	vec3 sun_k = LIGHT_UNDER(wpos, sun_under_pixel_m(wpos, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE), TIME, 1.0), fr = water_fill_ao > 0.5 ? v_fr : vec3(1.0);
	float att = LIGHT_IS_DIRECTIONAL ? ATTENUATION : min(ATTENUATION, 0.35);      // a lamp stands for a whole crown: no single branch beside it burns
	float face = dot(NORMAL, LIGHT);
#ifdef FLORA
	face = max(face, 0.45 - 0.55 * face);      // a leaf lets the sun through
#else
	if (LIGHT_IS_DIRECTIONAL) att *= smoothstep(-0.02, 0.18, dot(normalize(wnorm), (INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz));      // where the wood itself has turned from the sun, no plate of its bark still catches it
#endif
	DIFFUSE_LIGHT += style_nl(face) * att * LIGHT_COLOR / PI * sun_k / fr;
	if (!LIGHT_IS_DIRECTIONAL && glow_nits > 0.0) DIFFUSE_LIGHT += 1.7 * style_nl(dot(NORMAL, LIGHT)) * att * dot(LIGHT_COLOR, vec3(0.0, 0.4, 0.6)) / PI * vec3(1.0, 0.7, 0.75) * (1.0 - v_sand) / fr;      // the tips' blue-green wakes the same pink at night
}
