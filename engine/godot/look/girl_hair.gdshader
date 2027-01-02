// HER HAIR, real locks (25 Dec 2026, adapters/godot/girl_hair.gd). Every lock is a closed body; what makes it hair is the light on its strands: UV.x counts them (millimetres across the lock at its
// broadest, so they run together towards the point), UV.y = root to tip, TANGENT = the way the hair lies, UV2.x = chance per lock, UV2.y = how far it lies over the others, COLOR = the root of its colour. Light law as look/girl_light.gdshader.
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
uniform float soft_k = 0.0;         // softer light on the same locks, see below
uniform float vary = 0.11;          // lock to lock
uniform float vary_more = 0.12;
uniform float streak = 0.34;        // hair to hair inside a lock
uniform vec3 hair_tone = vec3(1.0);
uniform vec3 hair_scatter = vec3(0.45, 0.36, 0.28);
uniform float shine = 0.50;
uniform float shade_floor = 0.28;   // how much sun a shadow inside the hair keeps
uniform float through = 0.19;       // how much shines through a lock
uniform vec3 honey = vec3(1.36, 1.05, 0.76);      // and its colour: light that has been through hair comes out warm
uniform float water_rim_k = 0.10;
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;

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
float planes(float x, float b, float n) { if (plane_k <= 0.0) return x; float v = x * n + b * brush_w; float i = floor(v); return mix(x, (i + smoothstep(0.5 - plane_e, 0.5 + plane_e, v - i)) / n, plane_k); }
global uniform float moon_rim;       // by moonlight her edge of light is this much stronger, so she stands clear of a dark reef (0 by day; a mood's "under" "rim")
uniform float edge_k = 0.0;
uniform float dye_k = 0.0;       // cloth and hair: where light goes from fold to fold their own colour gets deeper, white stays white
vec3 form_at(vec3 n, float b, vec3 base) {
	if (form_k <= 0.0) return vec3(1.0);
	float f = smoothstep(-0.75, 0.95, dot(n, v_form)); f = clamp(planes(f, b, plane_n), 0.0, 1.0);
	vec3 own = dye_k > 0.0 ? pow(base / max(max(base.r, base.g), max(base.b, 0.01)), vec3(dye_k * (1.0 - f))) : vec3(1.0);
	return mix(vec3(1.0), mix(form_shade * 0.50, form_lit * 1.42, f) * own, form_k);
}
// softer light on the same chunky locks (28 Dec 2026, Gary: "Hair is mainly fine. Don't make all the hair u into individual strands. That will lose the charm"): light sees the whole head of hair first and the
// lock second, the lines of single hairs step back, and the bright water overhead lies on the locks as one wide soft band. No lock is cut, thinned or moved. 0 = without
uniform float whole = 0.48;          // how much of the light goes by the whole head's round form
uniform float loose = 1.0;           // and how much of that is left at a lock's end, where it stands free and has a form of its own
uniform float sheen = 18.0;
uniform float sheen_roof = 0.5;     // and where rock keeps the sun out (v_round): the water overhead is bright by the sun in it, so there the band is softer; in a cave it stood pale on brown hair
uniform float gap = 0.32;            // how deep a lock's colour gets where it turns away, so one chunk stands before the next
uniform float under = 0.30;           // locks that lie under others: how much deeper their colour is
uniform float shine_more = 0.5;
uniform float root_deep = 0.30;      // colour is deeper at the root and opens towards the tip
uniform float tone = 0.76;           // and starts a little deeper, so that the shine has room above it
uniform float sheen_e = 26.0;        // how narrow that band is
uniform float own_shine = 0.28;       // each lock carries its own piece of the shine, a little higher or lower than its neighbour's
uniform float shut_k = 0.0;          // how deep the colour gets where one lock lies on another (COLOR.a, tools/girl_light/locks.py shut())
varying float v_shut; varying float v_in; varying flat float v_id;
uniform vec3 tip_tone = vec3(1.14, 1.09, 1.03);      // tips have seen more sun
varying vec3 v_vol; varying vec3 v_geo;
varying vec3 v_fr; varying float v_sea; varying float v_round;
varying vec3 wpos;
varying float v_up;      // how far it is drawn towards the eye, m (lift_k)
varying vec3 v_col;
varying vec3 v_tw;
float h1(float x) { return fract(sin(x * 91.17) * 4375.85); }
float strand(float x) { float f = fract(x); return mix(h1(floor(x)), h1(floor(x) + 1.0), smoothstep(0.2, 0.8, f)) - 0.5; }
// SHE CAN BE FELT (29 Dec 2026, Gary: "ensure hair doesnt clip anywhere first before merging"). A lock is as broad as a hand and hangs on a thin line of joints; the line kept clear of her, its edges went through ear cups,
// neck, collar and shoulders by up to 3 cm in a swim. Now every point of it feels her: four small rooms hold how far each place is from her surface (.a) and which way is out (.rgb) (tools/girl_light/touch.py): her head with all
// that is fixed to it, her jacket with collar, straps and pack, her neck, her shoulders. A point may lie as deep as it was made (CUSTOM0, its root grows out of her head), no deeper; pressed on, a lock keeps some of its thickness.
// WHERE TWO BUNDLES CROSS one lies on top (2 Jan 2027, Gary: "Clean up the hair"). They may overlap, but two round bodies that cut each other flat leave a torn line. UV2.y says how far a bundle is drawn towards the eye (m,
// tools/girl_light/locks.py over()): its depth alone, neither its place nor its light.
// Under the headphones it is less than nothing, or hair would show through the band. 0 = without
uniform float lift_k = 1.0;
uniform float touch_on = 0.0;
uniform sampler3D room_head : filter_linear, repeat_disable; uniform vec3 head_at; uniform vec3 head_size;
uniform sampler3D room_chest : filter_linear, repeat_disable; uniform vec3 chest_at; uniform vec3 chest_size;
uniform sampler3D room_neck : filter_linear, repeat_disable; uniform vec3 neck_at; uniform vec3 neck_size;
uniform sampler3D room_arm : filter_linear, repeat_disable; uniform vec3 arm_at; uniform vec3 arm_size;      // her left shoulder; the right one is its mirror picture
uniform mat4 to_chest; uniform mat4 to_neck; uniform mat4 to_arm[4];      // from the hair's own space (her head as she was made) to that of her chest, neck and shoulders as they were made (a shoulder twice: with the arm, and halfway between arm and chest, where the cloth is carried by both); girl_model.gd, every tick
uniform vec4 sleeve_a[4]; uniform vec3 sleeve_b[4];      // her sleeves: from, to, how thick (.w), in the hair's space
const float LIE = 0.003; const float LIE_CLOTH = 0.010; const float PRESS = 0.6;      // m over her skin and over cloth, which gives a little; how much of its thickness a lock keeps where it is pressed on (locks.py lies() makes them so)
vec3 off_room(sampler3D room, vec3 p, vec3 at, vec3 size, float lim, int times) {
	for (int i = 0; i < times; i++) {
		vec3 u = (p - at) / size; if (any(lessThan(u, vec3(0.0))) || any(greaterThan(u, vec3(1.0)))) return p;
		vec3 n = vec3(textureSize(room, 0)); vec4 q = textureLod(room, (u * (n - 1.0) + 0.5) / n, 0.0); float d = (q.a - 0.5) * 0.064;
		if (d >= lim) return p;
		vec3 g = q.rgb * 2.0 - 1.0; p += g * ((lim - d) / max(length(g), 0.05));
	}
	return p;
}
vec3 touched(vec3 p, vec4 made) {
	float lay = PRESS * made.b * 0.032; float own = min((made.g - 0.502) * 0.064, LIE_CLOTH + lay);
	vec3 q = (to_chest * vec4(p, 1.0)).xyz; vec3 o = off_room(room_chest, q, chest_at, chest_size, own, 4); p += (o - q) * mat3(to_chest);
	q = (to_neck * vec4(p, 1.0)).xyz; o = off_room(room_neck, q, neck_at, neck_size, own, 3); p += (o - q) * mat3(to_neck);
	vec3 was = p; for (int i = 0; i < 4; i++) { q = (to_arm[i] * vec4(p, 1.0)).xyz; o = off_room(room_arm, q, arm_at, arm_size, own, 3); p += (o - q) * mat3(to_arm[i]); }
	for (int i = 0; i < 4; i++) { vec3 ab = sleeve_b[i] - sleeve_a[i].xyz; vec3 g = p - sleeve_a[i].xyz - ab * clamp(dot(p - sleeve_a[i].xyz, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0); float l = length(g); float r = sleeve_a[i].w + LIE_CLOTH + lay; if (l < r && l > 1e-4) p += g * (r / l - 1.0); }
	if (distance(was, p) > 0.001) {      // her arm may not push it into her chest
		q = (to_chest * vec4(p, 1.0)).xyz; o = off_room(room_chest, q, chest_at, chest_size, own, 4); p += (o - q) * mat3(to_chest);
		q = (to_neck * vec4(p, 1.0)).xyz; o = off_room(room_neck, q, neck_at, neck_size, own, 2); p += (o - q) * mat3(to_neck);
	}
	was = p; p = off_room(room_head, p, head_at, head_size, min((made.r - 0.502) * 0.064, LIE + lay), 4);      // her head last: what her shoulder pushes away must not end in her ear
	if (distance(was, p) > 0.002) {      // caught between her head and her collar: it lies as thin as it must
		q = (to_chest * vec4(p, 1.0)).xyz; o = off_room(room_chest, q, chest_at, chest_size, min(own, 0.002), 3); p += (o - q) * mat3(to_chest);
		q = (to_neck * vec4(p, 1.0)).xyz; o = off_room(room_neck, q, neck_at, neck_size, min(own, 0.002), 3); p += (o - q) * mat3(to_neck);
		p = off_room(room_head, p, head_at, head_size, min((made.r - 0.502) * 0.064, 0.001), 3);
	}
	return p;
}
uniform float round_k = 1.0;      // 1: a side that turns from the sun keeps its share only where the sun comes past the rocks (look/kept_shade.gdshaderinc sun_round); 0 = before 2 Jan 2027
void vertex() {
	v_form = form_from(); if (touch_on > 0.5) VERTEX = touched(VERTEX, CUSTOM0);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_tw = normalize(mat3(MODEL_MATRIX) * TANGENT);
	v_col = COLOR.rgb * COLOR.rgb * hair_tone * (1.0 + (vary + vary_more * soft_k) * (2.0 * UV2.x - 1.0));
	v_vol = MODELVIEW_NORMAL_MATRIX * normalize((VERTEX - vec3(0.0, 1.440, 0.0)) / vec3(0.0196, 0.0272, 0.0196)); v_geo = MODELVIEW_NORMAL_MATRIX * NORMAL;
	v_shut = COLOR.a; v_id = UV2.x; v_in = length((VERTEX - vec3(0.0, 1.440, 0.0)) / vec3(0.140, 0.165, 0.140));
	v_round = sun_round(wpos); PORT_VIEW(wpos); v_up = 0.0;
	if (!IN_SHADOW_PASS && PROJECTION_MATRIX[3][3] < 0.5) { v_up = lift_k * UV2.y; float d = POSITION.w; if (d > 0.1) POSITION.z = (PROJECTION_MATRIX[3][2] / (d - v_up) - PROJECTION_MATRIX[2][2]) * d; }
}
void fragment() {
	// three sizes of strand: hanks of 7 mm, bundles of 2 mm, single hairs of 0.6 mm; each fades out when it gets finer than the picture can show
	float x = UV.x + 1.5 * sin(UV.y * 5.0 + UV2.x * 40.0); vec3 w = vec3(1.0 / 7.0, 1.0 / 2.1, 1.0 / 0.62); vec3 fw = clamp(1.3 - fwidth(UV.x) * w, 0.0, 1.0);
	vec3 s = vec3(strand(x * w.x + UV2.x * 91.0), strand(x * w.y + 17.0), strand(x * w.z)) * fw; float g = s.x * 0.50 + s.y * 0.55 + s.z * 0.45;
	vec3 tv = normalize(mat3(VIEW_MATRIX) * v_tw); float tip = smoothstep(0.55, 1.0, UV.y); float face_ = abs(dot(normalize(v_geo), VIEW));
	NORMAL = normalize(normalize(mix(NORMAL, normalize(v_vol), whole * mix(1.0, loose, smoothstep(0.30, 0.85, UV.y)) * soft_k)) + normalize(cross(tv, VIEW)) * dot(s, mix(vec3(0.55, 0.50, 0.35), vec3(0.34, 0.20, 0.10), soft_k)));
	vec3 base = v_col * (1.0 + streak * 2.0 * mix(g, dot(s, vec3(0.34, 0.26, 0.16)), soft_k)) * mix(vec3(1.0), tone * mix(1.0 - root_deep, 1.0, smoothstep(0.0, 0.45, UV.y)) * mix(vec3(1.0), tip_tone, tip) * mix(gap, 1.0, max(smoothstep(0.05, 0.62, face_), 0.7 * tip)) * mix(1.0 - under, 1.0, smoothstep(0.86, 1.02, v_in)), soft_k); base *= mix(vec3(1.0), pow(vec3(v_shut), vec3(0.85, 1.05, 1.2)), shut_k); SPECULAR = 0.0; ROUGHNESS = 0.6;
#ifdef WET      // wet hair: dark, in hanks that stick together, and bright along its bend
	float above_ = wet_over(wpos, INV_VIEW_MATRIX[3].xyz), held_ = wet_own.x * above_; base *= mix(vec3(1.0), 0.66 + 0.30 * base, held_);
#endif
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); float z = max(water_y - wpos.y, 0.0); float up = 0.5 + 0.5 * nw.y; float sa = screen_ao(SCREEN_UV);
	vec3 rim = water_rim_k * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * mix(base * 4.0, vec3(1.0), 0.3) * w_fill_at(z, 1.0); vec3 bounce = base * w_bounce_at(z, 2.0 * up - 1.0);
	v_sea = mix(1.0, v_round, round_k); vec3 here = vec3(1.0);
	if (water_fill_ao > 0.5) {
		vec3 fr = w_fill_here(wpos, nw, z, up);
#ifdef WET
		fr = mix(fr, wet_fill(nw, up), wet_air(above_, wpos, INV_VIEW_MATRIX[3].xyz));
#endif
		here = w_sheen_here(fr, z, up); v_sea = w_sea_round(here) * mix(1.0, v_round, round_k); rim *= here; fr *= form_at(nw, 0.0, base); AO = ao_reef(min(AO, sa), fr, z, up); fr *= ao_own(AO, base, 1.0); v_fr = fr; ALBEDO = base * fr; EMISSION = rim;
	} else { EMISSION = base * w_fill_at(z, up) * form_at(nw, 0.0, base) + rim; ALBEDO = base; AO = 0.0; }
	EMISSION += bounce * here * sa;
#ifdef WET
	if (held_ > 0.0) { float c_ = dot(tv, normalize(VIEW + normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0)))); EMISSION += held_ * 0.55 * pow(max(1.0 - c_ * c_, 0.0), 8.0) * (0.35 + 0.65 * smoothstep(-0.2, 0.5, s.y + s.z)) * smoothstep(-0.3, 0.6, nw.y) * wet_sky(vec3(nw.x, 0.6, nw.z)) * sa; }
#endif
	if (soft_k > 0.0) { float ch = dot(tv, normalize(VIEW + normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0)))) + own_shine * (UV2.x - 0.5); EMISSION += soft_k * sheen * mix(sheen_roof, 1.0, v_round) * pow(max(1.0 - ch * ch, 0.0), sheen_e) * smoothstep(-0.2, 0.8, nw.y) * base * mix(vec3(1.0), honey, 0.45) * w_fill_at(z, 1.0) * here * (0.3 + 0.7 * sa); }
	if (edge_k > 0.0) EMISSION += edge_k * (1.0 + moon_rim) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * smoothstep(-0.35, 0.75, nw.y) * (0.25 + 0.75 * sa) * mix(base * 4.0, vec3(1.0), 0.25) * w_fill_at(z, 1.0) * here;
}
void light() { vec3 seen = wpos + normalize(INV_VIEW_MATRIX[3].xyz - wpos) * v_up; float sun_att = SUN_ATT(seen);      // where the picture's depth has it: the sun's pass knows a point by its distance (asked at wpos its answer came and went in rings)
	float z = max(water_y - wpos.y, 0.0); vec3 corr = w_sun_at(z);
	float px = length(wpos - INV_VIEW_MATRIX[3].xyz) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float caus = mix(1.0, caustic_sun_seen(SUN_SCREEN(seen), wpos, water_y - wpos.y, water_sun_w, px, TIME, caustic_strength), 0.5);
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = 1.0; }
	vec3 fr = water_fill_ao > 0.5 ? v_fr : vec3(1.0); float nl = dot(NORMAL, LIGHT); float at = sun_att;
	if (LIGHT_IS_DIRECTIONAL) { corr *= water_lit_tint; at = mix(shade_floor, 1.0, mix(sun_att, 0.30, 0.85 * (1.0 - smoothstep(0.10, 0.65, nl)))); at = mix(sun_att, at, v_sea); }      // hair is no wall: its shadows stay brown, and a lock that turns away is not darkened twice
	vec3 sun = LIGHT_COLOR / PI * corr / fr; vec3 lk = at * sun * caus;
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += through * (1.0 + 0.4 * soft_k) * honey * (1.0 - 0.8 * clamp(nl, 0.0, 1.0)) * sun * mix(sun_att, 1.0, v_sea);      // sun that comes through the lock
	DIFFUSE_LIGHT += clamp((vec3(nl) + hair_scatter * (1.0 + 0.35 * soft_k)) / (1.0 + hair_scatter * (1.0 + 0.35 * soft_k)), 0.0, 1.0) * lk;
	vec3 tv = normalize(mat3(VIEW_MATRIX) * v_tw); float c = dot(tv, normalize(LIGHT + VIEW)) + soft_k * own_shine * (v_id - 0.5); float k = pow(max(1.0 - c * c, 0.0), 24.0); k = mix(k, 0.55 * k + 0.45 * pow(max(1.0 - c * c, 0.0), 7.0), soft_k) * smoothstep(-0.1, 0.5, nl);
	DIFFUSE_LIGHT += shine * (1.0 + shine_more * soft_k) * k * lk * mix(honey, vec3(1.12, 1.03, 0.92), 0.5 * soft_k) * 1.55;      // in the hair's own colour, as light that has been inside it
}
