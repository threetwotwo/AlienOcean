// THE GIRL IN THE GAME (25 Dec 2026): suit, gear and skin of adapters/godot/girl_model.gd. Colour and relief come from two sheets baked from
// the film model; the light is the scene's, by the same law as look/body_style_nemo.gdshader (soft wrap, light net, the water's fill, screen shade).
// COLOR: r = polished shell (skin: wet, teeth and tear line), g = glows, b = dull and dark. far > 0.5: COLOR is the colour itself (square root), no sheets.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_schlick_ggx;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_screen.gdshaderinc"
#include "res://look/style_light.gdshaderinc"
uniform sampler2D tex_color : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float far = 0.0;
uniform float skin_v = 0.0;
uniform float relief_k = 1.0;
// her film look's law of light (girl_design.gdshader of the film model, 25 Dec 2026): the paint alone made her lemon yellow, her cream white and her cheek cut by a hard line
uniform float cloth_sun = 0.52;                        // so much of the sun a thick bright cloth throws back at once
uniform float cloth_glow = 0.45;                       // and so much of the rest comes out coloured where it turns away
uniform vec3 skin_shade = vec3(0.42, 0.325, 0.28);     // skin in shadow: light that came through it, reddish
uniform float fold_soft = 0.0;                         // her hands: fingers lie side by side, and the screen's shade in slits a few pixels wide came out as dirty streaks; so much of it is left out there
uniform float skin_soft = 0.0;                         // 1 = a child's soft skin: light creeps round the form, no hard edge to the shade, and the shade stays warm and light (26 Dec 2026)
uniform vec3 skin_fill = vec3(1.12, 1.14, 1.16);          // the water's light on her skin and ...
uniform vec3 skin_sun = vec3(1.04, 1.0, 0.98);           // ... the sun's, each as a hue of its own strength
uniform float skin_hue = 0.85;                         // so far do sun and water light keep her skin's own hue: a warm sun beside blue water made orange and grey violet patches on her face (26 Dec 2026, Gary: "What's wrong with the lighting here")
uniform float sheen_k = 0.18;
uniform float water_rim_k = 0.20;
uniform float rim_k = 0.35;
uniform float glow_k = 1.2;
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;
uniform float net_wrap = 0.35;
uniform float net_cloth = 0.60;      // on her suit the moving net of light reaches farther round, or her back stood evenly lit in a sea full of it
varying float v_nv;
varying float v_open;                                  // 1 = open skin, 0 = deep in a fold: light that creeps round or comes through ends there too, or lips, lids and hairline glow orange
vec3 skin_white(vec3 l, vec3 to) { return mix(l, dot(l, vec3(0.2126, 0.7152, 0.0722)) * to, skin_hue * skin_v * step(0.001, skin_soft)); }
varying vec3 v_fr;
varying vec3 wpos;
varying vec3 v_kind;
uniform vec2 shut = vec2(0.0);                         // her hands: how far the left and the right palm's lines are pulled flat while she holds something; COLOR.a = where, above 0.5 on the left hand, below it on the right (27 Dec 2026)
varying float v_flat;
varying vec3 v_n;                                        // the cloth's own even normal, without the relief
// her suit as cloth (26 Dec 2026; core/m04_body/suit_cloth.gd moves the net's knots, tools/girl_light/clothmap.py lays the net): UV2 = (sheet + way round, way down), COLOR.a = how loose the cloth is here
const int NU = 8; const int NV = 6;
uniform float cloth_on = 0.0;
uniform vec4 cloth_d[240];                             // sheet by sheet, row by row: how far each knot is from its place, m
uniform vec4 cloth_axis[30];                           // the way down of each row
uniform vec4 cloth_mid[12];                            // the plane between her legs, seen from each row of each leg
uniform vec4 cloth_fold[4]; uniform vec4 cloth_fold2[4];      // the plane through a folded elbow or knee; how much it counts, where the joint is on the way down, m
uniform float pleat_k = 1.0;                           // the folds that rise where she bends (27 Dec 2026)
const float PLEAT_L[5] = float[](0.046, 0.031, 0.031, 0.042, 0.042); const float PLEAT_H[5] = float[](0.0120, 0.0080, 0.0080, 0.0105, 0.0105);      // m from fold to fold, and how high they stand
varying vec2 v_pleat;                                  // how many folds down the cloth, and how steep
varying vec3 v_down;                                   // the way down the cloth, as the camera sees it
const float SHEET_R[5] = float[](0.155, 0.075, 0.075, 0.100, 0.100); const float SHEET_L[5] = float[](0.52, 0.39, 0.39, 0.535, 0.535);
vec4 bs(float f) { float g = 1.0 - f; return vec4(g * g * g, 4.0 - 6.0 * f * f + 3.0 * f * f * f, 4.0 - 6.0 * g * g + 3.0 * g * g * g, f * f * f) / 6.0; }
vec4 bd(float f) { float g = 1.0 - f; return vec4(-g * g, -4.0 * f + 3.0 * f * f, 4.0 * g - 3.0 * g * g, f * f) * 0.5; }
void cloth(inout vec3 p, inout vec3 n, vec2 at, float loose, out vec2 pleat, out vec3 down) {
	int sheet = int(floor(at.x)); float u = fract(at.x) * float(NU); float v = clamp(at.y, 0.0, 1.0) * float(NV) - 0.5; float iu = floor(u); float iv = floor(v);
	vec4 wu = bs(u - iu); vec4 wv = bs(v - iv); vec4 du = bd(u - iu); vec4 dv = bd(v - iv); vec3 d = vec3(0.0); float lost = 0.0; vec3 da = vec3(0.0); vec3 dl = vec3(0.0); int row = sheet * NV;
	for (int j = 0; j < 4; j++) { int r = clamp(int(iv) + j - 1, 0, NV - 1); vec3 a = vec3(0.0); vec3 b = vec3(0.0); float c = 0.0;
		for (int i = 0; i < 4; i++) { vec4 q = cloth_d[(row + r) * NU + (int(iu) + i - 1 + NU) % NU]; vec3 k = q.xyz; a += k * wu[i]; b += k * du[i]; c += q.w * wu[i]; }
		d += a * wv[j]; lost += c * wv[j]; dl += a * dv[j]; da += b * wv[j]; }
	int r0 = clamp(int(iv), 0, NV - 1); int r1 = clamp(int(iv) + 1, 0, NV - 1); float f = clamp(v - iv, 0.0, 1.0);
	vec3 ax = normalize(mix(cloth_axis[row + r0].xyz, cloth_axis[row + r1].xyz, f)); vec3 ea = cross(ax, n); float l = length(ea); ea /= max(l, 1e-4); vec3 el = cross(n, ea); el *= sign(dot(el, ax));
	p += d * loose; n = normalize(n - loose * smoothstep(0.2, 0.6, l) * (ea * dot(n, da) * float(NU) / (6.2832 * SHEET_R[sheet]) + el * dot(n, dl) * float(NV) / SHEET_L[sheet]));
	float turn = 6.2832 * u / float(NU); float dn = at.y * SHEET_L[sheet];      // folds: they wander, fork and end, as on real cloth, never a row of rings
	float many = dn / PLEAT_L[sheet] + 0.24 * sin(2.0 * turn + float(sheet) * 1.7) + 0.13 * sin(3.0 * turn + dn * 41.0); float high = PLEAT_H[sheet] * pleat_k * smoothstep(0.04, 0.26, lost) * smoothstep(0.02, 0.16, loose) * (0.68 + 0.32 * sin(3.0 * turn - dn * 33.0 + float(sheet)));
	pleat = vec2(many, high / PLEAT_L[sheet]); down = el; p += n * high * (0.9 * abs(sin(3.1416 * many)) - 0.35);
	if (sheet >= 3) {      // two trouser legs press flat against each other, neither goes through
		int m = (sheet - 3) * NV; vec4 pl = mix(cloth_mid[m + r0], cloth_mid[m + r1], f); float q = pl.w * 1.0 - dot(p, pl.xyz); float w = smoothstep(0.02, 0.10, at.y);
		if (q > 0.0) { p += pl.xyz * q * w; n = normalize(mix(n, -pl.xyz, 0.6 * w * smoothstep(0.0, 0.012, q))); }
	}
	if (sheet >= 1) {      // shank and thigh of a folded knee, forearm and arm of a folded elbow
		vec4 pl = cloth_fold[sheet - 1]; vec4 k = cloth_fold2[sheet - 1]; float t = at.y * SHEET_L[sheet] - k.y; float sg = t < 0.0 ? 1.0 : -1.0; float q = 0.001 - sg * (dot(p, pl.xyz) - pl.w);
		if (q > 0.0) p += pl.xyz * sg * q * k.x * smoothstep(0.020, 0.055, abs(t));
	}
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_kind = COLOR.rgb; v_flat = max(COLOR.a * 2.0 - 1.0, 0.0) * shut.x + max(1.0 - COLOR.a * 2.0, 0.0) * shut.y; v_pleat = vec2(0.0); v_down = vec3(0.0, -1.0, 0.0);
	if (cloth_on > 0.5 && far < 0.5 && COLOR.a > 0.004) { cloth(VERTEX, NORMAL, UV2, COLOR.a, v_pleat, v_down); wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
	v_n = (MODELVIEW_NORMAL_MATRIX * NORMAL); v_down = MODELVIEW_NORMAL_MATRIX * v_down;
	PORT_VIEW(wpos);
}
void fragment() {
	vec3 base; vec3 kind = v_kind;
	if (far > 0.5) { base = v_kind * v_kind; kind = vec3(0.0); }
	else { base = texture(tex_color, UV).rgb; NORMAL_MAP = texture(tex_relief, UV).rgb; NORMAL_MAP_DEPTH = relief_k * (1.0 - v_flat); }
	if (v_pleat.y > 0.002) {      // every pixel gets the fold's own slope, the few triangles only its rough form; the valley lies in shade
		float x = 3.1416 * v_pleat.x; float sn = sin(x); float seen = 1.0 - smoothstep(0.18, 0.50, fwidth(v_pleat.x)); float slope = 3.1416 * 0.9 * v_pleat.y * cos(x) * sn / sqrt(sn * sn + 0.03);
		NORMAL = normalize(NORMAL - normalize(v_down) * slope * seen); base *= mix(vec3(1.0), base * 0.55 + vec3(0.42), min(1.0, v_pleat.y * 6.0) * exp(-sn * sn / 0.05) * seen);
	}
	SPECULAR = 0.0; ALBEDO = base; ROUGHNESS = mix(mix(0.85, 0.62, skin_v), mix(0.42, 0.25, skin_v), kind.r);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float z = max(water_y - wpos.y, 0.0); float up = 0.5 + 0.5 * nw.y; float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	v_nv = max(nv, abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW)));      // the edge of light belongs where the cloth itself turns away: at a raised arm the bent normals alone put a grey patch on her back
	float sa = mix(screen_ao(SCREEN_UV), 1.0, max(fold_soft, 0.35 * skin_v * step(0.001, skin_soft)));
	vec3 rim = water_rim_k * pow(1.0 - v_nv, 3.0) * (1.0 - 0.7 * skin_v) * (1.0 - kind.b) * w_fill_at(z, 1.0);
	vec3 bounce = base * w_bounce_at(z, 2.0 * up - 1.0);
	if (water_fill_ao > 0.5) {
		vec3 fr = skin_white(w_fill_here(wpos, nw, z, up), skin_fill);
		AO = ao_reef(min(AO, sa), fr, z, up); v_open = smoothstep(0.35, 0.90, min(AO, sa));
		vec3 own = ao_own(AO, base, 1.0); own = mix(own, max(own.r, max(own.g, own.b)) * mix(vec3(1.0, 0.86, 0.78), vec3(1.0), clamp(AO, 0.0, 1.0)), skin_v * step(0.001, skin_soft)); fr *= own; v_fr = fr; ALBEDO = base * fr; EMISSION = rim;      // the garden lets folds sink into the paint's own deep colour: right for a coral, but on her lids and beside her locks it was a red patch, like make-up
	} else { EMISSION = base * skin_white(w_fill_at(z, up), skin_fill) + rim; AO = 0.0; v_open = smoothstep(0.35, 0.90, sa); }
	EMISSION += bounce * sa + base * kind.g * glow_k * w_fill_at(z, 1.0);
}
void light() { float sun_att = SUN_ATT(wpos);
	float z = max(water_y - wpos.y, 0.0); vec3 corr = w_sun_at(z);
	float px = length(wpos - INV_VIEW_MATRIX[3].xyz) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float caus = caustic_sun_seen(SUN_SCREEN(wpos), wpos, water_y - wpos.y, water_sun_w, px, TIME, caustic_strength);
	caus = mix(caus, mix(1.0, caus, 0.60), skin_v);      // skin spreads the light net inside itself
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = 1.0; }
	vec3 fr = water_fill_ao > 0.5 ? v_fr : vec3(1.0);
	float nl = dot(NORMAL, LIGHT); float ndl = clamp(nl, 0.0, 1.0);
	vec3 at = vec3(sun_att); float at_c = sun_att;
	float open = mix(1.0, v_open, skin_v * step(0.001, skin_soft));
	if (LIGHT_IS_DIRECTIONAL) {      // where a side turns from the sun it is dark already: its shadow must not count a second time
		corr = skin_white(corr * water_lit_tint, skin_sun);
		at_c = mix(0.55, sun_att, smoothstep(0.12, 0.55, min(nl, dot(normalize(v_n), LIGHT))));      // by the even normal too: where the sun only grazes the cloth its shadow falls on single triangles, hard at their edges
		float at_s = mix(sun_att, 0.42, 0.85 * (1.0 - smoothstep(0.20, 0.70, min(nl, dot(normalize(v_n), LIGHT)))));      // the same on skin: between her fingers it was dirty streaks
		at = mix(vec3(at_c * cloth_sun), mix(mix(skin_shade, vec3(0.60, 0.51, 0.50), skin_soft) * open, vec3(1.0), at_s), skin_v);
	}
	vec3 sun = LIGHT_COLOR / PI * corr / fr; vec3 lk = at * sun;
	float ws = clamp((nl + 0.75) / 1.75, 0.0, 1.0); vec3 on_skin = 0.9 * ws * ws * mix(vec3(1.0, 0.86, 0.80), vec3(1.0), ws);
	if (skin_soft > 0.0) { float w1 = clamp(0.5 + 0.5 * nl, 0.0, 1.0); on_skin = mix(on_skin, 0.80 * vec3(pow(w1, 1.15), pow(w1, 1.24), pow(w1, 1.28)), skin_soft); on_skin = mix(vec3(ndl), on_skin, open); } float on_cloth = clamp((nl + wrap_k) / (1.0 + wrap_k), 0.0, 1.0);
	DIFFUSE_LIGHT += mix(vec3(on_cloth), on_skin, skin_v) * lk * caus;
	if (LIGHT_IS_DIRECTIONAL) { vec3 dye = ALBEDO / fr; dye = mix(dye, vec3(dot(dye, vec3(0.2126, 0.7152, 0.0722))), 0.30); DIFFUSE_LIGHT += (1.0 - skin_v) * cloth_glow * cloth_sun * dye * mix(0.45, 1.0, at_c) * (1.0 - ndl) * sun; }
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT + max(mix(net_cloth, net_wrap, skin_v) - ndl, 0.0) * lk * (caus - 1.0), vec3(0.0));
	float nv = v_nv;
	DIFFUSE_LIGHT += rim_k * pow(1.0 - nv, 3.0) * smoothstep(-0.3, 0.4, nl + 0.3 * (1.0 - nv)) * open * lk * mix(vec3(1.0), vec3(1.0, 0.84, 0.74), skin_v);
	float r2 = ROUGHNESS * ROUGHNESS; float shin = 2.0 / max(r2 * r2, 1e-3) - 2.0; vec3 h = normalize(LIGHT + VIEW);
	float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(h, VIEW), 0.0, 1.0), 5.0);
	SPECULAR_LIGHT += mix(sheen_k, 0.9, step(ROUGHNESS, 0.5)) * pow(clamp(dot(NORMAL, h), 0.0, 1.0), shin) * (shin + 8.0) / (8.0 * PI) * ndl * f * sun_att * LIGHT_COLOR * corr * caus;
}
