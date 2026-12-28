// HOW NEAR THE ROCK IS, all round the small ship, as a car shows it when it parks (28 Dec 2026, Gary: "Instead of showing a big number 2.0 m try to indicate it visually via the hologram. Do it how smart cars do"; thread "Design and build the ships").
// Curved bands lie round it at the height of her lap, STEP m apart and true to scale, so that a band lights just before the rock it speaks of. Nothing is drawn while a side is free; on a side that is not, the band where the rock begins is bright and the
// ones between it and the hull are faint: they are the room that is left. Far off pale gold, nearer orange, at the end red, and it beats when the hull is about to touch. roof 1: the same as rings over the ship, for what hangs above it.
// UV: x once round from ahead clockwise, y 0 at the hull .. 1 where the last band ends.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
#include "res://look/small_sea_lens.gdshaderinc"
uniform float gap[24];      // m of free water beyond the hull, 24 ways round, from ahead clockwise
uniform float turned = 0.0; uniform float range = 14.0; uniform float wide = 0.24; uniform float glow = 0.0; uniform float roof = 0.0;
uniform float hull = 2.35; uniform float lap = -0.45; uniform float top = 1.45;      // m from the ship's middle to where the bands begin: sideways, how low they lie, overhead
const float STEP = 0.8; const float BANDS = 5.0;
varying vec2 at_;
void vertex() {
	float a = UV.x * TAU, r = UV.y * STEP * BANDS; vec3 way = vec3(sin(a), 0.0, -cos(a)); float cs = cos(turned), sn = sin(turned); way = vec3(cs * way.x + sn * way.z, 0.0, -sn * way.x + cs * way.z);
	vec3 p = roof > 0.5 ? way * (1.75 - 0.18 * r) + vec3(0.0, top + r, 0.0) : way * (hull + r) + vec3(0.0, lap, 0.0); at_ = vec2(UV.x * 24.0, r);
	VERTEX = into_case(MODEL_MATRIX[3].xyz + p * wide / range, INV_VIEW_MATRIX[3].xyz);
}
vec3 warm(float d) { vec3 c = mix(vec3(1.0, 0.30, 0.02), vec3(1.0, 0.66, 0.22), smoothstep(1.4, 3.2, d)); return mix(vec3(1.0, 0.045, 0.012), c, smoothstep(0.5, 1.5, d)); }
void fragment() {
	float x = at_.x; int i = int(floor(x)) % 24; float f = smoothstep(0.0, 1.0, fract(x)), d = mix(gap[i], gap[(i + 1) % 24], f), n = floor(at_.y / STEP), in_ = fract(at_.y / STEP);
	float fw = max(fwidth(at_.y / STEP), 1e-5), bar = clamp((min(in_ - 0.10, 0.80 - in_)) / fw + 0.5, 0.0, 1.0);      // the band, with free room between it and the next
	float e = 0.10, here = smoothstep(n * STEP - e, n * STEP + e, d) * (1.0 - smoothstep((n + 1.0) * STEP - e, (n + 1.0) * STEP + e, d)); if (n < 0.5) here = 1.0 - smoothstep(STEP - e, STEP + e, d); here *= 1.0 - smoothstep(0.9, 1.8, abs(gap[i] - gap[(i + 1) % 24]));      // where a rock ends the arc ends with it, it does not climb down band by band
	float room = step((n + 1.0) * STEP, d) * (1.0 - smoothstep(STEP * BANDS - 0.6, STEP * BANDS, d)), beat = d < 0.45 ? 0.72 + 0.28 * cos(TIME * 14.0) : 1.0;
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; vec2 p = on_pane(w, INV_VIEW_MATRIX[3].xyz); float seen = smoothstep(-0.002, -0.020, pane_edge(p, 0.052));
	ALBEDO = warm(d) * (here * beat * mix(1.25, 0.80, smoothstep(0.8, 4.0, d)) + 0.075 * room) * bar * seen * glow;      // unshaded = already in the camera's units
}
