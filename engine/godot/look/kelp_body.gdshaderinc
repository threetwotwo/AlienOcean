// The body of look/kelp.gdshader and look/kelp_near.gdshader (NEAR: a leaf she can touch, its edge cut to its teeth).
#ifdef NEAR
#define EDGE 1.0
#else
#define EDGE 0.9
#endif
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
uniform float leaf_len = 1.55;        // m
uniform float leaf_wide = 0.185;
uniform float stem_r = 0.011;
uniform float bulb_r = 0.031;
uniform float bulb_len = 0.25;
uniform sampler2D leaf_skin : filter_linear_mipmap_anisotropic, repeat_disable;      // four grown leaves (tools/kelp/grow_leaf.py): lean, thickness, edge
uniform float ruffle = 0.030;         // m: how far the edges wave
uniform float thin_from = 14.0; uniform float thin_to = 46.0; uniform float thin_min = 0.3;    // the share of leaves left far off, each wider
uniform vec4 body_a[BODIES]; uniform vec4 body_b[BODIES]; uniform int bodies = 0; uniform vec4 body_bound = vec4(0.0, -1e6, 0.0, 0.0);
uniform vec3 col_leaf : source_color = vec3(0.235, 0.235, 0.028);
uniform vec3 col_young : source_color = vec3(0.50, 0.50, 0.055);
uniform vec3 col_old : source_color = vec3(0.26, 0.185, 0.030);
uniform vec3 col_stem : source_color = vec3(0.25, 0.225, 0.042);
uniform vec3 col_through : source_color = vec3(0.94, 0.85, 0.045);
uniform float through_k = 1.1;    // what a wet blade lets through, x its own colour: a fifth or so of the light
uniform float shade_k = 1.9;          // the same for the light of the whole water: leaves in shade stay olive, not slate
uniform float far_shade = 0.65;        // what a plant's own leaves take of the sun, for one so far off that its shadow map is a blur or none
uniform float roof_k = 0.15;           // ART: the canopy seen from below glows gold, as in every photo of one; the haze of our water would pale it
uniform float low_min = 0.12;          // the share of leaves left where a stem has lost most
uniform float sheen = 0.02;
uniform float glow_through = 0.30;
uniform float leak = 0.22;            // what comes down through the leaves over a leaf: they are thin, their shade is gold, not dark
uniform float wet = 0.6;             // the bright water overhead in its wet skin, on every ridge that looks up
uniform float gloss = 0.10;          // the mirror in it: more, and every leaf seen flat wears the pale sky
uniform float calm = 0.75;            // ART: how far the sun is held level from the ground (calm_z) to the canopy. True light is four times stronger up there and the film turns gold to cream
uniform float calm_z = 13.0;
uniform float ridge = 1.7;           // how strongly the wrinkles turn the light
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
// half a leaf's width, of its widest: opens out of its bulb, widest a third of the way out, then runs to a point
float leaf_shape(float v) { float a = clamp(v / 0.34, 0.0, 1.0); a = a * (2.0 - a); return mix(0.17, 1.0, a * a * (1.6 - 0.6 * a)) * pow(max(1.0 - pow(max(v - 0.10, 0.0) / 0.9, 2.3), 0.0), 0.8); }
// a bulb, of its widest: a stalk that swells to a pear and draws in again where the leaf begins
float bulb_shape(float y) { float x = clamp((y - 0.14) / 0.90, 0.0, 1.0); return mix(0.22, 0.44, x) + 0.66 * pow(max(sin(PI * pow(x, 1.3)), 0.0), 1.25) + 0.22 * smoothstep(0.10, 0.0, y); }
// what a body asks of the piece of leaf from p to q: which way (unit), how far, where on it (0..1), how near
void clear_of(int i, vec3 p, vec3 q, float room, out vec3 dir, out float push, out float f, out float close_) {
	vec3 a = body_a[i].xyz, ba = body_b[i].xyz - a, pq = q - p; float lb = max(dot(ba, ba), 1e-8), lp = max(dot(pq, pq), 1e-8), k = 0.5; f = 0.5;
	for (int j = 0; j < 3; j++) { k = clamp(dot(p + pq * f - a, ba) / lb, 0.0, 1.0); f = clamp(dot(a + ba * k - p, pq) / lp, 0.0, 1.0); }
	vec3 w = p + pq * f - a - ba * k; float l = length(w), R = mix(body_a[i].w, body_b[i].w, k) + room; dir = w / max(l, 1e-4); push = max(R - l, 0.0); close_ = 1.0 - smoothstep(R, R + 0.25, l);
	const float SOFT = 0.12; if (l < R + SOFT) push = R + SOFT * pow(l / (R + SOFT), 3.0) - l; push = max(push, 0.0);
}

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
		float low = 1.0 - smoothstep(9.0, 3.0, water_y - p.y), patch_ = 0.5 + 0.5 * sin(s * (0.55 + 0.3 * fract(ph * 7.3)) + ph * 11.0), there = mix(1.0, mix(low_min, 0.75, patch_ * patch_), low * st.w);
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
		float len = leaf_len * size * mix(0.35, 1.0, slim) * (0.8 + 0.4 * h11(own * 43.0)), bl = bulb_len * mix(0.5, 1.0, sqrt(size)); vec3 flow_ = clamp(lean, vec3(-1.2), vec3(1.2)); float run = length(flow_);
		vec3 comb_ = flow_ / (run + 0.05), d0 = normalize(out_ * 0.45 + T * 0.5 + comb_ * 0.65), d1 = normalize(out_ * 0.17 + comb_ * (0.95 + 1.6 * min(run, 1.0)) + vec3(0.0, -0.80 + 0.5 * h11(own * 17.0), 0.0) + T * 0.1 + side * (h11(own * 37.0) - 0.5) * 0.35);      // however weak the water, all leaves of a stem trail the same way: combed, as in every photo
		// she and the fish: a leaf goes round a body as one leaf. Its middle line is asked where it is too near; from there on the whole leaf moves over, and it lies its flat side to her
		bool touched = bodies > 0 && distance(p, body_bound.xyz) < body_bound.w + len + bl + 0.4; float amp = 0.22 + 0.34 * min(run, 1.0); vec3 D[5]; for (int j = 0; j < 5; j++) D[j] = vec3(0.0); vec3 flat_ = vec3(0.0);
		if (touched) {
			for (int i = 0; i < bodies; i++) { vec3 dir; float push, f, cl; clear_of(i, p + d0 * bl * 0.5, p + d0 * bl, 0.05, dir, push, f, cl); if (push > 0.0) d0 = normalize(d0 * bl + dir * push); }
			vec3 P[5]; P[0] = p + d0 * bl; for (int j = 0; j < 4; j++) P[j + 1] = P[j] + leaf_dir((float(j) + 0.5) * 0.25, d0, d1, side, t, own, amp) * len * 0.25;
			for (int i = 0; i < bodies; i++) { if (distance(P[0], 0.5 * (body_a[i].xyz + body_b[i].xyz)) > len + 0.5 * distance(body_a[i].xyz, body_b[i].xyz) + body_a[i].w + 0.3) continue;
				for (int j = 0; j < 4; j++) { vec3 dir; float push, f, cl; clear_of(i, P[j] + D[j], P[j + 1] + D[j + 1], 0.035, dir, push, f, cl); float at = (float(j) + f) * 0.25; flat_ += dir * cl * exp(-(UV.y - at) * (UV.y - at) * 14.0);
					if (push > 0.0) for (int k = 1; k < 5; k++) D[k] += dir * push * (k > j ? 1.0 : float(k) / float(j)); } }
		}
		vec3 base = p;
		if (!leaf) {
			float y = UV.y, r = max(bulb_r * sqrt(size) * bulb_shape(y), 0.35 * px) * (COLOR.g > 0.0 ? 1.0 : 0.0), slope = (bulb_shape(y + 0.03) - bulb_shape(y - 0.03)) / 0.06 * bulb_r * sqrt(size) / bl; vec3 b1 = normalize(side - d0 * dot(side, d0) + T * 1e-3), b2 = cross(d0, b1); vec3 rd = b1 * cos(COLOR.b * TAU) + b2 * sin(COLOR.b * TAU);
			n = normalize(rd - d0 * slope); wp = base + d0 * (y * bl) + rd * r * smoothstep(0.0, 0.4, slim); acr = rd; lng = d0; luv = vec2(COLOR.b, y);
		} else {
			float v = UV.y; vec3 c = v * len * (0.173927 * (leaf_dir(v * 0.069432, d0, d1, side, t, own, amp) + leaf_dir(v * 0.930568, d0, d1, side, t, own, amp)) + 0.326073 * (leaf_dir(v * 0.330009, d0, d1, side, t, own, amp) + leaf_dir(v * 0.669991, d0, d1, side, t, own, amp)));
			vec3 d = leaf_dir(v, d0, d1, side, t, own, amp);
			if (touched) { float x = v * 4.0; int j = min(int(x), 3); float f = x - float(j); vec3 b_ = D[j], c_ = D[j + 1], m0 = 0.5 * (c_ - D[max(j - 1, 0)]), m1 = 0.5 * (D[min(j + 2, 4)] - b_), k2 = 3.0 * (c_ - b_) - 2.0 * m0 - m1, k3 = m0 + m1 - 2.0 * (c_ - b_); c += b_ + f * (m0 + f * (k2 + f * k3)); d = normalize(d + (m0 + f * (2.0 * k2 + 3.0 * f * k3)) * 4.0 / len); }
			vec3 a0 = normalize(side - d * dot(side, d) + T * 1e-3), nn = cross(a0, d); float tw = (h11(own * 53.0) - 0.5) * 1.3 + (h11(own * 29.0) - 0.5) * 1.6 * v + 0.22 * sin(t * 0.8 + own * 50.0) * v;
			vec3 ac = a0 * cos(tw) + nn * sin(tw); if (touched) { float fl = length(flat_); if (fl > 1e-3) { vec3 q = flat_ / fl; ac = normalize(ac - q * dot(ac, q) * min(fl, 0.95)); ac = normalize(ac - d * dot(ac, d)); } } nn = cross(ac, d);
			float hw = 0.5 * leaf_wide * mix(0.6, 1.0, size) * leaf_shape(v) * inversesqrt(keep) * slim * (0.85 + 0.3 * h11(own * 7.7)) * (0.75 + 0.55 * h11(own * 3.3));
			if (!ortho) hw *= mix(0.12, 1.0, smoothstep(0.3, 0.75, distance(base + d0 * bl + c, CAMERA_POSITION_WORLD)));      // a leaf right before the lens would be a wall: it goes thin there
			// its own form: a shallow trough, and edges that grew longer than its middle and so wave, each to its own beat
			float u = UV.x, cup = (0.10 + 0.45 * h11(own * 77.0)) * (h11(own * 19.0) > 0.3 ? 1.0 : -1.0) * hw, kw = (u < 0.0 ? 23.0 : 27.0) * (0.8 + 0.45 * h11(own * 31.0 + sign(u))), ph_ = own * 60.0 + (u < 0.0 ? 2.1 : 0.0) + 3.0 * sin(v * 5.0 + own * 20.0) - t * 0.5, env = ruffle * min(size, 1.3) * smoothstep(0.04, 0.3, v) * smoothstep(1.02, 0.75, v) * (0.6 + 0.8 * h11(own * 67.0)) * (1.0 - 0.7 * far_) * slim, u2 = u * u;
			float lift = cup * (u2 - 0.35) + env * u2 * sin(v * kw + ph_), du = 2.0 * u * (cup + env * sin(v * kw + ph_)), dv = env * u2 * (kw + 15.0 * cos(v * 5.0 + own * 20.0)) * cos(v * kw + ph_);
			wp = base + d0 * bl * 0.96 + c + ac * u * hw + nn * lift; n = normalize(nn - ac * du / max(hw, 0.004) - d * dv / len);
			vec3 vd = ortho ? vec3(0.0, -1.0, 0.0) : normalize(wp - CAMERA_POSITION_WORLD), sp = cross(d, vd); float sl = length(sp); if (sl > 1e-3) { sp /= sl; float pr = dot(ac, sp) * hw, need = max(0.45 * px * min(leaf_shape(v) * 3.0, 1.0) * slim, 0.12 * hw * far_); wp += sp * (sign(pr + 1e-6) * max(need - abs(pr), 0.0)) * UV.x; }
			acr = normalize(ac + nn * du / max(hw, 0.004)); lng = normalize(d + nn * dv / len); luv = vec2(UV.x * hw, v * len);
		}
	}
	if (gone && !stalk) wp = p;
	wp.y = min(wp.y, water_y - 0.12);
	wpos = wp; nrm = n;
	VERTEX = wp; NORMAL = n;
	PORT_VIEW(wpos);
}

float level_(vec3 now, vec3 low) { const vec3 W = vec3(0.2126, 0.7152, 0.0722); return pow(max(dot(now, W) / max(dot(low, W), 1e-9), 1.0), -calm); }

void fragment() {
	vec3 n = normalize(nrm); bool leaf = part > 0.75; float hill = 0.5, rim = 0.0;
	if (leaf) {      // its skin: ridges, grooves, the toothed edge
		float kind = floor(own * 3.999), turn = fract(own * 9.7) > 0.5 ? 1.0 : -1.0; vec4 k = texture(leaf_skin, vec2((kind + 0.5 + 0.496 * edge * turn * EDGE) * 0.25, along));
#ifdef NEAR
		if (k.a < 0.5) discard;
#endif
		vec2 g = (k.rg - 0.5) * 2.5 * ridge; n = normalize(n + normalize(acr) * g.x * turn + normalize(lng) * g.y); hill = k.b; rim = smoothstep(0.62, 0.95, abs(edge));
	} else { float s = sin(luv.x * TAU * 5.0 + along * 9.0 + sin(along * 31.0) * 0.8) * (1.0 - smoothstep(0.004, 0.02, length(fwidth(wpos)))); n = normalize(n + cross(n, normalize(lng)) * s * 0.08); hill = 0.5 + 0.2 * s; }
	float faced_ = n.y * (leaf && dot(n, CAMERA_POSITION_WORLD - wpos) < 0.0 ? -1.0 : 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float tone = h11(own * 13.0) - 0.5, old = smoothstep(0.62, 1.0, h11(own * 23.0)) * (1.0 - young);
	vec3 c = leaf ? mix(mix(col_leaf, col_old, 0.7 * old), col_young, max(max(0.7 * young, 0.55 * smoothstep(0.30, 0.0, along)), 0.20 * rim)) : col_stem; if (part > 0.25 && !leaf) c = mix(col_stem, col_young, 0.6);
	c *= 1.0 + tone * vec3(0.34, -0.10, 0.10);      // from olive green to amber brown, leaf by leaf
	 if (leaf) c *= mix(mix(0.80, 1.14, hill), 1.0, far_);
	float deep_ = leaf ? mix(0.42, 1.0, smoothstep(0.0, 0.55, along)) * (0.72 + 0.56 * h11(own * 5.3)) : (part > 0.25 ? 0.7 : 0.6); deep_ = mix(deep_, 1.0, young);      // a plant is dark inside, where its own leaves stand close, and bright at their ends
	ALBEDO = c; ROUGHNESS = leaf ? 0.52 : 0.4; SPECULAR = gloss;
	AO = own_shade(mix(0.55, 1.0, open_)) * deep_; AO_LIGHT_AFFECT = 0.0;
	float z = max(water_y - wpos.y, 0.0);
	if (water_fill_ao > 0.5) { { const vec3 Y = vec3(0.2126, 0.7152, 0.0722); vec3 all_ = max(w_ratio_at(z, 0.8), vec3(1e-5)); v_fr = all_ * clamp(dot(w_fill_here(wpos, vec3(0.447, 0.775, 0.447), z, 0.8), Y) / dot(all_, Y), 0.02, 1.5); }      // (how dark a rock makes it here, not its hue: right under the surface the grid's points hold almost only red, and leaves there turned red)
		ALBEDO *= v_fr; } else { EMISSION = ALBEDO * AO * w_fill_at(z, 0.8); AO = 0.0; }
	vec3 back = w_fill_at(z, 0.5); float lv = level_(back, w_fill_at(calm_z, 0.5)); back *= lv; AO *= lv; if (water_fill_ao > 0.5) back *= v_fr / max(w_ratio_at(z, 0.8), vec3(1e-5));
	float thin = leaf ? mix(0.75, 1.0, smoothstep(0.05, 0.4, along)) * mix(mix(1.35, 0.72, hill), 1.0, far_) * (1.0 + 0.25 * rim) : (part > 0.25 ? 0.75 : 0.7);
	EMISSION += c * col_through * shade_k * deep_ * back * thin * mix(0.6, 1.0, open_) * mix(0.42, 1.25, smoothstep(-0.9, 0.9, faced_));      // the water's own light comes from above: a side turned down is darker, and a leaf or a bulb is seen to be round
	float behind = smoothstep(-0.15, 0.9, normalize(wpos - CAMERA_POSITION_WORLD).y);      // what is behind a leaf shines through it: toward the surface the bright water, toward the ground little
	EMISSION += col_through * mix(vec3(1.0), c / max(max(c.r, c.g), 1e-3), 0.6) * back * thin * behind * deep_ * glow_through * mix(0.4, 1.0, open_);
	{ vec3 V = normalize(CAMERA_POSITION_WORLD - wpos), m = faced_ * n.y < 0.0 ? -n : n; float up_ = smoothstep(0.1, 0.95, reflect(-V, m).y), fres = 0.05 + 0.95 * pow(1.0 - abs(dot(V, m)), 4.0); EMISSION += back * mix(vec3(0.6), c / max(max(c.r, c.g), 1e-3), 0.55) * up_ * fres * wet * (1.0 - far_) * mix(0.5, 1.0, open_); }
	BACKLIGHT = col_through * vec3(1.04, 0.90, 0.9) * mix(vec3(1.0), c / max(max(c.r, c.g), 1e-3), 0.5) * through_k * thin * 0.5;
}

void light() { float sun_att = SUN_ATT(wpos); if (LIGHT_IS_DIRECTIONAL) sun_att = mix(leak, 1.0, sun_att);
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
	vec3 H = normalize(VIEW + LIGHT); float nh = abs(dot(NORMAL, H)); SPECULAR_LIGHT += lit_ * fr * same * SPECULAR_AMOUNT * gloss * (pow(nh, 14.0) + 1.5 * pow(nh, 60.0) * (1.0 - far_)) * abs(nl);
}
