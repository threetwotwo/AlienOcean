// THE SHIP'S CLEAR BALL FROM OUTSIDE (27 Dec 2026, Gary: "the glass needs some love too. 10/10 glass"; thread "Design and build the ships").
// What a ball of air behind thick acrylic does under water, worked out from the bend of the light and checked against a picture traced ray by ray (plans/ships/r11/src/glass_ref.py):
// acrylic is all but gone in water (1.49 against 1.33), the AIR inside is not. Light that comes in flat on it cannot get in and is thrown back whole: the outer part of the ball is a mirror,
// brighter than any glass in air. High on it lies the rippled sea with its bright window, round its waist the horizon, low on it the lit sand. Real: from 0.69 of the radius outward; here from
// `from` to `full`, so that she stays plain to see through the middle, and she is drawn her own size (the real ball would show her a quarter smaller).
// THE WALL IS SEEN (28 Dec 2026). Truly drawn, 10 cm of acrylic vanish: the glass bends the light so (1.49 x 0.921 > 1.333) that the air inside looks as wide as the ball, and a wall fit for 200 m reads
// as a soap bubble. So the air is drawn at its own width, and past it, from `inner` to the ball's edge, lies a ring of clear glass: half as wide as the wall is thick (vessel_rig.gd SHOWN; Gary: "Yes, but thinner").
// What lies behind the ball is bent in look/ship_lens.gdshaderinc.
// Needs render_priority 2, or the full-screen underwater view paints over it.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/ship_cast.gdshaderinc"
#include "res://look/ship_pane.gdshaderinc"
#ifdef WET      // over the sea: rain and sea water on the glass (adapters/godot/wet_body.gd)
#define WET_GLASS
#include "res://look/sky_dome.gdshaderinc"
#include "res://look/wet.gdshaderinc"
#endif
uniform float worn_k = 1.0;      // how plainly one sees scratches (look/ship_pane.gdshaderinc)
uniform float inner = 0.96;      // where the ring begins, of the ball's radius (vessel_rig.gd WINDOW, WALL, SHOWN)
uniform float from = 0.76; uniform float full = 0.95; uniform float mirror = 0.85;      // high up, where the sea's bright window lies in it
uniform float from_low = 0.935; uniform float mirror_low = 0.35;      // from her elbows down it mirrors nothing but sand, which is no reflection to the eye but fog: it hid the cabin's floor and her shoes (1 Jan 2027, two blind judges: "a thick, milky green rim and a foggy fade"), and over the black desk its soft edge looked like a blur
//      (2 Jan, the judges: "Towards the bottom the glass fades into a blurry dark edge."). So there it keeps to the last finger before the ring, and the ring's own line of light ends it
uniform float ring_k = 0.92; uniform float clear_k = 0.70; uniform float ship_k = 0.50; uniform float soft_r = 0.035; uniform vec3 stain = vec3(0.30, 0.08, 0.06);
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap; uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float line = 0.45; uniform float sky_k = 0.10;
uniform float wide = 0.42;      // the waves in the mirror are drawn this much broader than they are: a ball squeezes them to grain, and grain is noise, not detail
uniform float made = 0.55;      // how plainly one sees what the casting left (look/ship_cast.gdshaderinc)
uniform float ball_r = 1.26;      // m (vessel_rig.gd WINDOW)
varying vec3 wpos; varying vec3 on_ball;
// The model is a ball of 84 flat sides; what is seen is a true ball, met by the line of sight (29 Dec 2026; Gary: "Cockpit artifacts ... could use cleaning": its many-sided edge missed the frame's rubber by a dot here and there, a row of dark dashes).
// So the model is drawn a little larger, by what its sides cut off and a dot and a half of the picture, and the true ball ends inside it with a soft edge
void vertex() { on_ball = VERTEX; float dot_ = length((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y); VERTEX += normalize(VERTEX) * min(0.002 + 1.5 * dot_, 0.03); wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; PORT_VIEW(wpos); }
// the light that comes to p from direction r: water, then the rippled surface from below or the sand
vec3 around(vec3 p, vec3 r, float px) {
	float z = max(water_y - p.y, 0.05); vec3 sun = vec3(0.0, 1.0, 0.0);
	if (r.y > 0.0) {
		float L = min(z / max(r.y, 0.02), 80.0); vec2 q = (p.xz + r.xz * L) * wide;
		float net = caustic_net(vec3(q.x, water_y - 2.2, q.y), 2.2, sun, max(px * L * wide, 0.05), TIME);      // the same waves that draw the light on the sand
		float sky = smoothstep(0.46, 0.80, r.y + clamp(net - 1.0, -0.8, 1.6) * 0.16);      // Snell's window, its edge broken by the waves
		vec3 window = (water_ek0 * water_sky_hue * 1.777 / PI + water_es0 * 0.05) * (0.55 + 0.45 * net); vec3 back = w_floor_nits() * w_unified_T(max(water_y - water_floor_y, 0.5)) * (0.75 + 0.25 * net);
		return w_glow(r, z, L) + w_unified_T(L) * mix(back, window, sky);
	}
	float L = w_floor_dist(r, z); if (L < 0.0 || L > 80.0) return w_glow(r, z, 80.0);
	vec2 q = (p.xz + r.xz * L) * wide; float net = caustic_net(vec3(q.x, water_floor_y, q.y), max(water_y - water_floor_y, 0.3), water_sun_w, max(px * L * wide, 0.05), TIME);
	return w_glow(r, z, L) + w_unified_T(L) * w_floor_nits() * (0.60 + 0.40 * net);
}
// In the ring a line of sight meets glass only, up to 0.7 m of it: it shows what lies behind, bent a little the way a solid ball bends it (clear_k; sand creeps over the top, blue under the belly),
// a breath of sea green, and a line of light where the wall begins and where it ends. Of the ship itself it shows half (ship_k): all of it, and the dark arch makes a rubber ring of the glass.
void fragment() {
	vec3 ctr = MODEL_MATRIX[3].xyz, eye = INV_VIEW_MATRIX[3].xyz; float R = ball_r; vec3 V = normalize(wpos - eye), to = ctr - eye; float mid = dot(to, V), s = length(to - V * mid) / R, px = max(fwidth(s), 1e-4), whole = clamp((1.0 - s) / px, 0.0, 1.0); s = min(s, 1.0);
	float c = sqrt(1.0 - s * s), far = mid - R * c; vec3 at_ = eye + V * far, N = normalize(at_ - ctr); float nx = length(fwidth(N)), px_n = nx * 0.7;
	float under = smoothstep(0.0, 0.05, water_y - wpos.y); vec3 e = normalize(N + V * c + vec3(1e-5)), soft = w_fill_at(max(water_y - wpos.y, 0.0), 1.0);
	bool wall = s > inner; vec3 p = at_, r; float k;
	if (wall) { float a = asin(min(s, 0.9999)), o = asin(s * 1.333 / 1.49), b = a - o; p += (V * cos(b) - e * sin(b)) * 2.0 * R * cos(o); r = normalize(mix(V * cos(2.0 * b) - e * sin(2.0 * b), V, clear_k)); p = mix(p, at_, clear_k); k = ring_k * under; }      // clear_k: how little it bends, 1 = one sees straight through. Bent by the full 1.49 it was a pane of blue and green round her (1 Jan 2027). It stays a picture of its own all the same: made see-through, it let the cabin's floor shine in it, which ends right at the glass
	else { float turn = PI - 2.0 * asin(s / inner); r = normalize(V * cos(turn) + e * sin(turn)); float low = smoothstep(0.60, 0.05, N.y), m = smoothstep(mix(from, from_low, low), full, s); k = mix(m, m * m, low) * mix(mirror, mirror_low, low) * under; }      // the air throws it back whole
	vec3 col = vec3(0.0); if (k > 0.004) col = around(p, r, nx);
	if (wall && k > 0.004) {      // what of the ship itself lies there, from four looks close together: its edges melt a little
		vec4 q = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p + r * 0.15, 1.0)); vec2 uv = q.xy / q.w * 0.5 + 0.5, off = vec2(PROJECTION_MATRIX[0][0], abs(PROJECTION_MATRIX[1][1])) * 0.5 * soft_r / q.w; off = min(off, 2.0 / VIEWPORT_SIZE); vec4 ship = vec4(0.0);
		for (int i = 0; i < 4; i++) {
			vec2 at = uv + off * (i < 2 ? vec2(float(i) * 2.0 - 1.0, 0.4) : vec2(0.4, float(i) * 2.0 - 5.0)); vec4 w = INV_PROJECTION_MATRIX * vec4(at * 2.0 - 1.0, texture(depth_tex, at).r, 1.0);
			ship += vec4(textureLod(screen_tex, at, 2.0).rgb, 1.0) * smoothstep(far + 3.2, far + 2.6, length(w.xyz / w.w)) * 0.25;
		}
		vec3 T = w_unified_T(far); col = mix(col, ship.rgb / max(ship.a, 1e-3) * T / water_exposure + soft * (1.0 - T) * 0.2, ship.a * ship_k);
	}
	float way = 2.0 * R * (c - sqrt(max(inner * inner - s * s, 0.0)));      // m of glass on this line of sight: 0.1 through the middle, 0.7 just past the air
	col *= k * exp(-max(way - 0.1, 0.0) * stain);
	// lines of light: where the wall begins and where it ends
	float l = (exp(-pow((s - inner) / max(0.006, px), 2.0)) * 0.8 + smoothstep(0.985 - px, 0.995, s)) * line * (0.35 + 0.65 * smoothstep(-0.6, 0.8, N.y));
	vec3 up = reflect(V, N); col += soft * (l + sky_k * smoothstep(0.82, 0.97, up.y) * smoothstep(1.0, 0.7, c) * (1.0 - under));
	col += cast_light(soft) * made * cast_joint(normalize(on_ball), px_n) * smoothstep(1.0, 0.93, s) * under;
	if (pane_n > 0) { vec2 h = pane_lines(on_ball, length(fwidth(on_ball)) * 0.7, normalize(normalize(water_sun_w - V) * mat3(MODEL_MATRIX))) * smoothstep(1.0, 0.90, s) * worn_k; col += soft * (0.30 * h.x + 0.9 * h.y) * under; }
	float hides = clamp(k + l * 0.4, 0.0, 1.0);
#ifdef WET
	mat3 own_ = mat3(MODEL_MATRIX); vec3 n_ = N * own_; vec4 w_ = wet_glass(n_ * R, n_, own_, V, far * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y) / max(sqrt(c), 0.35)) * smoothstep(-0.02, 0.03, wpos.y - wet_sea_y(wpos)); col = col * (1.0 - w_.a) + w_.rgb; hides = mix(hides, 1.0, w_.a);
#endif
	ALBEDO = col * water_exposure * whole; ALPHA = hides * whole;
}
