// HOW NEAR THE ROCK IS, all round the small ship, as a car shows it when it parks (28 and 29 Dec 2026, Gary: "Instead of showing a big number 2.0 m try to indicate it visually via the hologram. Do it how smart cars do"; "how to improve readability"; thread "Design and build the ships").
// A shield of light stands between it and the rock, at the height of her lap, true to scale, just before what it speaks of. Nothing is drawn while a side is free. The nearer the rock, the closer it stands, the taller it is, and from pale gold
// it turns orange, then red; it beats when the hull is about to touch. Three signs for one thing, so that a glance tells it, also to an eye that can't tell red from green. (It was a flat line on the water: seen from this low it was as thin as a hair, and
// before rock in amber nobody saw it.) roof 1: the same as a ring over the ship, for what hangs above it.
// UV: x once round from ahead clockwise, y 0 its lower edge .. 1 its upper edge.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
#include "res://look/small_sea_lens.gdshaderinc"
uniform float gap[24];      // m of free water beyond the hull, 24 ways round, from ahead clockwise
uniform float turned = 0.0; uniform float range = 14.0; uniform float wide = 0.24; uniform float glow = 0.0; uniform float roof = 0.0;
uniform float hull = 1.9; uniform float lap = -0.45; uniform float top = 1.45;      // m from the ship's middle to where free water begins: sideways, how low the shield's middle stands, overhead
varying float x_; varying float y_; varying float tall_;
float room(float x) { int i = int(floor(x)) % 24; float f = fract(x), g = 1.0 - f; return (min(gap[(i + 23) % 24], 4.6) * g * g * g + min(gap[i], 4.6) * (3.0 * f * f * f - 6.0 * f * f + 4.0) + min(gap[(i + 1) % 24], 4.6) * (3.0 * g * g * g - 6.0 * g * g + 4.0) + min(gap[(i + 2) % 24], 4.6) * f * f * f) / 6.0; }      // a soft curve through what it feels
void vertex() {
	float a = UV.x * TAU, d = room(UV.x * 23.999), r = hull + max(d - 0.35, 0.15); vec3 way = vec3(sin(a), 0.0, -cos(a)); float cs = cos(turned), sn = sin(turned); way = vec3(cs * way.x + sn * way.z, 0.0, -sn * way.x + cs * way.z);
	x_ = UV.x * 23.999; y_ = UV.y; tall_ = mix(1.70, 0.60, smoothstep(0.5, 3.4, d));
	vec3 p = roof > 0.5 ? way * mix(1.05, 1.75, UV.y) + vec3(0.0, top + max(d - 0.25, 0.1), 0.0) : way * r + vec3(0.0, lap + (UV.y - 0.5) * tall_, 0.0);
	vec3 eye = INV_VIEW_MATRIX[3].xyz; VERTEX = into_case(MODEL_MATRIX[3].xyz + p * wide / range, eye); VERTEX += (eye - VERTEX) * 0.012;      // what lies between the ship and her eye is before the ship, what lies beyond it behind; a hand's breadth nearer, or bumps of the rock would bite into it
}
vec3 warm(float d) { vec3 c = mix(vec3(1.0, 0.36, 0.03), vec3(1.0, 0.80, 0.38), smoothstep(1.3, 2.8, d)); return mix(vec3(1.0, 0.035, 0.012), c, smoothstep(0.5, 1.4, d)); }
void fragment() {
	float d = room(x_), e = min(y_, 1.0 - y_), fw = max(fwidth(y_), 1e-5), bar = smoothstep(0.0, 1.6, e / fw), line = 1.0 - smoothstep(1.2, 3.2, e / fw);
	float here = 1.0 - smoothstep(2.9, 3.7, d);      // where the rock ends it bends away and fades
	float beat = d < 0.45 ? 0.72 + 0.28 * cos(TIME * 14.0) : 1.0;
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; vec2 p = on_pane(w, INV_VIEW_MATRIX[3].xyz); float seen = bar * here * smoothstep(-0.002, -0.014, pane_edge(p, 0.052)) * glow, full = mix(0.92, 0.55, smoothstep(0.8, 3.2, d));
	ALBEDO = own_colour(warm(d)) * beat * mix(full, 1.35, line) * seen; ALPHA = mix(full * 0.9, 0.95, line) * seen;      // unshaded = already in the camera's units
}
