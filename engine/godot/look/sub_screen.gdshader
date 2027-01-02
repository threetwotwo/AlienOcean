// THE LEFT DISPLAY (26 Dec 2026, thread "Design and build the ships"; as it is now 29 Dec 2026, Gary: "minimap too in the left display, as the primary feed. Switch to atlas feed only when something important catches her eye"): the map of the sea round the ship
// (look/ship_map.gdshaderinc); Atlas's picture opens in it from the place where he is, and goes back there. Behind a gently curved pane of glass with a ground edge, and drawn in fine lines (look/display_glass.gdshaderinc).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/display_glass.gdshaderinc"
#include "res://look/atlas_sight.gdshaderinc"
#include "res://look/ship_map.gdshaderinc"
uniform sampler2D page : source_color, filter_linear_mipmap;      // words for who climbs in (cockpit.gd)
uniform vec2 size = vec2(0.410, 0.228);      // m
uniform float glow = 0.0;      // 0 = off
uniform float words = 0.0;      // 1 = the page, over everything
uniform sampler2D seen : filter_linear;      // what Atlas's camera sees (adapters/godot/atlas_lens.gd), drawn as he sees it (look/atlas_sight.gdshaderinc)
uniform vec4 mark = vec4(0.5, 0.5, 0.1, 0.0);      // what he looks at
uniform float iris = 0.0;      // how far his picture has come up: a round opening, 1 = all of it
uniform vec2 iris_at = vec2(0.0);      // m on the glass: where it opens, his own place on the map
uniform float shut = 0.0;      // how far his eyelids are closed
const float BORDER = 0.0062;      // m of black between the frame and the picture, as on any good screen
varying vec3 w_;
void vertex() { w_ = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; map_roof = map_under(); }
void fragment() {
	vec2 p = (vec2(UV.x, 1.0 - UV.y) - 0.5) * size; vec2 q = abs(p) - size * 0.5 + 0.052; float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.052; if (d > 0.0) discard;
	float r = length(p) / length(size * 0.5), px = max(fwidth(d), 1e-6), in_ = smoothstep(-0.8, 1.2, (-BORDER - d) / px); float over = max(d + BORDER, 0.0); vec3 c = ship_map(p - pane_out(p, size * 0.5, 0.052) * over) * (1.0 - 0.25 * exp(-abs(d + BORDER) / 0.010));
	if (iris > 0.0) {      // a dark ring where it opens, a little darker toward its rim as any lens is
		float e = (iris * 1.05 * (length(size * 0.5) + length(iris_at)) - length(p - iris_at)) / length(size * 0.5); float w = max(fwidth(r), 1e-4); vec3 s = pow(atlas_sight(seen, (UV - 0.5) * size / (size - 2.0 * BORDER) + 0.5, 1.0 / vec2(textureSize(seen, 0)), mark), vec3(2.2)) * (1.0 - 0.34 * r * r) * (1.0 - 0.30 * exp((d + BORDER) / 0.007));
		float lid = 1.0 - shut * 1.05 - abs(p.y) / (size.y * 0.5) * (1.0 - 0.18 * p.x * p.x / (size.x * size.x * 0.25)); s *= smoothstep(-0.02, 0.05, lid);
		c = mix(c, vec3(0.0), smoothstep(-0.10, -0.02, e)); c = mix(c, s * (1.0 + 0.6 * optics * (1.0 - smoothstep(0.55, 1.0, iris))), smoothstep(-w, w, e));      // it comes up a little too bright and settles, as a tube does
		vec2 o = p - vec2(-0.5, 0.5) * size - vec2(0.034, -0.030); float sign_ = map_atlas(o / 0.0125) * 0.0125; float up = smoothstep(0.7, 1.0, iris); c *= 1.0 - 0.75 * up * (1.0 - smoothstep(0.0, 0.0060, sign_)); c = mix(c, vec3(1.0, 0.98, 0.92), up * (1.0 - smoothstep(-px, px, sign_)));      // whose eyes these are: his sign, the same as on the map and on his key
	}
	if (words > 0.0) c = mix(c, texture(page, UV).rgb, words);
	vec2 strike = tube_strike(p, size * 0.5); c = c * strike.x + STROKE * strike.y;
	c *= (1.0 + mix(0.085, 0.13, iris) * tube_lines(p, size * 0.5)) * tube_round(p, size * 0.5); vec3 v = normalize(INV_VIEW_MATRIX[3].xyz - w_); mat3 axes = mat3(MODEL_MATRIX);
	ALBEDO = c * glow * max(in_, optics * 0.30 * exp(-over / 0.0021)) + vec3(0.0016, 0.0030, 0.0036) + ground_edge(w_, v, axes, p, size * 0.5, 0.052, d) + tube_sheen(w_, v, axes, p, size * 0.5);      // unshaded = already in the camera's units
}
