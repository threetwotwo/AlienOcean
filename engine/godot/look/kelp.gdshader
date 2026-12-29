// Kelp 0.1.0 (thread "Grow a forest of kelp", 29 Dec 2026): giant kelp, stem, air bulbs and leaves. One instance is a stretch of SEG metres of one stem, so a stem of any length is
// made of the same few pieces and each piece has its own distance. No corner knows a place: it knows how far along the stem it is, on which leaf, how far out on it.
// - stem: the curve through the K points the rope solver keeps (look/kelp_rope.glsl).
// - leaf: a ribbon on its own air bulb. It leaves the stem up and out, then hangs over the way the water runs past it (the solver's lean, which has a memory), a slow wave running out along it.
// - what she touches: near her a leaf slides round her body, never through it.
// - light: the ribbon grass's (look/ribbon_grass.gdshader): brown olive where the light falls on it, amber and gold where it comes through. What the canopy keeps is `shade`.
// Mesh: UV = across -1..1, along 0..1; UV2 = which leaf of the stretch (its place 0..1 on it), its own number 0..1; COLOR.r = part: 0 stem, .5 bulb, 1 leaf; COLOR.g = half width there; COLOR.b = angle round (stem, bulb).
// INSTANCE_CUSTOM = which stem, where the stretch begins (m), its own number, how open the forest is over it (0..1).
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_schlick_ggx, world_vertex_coords;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_screen.gdshaderinc"
#include "res://look/water_sway.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"

#define K 40
#define BODIES 24
uniform sampler2D pose_now : filter_nearest, repeat_disable;
uniform sampler2D pose_was : filter_nearest, repeat_disable;
uniform sampler2D stems : filter_nearest, repeat_disable;       // a texel a stem: length, own phase, leaf size, age 0..1
uniform float seg_m = 3.0;
uniform float clock = 0.0;            // game time, wrapped (s)
uniform float leaf_len = 1.25;        // m
uniform float leaf_wide = 0.24;
uniform float stem_r = 0.013;
uniform float bulb_r = 0.046;
uniform float bulb_len = 0.19;
uniform float ruffle = 0.017;         // m: how far the edges wave
uniform float thin_from = 14.0; uniform float thin_to = 46.0; uniform float thin_min = 0.3;    // the share of leaves left far off, each wider
uniform vec4 body_a[BODIES]; uniform vec4 body_b[BODIES]; uniform int bodies = 0; uniform vec4 body_bound = vec4(0.0, -1e6, 0.0, 0.0);
uniform vec3 col_leaf : source_color = vec3(0.27, 0.24, 0.055);
uniform vec3 col_young : source_color = vec3(0.48, 0.44, 0.09);
uniform vec3 col_old : source_color = vec3(0.24, 0.15, 0.05);
uniform vec3 col_stem : source_color = vec3(0.36, 0.29, 0.10);
uniform vec3 col_through : source_color = vec3(0.94, 0.79, 0.10);
uniform float through_k = 1.7;    // what a wet blade lets through, x its own colour: a fifth or so of the light
uniform float shade_k = 0.9;          // the same for the light of the whole water: leaves in shade stay olive, not slate
uniform float far_shade = 0.65;        // what a plant's own leaves take of the sun, for one so far off that its shadow map is a blur or none
uniform float roof_k = 0.15;           // ART: the canopy seen from below glows gold, as in every photo of one; the haze of our water would pale it
uniform float low_min = 0.12;          // the share of leaves left where a stem has lost most
uniform float sheen = 0.02;
uniform float gloss = 0.04;          // the mirror in it: more, and every leaf seen flat wears the pale sky
uniform float calm = 0.75;            // ART: how far the sun is held level from the ground (calm_z) to the canopy. True light is four times stronger up there and the film turns gold to cream
uniform float calm_z = 13.0;
uniform float ridge = 0.95;           // how strongly the wrinkles turn the light
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;

varying vec3 wpos; varying vec3 nrm; varying vec3 acr; varying vec3 lng;
varying vec2 luv;       // on the leaf, metres: across, along
varying float part;     // 0 stem, .5 bulb, 1 leaf
varying float edge;     // -1..1 across
varying float along;    // 0..1
varying float own; varying float young; varying float open_; varying float far_;
varying vec3 v_fr;

float h11(float n) { return fract(sin(n * 12.9898 + 0.7) * 43758.5453); }
vec4 at_(int i, int row, bool was) { ivec2 q = ivec2(clamp(i, 0, K - 1), row); return was ? texelFetch(pose_was, q, 0) : texelFetch(pose_now, q, 0); }
// the stem at u (0 foot .. 1 tip): a Catmull-Rom curve through its points
void stem_at(int id, float u, bool was, out vec3 p, out vec3 t, out vec3 lean, out float held) {
	float x = clamp(u, 0.0, 1.0) * float(K - 1); int i = min(int(x), K - 2); float f = x - float(i); int r = 2 * id;
	vec4 b4 = at_(i, r, was), c4 = at_(i + 1, r, was); vec3 b = b4.xyz, c = c4.xyz, a = i > 0 ? at_(i - 1, r, was).xyz : 2.0 * b - c, d = i < K - 2 ? at_(i + 2, r, was).xyz : 2.0 * c - b;
	vec3 m0 = 0.5 * (c - a), m1 = 0.5 * (d - b), k2 = 3.0 * (c - b) - 2.0 * m0 - m1, k3 = m0 + m1 - 2.0 * (c - b);
	p = b + f * (m0 + f * (k2 + f * k3)); t = normalize(m0 + f * (2.0 * k2 + 3.0 * f * k3) + vec3(0.0, 1e-5, 0.0)); held = mix(b4.w, c4.w, f);
	lean = mix(at_(i, r + 1, was).xyz, at_(i + 1, r + 1, was).xyz, f);
}
// which way the leaf runs at v (0 bulb .. 1 tip)
vec3 leaf_dir(float v, vec3 d0, vec3 d1, vec3 side, float t, float q, float amp) {
	float s = smoothstep(0.0, 0.75, v); vec3 d = mix(d0, d1, s);
	float cu = fract(q * 7.31), roll = (cu * cu * 2.6 - 0.25) * (fract(q * 3.77) > 0.35 ? 1.0 : -1.0) * v * v; vec3 up_ = cross(d1, side); d = d * cos(roll) + up_ * sin(roll);      // each leaf its own curl: most hang, some roll over at the end
	return normalize(d + (up_ * sin(5.2 * v - t * (1.3 + 0.5 * q) + q * 40.0) + side * 0.55 * sin(3.6 * v - t * (0.9 + 0.4 * q) + q * 71.0)) * amp * v);
}
float leaf_shape(float v) { return pow(clamp(v / 0.24, 0.0, 1.0), 0.75) * (1.0 - smoothstep(0.24, 1.0, v) * 0.88) * sqrt(clamp((1.0 - v) * 3.2, 0.0, 1.0)) * (0.82 + 0.18 * smoothstep(0.0, 0.1, v)); }

void vertex() {
	int id = int(INSTANCE_CUSTOM.x + 0.5); vec4 st = texelFetch(stems, ivec2(id % 1024, id / 1024), 0); float L = st.x, ph = st.y;
	bool ortho = PROJECTION_MATRIX[3][3] > 0.5; float ago = sway_ago(TIME); bool was = ago < -1e-6; float t = clock + ago;
	float s = INSTANCE_CUSTOM.y + UV2.x * seg_m; own = fract(UV2.y + INSTANCE_CUSTOM.z * 0.618); part = COLOR.r; edge = UV.x; along = UV.y; open_ = INSTANCE_CUSTOM.w;
	vec3 p, T, lean; float held; bool leaf = part > 0.75, stalk = part < 0.25; if (stalk) s = INSTANCE_CUSTOM.y + UV.y * seg_m;
	bool gone = s > L - 0.02 || (!stalk && s < 0.8 + 0.5 * own); if (stalk) s = min(s, L);
	stem_at(id, s / L, was, p, T, lean, held);
	float dist = ortho ? 0.0 : distance(p, CAMERA_POSITION_WORLD), px = dist * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	far_ = smoothstep(6.0, 22.0, dist);
	float top_ = smoothstep(3.5, 1.0, water_y - p.y), keep = mix(1.0, thin_min, smoothstep(thin_from, thin_to, dist) * (1.0 - 0.75 * top_)), has = COLOR.a, slim = clamp(6.0 - 5.0 * own * has / min(keep, has), 0.0, 1.0); keep = min(keep, has); if (!stalk) {      // an old frond has lost leaves low down, some stretches more than others: stems show, and a plant is no bottle brush. The roof stays whole
		float low = 1.0 - smoothstep(9.0, 3.0, water_y - p.y), patch_ = 0.5 + 0.5 * sin(s * (0.55 + 0.3 * fract(ph * 7.3)) + ph * 11.0), there = mix(1.0, mix(low_min, 1.0, patch_), low * st.w);
		slim *= clamp((there - h11(own * 61.0)) * 6.0 + 0.5, 0.0, 1.0); gone = gone || slim < 1e-3; }
	{ float w = smoothstep(0.3, 4.0, s) * (0.05 + 0.10 * fract(ph * 3.1)), k1 = 1.1 + 0.7 * fract(ph * 5.7); vec3 e = normalize(cross(T, vec3(0.3, 0.1, 1.0))), e2 = cross(T, e); p += w * (e * sin(s * k1 + ph * 3.0) + e2 * cos(s * k1 * 0.83 + ph * 5.0)); T = normalize(T + w * k1 * (e * cos(s * k1 + ph * 3.0) - e2 * 0.83 * sin(s * k1 * 0.83 + ph * 5.0))); }      // it never grew straight: the stems of a plant twine round each other
	vec3 h = normalize(cross(T, normalize(vec3(cos(ph), 0.12, sin(ph))))), hb = cross(T, h);           // round the stem
	float tip = clamp((L - s) / 2.0, 0.0, 1.0), size = mix(0.12, 1.0, tip * (2.0 - tip)) * mix(0.55, 1.0, smoothstep(0.5, 4.0, s)) * st.z * (0.8 + 0.4 * h11(own * 91.0)) * (1.0 + 0.45 * top_);      // (the ones that lie in the sun at the surface grow largest) young = 1.0 - tip;
	vec3 wp = p, n = h; acr = hb; lng = T; luv = vec2(0.0);
	if (stalk) {
		float r = max(stem_r * mix(1.25, 0.45, s / L) * mix(0.25, 1.0, smoothstep(0.0, 0.5, L - s)), 0.55 * px); n = h * cos(COLOR.b * TAU) + hb * sin(COLOR.b * TAU); wp = p + n * r; acr = n;
	} else if (!gone) {
		// leaves stand to both sides by turns, and the pair turns slowly round the stem; where the stem lies along the surface they hang to its sides and down
		float k = floor(UV2.x * 64.0 + 0.5) + INSTANCE_CUSTOM.y * 21.0, a = mod(k, 2.0) * PI + s * 0.8 + (own - 0.5) * 1.6; vec3 out_ = h * cos(a) + hb * sin(a), side = cross(T, out_);
		float len = leaf_len * size, bl = bulb_len * mix(0.5, 1.0, sqrt(size)); vec3 flow_ = clamp(lean, vec3(-1.2), vec3(1.2)); float run = length(flow_);
		vec3 comb_ = flow_ / (run + 0.05), d0 = normalize(out_ * 0.45 + T * 0.5 + comb_ * 0.65), d1 = normalize(out_ * 0.17 + comb_ * (0.95 + 1.6 * min(run, 1.0)) + vec3(0.0, -0.80 + 0.5 * h11(own * 17.0), 0.0) + T * 0.1 + side * (h11(own * 37.0) - 0.5) * 0.35);      // however weak the water, all leaves of a stem trail the same way: combed, as in every photo
		vec3 base = p + T * 0.0 + d0 * 0.0;
		if (!leaf) {
			float r = max(bulb_r * sqrt(size) * COLOR.g, (COLOR.g > 0.05 ? 0.35 : 0.0) * px); vec3 b1 = normalize(side - d0 * dot(side, d0) + T * 1e-3), b2 = cross(d0, b1); n = b1 * cos(COLOR.b * TAU) + b2 * sin(COLOR.b * TAU);
			wp = base + d0 * (UV.y * bl) + n * r * slim; acr = n;
		} else {
			float amp = 0.22 + 0.34 * min(run, 1.0), v = UV.y; vec3 c = v * len * (0.173927 * (leaf_dir(v * 0.069432, d0, d1, side, t, own, amp) + leaf_dir(v * 0.930568, d0, d1, side, t, own, amp)) + 0.326073 * (leaf_dir(v * 0.330009, d0, d1, side, t, own, amp) + leaf_dir(v * 0.669991, d0, d1, side, t, own, amp)));
			vec3 d = leaf_dir(v, d0, d1, side, t, own, amp), a0 = normalize(side - d * dot(side, d) + T * 1e-3), nn = cross(a0, d); float tw = (h11(own * 53.0) - 0.5) * 1.3 + (h11(own * 29.0) - 0.5) * 1.6 * v + 0.22 * sin(t * 0.8 + own * 50.0) * v;
			vec3 ac = a0 * cos(tw) + nn * sin(tw); nn = cross(ac, d); float hw = 0.5 * leaf_wide * mix(0.6, 1.0, size) * leaf_shape(v) * inversesqrt(keep) * slim * (0.85 + 0.3 * h11(own * 7.7)) * (0.75 + 0.55 * h11(own * 3.3));
			wp = base + d0 * bl * 0.96 + c + ac * UV.x * hw + nn * ((0.15 + 0.5 * h11(own * 77.0)) * hw * (UV.x * UV.x - 0.5) + ruffle * size * abs(UV.x) * (1.0 - far_) * sin(v * 26.0 + UV.x * 1.3 + own * 60.0) * smoothstep(0.02, 0.2, v));
			vec3 vd = ortho ? vec3(0.0, -1.0, 0.0) : normalize(wp - CAMERA_POSITION_WORLD), sp = cross(d, vd); float sl = length(sp); if (sl > 1e-3) { sp /= sl; float pr = dot(ac, sp) * hw, need = max(0.45 * px * min(leaf_shape(v) * 3.0, 1.0) * slim, 0.12 * hw * far_); wp += sp * (sign(pr + 1e-6) * max(need - abs(pr), 0.0)) * UV.x; }
			if (!ortho) { float near_ = distance(wp, CAMERA_POSITION_WORLD); wp -= ac * UV.x * hw * (1.0 - smoothstep(0.45, 1.0, near_)); }      // a leaf right before the lens would be a wall: it goes thin there
			n = nn; acr = ac; lng = d; luv = vec2(UV.x * hw, v * len);
		}
	}
	{	// she and the fish: round the body, not through it
		if (bodies > 0 && distance(wp, body_bound.xyz) < body_bound.w + 0.3) for (int i = 0; i < bodies; i++) {
			vec3 ba = body_b[i].xyz - body_a[i].xyz, w = wp - body_a[i].xyz; float k2 = clamp(dot(w, ba) / max(dot(ba, ba), 1e-8), 0.0, 1.0), R = mix(body_a[i].w, body_b[i].w, k2) + 0.012; vec3 q = w - ba * k2; float l = length(q), soft = 0.10;
			if (l < R + soft) { float to = R + soft * (l / (R + soft)) * (l / (R + soft)); wp += q / max(l, 1e-4) * max(to - l, 0.0); }
		}
	}
	if (gone && !stalk) wp = p;
	wp.y = min(wp.y, water_y - 0.015);
	wpos = wp; nrm = n;
	VERTEX = wp; NORMAL = n;
	PORT_VIEW(wpos);
}

float wrinkle(vec2 m, float q) {      // the ridges of a leaf (m on it): they run along it, wander, fork
	float w = 0.35 * sin(m.y * 38.0 + q * 30.0 + 9.0 * sin(m.x * 60.0)) + 0.5 * sin(m.y * 17.0 + m.x * 45.0 + q * 11.0); return sin(m.x * 560.0 + 3.0 * w + 2.0 * sin(m.y * 29.0 - m.x * 90.0));
}

float folds(vec2 m, float q) { return sin(m.x * 165.0 + 1.6 * sin(m.y * 21.0 + q * 50.0) + 1.1 * sin(m.y * 47.0 - m.x * 60.0 + q * 23.0)) * (0.75 + 0.25 * sin(m.y * 33.0 + q * 9.0)); }      // the large folds, a hand's width: what a leaf shows from two metres off

float level_(vec3 now, vec3 low) { const vec3 W = vec3(0.2126, 0.7152, 0.0722); return pow(max(dot(now, W) / max(dot(low, W), 1e-9), 1.0), -calm); }

void fragment() {
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos), n = normalize(nrm); bool leaf = part > 0.75; float fine = leaf ? 1.0 - smoothstep(0.0008, 0.0026, length(fwidth(luv))) : 0.0, rid = 0.0, fold = 0.0, mid_ = leaf ? 1.0 - smoothstep(0.005, 0.018, length(fwidth(luv))) : 0.0;
	if (mid_ > 0.01) { float e = 0.003; fold = folds(luv, own); vec2 g = vec2(folds(luv + vec2(e, 0.0), own), folds(luv + vec2(0.0, e), own)) - fold; n = normalize(n - (normalize(acr) * g.x + normalize(lng) * g.y) * 0.5 * mid_); fold *= mid_; }
	if (leaf && fine > 0.01) { float e = 0.0012; rid = wrinkle(luv, own); float dx = wrinkle(luv + vec2(e, 0.0), own) - rid; n = normalize(n - normalize(acr) * dx * ridge * fine * (1.0 - 0.6 * abs(edge))); }
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz) * (leaf ? (FRONT_FACING ? 1.0 : 1.0) : 1.0);
	float tone = h11(own * 13.0) - 0.5, old = smoothstep(0.62, 1.0, h11(own * 23.0)) * (1.0 - young);
	vec3 c = leaf ? mix(mix(col_leaf, col_old, 0.7 * old), col_young, max(0.7 * young, 0.35 * smoothstep(0.35, 0.0, along))) : col_stem; if (part > 0.25 && !leaf) c = mix(col_stem, col_young, 0.6) * 1.35;
	c *= 1.0 + tone * vec3(0.30, 0.26, 0.10); if (leaf) c *= (1.0 + 0.24 * rid * fine) * (1.0 + 0.13 * fold);
	c = mix(c, c * vec3(1.12, 1.04, 0.8), leaf ? smoothstep(0.7, 1.0, abs(edge)) * 0.5 : 0.0);
	ALBEDO = c; ROUGHNESS = leaf ? 0.52 : 0.4; SPECULAR = gloss;
	AO = own_shade(mix(0.55, 1.0, open_)); AO_LIGHT_AFFECT = 0.0;
	float z = max(water_y - wpos.y, 0.0);
	if (water_fill_ao > 0.5) { { const vec3 Y = vec3(0.2126, 0.7152, 0.0722); vec3 all_ = max(w_ratio_at(z, 0.8), vec3(1e-5)); v_fr = all_ * clamp(dot(w_fill_here(wpos, vec3(0.447, 0.775, 0.447), z, 0.8), Y) / dot(all_, Y), 0.02, 1.5); }      // (how dark a rock makes it here, not its hue: right under the surface the grid's points hold almost only red, and leaves there turned red)
		ALBEDO *= v_fr; } else { EMISSION = ALBEDO * AO * w_fill_at(z, 0.8); AO = 0.0; }
	vec3 back = w_fill_at(z, 0.5); float lv = level_(back, w_fill_at(calm_z, 0.5)); back *= lv; AO *= lv; if (water_fill_ao > 0.5) back *= v_fr / max(w_ratio_at(z, 0.8), vec3(1e-5));
	float thin = leaf ? mix(0.75, 1.0, smoothstep(0.1, 0.6, along)) * (1.0 - 0.26 * rid * fine) * (1.0 - 0.18 * fold) : 0.35;
	EMISSION += c * col_through * shade_k * back * thin * mix(0.6, 1.0, open_);
	BACKLIGHT = col_through * mix(vec3(1.0), c / max(max(c.r, c.g), 1e-3), 0.5) * through_k * thin * 0.5;
}

void light() { float sun_att = SUN_ATT(wpos);
	float z = max(water_y - wpos.y, 0.0); vec3 corr = w_sun_at(z); corr *= level_(corr, w_sun_at(calm_z));
	float px = (PROJECTION_MATRIX[3][3] > 0.5 ? 1.0 : length(wpos - INV_VIEW_MATRIX[3].xyz)) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float caus = caustic_sun_seen(SUN_SCREEN(wpos), wpos, z, water_sun_w, px, TIME, caustic_strength); caus = min(caus, 1.25);      // (a leaf is a few pixels: the net's bright lines made single ones flash white)
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = 1.0; }
	vec3 fr = vec3(1.0); if (water_fill_ao > 0.5) fr = v_fr;
	float nl = dot(NORMAL, LIGHT), nv = dot(NORMAL, VIEW); vec3 lit_ = sun_att * LIGHT_COLOR / PI * corr * caus / fr * mix(open_, 1.0, 0.35) * (1.0 - far_shade * far_ * (0.5 + 0.5 * own));
	float same = smoothstep(-0.12, 0.12, nl * nv), w = clamp((abs(nl) + 0.3) / 1.3, 0.0, 1.0);
	DIFFUSE_LIGHT += lit_ * w * same;
	float roof = 1.0 + roof_k * smoothstep(5.0, 0.5, z);
	float at_sun = pow(clamp(dot(-VIEW, LIGHT) * 0.5 + 0.5, 0.0, 1.0), 6.0);         // looked at against the sun a leaf burns
	DIFFUSE_LIGHT += lit_ * fr * w * (1.0 - same) * BACKLIGHT * (1.0 + 2.4 * at_sun) * roof / max(ALBEDO, vec3(1e-3));
	DIFFUSE_LIGHT += lit_ * fr * sheen * pow(1.0 - abs(nv), 3.0) / max(ALBEDO, vec3(0.05)) * 0.5;
	vec3 H = normalize(VIEW + LIGHT); float nh = abs(dot(NORMAL, H)); SPECULAR_LIGHT += lit_ * fr * same * SPECULAR_AMOUNT * gloss * pow(nh, 12.0) * abs(nl);
}
