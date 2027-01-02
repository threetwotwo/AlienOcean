// Soft life 0.7.0 (key frame thread, 22 Dec 2026; Gary: "Let's add soft bodies like anemone too"): the skin of anemones, leather coral and
// pulsing coral built by creatures/soft/soft_life.py, drawn by adapters/godot/soft_life.gd.
// - shape: every arm is a round tube along a curve that keeps its length, given by two leans (at its foot and at its tip). The vertex carries
//   the arm, not its place: the place is worked out here, so an arm bends and never stretches, and the light sees the bent skin.
// - motion: the water's own current (look/water_sway.gdshaderinc, the same wave the grass and the swimmer feel); what swims by
//   (adapters/godot/leaf_movers.gd, the same bodies the grass gives way to); folding in when touched (`shut`, per animal); a pulse for the kinds
//   that have one. Nothing is stored or stepped here, so it is the same at any frame rate.
// - light: thin living tissue. An arm takes light on the side it falls and glows through on the other; the deeper between the arms, the darker.
//   An arm is no wall to the sun: it lets part of it on to its neighbours, so in the shadow map an arm is drawn thinner than it is (`shade_k`), and the
//   light that has gone through one arm lights the next in its own warm colour. Rock still shades it fully.
//   The shade side gets what the sand and the rock round it throw back (look/reef_light.gdshaderinc), as every other skin in the reef does. Until 0.3.0 it
//   took one even light from above whichever way it faced, so a foot or the under side of a cap went near black.
// - who sits in it: a crab that lives among the arms has them lying against his shell, not standing off as from a fish that passes, and he shades them (`rests`, adapters/godot/soft_perch.gd; 29 Dec 2026).
// - fur: a cap set with thousands of polyps a millimetre wide carries them on its skin: round heads near, then the tufts they stand in, then their mean colour.
//   The light hardly reaches down between them, so the skin there is darker and warmer; and a fur of small round heads has no gloss of its own, near or far.
// Mesh: CUSTOM0 = the arm's root xyz and how far along it (0..1); CUSTOM1 = foot lean xz, tip lean xz (rad from upright); CUSTOM2 = the arm's
// length (0 = the body, which does not bend), its phase, the skin's offset x z round the arm; on the body CUSTOM1 = the colour of its polyps' heads, how furred it is; UV = the arm's rank, the slope of its skin;
// UV2 = the lean of the hand it belongs to; COLOR = paint (sRGB), a = how open it is to the light.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_screen.gdshaderinc"
global uniform vec4 sea_god;      // .y: the frame screen noise steps with (WorldRoot.noise_frame)
#include "res://look/water_sway.gdshaderinc"
#include "res://look/screen_ao.gdshaderinc"

#define MOVERS 64
uniform vec4 mover_a[MOVERS];         // as in look/ribbon_leaf.gdshaderinc: what swims by, as round cones: front end, radius
uniform vec4 mover_b[MOVERS];         // back end, radius
uniform vec4 mover_c[MOVERS];         // x, y: how long ago it was there (0 now .. 1 at rest again); z: how much it counts; w: half its length
uniform vec4 mover_bound = vec4(0.0, -1e6, 0.0, 0.0);
uniform int movers = 0;
#ifdef SITS                            // only the one animal somebody sits in wears this program, and only while he is there (SoftLife.sit)
#define RESTS 14
uniform vec4 rest_a[RESTS];           // who sits among its arms (adapters/godot/soft_perch.gd), as round capsules: one end, radius
uniform vec4 rest_b[RESTS];           // the other end; w: 1 = the arms lie against it, 0 = it only shades them (a foot), 2 = they only keep out of it (before his face)
uniform vec4 rest_bound = vec4(0.0, -1e6, 0.0, 0.0);
uniform float rest_tube = 0.008;      // m: half as thick as an arm is
uniform int rests = 0;
uniform vec3 rest_up = vec3(0.0, 1.0, 0.0);      // which way he stands
#endif
uniform float rooted = 0.0;           // 1 = the arms grow out of the flesh with a wide soft foot, dark between them; 0 = as they were made

#ifdef CROWN                           // the great anemones (SoftLife KINDS `crown`): a tall bunch of slim arms, lit as one soft body that light sinks into; each arm a tube of thin flesh full of water. UV2 = how an arm's last third curls; on the body how far up it is (0..1), 1 = its wall
uniform vec4 crown = vec4(0.19, 0.32, 0.17, 0.205);      // m at size 1: the height of the arms' middle, half the crown's width, half its height, the disc's radius
uniform vec4 purse = vec4(0.46, 0.20, 0.075, 1.04);      // folded in: the lip's radius (share of the disc's), its height (m), how deep the disc sinks (m), the belly's radius (share)
uniform float foot_r = 0.65;          // the body's radius where it stands (share of the disc's)
uniform vec3 stain = vec3(0.82, 0.55, 0.70);             // what its flesh leaves of white light on a long way through
uniform float sink = 5.5;             // how quickly the sun is taken on its way into the crown (1/m at size 1)
uniform float glow = 1.0;             // how much light comes through an arm
varying vec3 on_arm;                   // m: where on its arm's skin this lies, each arm in a place of its own: what its fine marks are drawn from
varying vec2 wall_;                    // on the body: how far up (0..1), 1 = its wall
varying vec2 sun_way;                 // m at size 1: how far into the crown this lies, seen from the sun; m: the way out of it
#ifdef CARPET                          // the carpet anemones (SoftLife KINDS `carpet`; always with CROWN): thousands of short fingers on a folded sheet (creatures/soft/carpet.py). A finger has no hook; UV2 = how much of all directions is open there, how
#define BEND vec2(0.0)                 // strongly that leans to one side, NORMAL = to which: so each place knows whether its own folds stand in the sun's way, softly, whatever the hour
varying float in_sun;
#else
#define BEND UV2
#endif
#define HOOK , BEND
#else
#define BEND UV2
#define HOOK
#endif

instance uniform float cast_k = 0.0;
instance uniform float shut = 0.0;    // 0 = open .. 1 = folded in
instance uniform float tone = 0.0;    // -1 .. 1: each animal its own shade
instance uniform vec4 dye = vec4(0.0);    // its colour (linear), a = the mean lightness of its own paint; a = 0: as painted. Light and dark stay, only the colour is new (tools/reef/kit/dye.py, the same rule)

uniform float water_turn = 5.5;       // rad an arm's tip turns for each metre the water moved it
uniform float turn_max = 1.05;        // rad: never more than this
uniform float push_soft = 0.05;       // m: how far off the arms already make way
uniform float pulse_s = 0.0;          // s for one opening and closing; 0 = this kind does not pulse
uniform float clock = 0.0;            // game time (s), written with the sway
uniform float lod_a = 0.0;            // m at size 1 (a small animal hands over nearer): from here to lod_b this level thins out to the arms the next one has
uniform float lod_b = 0.0;            // 0 = no coarser level
uniform float lod_share = 1.0;        // the share of its arms the next level has (rank below it)
uniform float lod_size = 1.0;         // how much thicker the next level's arms are
uniform float through_k = 1.0;        // light let through
uniform float shade_k = 0.55;         // how thick an arm's shadow is against the arm: the rest of the light goes through
uniform float shade_far = 0.0;        // m at size 1: a fine feather's shadow thins out from half of this to here, for farther off its net is finer than the shadow map and only leaves dark stripes; 0 = never
uniform float fur_m = 0.0062;         // m from one polyp of a furred cap to the next (Sarcophyton)
uniform float tuft = 3.4;             // how many polyps wide one of its tufts is
uniform float wall_min = 0.35;        // what is left of the light on the body where nothing is open: the kinds whose own shade is worked out in the mesh (soft_life.py openness) take less
uniform float wet = 0.35;             // the soft sheen of slime
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;

varying vec3 wpos;
varying float open_;
#ifdef SITS
varying float rest_dim;               // what someone sitting there leaves of the light (fragment() to light())
#endif
varying float along;                  // 0 at an arm's foot .. 1 at its end; the body -1
varying vec4 fur;                     // the body: the colour of its polyps' heads (sRGB), how furred it is
varying vec3 at_rest;                 // where on the body this is, before it folds
varying float gloss;                 // how much this skin shines
#ifdef PLUME                          // soft tufts (adapters/godot/cave_tufts.gd): an arm is a flat plume, a rib with fine hairs down both sides. UV2 = how far across it (-1..1), its own number; NORMAL = the way out of its bush, so a bush is lit as one soft body
varying vec2 plume;
varying flat vec2 plume_m;            // its length, half its width (m)
uniform float hair_m = 0.0030;        // m from one hair to the next. Farther off they draw together in twos, fours, eights: never finer than the picture can show, so a tuft keeps its frayed rim and does not flicker
#endif
varying vec3 v_fr;                    // the fill ALBEDO carries; light() divides it out again

vec3 lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }
vec2 hash2(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy); }
#ifdef PLUME
bool in_plume(vec2 at, float h, vec2 m, float px) {
	float a = abs(at.x), wide = m.y * a, body = smoothstep(0.0, 0.16, h) * (1.0 - 0.80 * h * h), p = hair_m * exp2(ceil(log2(max(px * 1.7 / hair_m, 1.0)))), s = (h * m.x - wide * (0.9 + 0.9 * a)) / p + 0.5 * step(0.0, at.x);
	vec2 k = hash2(vec2(floor(s) + 0.5, floor(at.y * 97.0) + 31.0 * step(0.0, at.x)));
	return wide < max(0.0011 * (1.0 - 0.6 * h), 0.45 * px) || (h < 0.985 && a < body * (0.20 + 0.80 * k.x) && abs(fract(s) - 0.5 + 0.35 * (k.y - 0.5)) < 0.27 * (1.15 - 0.80 * a / max(body, 0.05)));
}
#endif
vec3 nearest_polyp(vec2 x) {          // -> from its middle to here (cells), how far
	vec2 i = floor(x), f = x - i; vec3 best = vec3(0.0, 0.0, 9.0);
	for (int a = -1; a < 2; a++) for (int b = -1; b < 2; b++) { vec2 g = vec2(float(a), float(b)), o = f - g - 0.5 - 0.62 * (hash2(i + g) - 0.5); float d = dot(o, o); if (d < best.z) best = vec3(o, d); }
	return vec3(best.xy, sqrt(best.z));
}

vec3 dir_of(vec2 b) { float m = length(b), k = m > 1e-4 ? sin(m) / m : 1.0; return vec3(b.x * k, cos(m), b.y * k); }
vec2 soft_cap(vec2 b, float c) { float m = length(b); return m > 1e-5 ? b * (c * tanh(m / c) / m) : b; }
vec3 turn_to(vec3 t, float x, float z) {   // an offset carried from upright to the direction t by the shortest turn
	float k = 1.0 / (1.0 + max(t.y, -0.98)); return vec3(x * (1.0 - t.x * t.x * k) - z * t.x * t.z * k, -(x * t.x + z * t.z), z * (1.0 - t.z * t.z * k) - x * t.x * t.z * k);
}
#ifdef CROWN
vec2 lean(vec2 a, vec2 b, float h, vec2 k) { return mix(a, b, h) + k * (h * h * h); }      // an arm's lean grows evenly from foot to tip, and its last third curls on
vec3 curve(vec2 a, vec2 b, float L, float h, vec2 k) {
	return h * L * (0.173927 * (dir_of(lean(a, b, h * 0.069432, k)) + dir_of(lean(a, b, h * 0.930568, k))) + 0.326073 * (dir_of(lean(a, b, h * 0.330009, k)) + dir_of(lean(a, b, h * 0.669991, k))));
}
// folded in, its body is drawn shut like a purse round the arms: the wall bellies out, the lip comes together over the sunken disc. p: where a place lies on the open animal; wall: how far up, 1 = on the wall
vec3 to_purse(vec3 p, vec2 wall, out vec3 n) {
	float R = crown.w, rho = length(p.xz), s = wall.x; vec2 way = p.xz / max(rho, 1e-5); float q = min(rho / R, 1.15), a = atan(p.z, p.x), pleat = sin(a * 17.0 + 1.6 * sin(a * 3.0 + 1.0)), bulge = sin(a * 2.0 + 0.7) + 0.7 * sin(a * 5.0 + 2.1);
	if (wall.y > 0.5) {
		float b = purse.w - 0.5 * (foot_r + purse.x), r = R * (mix(foot_r, purse.x, s) + b * 4.0 * s * (1.0 - s)), dr = R * (purse.x - foot_r + b * 4.0 * (1.0 - 2.0 * s)), up = purse.y + 0.09, y = up * (1.0 - (1.0 - s) * (1.0 - 0.45 * s)) - 0.09, dy = up * (1.45 - 0.90 * s);
		r *= 1.0 + 0.045 * pleat * smoothstep(0.35, 1.0, s) + 0.035 * bulge * sin(3.1416 * s); y += 0.012 * bulge * s; n = normalize(vec3(way.x * dy, -dr, way.y * dy)); return vec3(way.x * r, y, way.y * r);
	}
	float r = purse.x * R * q; n = normalize(vec3(-way.x * q, 1.2, -way.y * q)); return vec3(way.x * r, purse.y - purse.z * (1.0 - q * q), way.y * r);
}
#else
vec3 curve(vec2 a, vec2 b, float L, float h) {   // the sum of its directions from the foot (4-point Gauss), as soft_life.py
	return h * L * (0.173927 * (dir_of(mix(a, b, h * 0.069432)) + dir_of(mix(a, b, h * 0.930568))) + 0.326073 * (dir_of(mix(a, b, h * 0.330009)) + dir_of(mix(a, b, h * 0.669991))));
}
#endif

#ifdef SITS
// how much farther an arm must lean so that it lies against who sits there and not in it: asked at three places along it, twice
// (mostly away from his middle, each arm by where it grows: pushed only off the nearest part of him, arms crossed before his face)
#ifdef CROWN
// arms that grow right under who stands there are pressed short: how much is left of one
float pressed(vec3 root, vec3 up) {
	float least = 1.0;
	for (int i = 0; i < rests; i++) {
		if (rest_b[i].w < 0.5) continue;
		vec3 a = rest_a[i].xyz, ab = rest_b[i].xyz - a, v = root - a; v -= up * dot(v, up); ab -= up * dot(ab, up);
		least = min(least, mix(0.02, 1.0, smoothstep(1.15, 2.1, length(v - ab * clamp(dot(v, ab) / (dot(ab, ab) + 1e-7), 0.0, 1.0)) / (rest_a[i].w * (rest_b[i].w > 1.5 ? 0.55 : 1.0)))));      // (before its face a narrower strip)
	}
	return least;
}
#endif
vec2 make_room(vec3 off, vec3 root, vec2 foot, vec2 tip, vec2 bend, float L, float s, float tube, mat4 M, mat3 B, vec2 hook) {
	vec2 way = (off * B).xz; way /= length(way) + 0.002;
#ifdef CROWN
	const vec3 asked = vec3(0.30, 0.95, 0.60);      // (long arms: also low down, where his back is)
#else
	const vec3 asked = vec3(0.55, 0.95, 0.75);
#endif
	for (int k = 0; k < 6; k++) {
		float h = asked[k % 3], lever = h * (0.3 + 0.35 * h) * L * s, most = 0.0; vec2 go = vec2(0.0);
		#ifdef CROWN
		vec3 q = (M * vec4(root + curve(foot + 0.3 * bend, tip + bend, L, h, hook), 1.0)).xyz;
#else
		vec3 q = (M * vec4(root + curve(foot + 0.3 * bend, tip + bend, L, h), 1.0)).xyz;
#endif
		for (int i = 0; i < rests; i++) {
			if (rest_b[i].w < 0.5) continue;
			vec3 a = rest_a[i].xyz, ab = rest_b[i].xyz - a, v = q - a - ab * clamp(dot(q - a, ab) / (dot(ab, ab) + 1e-7), 0.0, 1.0); float need = rest_a[i].w + tube + 0.0030 - length(v);
			if (need > most) { most = need; vec2 d = (v * B).xz; go = (rest_b[i].w > 1.5 ? vec2(0.0) : d / (length(d) + 0.002)) + 1.5 * way; go /= length(go) + 0.01; }
		}
		bend += go * min(most / lever, 0.9);
	}
	return bend;
}
#endif

void vertex() {
	float L = CUSTOM2.x, h = CUSTOM0.w; along = L > 0.0 ? h : -1.0; open_ = COLOR.a;
	float fold = shut * shut * (3.0 - 2.0 * shut);
	vec3 p = VERTEX, n = NORMAL; at_rest = p; fur = L > 0.0 ? vec4(0.0) : CUSTOM1;
	if (L > 0.0) {
		vec3 root = CUSTOM0.xyz; vec2 foot = CUSTOM1.xy, tip = CUSTOM1.zw, axis = UV2; float size = 1.0;
		float s = length(MODEL_MATRIX[1].xyz); mat3 B = mat3(MODEL_MATRIX) / s;      // the animal's own frame in the world
		vec3 wr = (MODEL_MATRIX * vec4(root, 1.0)).xyz;
		if (lod_b > 0.0) {                                                            // toward the next level: the arms it lacks draw in, the others fill their place
			float k = smoothstep(lod_a, lod_b, distance(wr, CAMERA_POSITION_WORLD) / s);
			if (UV.x < lod_share) size = mix(1.0, lod_size, k); else { size = 1.0 - k; L *= 1.0 - k; }
		}
#ifdef PULSES                                                                         // only in the kinds that pulse (adapters/godot/soft_life.gd): what names TIME here is drawn twice in every picture (tests/test_still_programs.gd)
		if (pulse_s > 0.0) {                                                          // the hand closes quickly and opens slowly
			float u = fract((clock + sway_ago(TIME)) / pulse_s - CUSTOM2.y / 6.28318530718), c = u < 0.35 ? smoothstep(0.0, 0.35, u) : 1.0 - smoothstep(0.35, 1.0, u);
			if (dot(axis, axis) > 0.0) { foot = mix(foot, axis, 0.75 * c); tip = mix(tip, axis, 0.88 * c); }
		}
#endif
		vec2 bend = vec2(0.0);
		if (sway_tau > 0.0) { vec2 d = water_sway(wr.xz, sway_tau * (0.8 + 0.4 * fract(CUSTOM2.y * 0.159155))); vec3 o = vec3(d.x, 0.0, d.y) * B; bend = soft_cap(o.xz * water_turn, turn_max); }
		if (movers > 0 && length(wr - mover_bound.xyz) < mover_bound.w + L * s + push_soft) {
			vec3 mid = (MODEL_MATRIX * vec4(root + curve(foot + 0.3 * bend, tip + bend, L, 0.7 HOOK), 1.0)).xyz; vec3 sum = vec3(0.0);
			for (int i = 0; i < movers; i++) {
				vec4 a = mover_a[i], b = mover_b[i]; vec3 ab = b.xyz - a.xyz; float t = clamp(dot(mid - a.xyz, ab) / (dot(ab, ab) + 1e-4), 0.0, 1.0);
				vec3 v = mid - a.xyz - ab * t; float m = length(v), r = mix(a.w, b.w, t), e = clamp(1.0 - (m - r) / (push_soft + 0.5 * L * s), 0.0, 1.0), ago = mix(mover_c[i].x, mover_c[i].y, t);
				sum += v / (m + 0.01) * (e * e * (3.0 - 2.0 * e) * abs(mover_c[i].z) * (1.0 - ago) * (1.0 - ago));
			}
			bend += soft_cap((sum * B).xz * 1.6, 1.3);
		}
#ifdef SITS
#ifdef CROWN
		if (length(wr - rest_bound.xyz) < rest_bound.w) { float k = pressed(wr, rest_up); L *= k; size *= sqrt(k); }
#endif
		if (length(wr - rest_bound.xyz) < rest_bound.w + L * s) bend = make_room(wr - rest_bound.xyz, root, foot, tip, bend, L, s, rest_tube * s * size, MODEL_MATRIX, B, BEND);
#endif
#ifdef CROWN
		on_arm = vec3(CUSTOM2.z, h * L + CUSTOM2.y * 3.0, CUSTOM2.w) + CUSTOM0.xyz * 7.0;
#ifdef CARPET
		root.xz *= 1.0 - 0.22 * fold; root.y *= 1.0 + 0.10 * fold; foot += 0.3 * bend; tip += bend; L *= 1.0 - 0.60 * fold;      // touched, a carpet draws its fingers short and its sheet together
#else
		vec3 up_; root = mix(root, to_purse(root, vec2(0.0), up_), fold); foot = (foot + 0.3 * bend) * (1.0 - 0.75 * fold); tip = (tip + bend) * (1.0 - 0.45 * fold); L *= 1.0 - 0.38 * fold;
#endif
		vec3 t = dir_of(lean(foot, tip, h, BEND));
#else
		foot = (foot + 0.3 * bend) * (1.0 - (0.75 - 0.6 * rooted) * fold); tip = (tip + bend) * (1.0 - (1.15 + 0.35 * rooted) * fold);      // folding in: the arms draw short and lie over the middle (rooted: they still grow square out of the flesh and curl in like fingers)
		L *= 1.0 - 0.55 * fold; root.xz *= 1.0 - 0.30 * fold; root.y *= 1.0 - 0.12 * fold;
		vec3 t = dir_of(mix(foot, tip, h));
#endif
		float r = length(CUSTOM2.zw); vec2 c = r > 1e-6 ? CUSTOM2.zw / r : vec2(1.0, 0.0);
		if (cast_k > 0.0) size *= cast_k;      // its copy in the kept sun shadows' picture (KeptShade): no shadow pass, the same thinning, told from outside
		if (IN_SHADOW_PASS) size *= shade_k * (shade_far > 0.0 ? 1.0 - smoothstep(0.5 * shade_far, 0.95 * shade_far, distance((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) / s) : 1.0);
		float low = rooted * (1.0 - smoothstep(0.0, 0.2, h));      // its foot: wide, lit as the flesh it grows out of, dim between its neighbours
		
#ifdef CROWN
		p = root + curve(foot, tip, L, h, BEND) + turn_to(t, CUSTOM2.z, CUSTOM2.w) * (size * (1.0 + (0.35 - 0.3 * fold) * low));
#else
		p = root + curve(foot, tip, L, h) + turn_to(t, CUSTOM2.z, CUSTOM2.w) * (size * (1.0 + (0.25 - 0.2 * rooted) * fold) * (1.0 + (0.7 - 1.2 * fold) * low));
#endif
		n = UV.y > 5.0 ? turn_to(t, cos(UV.y - 10.0), sin(UV.y - 10.0)) : normalize(turn_to(t, c.x, c.y) - t * UV.y);      // over 5: a feather's flat side branch, its face looks 10 less round the arm (creatures/soft/feather_star.py)
		n = normalize(mix(n, dir_of(CUSTOM1.xy * 0.8), 0.85 * low)); open_ *= 1.0 - 0.55 * rooted * (1.0 - smoothstep(0.0, 0.45, h));
#ifdef PLUME
		n = NORMAL; plume = UV2; plume_m = vec2(L, max(r * size, 1e-5));
#endif
#ifdef CARPET
		in_sun = clamp(UV2.x + UV2.y * dot(NORMAL, normalize(water_sun_w * mat3(MODEL_MATRIX))), 0.0, 1.0);
	} else { on_arm = p; wall_ = vec2(0.0, UV2.y); p.xz *= 1.0 - 0.22 * fold; p.y *= 1.0 + 0.10 * fold; in_sun = open_ * open_; }
	sun_way = vec2(0.0, crown.y * length(MODEL_MATRIX[1].xyz));      // (only what stands farther off than its own folds throws a hard shadow on it)
#elif defined(CROWN)
	} else { on_arm = p; wall_ = UV2; vec3 m; vec3 c = to_purse(p, UV2, m); p = mix(p, c, fold); n = normalize(mix(n, m, fold)); open_ = mix(open_, 0.35 + 0.65 * UV2.x, fold * UV2.y); open_ *= 1.0 - 0.6 * (1.0 - UV2.y); }
	{
		vec3 k = mix(crown.xyz, vec3(purse.y + 0.06, 1.35 * purse.x * crown.w, 0.09), fold), o = normalize(water_sun_w * mat3(MODEL_MATRIX)), e = (p - vec3(0.0, k.x, 0.0)) / k.yzy, d = o / k.yzy;
		float a = dot(d, d), b = dot(e, d), c = dot(e, e) - 1.0, q = b * b - a * c, w = sqrt(max(q, 0.0)); sun_way = c < 0.0 ? vec2((w - b) / a) : b < 0.0 && q > 0.0 ? vec2(2.0 * w, w - b) / a : vec2(0.0);      // (under it: only the stretch that runs through it counts)
		sun_way.y = sun_way.y * length(MODEL_MATRIX[1].xyz) + 0.02;
	}
#else
	} else { p.xz *= 1.0 - 0.30 * fold; p.y *= 1.0 - 0.12 * fold; open_ *= 1.0 - 0.6 * rooted * smoothstep(0.0, 0.5, n.y); }      // (the flesh between the arms' feet lies in their shade)
	open_ *= 1.0 - 0.3 * fold;
#endif
	VERTEX = p; NORMAL = n;
	wpos = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	PORT_VIEW(wpos);
}

#ifdef CROWN
float cells(vec3 p) {      // soft noise, 0..1
	vec3 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f);
	float s = 0.0;
	for (int c = 0; c < 8; c++) { vec3 o = vec3(float(c & 1), float((c >> 1) & 1), float(c >> 2)); vec3 q = fract((i + o) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); vec3 w = mix(1.0 - f, f, o); s += fract((q.x + q.y) * q.z) * w.x * w.y * w.z; }
	return s;
}
#endif

vec3 dyed(vec3 c) { return min(dye.rgb * pow(dot(c, vec3(1.0 / 3.0)) / dye.a, 0.8), vec3(1.0)); }

#ifdef SITS
// the soft shade where someone sits on it: near his shell and under each foot
float rest_shade(vec3 w) {
	float o = 0.0;
	for (int i = 0; i < rests; i++) {
		if (rest_b[i].w > 1.5) continue;
		vec3 a = rest_a[i].xyz, ab = rest_b[i].xyz - a, v = w - a - ab * clamp(dot(w - a, ab) / (dot(ab, ab) + 1e-7), 0.0, 1.0); float r = rest_a[i].w, d = length(v) - r;
		o = max(o, (1.0 - smoothstep(0.0, 0.5 * r + 0.004, d)) * (0.6 - 0.4 * clamp(v.y / (r + 0.002), -1.0, 1.0)));      // deepest under him
	}
	return 1.0 - 0.8 * o;
}
#endif

void fragment() {
#ifdef PLUME
	if (!in_plume(plume, along, plume_m, max(length(fwidth(vec2(plume.x * plume_m.y, along * plume_m.x))), 1e-5))) discard;
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);      // (both faces of a plume look the way its bush does)
#endif
#ifdef SITS
	rest_dim = distance(wpos, rest_bound.xyz) < rest_bound.w ? rest_shade(wpos) : 1.0; float op = open_ * rest_dim;
#else
	float op = open_;
#endif
	vec3 c = lin(COLOR.rgb);
	vec3 heads = lin(fur.rgb), between = vec3(0.60, 0.52, 0.38);
	if (dye.a > 0.0) { c = dyed(c); heads = dyed(heads); between = vec3(0.50); }      // its polyps take the new colour too: they cover almost all of a cap
	if (fur.a > 0.003) {
		float px = length(fwidth(at_rest.xz)) / fur_m, seen = 1.0 - smoothstep(0.40, 0.95, px), head = 0.42;      // 0.42: the share of the skin the heads cover
		vec3 deep = c * between;
		if (seen > 0.0) {
			vec3 q = nearest_polyp(at_rest.xz / fur_m); float h = 1.0 - smoothstep(0.40 - 0.5 * px, 0.46 + 0.5 * px, q.z); head = mix(head, h, seen);
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(q.x, 0.0, q.y, 0.0)).xyz / length(MODEL_MATRIX[1].xyz) * (1.5 * h * seen * fur.a));      // each head is round
		}
		c = mix(c, mix(deep, heads, head), fur.a);
		// polyps lean together in tufts a finger wide: seen long after the single heads are gone. A cap is mostly looked at along its skin, where one point of the
		// picture reaches far across it but not wide, so three places along that reach are averaged instead of giving up
		vec2 dx = dFdx(at_rest.xz) / (fur_m * tuft), dy = dFdy(at_rest.xz) / (fur_m * tuft); vec2 lng = dot(dx, dx) > dot(dy, dy) ? dx : dy; float lm = length(lng), wide = abs(dx.x * dy.y - dx.y * dy.x) / max(lm, 1e-5);
		float far = 1.0 - smoothstep(0.35, 0.90, max(wide, lm / 3.0));
		if (far > 0.0) {
			vec3 q = vec3(0.0);
			for (int i = -1; i < 2; i++) { vec3 o = nearest_polyp(at_rest.xz / (fur_m * tuft) + 7.3 + lng * float(i) / 3.0); q += vec3(o.xy, smoothstep(0.18, 0.66, o.z)) / 3.0; }
			c *= 1.0 - 0.40 * (q.z - 0.45) * far * fur.a;
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(q.x, 0.0, q.y, 0.0)).xyz / length(MODEL_MATRIX[1].xyz) * (0.38 * far * fur.a));
		}
	}
	c *= 1.0 + tone * vec3(0.14, 0.06, -0.04);
#ifdef CROWN
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0); rim *= rim;
	c *= mix(stain, vec3(1.0), smoothstep(0.0, along < 0.0 ? 0.55 : 0.38, op));      // light that has come a long way through its flesh is the flesh's colour
	if (along >= 0.0) c = mix(c * mix(stain, vec3(1.0), 0.55), sqrt(c), 0.10 + 0.55 * rim);           // looked at along its wall an arm is thicker and paler, in the middle one sees into it
	else {
		c *= mix(vec3(1.0), sqrt(stain) * 1.25, rim) * (1.0 + 0.9 * rim);      // its thick wall glows along its edge, as velvet does
		#ifndef CARPET
		vec2 w_ = vec2(atan(at_rest.z, at_rest.x) * 9.5493, wall_.x * 20.0); w_.x += 0.5 * step(0.5, fract(floor(w_.y) * 0.5)); vec2 i_ = floor(w_), g = fract(w_) - 0.5 - 0.35 * (hash2(i_ + 3.0) - 0.5); float px = length(fwidth(at_rest)) / 0.010, big = 0.08 + 0.10 * hash2(i_).x;      // small pale knobs in loose rows up the wall, as it has them
		c = mix(c, sqrt(c) * vec3(1.0, 0.85, 1.0), 0.20 * wall_.y * smoothstep(0.35, 0.75, wall_.x) * (1.0 - smoothstep(big - 0.04, big + 0.10 + 0.5 * px, length(g))) * (1.0 - smoothstep(0.3, 0.9, px)));
#endif
	}
	float fine = 1.0 - smoothstep(0.5, 1.6, distance(wpos, CAMERA_POSITION_WORLD));
	if (fine > 0.0) { float m = cells(on_arm * 620.0), b = cells(on_arm * 190.0); c *= 1.0 + (along < 0.0 ? 0.4 : 1.0) * fine * (0.16 * (smoothstep(0.35, 0.75, m) - 0.5) + 0.22 * (b - 0.5)); }      // the brown grains of the plants that live in its skin, and soft blotches
#endif
	ALBEDO = c; ROUGHNESS = mix(0.42, 0.9, fur.a); gloss = wet * op * (1.0 - 0.95 * fur.a);
#ifdef CROWN
	if (along < 0.0) gloss *= 0.25;      // (its wall is velvet, not glass)
#endif
	 SPECULAR = gloss;
	AO = own_shade(mix(along < 0.0 ? wall_min : 0.35, 1.0, op)); AO_LIGHT_AFFECT = 0.0;
	float z = max(water_y - wpos.y, 0.0);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); float up = 0.5 + 0.5 * nw.y;
	vec3 bounce = ALBEDO * AO * w_bounce_at(z, nw.y); v_fr = vec3(1.0);      // style A's shared sand bounce, as on sand, stone and bodies
	if (water_fill_ao > 0.5) { v_fr = w_fill_here(wpos, nw, z, up); ALBEDO *= v_fr; }
	else { EMISSION = ALBEDO * AO * w_fill_at(z, up); AO = 0.0; }
	EMISSION += bounce;
	float thin = along < 0.0 ? 0.15 : mix(0.45, 1.0, smoothstep(0.3, 1.0, along));
#ifdef CROWN
	thin = along < 0.0 ? 0.7 : mix(0.6, 1.0, along) * (0.7 + 0.9 * rim) * glow;
#endif
	EMISSION += c * c * through_k * 0.8 * w_fill_at(z, 0.5) * place_share(wpos, -nw) * op * thin;      // the water's light comes through from behind as well
	BACKLIGHT = c * mix(vec3(1.0, 0.72, 0.62), vec3(1.0), 0.5) * through_k * thin;
}

void light() {
#ifdef CROWN
	// its own arms do not cut the sun with hard edges: the light sinks into the crown and loses itself there. Only what stands outside it throws a shadow on it
	float sun_att = LIGHT_IS_DIRECTIONAL && kept_v.w > 0.5 ? ATTENUATION * kept_free(wpos + water_sun_w * sun_way.y, 0.03, FRAGCOORD.xy, sea_god.y) : SUN_ATT(wpos);
#else
	float sun_att = SUN_ATT(wpos);
#endif
	float z = max(water_y - wpos.y, 0.0);
	vec3 corr = w_sun_at(z) * (LIGHT_IS_DIRECTIONAL ? water_lit_tint : vec3(1.0));   // the same warm sun as on sand and stone (sun_under)
	float px = (PROJECTION_MATRIX[3][3] > 0.5 ? 1.0 : length(wpos - INV_VIEW_MATRIX[3].xyz)) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float caus = caustic_sun_seen(SUN_SCREEN(wpos), wpos, water_y - wpos.y, water_sun_w, px, TIME, caustic_strength);
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = 1.0; }
	float nl = dot(NORMAL, LIGHT);
	vec3 lit_ = sun_att * LIGHT_COLOR / PI * corr * caus * mix(open_, 1.0, along < 0.0 ? 0.7 * wall_min : 0.25);
#ifdef SITS
	lit_ *= mix(1.0, rest_dim, 0.8);
#endif
#ifdef CROWN
	#ifdef CARPET
	float inn = LIGHT_IS_DIRECTIONAL ? smoothstep(0.17, 0.72, in_sun) : 1.0;
#else
	float inn = LIGHT_IS_DIRECTIONAL ? exp(-sink * sun_way.x) : 1.0;
#endif
	lit_ = sun_att * LIGHT_COLOR / PI * corr * caus * mix(along < 0.0 ? 0.45 : 0.68, 1.0, open_) * pow(vec3(inn), vec3(0.75, 1.20, 0.85));
#ifdef SITS
	lit_ *= mix(1.0, rest_dim, 0.8);
#endif
	float round_ = clamp((nl + 0.6) / 1.6, 0.0, 1.0); DIFFUSE_LIGHT += lit_ / v_fr * mix(stain * round_, vec3(1.0), round_) * round_;
#else
	DIFFUSE_LIGHT += lit_ / v_fr * clamp((nl + 0.35) / 1.35, 0.0, 1.0);                                        // soft flesh: the light creeps round
#endif
	DIFFUSE_LIGHT += lit_ * clamp((0.35 - nl) / 1.35, 0.0, 1.0) * BACKLIGHT / max(ALBEDO, vec3(1e-6)) * 0.75;      // ALBEDO carries the fill as well, so no v_fr here
	vec3 H = normalize(LIGHT + VIEW); float a = 0.16, d = max(dot(NORMAL, H), 0.0), q = d * d * (a * a - 1.0) + 1.0;
	SPECULAR_LIGHT += lit_ * gloss * 0.04 * a * a / (q * q) * max(nl, 0.0);      // never SPECULAR_AMOUNT (a lamp's own setting, 1 for the sun, not this skin's gloss) nor v_fr (the engine multiplies only diffuse light by ALBEDO)
}
