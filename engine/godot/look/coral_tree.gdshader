// Giant coral trees 0.1.0 (open world thread, 23 Dec 2026): the skin of tools/reef/kit/coral_tree.py and coral_giants.py.
// COLOR.rgb = the tree's own paint (the square root of linear: 8 bits hold its dark reds); COLOR.a = how much of the night glow lives there (1 at the growing tips, 0 on old wood).
// Three sizes of one calm skin, each gone before it turns to noise: broad tone (metres), low swellings (0.3 m, to 25 m), polyp cups (4 cm, look/coral_macro).
// Lit like every coral (look/seabed_surface): sun through the water with its net, the water's own light in the shade.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
varying vec3 v_fr;
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_under.gdshaderinc"
#include "res://look/style_light.gdshaderinc"
#include "res://look/coral_macro.gdshaderinc"

uniform float cup_m : hint_range(0.0, 0.2) = 0.055;       // m from one polyp cup to the next
uniform float cup_near_m : hint_range(0.0, 8.0) = 6.0;    // m from the eye: cups whole this near, gone at twice that
uniform float swell_k : hint_range(0.0, 1.0) = 0.24;      // how far the low swellings bend the light
uniform float tone_k : hint_range(0.0, 0.5) = 0.07;       // the broad light and dark of old wood
// Corals of deep, blue water carry red pigments that drink the blue light and give it back as pink and orange (fluorescence: why they
// stay warm at 20 m, where the sun's own red is long gone). fluor_k = how much of the blue light a face gets comes back in the tree's own paint. Above 1 it is art
// direction, not physics (and a little less right beside her, where no water dims it): Gary's pink must hold in the shade 20 m down (11 until the forest got its own light, 24 Dec: so much of it made the wood look lit from inside).
uniform float fluor_k : hint_range(0.0, 16.0) = 1.8;
uniform float shade_k : hint_range(0.0, 1.0) = 0.2;      // how much of the crown's shade the pigments feel
uniform vec3 glow_c : source_color = vec3(0.0, 0.95, 0.60);
uniform float glow_nits = 0.0;                            // the tips' own light by night (0 = none; the level fades it in with the dark). Near the eye it is held to .22: a tip is a colour there, and only far off a spark
uniform float speck_k : hint_range(0.0, 2.0) = 0.8;       // single polyps alight on trunks and branches (Gary, 23 Dec: "scattered sparsely"), as bright as this share of a tip
uniform float open_k : hint_range(0.0, 1.0) = 0.8;        // how pale the open polyps are by day (the ones that glow at night)
uniform float skin_k : hint_range(0.0, 1.0) = 1.0;        // how clearly the closed polyps show on the wood
uniform float age_k : hint_range(0.0, 1.5) = 1.0;         // how far the years show: broad drifts of plum and ochre, tops worn pale, crusts of other life low on the wood
uniform float tip_k : hint_range(0.0, 1.0) = 0.5;         // how cream the young ends are: a branch grows from its tip, and new skeleton has no colour yet (the accepted picture's #ffd9c2)
uniform vec3 wood_c = vec3(0.80, 0.55, 0.55);              // the wood's own depth: deep crimson, so that in open shade a girl or a pale fish before it is the brighter shape (24 Dec: at 1 it washed to candy pink as soon as the shade was open enough to see her)
instance uniform vec4 tree_hue : source_color = vec4(1.0);        // each tree's own lean of colour (x its paint): rose, apricot, violet
instance uniform float glow_mood : hint_range(0.0, 1.0) = 0.3;      // what the tree feels (core/m35_lives): low, only the tips; high, the light comes down into the limbs
varying vec3 wpos;
varying vec3 wnorm;

float ct_h(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
const mat3 TURN = mat3(vec3(0.00, 0.80, 0.60), vec3(-0.80, 0.36, -0.48), vec3(-0.60, -0.48, 0.64));      // (its lattice lies askew: no grid shows on a limb)
vec4 ct_noise(vec3 x) {      // value noise and its slope
	x = TURN * x; vec3 i = floor(x), f = fract(x), u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0), du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	float a = ct_h(i), b = ct_h(i + vec3(1, 0, 0)), c = ct_h(i + vec3(0, 1, 0)), d = ct_h(i + vec3(1, 1, 0)), e = ct_h(i + vec3(0, 0, 1)), g = ct_h(i + vec3(1, 0, 1)), h = ct_h(i + vec3(0, 1, 1)), k = ct_h(i + vec3(1));
	float k1 = b - a, k2 = c - a, k3 = e - a, k4 = a - b - c + d, k5 = a - c - e + h, k6 = a - b - e + g, k7 = -a + b + c - d + e - g - h + k;
	return vec4(a + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z,
		(du * vec3(k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z, k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x, k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y)) * TURN);
}

// Sparse lights on the wood: single polyps in loose families with dark wood between, never an even dusting. Smaller than a pixel they keep their light, not their size.
float ct_specks(vec3 p, float px, float many, float CELL, float big) {      // many = the share of the places in a family that hold one, CELL = m from place to place, big = the largest (m)
	float fam = smoothstep(0.48, 0.70, ct_noise(p * 0.8 + 31.0).x); if (fam <= 0.0) return 0.0;
	vec3 q = p / CELL, i0 = floor(q - 0.5); float sum = 0.0;
	for (int k = 0; k < 8; k++) {
		vec3 i = i0 + vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2)); float h = ct_h(i + 5.3); if (h > many * fam) continue;
		vec3 c = (i + 0.3 + 0.4 * vec3(ct_h(i + 1.7), ct_h(i + 11.1), ct_h(i + 23.9))) * CELL;
		float r = big * mix(0.33, 1.0, pow(fract(h * 37.0), 2.0)), r1 = max(r, 0.9 * px); float d = length(p - c);
		sum += (r * r) / (r1 * r1) * (1.0 - smoothstep(0.35 * r1, r1, d));
	}
	return min(sum, 1.0);
}

// The closed polyps: a small dome in every cell, each its own size, the lowest wood between them. x = height 0..1, yzw = its slope.
vec4 ct_carpet(vec3 p, float fat) {      // fat = how the family here has grown: under 1 small and apart, over 1 swollen and touching
	const float CELL = 0.040;
	vec3 q = TURN * p / CELL, i0 = floor(q - 0.5); vec4 best = vec4(0.0);
	for (int k = 0; k < 8; k++) {
		vec3 i = i0 + vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2)); float h = ct_h(i + 3.1);
		vec3 c = q - (i + 0.08 + 0.84 * vec3(h, fract(h * 17.3), fract(h * 91.7))); float r = (0.62 + 0.36 * fract(h * 37.0)) * fat, e = max(1.0 - dot(c, c) / (r * r), 0.0);
		if (e > best.x) best = vec4(e, -2.0 * c / r);
	}
	return vec4(best.x, best.yzw * TURN);
}

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz); cm_p = VERTEX * s; cm_n = NORMAL; cm_m = mat3(MODEL_MATRIX) / s;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float d = length(wpos - CAMERA_POSITION_WORLD), px = 2.0 * d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), old = 1.0 - clamp(COLOR.a * 3.0, 0.0, 1.0);
	vec3 alb = COLOR.rgb * COLOR.rgb, n = NORMAL;
	float broad = ct_noise(cm_p * 0.55).x + 0.5 * ct_noise(cm_p * 1.7 + 9.0).x - 0.75;
	alb *= 1.0 + tone_k * 2.0 * broad * old;
	alb *= tree_hue.rgb; alb = mix(alb, dot(alb, vec3(0.3, 0.5, 0.2)) * vec3(1.9, 0.86, 1.02), 0.30 * old);      // old wood is dusky rose, not flesh red
	float lum = dot(alb, vec3(0.3, 0.5, 0.2)); float a_ = age_k * old;
	float d1 = ct_noise(cm_p * 0.42 + 40.0).x, d2 = ct_noise(cm_p * vec3(0.9, 0.55, 0.9) + 70.0).x, fine = ct_noise(cm_p * 5.0).x;
	alb = mix(alb, lum * vec3(1.70, 0.72, 1.40), 0.40 * a_ * smoothstep(0.45, 0.80, d1)); alb = mix(alb, lum * vec3(2.1, 0.90, 0.62), 0.32 * a_ * smoothstep(0.46, 0.72, d2) * (1.0 - smoothstep(0.45, 0.80, d1)));      // plum here, gold there, never both
	float worn = smoothstep(0.35, 0.9, wnorm.y) * smoothstep(0.30, 0.62, 0.7 * ct_noise(cm_p * 1.3 + 5.0).x + 0.3 * fine); alb = mix(alb, alb * 1.45 + vec3(0.05, 0.035, 0.035), 0.55 * a_ * worn);
	float low = exp(-max(cm_p.y, 0.0) / 2.6), edge = 0.75 * ct_noise(cm_p * 2.6 + 90.0).x + 0.25 * ct_noise(cm_p * 11.0).x, crust = smoothstep(0.76 - 0.24 * low, 0.86 - 0.24 * low, edge) * a_;      // crusts: thick at the foot, few and small higher up, with clean lobed edges
	vec3 kind = ct_noise(cm_p * 0.7 + 15.0).x > 0.5 ? vec3(0.42, 0.17, 0.30) : vec3(0.55, 0.20, 0.09); alb = mix(alb, kind * (0.75 + 0.5 * fine), 0.5 * crust);
	vec4 sw = ct_noise(cm_p * vec3(3.4, 2.0, 3.4)); vec3 g = sw.yzw * vec3(1.0, 0.6, 1.0); g -= normalize(cm_n) * dot(g, normalize(cm_n));      // a little longer up the tree than round it
	float k = swell_k * old * (1.0 - smoothstep(12.0, 25.0, d)); n = normalize(n - (VIEW_MATRIX * vec4(cm_m * g, 0.0)).xyz * k); alb *= 1.0 + 0.10 * (sw.x - 0.5) * k / max(swell_k, 1e-3);
	coral_macro(vec2(cup_m, (0.30 + 0.35 * (1.0 - old)) * smoothstep(0.42, 0.62, ct_noise(cm_p * 1.1 + 61.0).x)), vec2(cup_near_m, 0.0), 0.0, d, px, VIEW_MATRIX, n, alb);
	float seen = skin_k * old * (1.0 - smoothstep(0.35, 0.90, 25.0 * px));      // the living skin: a carpet of closed polyps some 4 cm across, every one touching the next: bare wood between them drew brown scribbles wherever the sun does not model the domes (24 Dec); never a pale dust; gone before a pixel holds two
	if (seen > 0.0) { float fam = smoothstep(0.30, 0.70, d2), open_ = smoothstep(0.35, 0.65, d1); vec4 c = ct_carpet(cm_p, mix(0.92, 1.15, fam)); vec3 s = c.yzw - normalize(cm_n) * dot(c.yzw, normalize(cm_n)); n = normalize(n - (VIEW_MATRIX * vec4(cm_m * s, 0.0)).xyz * 0.44 * seen); alb = mix(alb, mix(alb * 0.72, alb * mix(1.06, 1.16, open_) + mix(0.0, 0.02, open_) * vec3(1.0, 0.45, 0.42), smoothstep(-0.1, 0.85, c.x)), seen); }
	alb *= mix(vec3(1.0), wood_c, 0.35 + 0.65 * old);
	alb = mix(alb, vec3(0.95, 0.68, 0.50) * clamp(lum * 4.0, 0.55, 1.0), tip_k * smoothstep(0.45, 1.0, COLOR.a));
	if (open_k > 0.0 && d < 24.0) alb = mix(alb, vec3(0.95, 0.52, 0.44), open_k * old * ct_specks(cm_p, px, 0.75, 0.095, 0.027) * (1.0 - smoothstep(14.0, 24.0, d)));      // by day the same single polyps stand open, pale
	NORMAL = n; ALBEDO = alb; ROUGHNESS = 0.92;
	float z = max(water_y - wpos.y, 0.0), up = 0.5 + 0.5 * wnorm.y;
	vec3 bounce = ALBEDO * w_bounce_at(z, 2.0 * up - 1.0);
	if (water_fill_ao > 0.5) { v_fr = w_fill_here(wpos, wnorm, z, up); AO = ao_reef(min(AO, screen_ao(SCREEN_UV)), v_fr, z, up); ALBEDO *= v_fr; }
	else { EMISSION = ALBEDO * w_fill_at(z, up); AO = 0.0; }
	EMISSION += bounce * screen_ao(SCREEN_UV);
	vec3 blue = water_fill_ao > 0.5 ? w_fill_pigment(v_fr, z, up, shade_k) : w_fill_at(z, up);      // the water's light here, under this crown
	EMISSION += fluor_k * mix(0.8, 1.0, smoothstep(2.0, 12.0, d)) * smoothstep(5.0, 20.0, z) * dot(blue, vec3(0.0, 0.3, 0.7)) * alb * vec3(1.06, 0.72, 0.52) * mix(0.55, 1.0, screen_ao(SCREEN_UV));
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
