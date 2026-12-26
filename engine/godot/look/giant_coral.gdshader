// Giant corals 0.1.0 (giant tree thread, 27 Dec 2026): the living skin of the giants grown by tools/reef/kit/giants. The forest's other trees keep look/coral_tree.gdshader until they are regrown.
// COLOR.rgb = the coral's own paint, strand by strand (square root of linear), its hollows already deep; COLOR.a = how much still grows there: pale by day, alight by night.
// UV.x = how many polyps stand open there (backs and growing ends many, hollows none), UV.y = how deep the place lies between the strands (0 a free back, 1 buried).
// Built as the real one is (Paragorgia, the bubblegum coral): a dark, rich, velvety flesh; on it warts, the closed houses; and in crowds the open polyps, pale flowers with eight arms. From afar the crowds are what
// makes one back paler than the next, so near and far tell the same story: a polyp too small to see gives its place its mean colour.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
varying vec3 v_fr;
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_under.gdshaderinc"
#include "res://look/style_light.gdshaderinc"


varying vec3 cm_p;            // the coral's own space, metres as drawn
varying vec3 cm_n;
varying mat3 cm_m;            // from there to the world
uniform float body_k : hint_range(0.0, 1.5) = 0.62;       // the flesh under the polyps against its paint
uniform float polyp_m : hint_range(0.01, 0.2) = 0.060;    // from one open polyp to the next, m
uniform float polyp_pale : hint_range(0.0, 1.0) = 0.62;   // how far their arms go from the coral's paint to its palest
uniform vec3 pale_c : source_color = vec3(1.0, 0.80, 0.68);
uniform float velvet_k : hint_range(0.0, 0.5) = 0.10;     // the coat of fine hairs: pale along every outline
uniform float swell_k : hint_range(0.0, 1.0) = 0.22;
uniform float fluor_k : hint_range(0.0, 16.0) = 1.8;      // (as in look/coral_tree.gdshader)
uniform float shade_k : hint_range(0.0, 1.0) = 0.2;
uniform vec3 glow_c : source_color = vec3(0.0, 0.95, 0.60);
uniform float glow_nits = 0.0;
uniform float speck_k : hint_range(0.0, 2.0) = 0.8;
uniform float age_k : hint_range(0.0, 1.5) = 1.0;         // crusts of other life low on the wood
instance uniform vec4 tree_hue : source_color = vec4(1.0);
instance uniform float glow_mood : hint_range(0.0, 1.0) = 0.3;
varying vec3 wpos;
varying vec3 wnorm;
#include "res://look/coral_tree_noise.gdshaderinc"

// Open polyps lying on the skin: x = the flower (arms and rim), y = its dark mouth, zw = the way out from its middle in the skin's two directions (A, B). many = the share of the places that hold one.
vec4 open_polyps(vec3 p, vec3 n, vec3 A, vec3 B, float many, float cell) {
	vec3 q = TURN * p / cell, i0 = floor(q - 0.5), nq = TURN * n; vec4 best = vec4(0.0); float top = -1.0;
	for (int k = 0; k < 8; k++) {
		vec3 i = i0 + vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2)); float h = ct_h(i + 7.7); if (h > many) continue;
		vec3 v = q - (i + 0.22 + 0.56 * vec3(ct_h(i + 1.3), ct_h(i + 12.9), ct_h(i + 27.1))); float off = dot(v, nq); v -= nq * off; float here = 1.0 - smoothstep(0.42, 0.62, abs(off)); if (here <= 0.0) continue;
		float R = mix(0.26, 0.44, fract(h * 53.0)) * (0.6 + 0.4 * smoothstep(0.0, 0.25, many - h)), r = length(v) / R; if (r > 1.0) continue;
		vec3 w = v * TURN; vec2 e = vec2(dot(w, A), dot(w, B)); float arm = 0.5 + 0.5 * cos(8.0 * atan(e.y, e.x) + h * 40.0), edge = mix(0.60, 1.0, arm); float f = (1.0 - smoothstep(edge - 0.16, edge, r)) * here; if (f * (1.0 - 0.3 * r) <= top) continue;
		top = f * (1.0 - 0.3 * r); best = vec4(f * mix(0.72, 1.0, arm), f * (1.0 - smoothstep(0.16, 0.30, r)), e / max(length(e), 1e-4) * f * smoothstep(0.1, 0.8, r));
	}
	return best;
}
// The closed ones: low warts, touching here, apart there. x = height, yzw = slope
vec4 warts(vec3 p, float cell, float fat) {
	vec3 q = TURN * p / cell, i0 = floor(q - 0.5); vec4 best = vec4(0.0);
	for (int k = 0; k < 8; k++) { vec3 i = i0 + vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2)); float h = ct_h(i + 3.1); vec3 c = q - (i + 0.10 + 0.80 * vec3(h, fract(h * 17.3), fract(h * 91.7))); float r = (0.42 + 0.34 * fract(h * 37.0)) * fat, e = max(1.0 - dot(c, c) / (r * r), 0.0); e *= e; if (e > best.x) best = vec4(e, -4.0 * c / r * sqrt(e)); }
	return vec4(best.x, best.yzw * TURN);
}

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz); cm_p = VERTEX * s; cm_n = NORMAL; cm_m = mat3(MODEL_MATRIX) / s;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float d = length(wpos - CAMERA_POSITION_WORLD), px = 2.0 * d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), grow = clamp(COLOR.a, 0.0, 1.0), old = 1.0 - clamp(grow * 3.0, 0.0, 1.0), deep = UV.y;
	vec3 paint = COLOR.rgb * COLOR.rgb * tree_hue.rgb, n = NORMAL, cn = normalize(cm_n), A = normalize(cross(cn, abs(cn.y) < 0.8 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))), B = cross(cn, A);
	float d1 = ct_noise(cm_p * 0.42 + 40.0).x, crowd = ct_noise(cm_p * vec3(1.3, 0.75, 1.3) + 70.0).x, fine = ct_noise(cm_p * 5.0).x;
	paint = mix(paint, dot(paint, vec3(0.3, 0.5, 0.2)) * vec3(1.75, 0.62, 1.30), 0.35 * old * smoothstep(0.45, 0.80, d1));      // broad drifts of plum over the strands' own tones
	vec4 sw = ct_noise(cm_p * vec3(3.4, 2.0, 3.4)); vec3 g = sw.yzw * vec3(1.0, 0.6, 1.0); g -= cn * dot(g, cn); n = normalize(n - (VIEW_MATRIX * vec4(cm_m * g, 0.0)).xyz * swell_k * old * (1.0 - smoothstep(12.0, 25.0, d)));
	float many = clamp(UV.x * smoothstep(0.22, 0.62, 0.8 * crowd + 0.35 * UV.x + 0.2 * fine), 0.0, 0.85);
	vec3 flesh = paint * mix(body_k, 1.0, 0.75 * grow) * (1.0 + 0.16 * (sw.x - 0.5)), alb = flesh, pale = mix(paint, dot(paint, vec3(0.3, 0.5, 0.2)) * 0.5 + pale_c * 0.55, polyp_pale);
	float low = exp(-max(cm_p.y, 0.0) / 2.2), edge = 0.75 * ct_noise(cm_p * 2.6 + 90.0).x + 0.25 * ct_noise(cm_p * 11.0).x, crust = smoothstep(0.80 - 0.22 * low, 0.86 - 0.22 * low, edge) * age_k * old;      // crusts of other life: at the foot, few higher up, with clean lobed edges; no polyp stands there
	alb = mix(alb, (ct_noise(cm_p * 0.7 + 15.0).x > 0.5 ? vec3(0.36, 0.13, 0.27) : vec3(0.50, 0.20, 0.10)) * (0.7 + 0.6 * fine), 0.6 * crust); many *= 1.0 - crust;
	float wart = (1.0 - smoothstep(0.25, 0.7, px / 0.022)) * (1.0 - 0.6 * deep);
	if (wart > 0.0) { vec4 c = warts(cm_p, 0.034, mix(0.75, 1.10, smoothstep(0.3, 0.7, fine))); vec3 s = c.yzw - cn * dot(c.yzw, cn); n = normalize(n - (VIEW_MATRIX * vec4(cm_m * s, 0.0)).xyz * 0.085 * wart); alb *= 1.0 + wart * (0.26 * c.x - 0.07); }
	float R = 0.35 * polyp_m, seen = 1.0 - smoothstep(0.30, 0.90, px / R); vec4 f = seen > 0.0 && many > 0.0 ? open_polyps(cm_p, cn, A, B, many, polyp_m) : vec4(0.0); float part = 0.30 * many;      // (a polyp fills some .3 of its place)
	alb = mix(alb, pale, mix(part, f.x, seen)); alb = mix(alb, flesh * 0.45, f.y * seen * 0.85); n = normalize(n + (VIEW_MATRIX * vec4(cm_m * (A * f.z + B * f.w), 0.0)).xyz * 0.38 * seen);
	float nv = clamp(dot(normalize(NORMAL), VIEW), 0.3, 1.0), fz = mix(1.0 - exp(-velvet_k / (nv * nv * nv)), min(2.0 * velvet_k, 0.5), smoothstep(0.4, 1.0, fwidth(nv))); alb = mix(alb, mix(paint, pale, 0.45) * 1.05, fz * (1.0 - 0.7 * deep));
	NORMAL = n; ALBEDO = alb; ROUGHNESS = 0.92;
	float z = max(water_y - wpos.y, 0.0), up = 0.5 + 0.5 * wnorm.y;
	vec3 bounce = ALBEDO * w_bounce_at(z, 2.0 * up - 1.0);
	if (water_fill_ao > 0.5) { v_fr = w_fill_here(wpos, wnorm, z, up); AO = ao_reef(min(AO, screen_ao(SCREEN_UV)), v_fr, z, up); ALBEDO *= v_fr; }
	else { EMISSION = ALBEDO * w_fill_at(z, up); AO = 0.0; }
	EMISSION += bounce * screen_ao(SCREEN_UV);
	vec3 blue = water_fill_ao > 0.5 ? w_fill_pigment(v_fr, z, up, shade_k) : w_fill_at(z, up);      // the water's light here, under this crown
	EMISSION += fluor_k * mix(0.8, 1.0, smoothstep(2.0, 12.0, d)) * smoothstep(5.0, 20.0, z) * dot(blue, vec3(0.0, 0.3, 0.7)) * alb * vec3(1.06, 0.72, 0.52) * mix(0.55, 1.0, screen_ao(SCREEN_UV)) * (1.0 - 0.55 * deep);
	if (glow_nits > 0.0) EMISSION += glow_nits * 0.60 * (alb + 0.02) * vec3(0.95, 0.75, 1.0) * (0.35 + 0.65 * max(wnorm.y, 0.0)) * screen_ao(SCREEN_UV);      // the whole canopy's faint light on the wood under it: trunks keep their shape in the dark
	if (glow_nits > 0.0) EMISSION += glow_c * glow_nits * mix(0.22, 1.0, smoothstep(3.0, 22.0, d)) * (0.35 + 2.2 * glow_mood) * (smoothstep(0.55 - 0.45 * glow_mood, 1.1, COLOR.a) * mix(0.25, 1.15, smoothstep(0.3, 0.7, ct_noise(cm_p * 1.6 + 3.0).x)) + speck_k * old * ct_specks(cm_p, px, 0.30, 0.17, 0.06));
	if (water_fill_ao > 0.5) { vec3 own = ao_own(AO, alb, 1.0); ALBEDO *= own; v_fr *= own; }      // and what its own folds and twigs throw at each other
}

void light() {
	vec3 sun_k = LIGHT_UNDER(wpos, sun_under_pixel_m(wpos, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE), TIME, 1.0), fr = water_fill_ao > 0.5 ? v_fr : vec3(1.0);
	float att = LIGHT_IS_DIRECTIONAL ? ATTENUATION : min(ATTENUATION, 0.35);      // a lamp stands for a whole crown: no single branch beside it burns
	DIFFUSE_LIGHT += style_nl(dot(NORMAL, LIGHT)) * att * LIGHT_COLOR / PI * sun_k / fr;
	if (!LIGHT_IS_DIRECTIONAL && glow_nits > 0.0) DIFFUSE_LIGHT += 1.7 * style_nl(dot(NORMAL, LIGHT)) * att * dot(LIGHT_COLOR, vec3(0.0, 0.4, 0.6)) / PI * vec3(1.0, 0.7, 0.75) / fr;      // the tips' blue-green wakes the same pink at night
}
