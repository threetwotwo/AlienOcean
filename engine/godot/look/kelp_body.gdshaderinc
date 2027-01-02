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
#define LEAVES 9
uniform sampler2D pose_now : filter_nearest, repeat_disable;
uniform sampler2D pose_was : filter_nearest, repeat_disable;
uniform sampler2D leaf_now : filter_nearest, repeat_disable;      // the leaves near her, moved one by one (look/kelp_leaf.glsl): a row a leaf, 6 points of its middle line from its foot, then which way each is pressed flat
uniform sampler2D leaf_was : filter_nearest, repeat_disable;
uniform sampler2D slots : filter_nearest, repeat_disable;       // a texel a stretch of stem (across: which stretch, down: which stem): its place among the moved ones, how much it is one of them
uniform sampler2D stems : filter_nearest, repeat_disable;       // a texel a stem: length, own phase, leaf size, age 0..1
uniform float seg_m = 3.0;
uniform float clock = 0.0;            // game time, wrapped (s)
uniform float leaf_wide = 0.31;
uniform float stem_r = 0.009;
uniform float wet_shine = 3.0;
uniform float wet_glow = 1.0;      // 0: a near leaf as on 1 Jan; 1: light comes through it unevenly and its skin is wet
uniform float bulb_r = 0.046;
uniform sampler2D leaf_skin : filter_linear_mipmap_anisotropic, repeat_disable;      // four grown leaves (tools/kelp/grow_leaf.py): lean, thickness, edge
uniform float ruffle = 0.045;         // m: how far the edges wave
uniform float thin_from = 14.0; uniform float thin_to = 46.0; uniform float thin_min = 0.3;    // the share of leaves left far off, each wider
uniform vec3 col_leaf : source_color = vec3(0.200, 0.205, 0.026);
uniform vec3 col_young : source_color = vec3(0.50, 0.50, 0.055);
uniform vec3 col_old : source_color = vec3(0.26, 0.185, 0.030);
uniform vec3 col_stem : source_color = vec3(0.18, 0.13, 0.030);
uniform float through_k = 5.2;    // what a wet blade lets through, x its own colour: a fifth or so of the light
uniform float inside_k = 1.0;         // how dark a plant is inside, where its leaves begin (0..1)
uniform float shade_k = 2.3;          // the same for the light of the whole water: leaves in shade stay olive, not slate
uniform float far_shade = 0.65;        // what a plant's own leaves take of the sun, for one so far off that its shadow map is a blur or none
uniform float roof_k = 1.6;            // ART: the canopy seen from below glows gold, as in every photo of one; the haze of our water would pale it
uniform float sheen = 0.02;
uniform float glow_through = 1.3;
uniform float sunward = 2.2;         // murky water is brightest towards the sun: a leaf that hangs before that bright water glows, in the shade of others too
uniform float face_k = 0.62;            // how much of the sun the skin itself sends back: kelp is a dark thing, what is bright in it is light that has come through
uniform vec3 drinks = vec3(0.26, 0.46, 5.0);      // what a millimetre or so of kelp takes out of the light that goes through it: blue at once, green slowly, red hardly. So a thin place glows yellow, a thick one amber, two leaves deep brown
uniform float soft_skin = 0.6;          // how much of the skin's fine lean the light inside forgets: it has spread by the time it comes out
uniform float floor_far = 0.0;         // how far a leaf more than 4.5 m off keeps the same least light as a near one (0 = it may go black in deep shade; 1 = all of it: water open all round, kelp as single pillars)
uniform float leak = 0.13;            // what comes down through the leaves over a leaf: they are thin, their shade is gold, not dark
uniform float wet = 0.35;             // the bright water overhead in its wet skin, on every ridge that looks up
uniform float gloss = 0.12;          // the mirror in it: more, and every leaf seen flat wears the pale sky
uniform float calm = 0.40;            // ART: how far the sun is held level from the ground (calm_z) to the canopy. True light is four times stronger up there and the film turns gold to cream
uniform float calm_z = 13.0;
uniform float keep_gold = 0.85;       // ART: the share of the water's colour the eye takes back out of the light on kelp. True light deep in green water makes gold leaves lettuce green; every photo of kelp keeps them amber
uniform float ridge = 1.35;           // how strongly the wrinkles turn the light
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;

varying vec3 wpos; varying vec3 nrm; varying vec3 acr; varying vec3 lng;
varying vec2 luv;       // on the leaf, metres: across, along
varying float gilt;     // 1: the one pale plant with gold edges that marks a short cut (its age in the record is over 1.5)
varying float near_;    // a bulb's own way to the lens: it thins away whole, else it stands there cut open
varying float part;     // 0 stem, .5 bulb, 1 leaf
varying float edge;     // -1..1 across
varying float along;    // 0..1
varying float own; varying float young; varying float open_; varying float far_;
varying vec3 v_fr; varying vec3 v_soft; varying vec3 v_pass;     // what the light inside sees: a smoothed skin, the colour that comes through

#include "res://look/kelp_form.gdshaderinc"
vec4 at_(int i, int row, bool was) { ivec2 q = ivec2(clamp(i, 0, K - 1), row); return was ? texelFetch(pose_was, q, 0) : texelFetch(pose_now, q, 0); }
// the stem at u (0 foot .. 1 tip): a Catmull-Rom curve through its points
void stem_at(int id, float u, bool was, out vec3 p, out vec3 t, out vec3 lean, out float held) {
	float x = clamp(u, 0.0, 1.0) * float(K - 1); int i = min(int(x), K - 2); float f = x - float(i); int r = 2 * id;
	vec4 b4 = at_(i, r, was), c4 = at_(i + 1, r, was); vec3 b = b4.xyz, c = c4.xyz, a = i > 0 ? at_(i - 1, r, was).xyz : 2.0 * b - c, d = i < K - 2 ? at_(i + 2, r, was).xyz : 2.0 * c - b;
	vec3 m0 = 0.5 * (c - a), m1 = 0.5 * (d - b), k2 = 3.0 * (c - b) - 2.0 * m0 - m1, k3 = m0 + m1 - 2.0 * (c - b);
	p = b + f * (m0 + f * (k2 + f * k3)); t = normalize(m0 + f * (2.0 * k2 + 3.0 * f * k3) + vec3(0.0, 1e-5, 0.0)); held = mix(b4.w, c4.w, f);
	lean = mix(at_(i, r + 1, was).xyz, at_(i + 1, r + 1, was).xyz, f);
}
vec3 leaf_at(int row, int i, bool was) { ivec2 q = ivec2(i, row); return was ? texelFetch(leaf_was, q, 0).xyz : texelFetch(leaf_now, q, 0).xyz; }
// half a leaf's width, of its widest: opens out of its bulb, widest a third of the way out, then runs to a point
float leaf_shape(float v) { float a = clamp(v / 0.34, 0.0, 1.0); a = a * (2.0 - a); return mix(0.17, 1.0, a * a * (1.6 - 0.6 * a)) * pow(max(1.0 - pow(max(v - 0.10, 0.0) / 0.9, mix(2.2, 5.0, h11(own * 83.0))), 0.0), 0.8); }      // (some end in a long point, most are straps whose tip the water has worn blunt)
// a bulb, of its widest: a stalk that swells to a pear and draws in again where the leaf begins
float bulb_shape(float y) { float x = clamp((y - 0.14) / 0.90, 0.0, 1.0); return (mix(0.22, 0.44, x) + 0.66 * pow(max(sin(PI * pow(x, 1.3)), 0.0), 1.25) + 0.10 * smoothstep(0.16, 0.06, y)) * sqrt(clamp(y / 0.07, 0.0, 1.0)) * sqrt(max(1.0 - pow(clamp((y - 0.80) / 0.22, 0.0, 1.0), 2.0), 0.0)); }      // (closed at both ends, its foot inside the stem it grows out of: close by one looked into an open tube)
void vertex() {
	near_ = 1.0; gilt = 0.0;
	int id = int(INSTANCE_CUSTOM.x + 0.5); vec4 st = texelFetch(stems, ivec2(id % 1024, id / 1024), 0); float L = st.x, ph = st.y;
	bool ortho = PROJECTION_MATRIX[3][3] > 0.5; float ago = sway_ago(TIME); bool was = ago < -1e-6; float t = clock + ago;
	float s = INSTANCE_CUSTOM.y + UV2.x * seg_m; own = kelp_own(UV2.y, ph, floor(INSTANCE_CUSTOM.y / seg_m + 0.5)); part = COLOR.r; edge = UV.x; along = UV.y; open_ = INSTANCE_CUSTOM.w;
	gilt = step(1.5, st.w);
	vec3 p, T, lean; float held; bool leaf = part > 0.75, stalk = part < 0.25; if (stalk) s = INSTANCE_CUSTOM.y + UV.y * seg_m;
	if (stalk) { s = min(s, L); gilt *= smoothstep(0.2, 1.1, s); }      // (dark and slim where it leaves the roots, like every other)
	stem_at(id, s / L, was, p, T, lean, held); kelp_twine(s, ph, p, T);
	float dist = ortho ? 0.0 : distance(p, CAMERA_POSITION_WORLD), px = dist * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), under = water_y - p.y; far_ = smoothstep(6.0, 22.0, dist); young = kelp_young(s, L);
	vec3 wp = p, n = T; acr = T; lng = T; luv = vec2(0.0); bool gone = false;
	if (stalk) {
		vec3 h = normalize(cross(T, normalize(vec3(cos(ph), 0.12, sin(ph))))), hb = cross(T, h); float r = max(stem_r * (0.65 + 0.75 * h11(ph * 9.1)) * (1.0 + 0.6 * gilt) * mix(1.25, 0.45, s / L) * mix(0.25, 1.0, smoothstep(0.0, 0.5, L - s)), 0.55 * px); n = h * cos(COLOR.b * TAU) + hb * sin(COLOR.b * TAU); wp = p + n * r; acr = n;
	} else {
		float top_ = smoothstep(3.5, 1.0, under), keep = mix(1.0, thin_min, smoothstep(thin_from, thin_to, dist) * (1.0 - 0.75 * top_)), has = COLOR.a, left = clamp(6.0 - 5.0 * own * has / min(keep, has), 0.0, 1.0); keep = min(keep, has);
		KelpLeaf q = kelp_leaf(T, lean, s, st, UV2.x, own, INSTANCE_CUSTOM.y, under, left); float slim = q.slim, size = q.size, len = q.len, bl = q.bl, amp = q.amp; vec3 d0 = q.d0, d1 = q.d1, side = q.side; gone = slim < 1e-3;
		if (!gone) {
			float moved = 0.0; int row = 0;
			vec2 sl_ = texelFetch(slots, ivec2(int(INSTANCE_CUSTOM.y / seg_m + 0.5), id), 0).rg; moved = sl_.y; row = int(sl_.x + 0.5) * LEAVES + int(UV2.x * float(LEAVES)); vec3 foot = d0 * bl; if (moved > 0.0) foot = mix(foot, leaf_at(row, 0, was), moved); d0 = normalize(foot + vec3(0.0, 1e-6, 0.0)); bl = length(foot);
			if (!leaf) {
				float y = UV.y, r = max(bulb_r * sqrt(size) * bulb_shape(y), 0.35 * px) * (COLOR.g > 0.0 ? 1.0 : 0.0), slope = (bulb_shape(y + 0.03) - bulb_shape(y - 0.03)) / 0.06 * bulb_r * sqrt(size) / bl; vec3 b1 = normalize(side - d0 * dot(side, d0) + T * 1e-3), b2 = cross(d0, b1); vec3 rd = b1 * cos(COLOR.b * TAU) + b2 * sin(COLOR.b * TAU);
				n = normalize(rd - d0 * slope); wp = p + d0 * (y * bl) + rd * r * smoothstep(0.0, 0.4, slim); acr = rd; lng = d0; luv = vec2(COLOR.b, y); near_ = distance(p + d0 * (0.6 * bl), CAMERA_POSITION_WORLD) - 0.10;
			} else {
				float v = UV.y; vec3 c = vec3(0.0), d = vec3(0.0), flat_ = vec3(0.0);
				if (moved < 1.0) { vec3 e0 = q.d0;
					c = v * len * (0.173927 * (leaf_dir(v * 0.069432, e0, d1, side, t, own, amp) + leaf_dir(v * 0.930568, e0, d1, side, t, own, amp)) + 0.326073 * (leaf_dir(v * 0.330009, e0, d1, side, t, own, amp) + leaf_dir(v * 0.669991, e0, d1, side, t, own, amp))); d = leaf_dir(v, e0, d1, side, t, own, amp); }
				if (moved > 0.0) {      // through the points its own movement put there
					float x = v * 5.0; int j = min(int(x), 4); float f = x - float(j); vec3 o = leaf_at(row, 0, was), b_ = leaf_at(row, j, was) - o, c_ = leaf_at(row, j + 1, was) - o, a_ = j > 0 ? leaf_at(row, j - 1, was) - o : b_ - o * (len * 0.2 / max(length(o), 1e-3)), e_ = j < 4 ? leaf_at(row, j + 2, was) - o : 2.0 * c_ - b_;
					vec3 m0 = 0.5 * (c_ - a_), m1 = 0.5 * (e_ - b_), k2 = 3.0 * (c_ - b_) - 2.0 * m0 - m1, k3 = m0 + m1 - 2.0 * (c_ - b_); c = mix(c, b_ + f * (m0 + f * (k2 + f * k3)), moved); d = mix(d, normalize(m0 + f * (2.0 * k2 + 3.0 * f * k3)), moved); d = normalize(d + vec3(0.0, 1e-5, 0.0));
					flat_ = mix(leaf_at(row, 6 + j, was), leaf_at(row, 7 + j, was), f) * moved;
				}
				// the flat of the leaf, carried from its foot round every bend: taken anew from one fixed side it flipped where the leaf turned that way, a hard fold like card
				vec3 a0 = normalize(side - d0 * dot(side, d0) + T * 1e-3); a0 = normalize(a0 - (d0 + d) * dot(a0, d) / max(1.0 + dot(d0, d), 0.08)); a0 = normalize(a0 - d * dot(a0, d)); vec3 nn = cross(a0, d); float tw = (h11(own * 53.0) - 0.5) * 1.3 + (h11(own * 29.0) - 0.5) * 1.6 * v + 0.22 * sin(t * 0.8 + own * 50.0) * v;
				vec3 ac = a0 * cos(tw) + nn * sin(tw); float fl = length(flat_); if (fl > 1e-3) { vec3 g = flat_ / fl; ac = normalize(ac - g * dot(ac, g) * min(fl, 0.95)); ac = normalize(ac - d * dot(ac, d)); } nn = cross(ac, d);
				float hw = 0.5 * leaf_wide * mix(0.6, 1.0, size) * leaf_shape(v) * inversesqrt(keep) * slim * (0.85 + 0.3 * h11(own * 7.7)) * (0.55 + 0.80 * h11(own * 3.3)) * (1.12 - 0.34 * h11(own * 43.0));
				if (!ortho) hw *= mix(0.12, 1.0, smoothstep(0.3, 0.75, distance(p + d0 * bl + c, CAMERA_POSITION_WORLD)));      // a leaf right before the lens would be a wall: it goes thin there
				// (COLOR.g of a leaf: how much of its edge's wave this mesh has points for: a wave on too few points is a zigzag, and leaves a few metres off looked like crumpled paper)
				// its own form: a shallow trough, and edges that grew longer than its middle and so wave, each to its own beat
				float u = UV.x, cup = (0.10 + 0.45 * h11(own * 77.0)) * (h11(own * 19.0) > 0.3 ? 1.0 : -1.0) * hw, kw = (u < 0.0 ? 23.0 : 27.0) * (0.8 + 0.45 * h11(own * 31.0 + sign(u))), ph_ = own * 60.0 + (u < 0.0 ? 2.1 : 0.0) + 3.0 * sin(v * 5.0 + own * 20.0) - t * 0.5, env = ruffle * min(size, 1.3) * smoothstep(0.04, 0.3, v) * smoothstep(1.02, 0.75, v) * (0.6 + 0.8 * h11(own * 67.0)) * (1.0 - 0.7 * far_) * slim * COLOR.g, u2 = u * u;
				float lift = cup * (u2 - 0.35) + env * u2 * sin(v * kw + ph_), du = 2.0 * u * (cup + env * sin(v * kw + ph_)), dv = env * u2 * (kw + 15.0 * cos(v * 5.0 + own * 20.0)) * cos(v * kw + ph_);
				wp = p + d0 * bl * 0.96 + c + ac * u * hw + nn * lift; n = normalize(nn - ac * du / max(hw, 0.004) - d * dv / len);
				vec3 vd = ortho ? vec3(0.0, -1.0, 0.0) : normalize(wp - CAMERA_POSITION_WORLD), sp = cross(d, vd); float sl = length(sp); if (sl > 1e-3) { sp /= sl; float pr = dot(ac, sp) * hw, need = max(0.45 * px * min(leaf_shape(v) * 3.0, 1.0) * slim, 0.12 * hw * far_); wp += sp * (sign(pr + 1e-6) * max(need - abs(pr), 0.0)) * UV.x; }
				acr = normalize(ac + nn * du / max(hw, 0.004)); lng = normalize(d + nn * dv / len); luv = vec2(UV.x * hw, v * len);
			}
		}
	}
	if (gone && !stalk) wp = p;
	wp.y = min(wp.y, water_y - 0.12);
	wpos = wp; nrm = n;
	VERTEX = wp; NORMAL = n;
	PORT_VIEW(wpos);
}

vec3 gold_(vec3 l) { return mix(l, vec3(dot(l, vec3(0.2126, 0.7152, 0.0722))), keep_gold); }
float level_(vec3 now, vec3 low) { const vec3 W = vec3(0.2126, 0.7152, 0.0722); return pow(max(dot(now, W) / max(dot(low, W), 1e-9), 1.0), -calm); }

uniform sampler2D leaf_in : filter_linear_mipmap_anisotropic, repeat_disable;      // what lies in a near leaf: how high its skin stands, its pigment, the crust on it
uniform vec3 col_crust : source_color = vec3(0.50, 0.55, 0.42);
float soft_(vec2 p) { vec2 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); vec2 a = mod(i, 61.0), b = mod(i + 1.0, 61.0); return mix(mix(h11(a.x + a.y * 67.0), h11(b.x + a.y * 67.0), f.x), mix(h11(a.x + b.y * 67.0), h11(b.x + b.y * 67.0), f.x), f.y); }
void fragment() {
#ifdef NEAR
	{ float to_lens = part > 0.25 && part < 0.75 ? near_ : length(VERTEX); if (to_lens < 0.24 && fract(52.9829189 * fract(dot(FRAGCOORD.xy + 5.588238 * floor(mod(TIME * 60.0, 8.0)), vec2(0.06711056, 0.00583715)))) > smoothstep(0.10, 0.24, to_lens)) discard; }      // what all but touches the lens thins away: a leaf there is a flat yellow slab over half the picture
#endif
	float high = 0.5, pigment = 0.5, crust = 0.0, lip = 0.0;
	vec3 n = normalize(nrm); bool leaf = part > 0.75; float hill = 0.5, rim = 0.0;
	if (leaf) {      // its skin: ridges, grooves, the toothed edge
		float kind = floor(own * 3.999), turn = fract(own * 9.7) > 0.5 ? 1.0 : -1.0; vec4 k = texture(leaf_skin, vec2((kind + 0.5 + 0.496 * edge * turn * EDGE) * 0.25, along));
#ifdef NEAR
		if (k.a < 0.5) discard;
#endif
		vec3 in_ = texture(leaf_in, vec2((kind + 0.5 + 0.496 * edge * turn * EDGE) * 0.25, along)).rgb; high = dot(normalize(nrm), CAMERA_POSITION_WORLD - wpos) < 0.0 ? 1.0 - in_.r : in_.r; pigment = in_.g; crust = 0.75 * in_.b * smoothstep(0.50, 0.85, h11(own * 23.0)) * (1.0 - young); lip = 1.0 - smoothstep(0.56, 0.90, k.a);
		vec2 g = (k.rg - 0.5) * 2.5 * ridge; n = normalize(n + normalize(acr) * g.x * turn + normalize(lng) * g.y); hill = k.b; rim = smoothstep(0.62, 0.95, abs(edge));
	} else { float s = sin(luv.x * TAU * 5.0 + along * 9.0 + sin(along * 31.0) * 0.8) * (1.0 - smoothstep(0.004, 0.02, length(fwidth(wpos)))); n = normalize(n + cross(n, normalize(lng)) * s * 0.08); hill = 0.5 + 0.2 * s; }
	float faced_ = n.y * (leaf && dot(n, CAMERA_POSITION_WORLD - wpos) < 0.0 ? -1.0 : 1.0);
	v_soft = normalize((VIEW_MATRIX * vec4(normalize(mix(n, normalize(nrm), soft_skin)), 0.0)).xyz);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float tone = h11(own * 13.0) - 0.5, old = smoothstep(0.62, 1.0, h11(own * 23.0)) * (1.0 - young);
	vec3 c = leaf ? mix(mix(col_leaf, col_old, 0.35 * old), col_young, max(max(0.7 * young, 0.55 * smoothstep(0.30, 0.0, along)), 0.20 * rim)) : col_stem; if (part > 0.25 && !leaf) c = mix(col_stem, col_young, 0.42) * 1.15;      // a bulb is full of gas: thin-walled and pale, the brightest thing on the plant
	{ float hue_ = h11(own * 37.0); c = mix(c, c * vec3(0.62, 0.92, 0.75), smoothstep(0.55, 0.0, hue_) * 0.8); c = mix(c, c * vec3(0.98, 0.74, 0.55), smoothstep(0.72, 1.0, hue_) * 0.6); } c *= (1.0 + tone * vec3(0.46, -0.08, 0.10)) * (0.78 + 0.5 * h11(own * 71.0));      // from olive green to amber brown, leaf by leaf
	if (gilt > 0.0) c = mix(c, leaf ? mix(mix(c, col_young, 0.75) * 1.15, vec3(0.95, 0.62, 0.13), smoothstep(0.45, 0.85, abs(edge))) : vec3(0.88, 0.80, 0.50), gilt);
	 if (leaf) c *= mix(mix(0.88, 1.12, hill), 1.0, far_);
	float fold = mix(0.68, 1.12, smoothstep(0.15, 0.75, high));      // light finds its way into a fold less than onto a hill
	if (leaf) { c *= mix(1.25, 0.72, pigment) * fold; c = mix(c, col_young * 1.2, 0.7 * lip); c = mix(c, col_crust * mix(0.8, 1.0, high), crust); } else fold = 1.0;
	float deep_ = leaf ? mix(mix(0.42, 0.10, inside_k), 1.0, smoothstep(0.0, mix(0.7, 0.95, inside_k), along)) * (0.72 + 0.56 * h11(own * 5.3)) : (part > 0.25 ? 0.7 : 0.6 - 0.35 * inside_k); deep_ = mix(deep_, 1.0, young);      // a plant is dark inside, where its own leaves stand close, and bright at their ends
	ALBEDO = c; ROUGHNESS = leaf ? 0.52 : 0.4; SPECULAR = gloss;
	AO = own_shade(mix(0.55, 1.0, open_)) * deep_; AO_LIGHT_AFFECT = 0.0;
	float z = max(water_y - wpos.y, 0.0);
	if (water_fill_ao > 0.5) { { const vec3 Y = vec3(0.2126, 0.7152, 0.0722); vec3 all_ = max(w_ratio_at(z, 0.8), vec3(1e-5)); v_fr = all_ * clamp(dot(w_fill_here(wpos, vec3(0.447, 0.775, 0.447), z, 0.8), Y) / dot(all_, Y), 0.30, 1.5); }      // (never under .3: the grid of light is 1 m and coarser, a point of it inside the rock made leaves beside the rock black)
		{ }      // (how dark a rock makes it here, not its hue: right under the surface the grid's points hold almost only red, and leaves there turned red)
		v_fr = gold_(v_fr); ALBEDO *= v_fr; } else { EMISSION = ALBEDO * AO * w_fill_at(z, 0.8); AO = 0.0; }
	vec3 back = w_fill_at(z, 0.5); float lv = level_(back, w_fill_at(calm_z, 0.5)); back *= lv; AO *= lv; if (water_fill_ao > 0.5) { vec3 r_ = max(gold_(w_ratio_at(z, 0.8)), vec3(1e-5)); back *= v_fr / r_; } back = gold_(back);
	// light inside: how long its way through is here (a ridge, a slanting look, a bulb's rim are longer), and what is left of it
	vec3 look_ = normalize(wpos - CAMERA_POSITION_WORLD); float slant = 1.0 / (0.35 + 0.65 * abs(dot(look_, normalize(nrm)))), thick = (leaf ? mix(mix(0.50, 1.15, hill), 0.8, far_) * mix(1.5, 1.0, smoothstep(0.0, 0.35, along)) * mix(1.0, 0.75, rim) : part > 0.25 ? 0.5 : 1.5) * slant;
	thick *= mix(0.55, 1.65, pigment) * (leaf ? mix(1.26, 0.88, smoothstep(0.15, 0.75, high)) : 1.0) * mix(1.0, 0.35, lip) + 2.5 * crust; thick *= 0.65 + 0.9 * h11(own * 37.0 + 3.0) + 0.5 * old; v_pass = exp(-drinks * thick) * (0.9 + 0.35 * tone);      // young leaves are thin and glow gold, old ones thick and go olive brown
	float near_k = mix(leaf ? 0.45 : 0.30, leaf ? 1.0 : 0.6, smoothstep(0.5, 3.0, length(VERTEX)));      // a leaf that fills the picture shows its skin, not a sheet of light; a bulb has a thick wall
	float skin_k = shade_k, lit_now = 1.0, near_w = 0.0;
#ifdef NEAR
	if (leaf) {
		near_w = wet_glow * (1.0 - smoothstep(2.0, 4.5, length(VERTEX)));
		// the leaves between it and the light lay their shadows on it. Which leaf is not known for the light of the whole water (the sun's own shade is): a stand-in, a slow pattern that stands in the water across the way to the sun, so it slides over a leaf that sways
		vec3 su = normalize(water_sun_w), sx = normalize(cross(su, vec3(0.3, 0.1, 1.0))), sy = cross(su, sx); vec2 q_ = vec2(dot(wpos, sx), dot(wpos, sy)) + 0.03 * vec2(sin(TIME * 0.6 + wpos.y), cos(TIME * 0.5 + wpos.x));
		float cover = 0.62 * soft_(q_ * vec2(4.5, 10.0) + 300.0) + 0.38 * soft_(q_.yx * vec2(9.0, 21.0) + 500.0); lit_now = mix(1.0, mix(mix(1.0, 0.24, smoothstep(0.15, 0.75, deep_ * open_)), 1.30, smoothstep(0.38, 0.66, cover)), near_w);
		// (only where it hangs open: a leaf deep in a plant has that shade already, twice made it black)
		v_pass = mix(v_pass, pow(v_pass, vec3(1.30, 1.18, 1.3)) * 1.15, near_w);      // thin and thick further apart
		near_k = mix(near_k, 1.05, near_w); skin_k = mix(shade_k, mix(1.35, 0.50, smoothstep(0.03, 0.22, v_pass.g * deep_)) * shade_k, near_w);      // its skin sends little back: what is bright in it comes through
	}
#endif
	float above = mix(0.55, 1.25, smoothstep(-0.9, 0.9, faced_)), behind = smoothstep(-0.55, 0.75, look_.y); vec3 under_ = back * mix(1.0, fold, 0.5) * (0.24 + 0.76 * deep_ * mix(0.5, 1.0, open_));      // (the water's own light comes from above: a side turned down is darker, and a leaf or a bulb is seen to be round)
	float shade_ = mix(1.0, fold, 0.5) * (0.24 + 0.76 * deep_ * mix(0.5, 1.0, open_)), dim_ = shade_ * above * mix(1.0, lit_now, 0.35); vec3 tint_ = mix(vec3(1.0), v_pass, 0.5);
	// the fold, the plant round it, the side turned down and the leaves over it all darken a leaf: each is right, multiplied they made it black. Together they never take more than the water all round gives back
	if (leaf) { float had = dim_ * dot(tint_, vec3(0.3, 0.6, 0.1)); dim_ *= mix(1.0, sqrt(had * had + 0.36) / max(had, 1e-3) / sqrt(1.36), max(near_w, floor_far)); }
	EMISSION += back * c * skin_k * dim_ * tint_;
	EMISSION += under_ * ( v_pass * mix(v_pass, vec3(1.0), 0.6) * glow_through * near_k * lit_now * (mix(0.35, 1.0, behind) + sunward * pow(max(dot(look_, water_sun_w), 0.0), 2.0)));      // it has come through leaves above already: coloured twice
	{ vec3 V = normalize(CAMERA_POSITION_WORLD - wpos), m = normalize(mix(n, normalize(nrm), 0.72)); m *= m.y < 0.0 ? -1.0 : 1.0; float up_ = 0.12 * smoothstep(0.0, 0.8, reflect(-V, m).y) + 2.4 * smoothstep(0.80, 0.98, reflect(-V, m).y), fres = (leaf ? 0.10 : 0.16) + 0.85 * pow(1.0 - abs(dot(V, m)), 4.0); EMISSION += back * mix(vec3(0.6), c / max(max(c.r, c.g), 1e-3), 0.55) * up_ * fres * wet * (1.0 - far_) * mix(0.5, 1.0, open_); }
#ifdef NEAR
	if (near_w > 0.0) {      // wet: the bright water overhead and the sun's side stand in every wrinkle that faces them, broken up by the waves
		vec3 V = normalize(CAMERA_POSITION_WORLD - wpos), m = normalize(mix(n, normalize(nrm), 0.25)); m *= dot(m, V) < 0.0 ? -1.0 : 1.0; vec3 rr = reflect(-V, m);
		float wave_ = 0.35 + 1.3 * soft_(rr.xz * 7.0 + vec2(TIME * 0.35, -TIME * 0.27) + 200.0), sky_ = smoothstep(0.45, 0.95, rr.y), sunny = pow(max(dot(rr, normalize(water_sun_w)), 0.0), 18.0), fr_ = 0.06 + 0.34 * pow(1.0 - clamp(dot(V, m), 0.0, 1.0), 4.0);
		EMISSION += back * near_w * wet_shine * wave_ * (sky_ * 0.8 + sunny * 2.2) * fr_ * mix(0.35, 1.0, lit_now * 0.6) * mix(vec3(0.8, 1.0, 0.9), c / max(c.g, 1e-3), 0.35);
	}
#endif
	BACKLIGHT = vec3(through_k * near_k);
}

void light() { float sun_att = SUN_ATT(wpos), through_att = sun_att; if (LIGHT_IS_DIRECTIONAL) { through_att = mix(2.2 * leak, 1.0, sun_att); sun_att = mix(0.8 * leak, 1.0, sun_att); }
	float z = max(water_y - wpos.y, 0.0); vec3 corr = w_sun_at(z); corr *= level_(corr, w_sun_at(calm_z)); corr = gold_(corr);
	float px = (PROJECTION_MATRIX[3][3] > 0.5 ? 1.0 : length(wpos - INV_VIEW_MATRIX[3].xyz)) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float caus = caustic_sun_seen(SUN_SCREEN(wpos), wpos, z, water_sun_w, px, TIME, caustic_strength); caus = min(caus, 1.25);      // (a leaf is a few pixels: the net's bright lines made single ones flash white)
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = 1.0; }
	vec3 fr = vec3(1.0); if (water_fill_ao > 0.5) fr = v_fr;
	float nl = dot(NORMAL, LIGHT), nv = dot(NORMAL, VIEW); vec3 lit_ = sun_att * LIGHT_COLOR / PI * corr * caus / fr * mix(open_, 1.0, 0.35) * (1.0 - far_shade * far_ * (0.5 + 0.5 * own));
	// light that enters a leaf spreads and comes out on both sides: what is lit from here fades softly into what is lit from behind, red first (it goes furthest), and nowhere is there a hard edge
	float sl = dot(v_soft, LIGHT), side_ = sign(dot(v_soft, VIEW) + 1e-4), wl = sl * side_; vec3 wrap_ = vec3(0.55, 0.38, 0.12) + 0.10;
	vec3 here = clamp((vec3(mix(wl, nl * side_, 0.7), mix(wl, nl * side_, 0.85), nl * side_) + wrap_) / (1.0 + wrap_), 0.0, 1.0); here *= here;
	float through_ = smoothstep(0.35, -0.75, wl) * 0.75 + 0.25 * abs(wl) * step(wl, 0.0);
	DIFFUSE_LIGHT += lit_ * here * face_k;
	vec3 roof = 1.0 + roof_k * smoothstep(7.0, 1.0, z) * vec3(1.35, 0.90, 0.15); float  to_sun = clamp(dot(-VIEW, LIGHT), -1.0, 1.0), ahead = 0.55 / pow(1.36 - 1.2 * to_sun, 1.5) + 0.75;         // looked at against the sun a leaf burns: most light goes on the way it came
	DIFFUSE_LIGHT += lit_ * (through_att / max(sun_att, 1e-3)) * fr * through_ * v_pass * mix(v_pass, vec3(1.0), sun_att) * BACKLIGHT * min(ahead, 3.0) * roof / max(ALBEDO, vec3(1e-3));
	DIFFUSE_LIGHT += lit_ * fr * sheen * pow(1.0 - abs(nv), 3.0) / max(ALBEDO, vec3(0.05)) * 0.5;
	vec3 H = normalize(VIEW + LIGHT); float nh = abs(dot(NORMAL, H)), same = smoothstep(-0.12, 0.12, nl * nv); SPECULAR_LIGHT += lit_ * fr * same * SPECULAR_AMOUNT * gloss * (pow(nh, 14.0) + 5.0 * pow(nh, 90.0) * (1.0 - far_)) * abs(nl);
}
