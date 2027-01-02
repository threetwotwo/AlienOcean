// THE GIRL IN THE GAME (25 Dec 2026): suit, gear and skin of adapters/godot/girl_model.gd. Colour and relief come from two sheets baked from
// the film model; the light is the scene's, by the same law as look/body_style_nemo.gdshader (soft wrap, light net, the water's fill, screen shade).
// COLOR: r = polished shell (skin: wet, teeth and tear line), g = glows (skin: how shut in her mouth is while it is closed), b = dull and dark, on her skin how shut in it lies. far > 0.5: COLOR is the colour itself (square root), no sheets.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_schlick_ggx;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_screen.gdshaderinc"
#include "res://look/style_light.gdshaderinc"
#ifdef WET      // out of the sea (adapters/godot/wet_body.gd)
#include "res://look/sky_dome.gdshaderinc"
#include "res://look/wet.gdshaderinc"
#endif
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
uniform float blood_k = 0.75;      // how much light comes back out of lips that lie on each other
uniform float parted = 0.0;      // 1: her lips are apart, what they shut in lies open (girl_model.gd _lips)
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;
uniform float net_wrap = 0.35;
uniform float net_gain = 1.0;      // how strongly the net of light draws on her suit
uniform float cloth_dark = 0.55;    // how much sun the shade on her suit keeps
uniform float net_cloth = 0.60;      // on her suit the moving net of light reaches farther round, or her back stood evenly lit in a sea full of it

// ---- HER FINISH (28 Dec 2026; adapters/godot/girl_model.gd FINISH, AO_GIRL_FINISH=0: without). form: the water's soft light comes from a side, as the open sea's does: brighter and warmer where she
// looks up to the sun, cooler and deeper where she looks away and down, so a face in shade has form too. edge: a soft bright rim from the lit water behind her.
uniform float form_k = 0.0;
uniform vec3 form_lit = vec3(1.10, 1.02, 0.90);
uniform vec3 form_shade = vec3(0.80, 0.97, 1.16);
uniform vec3 her_right = vec3(0.0);      // her right hand's side, in the world (girl_model.gd): that light stands on the side of her the sun stands on; with the sun straight ahead or behind it comes from above
varying flat vec3 v_form;
vec3 form_from() { vec2 r = her_right.xz; vec2 s = normalize(water_sun_w.xz + vec2(1e-4)); float k = dot(r, s); k = k / (abs(k) + 0.12); return normalize(vec3(r.x * k * 0.90, 0.52, r.y * k * 0.90)); }
uniform float plane_e = 0.22; uniform float plane_k = 0.0;     // painted: light turns into shade in planes, not in one long slope
uniform float plane_n = 3.0; uniform float brush_w = 0.45;    // and the edge of a plane is a brush's: how far a stroke pushes it
vec4 coat_read(vec3 t) { return vec4(t.r, max(t.g * 2.0 - 1.0, 0.0), t.b * 2.0 - 1.0, min(t.g * 2.0, 1.0)); }      // its green holds two things: tools/girl_light/skin_calm.py
float planes(float x, float b, float n, float k) { if (plane_k <= 0.0) return x; float v = x * n + b * brush_w; float i = floor(v); return mix(x, (i + smoothstep(0.5 - plane_e, 0.5 + plane_e, v - i)) / n, plane_k * k); }
uniform float big_n = 0.90;     // how far that light sees only the big form: on skin a painter leaves out the dents, on her suit the folds are what he paints
global uniform float moon_rim;       // by moonlight her edge of light is this much stronger, so she stands clear of a dark reef (0 by day; a mood's "under" "rim")
uniform float edge_k = 0.0;
uniform float dye_k = 0.0;       // cloth and hair: where light goes from fold to fold their own colour gets deeper, white stays white
vec3 form_at(vec3 n, vec2 b, vec3 base) {
	if (form_k <= 0.0) return vec3(1.0);
	float f = smoothstep(-0.75, 0.95, dot(n, v_form)); f = clamp(planes(f, b.x, plane_n, b.y), 0.0, 1.0);
	vec3 own = dye_k > 0.0 ? pow(base / max(max(base.r, base.g), max(base.b, 0.01)), vec3(dye_k * (1.0 - f))) : vec3(1.0);
	return mix(vec3(1.0), mix(form_shade * 0.50, form_lit * 1.42, f) * own, form_k);
}
uniform sampler2D tex_coat : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;      // skin: r = moist, g = thin (light comes through)
uniform float coat_k = 0.0;
uniform vec3 thin_tone = vec3(1.0, 0.36, 0.20);      // light that has been through a finger, an ear
uniform float thin_lo = 0.0;      // and what still comes through where it is thick: a palm
uniform float film_k = 1.0; uniform float thin_k = 1.0; uniform float turn_k = 1.0;
uniform float level_k = 1.0;      // how light she is painted, before any light: near the top of the film's curve every form is burnt to one flat colour
uniform float sun_pow = 1.0;      // how fast the sun's light falls as the cloth turns from it
uniform float bounce_k = 1.0;     // how much of the bright sand's light from below reaches her
varying vec4 v_coat;       // moist, thin skin, brush stroke, how much of the planes
varying float v_nv;
varying float v_open;                                  // 1 = open skin, 0 = deep in a fold: light that creeps round or comes through ends there too, or lips, lids and hairline glow orange
vec3 skin_white(vec3 l, vec3 to) { return mix(l, dot(l, vec3(0.2126, 0.7152, 0.0722)) * to, skin_hue * skin_v * step(0.001, skin_soft)); }
varying vec3 v_fr; varying float v_sea; varying float v_round;      // how open the sea lies round her (w_sea_round)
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
uniform float round_k = 1.0;      // 1: a side that turns from the sun keeps its share only where the sun comes past the rocks (look/kept_shade.gdshaderinc sun_round); 0 = before 2 Jan 2027
void vertex() {
	v_form = form_from();
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_kind = COLOR.rgb; if (skin_v > 0.5 && far < 0.5) { v_kind.g *= 1.0 - parted; v_kind.b = max(v_kind.b, v_kind.g); } v_flat = max(COLOR.a * 2.0 - 1.0, 0.0) * shut.x + max(1.0 - COLOR.a * 2.0, 0.0) * shut.y; v_pleat = vec2(0.0); v_down = vec3(0.0, -1.0, 0.0);
	if (cloth_on > 0.5 && far < 0.5 && COLOR.a > 0.004) { cloth(VERTEX, NORMAL, UV2, COLOR.a, v_pleat, v_down); wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
	v_n = (MODELVIEW_NORMAL_MATRIX * NORMAL); v_down = MODELVIEW_NORMAL_MATRIX * v_down;
	v_round = sun_round(wpos); PORT_VIEW(wpos);
}
void fragment() {
	vec3 base; vec3 kind = v_kind;
	if (far > 0.5) { base = v_kind * v_kind; kind = vec3(0.0); }
	else { base = texture(tex_color, UV).rgb; NORMAL_MAP = texture(tex_relief, UV).rgb; NORMAL_MAP_DEPTH = relief_k * (1.0 - v_flat); }
	if (v_pleat.y > 0.002) {      // every pixel gets the fold's own slope, the few triangles only its rough form; the valley lies in shade
		float x = 3.1416 * v_pleat.x; float sn = sin(x); float seen = 1.0 - smoothstep(0.18, 0.50, fwidth(v_pleat.x)); float slope = 3.1416 * 0.9 * v_pleat.y * cos(x) * sn / sqrt(sn * sn + 0.03);
		NORMAL = normalize(NORMAL - normalize(v_down) * slope * seen); base *= mix(vec3(1.0), base * 0.55 + vec3(0.42), min(1.0, v_pleat.y * 6.0) * exp(-sn * sn / 0.05) * seen);
	}
	base *= level_k;
	v_coat = coat_k > 0.0 && skin_v > 0.5 && far < 0.5 ? coat_read(texture(tex_coat, UV).rgb) : vec4(0.0, 0.0, 0.0, 1.0);
	SPECULAR = 0.0; ALBEDO = base; ROUGHNESS = mix(mix(0.85, mix(0.62, 0.66 - 0.32 * v_coat.r, coat_k), skin_v), mix(0.42, 0.25, skin_v), kind.r);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
#ifdef WET      // wet cloth is darker, deeper and shines; on skin and on the cloth's finish the water stands in beads
	float above_ = wet_over(wpos, INV_VIEW_MATRIX[3].xyz), held_ = wet_own.x * above_, film_ = held_ * mix(0.75, 0.60, skin_v) * (0.6 + 0.4 * smoothstep(0.0, 0.8, wet_own.y)); vec3 wet_n = NORMAL, glint_ = vec3(0.0);
	base = mix(base, base * mix(0.45 + 0.35 * base, vec3(0.90), skin_v), max(held_, 1.0 - above_)); ALBEDO = base; ROUGHNESS = mix(ROUGHNESS, mix(0.34, 0.24, skin_v), held_ * 0.8);
	if (wet_sheet > 0.0 && far < 0.5 && held_ > 0.01) { float px_ = length(VERTEX) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y) / max(sqrt(clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 0.35); vec4 b_ = wet_sheet_beads(UV, held_ * mix(0.60, 0.30, skin_v), px_, mix(1.0, 0.95, skin_v)); wet_n = normalize(NORMAL + (TANGENT * b_.x + BINORMAL * b_.y) * b_.a); film_ = max(film_, b_.a); glint_ = wet_glint((INV_VIEW_MATRIX * vec4(wet_n, 0.0)).xyz, (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz) * smoothstep(0.25, 0.8, length(b_.xyz)) * b_.a; NORMAL = wet_n; nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); float e_ = smoothstep(0.35, 1.2, length(b_.xyz)) * b_.a; base *= 1.0 - 0.60 * e_ * smoothstep(0.5, -0.5, nw.y); base += b_.a * (1.0 - e_) * smoothstep(0.1, -0.5, nw.y) * 0.35 * base; ALBEDO = base; }
	if (above_ > 0.0 && far < 0.5) { vec4 f_ = wet_film(wpos, nw, vec3(0.0, 1.0, 0.0), wet_wash_at(wpos.y), length(VERTEX) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y)) * mix(0.55, 0.85, skin_v) * above_; if (f_.a > 0.0) { nw = normalize(nw + f_.rgb * 0.5); NORMAL = wet_n = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz); film_ = max(film_, f_.a); glint_ = mix(glint_, wet_glint(nw, (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz) * length(f_.rgb), f_.a); ROUGHNESS = mix(ROUGHNESS, 0.2, f_.a); } }      // the sheet the last wave left on her
#endif
	vec3 nb = plane_k > 0.0 ? normalize(mix(nw, (INV_VIEW_MATRIX * vec4(normalize(v_n), 0.0)).xyz, big_n)) : nw;      // a painter sees the big form, not every dent
	float z = max(water_y - wpos.y, 0.0); float up = 0.5 + 0.5 * nw.y; float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	base = w_paint_deep(base, z); ALBEDO = base;
	vec3 lies = cross(dFdx(VERTEX), dFdy(VERTEX)); v_nv = clamp(max(nv, abs(dot(lies, VIEW)) / max(length(lies), 1e-14)), 0.0, 1.0); v_nv = mix(1.0, v_nv, smoothstep(0.30, 0.80, length(VERTEX)));      // the edge of light belongs where the cloth itself turns away: at a raised arm the bent normals alone put a grey patch on her back. Never over 1: a place that looked straight at the eye came out at 1.0000001, its rim was no number any more, and the picture's glow made a white ball of it. And none of it nearer to the lens than an arm's length: along her own sleeve, seen with her own eyes, all of the cloth turns away, and what lies behind it is her cabin, no lit water (her sleeves shone like glass at dusk)
	float sa = mix(screen_ao(SCREEN_UV), 1.0, max(fold_soft, 0.35 * skin_v * step(0.001, skin_soft))); sa *= 1.0 - 0.9 * kind.b * skin_v;      // skin that lies against skin (tools/girl_light/suit_fine/folds.py): no edge light, no wet shine between her lips
	vec3 rim = water_rim_k * pow(1.0 - v_nv, 3.0) * (1.0 - 0.7 * skin_v) * (1.0 - kind.b) * w_fill_at(z, 1.0);
	vec3 bounce = base * w_bounce_at(z, 2.0 * up - 1.0) * bounce_k;
	v_sea = mix(1.0, v_round, round_k); vec3 here = vec3(1.0);      // what this spot has of the open water's light: for her edge and her wet film
	if (water_fill_ao > 0.5) {
		vec3 fr = w_fill_here(wpos, nw, z, up);
#ifdef WET
		fr = mix(fr, wet_fill(nw, up), wet_air(above_, wpos, INV_VIEW_MATRIX[3].xyz));
#endif
		here = w_sheen_here(fr, z, up); v_sea = w_sea_round(here) * mix(1.0, v_round, round_k);
#ifdef WET
		here *= 1.0 - 0.85 * (wet_air(above_, wpos, INV_VIEW_MATRIX[3].xyz) - above_);      // (from the air, what is under the line shows its own colour and no shine: her trousers looked like bare skin)
#endif
		rim *= here; fr = skin_white(fr, skin_fill) * form_at(nb, v_coat.ba, base);
		AO = ao_reef(min(AO, sa), fr, z, up); v_open = smoothstep(0.35, 0.90, min(AO, sa));
		vec3 own = ao_own(AO, base, 1.0); own = mix(own, max(own.r, max(own.g, own.b)) * mix(vec3(1.0, 0.86, 0.78), vec3(1.0), clamp(AO, 0.0, 1.0)), skin_v * step(0.001, skin_soft)); fr *= own; v_fr = fr; ALBEDO = base * fr; EMISSION = rim;      // the garden lets folds sink into the paint's own deep colour: right for a coral, but on her lids and beside her locks it was a red patch, like make-up
	} else { EMISSION = base * skin_white(w_fill_at(z, up), skin_fill) * form_at(nb, v_coat.ba, base) + rim; AO = 0.0; v_open = smoothstep(0.35, 0.90, sa); }
	EMISSION += bounce * here * sa + mix(base * glow_k * kind.g, blood_k * vec3(1.0, 0.27, 0.16) * kind.g + 0.25 * base * vec3(1.0, 0.5, 0.4) * kind.b, skin_v) * w_fill_at(z, 1.0);      // on skin: light that went in on either side comes back red where lip lies on lip (her paint is nearly black there), else her mouth is a hard black line
	if (edge_k > 0.0) EMISSION += edge_k * (1.0 + moon_rim) * pow(1.0 - v_nv, 3.5) * smoothstep(-0.35, 0.75, nw.y) * (0.25 + 0.75 * sa) * mix(base * 1.6, vec3(1.0), 0.35) * w_fill_at(z, 1.0) * here;
#ifdef WET
	if (film_ > 0.0) EMISSION += wet_sky((INV_VIEW_MATRIX * vec4(reflect(-VIEW, wet_n), 0.0)).xyz) * (0.02 + 0.98 * pow(1.0 - clamp(dot(wet_n, VIEW), 0.0, 1.0), 5.0)) * film_ * sa * (1.0 - kind.b) + glint_ * sa;
#endif
	if (coat_k > 0.0 && skin_v > 0.5) {      // the wet film: a soft mirror of the bright water above her, uneven as the skin is
		vec3 rw = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz; float fz = 0.030 + (0.55 * v_coat.r) * pow(1.0 - nv, 4.0); float win = smoothstep(-0.25, 0.95, rw.y);
		EMISSION += coat_k * film_k * (0.35 + 1.1 * v_coat.r) * fz * win * (1.0 + 2.2 * win * win) * sa * w_fill_at(z, 1.0) * vec3(1.05, 1.0, 0.96) * here;
	}
}
void light() { float sun_att = SUN_ATT(wpos);
	float z = max(water_y - wpos.y, 0.0); vec3 corr = w_sun_at(z);
	float px = length(wpos - INV_VIEW_MATRIX[3].xyz) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
#ifdef WET
	float deep_ = water_y - wet_lit(wpos).y;      // (none of it on what stands out of the sea)
#else
	float deep_ = water_y - wpos.y;
#endif
	float caus = caustic_sun_seen(SUN_SCREEN(wpos), wpos, deep_, water_sun_w, px, TIME, caustic_strength);
	caus = mix(caus, mix(1.0, caus, 0.60), skin_v);      // skin spreads the light net inside itself
	caus = max(0.0, 1.0 + (caus - 1.0) * mix(net_gain, 1.0, skin_v));
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = 1.0; }
	vec3 fr = water_fill_ao > 0.5 ? v_fr : vec3(1.0);
	float nl = dot(NORMAL, LIGHT); float ndl = clamp(nl, 0.0, 1.0);
	vec3 at = vec3(sun_att); float at_c = sun_att;
	float open = mix(1.0, v_open, skin_v * step(0.001, skin_soft));
	float shut_in = far > 0.5 ? 0.0 : v_kind.b;
	if (LIGHT_IS_DIRECTIONAL) {      // where a side turns from the sun it is dark already: its shadow must not count a second time
		corr = skin_white(corr * water_lit_tint, skin_sun);
		at_c = mix(cloth_dark, sun_att, smoothstep(0.12, 0.55, min(nl, dot(normalize(v_n), LIGHT))));      // by the even normal too: where the sun only grazes the cloth its shadow falls on single triangles, hard at their edges
		float at_s = mix(sun_att, 0.42, 0.85 * (1.0 - smoothstep(0.20, 0.70, min(nl, dot(normalize(v_n), LIGHT)))));      // the same on skin: between her fingers it was dirty streaks
		at_s *= 1.0 - 0.9 * shut_in;      // her upper lip is thinner than what the sun's shadow can tell apart
		at_c = mix(sun_att, at_c, v_sea); at_s = mix(sun_att, at_s, v_sea);
		at = mix(vec3(at_c * cloth_sun), mix(mix(skin_shade, vec3(0.60, 0.51, 0.50), skin_soft) * open * v_sea, vec3(1.0), at_s), skin_v);
	}
	vec3 sun = LIGHT_COLOR / PI * corr / fr; vec3 lk = at * sun;
	float ws = clamp((nl + 0.75) / 1.75, 0.0, 1.0); vec3 on_skin = 0.9 * ws * ws * mix(vec3(1.0, 0.86, 0.80), vec3(1.0), ws);
	if (skin_soft > 0.0) { float w1 = clamp(planes(clamp(0.5 + 0.5 * nl, 0.0, 1.0), v_coat.b, plane_n, v_coat.a), 0.0, 1.0); on_skin = mix(on_skin, 0.80 * vec3(pow(w1, 1.15), pow(w1, 1.24), pow(w1, 1.28)), skin_soft); on_skin = mix(vec3(ndl), on_skin, open); } float on_cloth = pow(clamp((nl + wrap_k) / (1.0 + wrap_k), 0.0, 1.0), sun_pow); on_skin = pow(on_skin, vec3(mix(1.0, sun_pow, skin_v)));
	DIFFUSE_LIGHT += mix(vec3(on_cloth), on_skin, skin_v) * lk * caus;
	if (LIGHT_IS_DIRECTIONAL) { vec3 dye = ALBEDO / fr; dye = mix(dye, vec3(dot(dye, vec3(0.2126, 0.7152, 0.0722))), 0.30); DIFFUSE_LIGHT += (1.0 - skin_v) * cloth_glow * cloth_sun * dye * mix(0.45 * v_sea, 1.0, at_c) * (1.0 - ndl) * sun; }
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT + max(mix(net_cloth, net_wrap, skin_v) - ndl, 0.0) * lk * (caus - 1.0), vec3(0.0));
	float nv = v_nv;
	DIFFUSE_LIGHT += rim_k * pow(1.0 - nv, 3.0) * smoothstep(-0.3, 0.4, nl + 0.3 * (1.0 - nv)) * open * lk * mix(vec3(1.0), vec3(1.0, 0.84, 0.74), skin_v);
	if (coat_k > 0.0 && skin_v > 0.5 && LIGHT_IS_DIRECTIONAL) {      // where light turns into shade blood shows red; and thin skin with the sun behind it glows
		DIFFUSE_LIGHT += coat_k * turn_k * 0.22 * vec3(1.0, 0.26, 0.14) * exp(-(nl - 0.02) * (nl - 0.02) / 0.075) * sun_att * open * open * open * sun;
		DIFFUSE_LIGHT += coat_k * thin_k * max(v_coat.g, thin_lo) * thin_tone * clamp(0.35 - 0.65 * nl, 0.0, 1.0) * 1.3 * sun;
	}
	float r2 = ROUGHNESS * ROUGHNESS; float shin = 2.0 / max(r2 * r2, 1e-3) - 2.0; vec3 h = normalize(LIGHT + VIEW);
	float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(h, VIEW), 0.0, 1.0), 5.0);
	SPECULAR_LIGHT += mix(sheen_k, 0.9, 1.0 - smoothstep(0.42, 0.58, ROUGHNESS)) * pow(clamp(dot(NORMAL, h), 0.0, 1.0), shin) * (shin + 8.0) / (8.0 * PI) * ndl * f * sun_att * open * LIGHT_COLOR * corr * caus;
}
