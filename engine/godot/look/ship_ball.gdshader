// THE SHIP'S CLEAR BALL FROM OUTSIDE (27 Dec 2026, Gary: "the glass needs some love too. 10/10 glass"; thread "Design and build the ships").
// What a ball of air behind thick acrylic does under water, worked out from the bend of the light and checked against a picture traced ray by ray (plans/ships/r11/src/glass_ref.py):
// acrylic is all but gone in water (1.49 against 1.33), the AIR inside is not. Light that comes in flat on it cannot get in and is thrown back whole: the outer part of the ball is a mirror,
// brighter than any glass in air. High on it lies the rippled sea with its bright window, round its waist the horizon, low on it the lit sand. Real: from 0.69 of the radius outward; here from
// `from` to `full`, so that she stays plain to see through the middle, and she is drawn her own size (the real ball would show her a quarter smaller).
// Needs render_priority 2, or the full-screen underwater view paints over it.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
uniform float inner = 0.921;      // the air's radius over the ball's: 1.11 of 1.205 m
uniform float from = 0.74; uniform float full = 0.97; uniform float mirror = 0.85; uniform float line = 0.30; uniform float sky_k = 0.10;
uniform float wide = 0.42;      // the waves in the mirror are drawn this much broader than they are: a ball squeezes them to grain, and grain is noise, not detail
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; PORT_VIEW(wpos); }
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
void fragment() {
	vec3 V = normalize(wpos - INV_VIEW_MATRIX[3].xyz); vec3 N = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); float c = clamp(-dot(N, V), 0.0, 1.0), s = sqrt(max(1.0 - c * c, 0.0));
	float under = smoothstep(0.0, 0.05, water_y - wpos.y);
	float o0 = asin(min(s, 0.9999)), o1 = asin(s * 1.333 / 1.49), o2 = asin(min(s * 1.333 / 1.49 / inner, 0.9999)), turn = PI - 2.0 * o2 - 2.0 * (o0 - o1);      // bent into the shell, thrown back by the air, bent out again
	vec3 e = normalize(N + V * c + vec3(1e-5)); vec3 r = normalize(V * cos(turn) + e * sin(turn));
	float k = smoothstep(from, full, s) * mirror * under; vec3 col = vec3(0.0);
	if (k > 0.004) col = around(wpos, r, length(fwidth(N))) * k;
	vec3 soft = w_fill_at(max(water_y - wpos.y, 0.0), 1.0); float rim = smoothstep(0.972, 0.992, s) * line + exp(-pow((s - from - 0.03) / 0.018, 2.0)) * line * 0.22;      // the shell seen end on, and where the mirror begins
	vec3 up = reflect(V, N); col += soft * (rim + sky_k * smoothstep(0.82, 0.97, up.y) * smoothstep(1.0, 0.7, c) * (1.0 - under)); 
	ALBEDO = col * water_exposure; ALPHA = clamp(k + rim * 0.4, 0.0, 1.0);
}
