// THE LEFT DISPLAY (26 Dec 2026, thread "Design and build the ships"; as it is now 28 Dec 2026, Gary: "silhouette is right. But far from 10/10"): what Atlas's camera sees, as bright by day as by night, behind a pane of glass with a ground edge.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/display_glass.gdshaderinc"
#include "res://look/atlas_sight.gdshaderinc"
uniform sampler2D page : source_color, filter_linear_mipmap;      // words for who climbs in (cockpit.gd)
uniform vec2 size = vec2(0.410, 0.228);      // m
uniform float glow = 0.0;      // 0 = off
uniform float words = 0.0;      // 1 = the page, over everything
uniform sampler2D seen : filter_linear;      // what Atlas's camera sees (adapters/godot/atlas_lens.gd), drawn as he sees it (look/atlas_sight.gdshaderinc)
uniform vec4 mark = vec4(0.5, 0.5, 0.1, 0.0);      // what he looks at
uniform float iris = 0.0;      // how far his picture has come up: a round opening from the middle, 1 = all of it
uniform float shut = 0.0;      // how far his eyelids are closed
const float BORDER = 0.0062;      // m of black between the frame and the picture, as on any good screen
varying vec3 w_;
void vertex() { w_ = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = (vec2(UV.x, 1.0 - UV.y) - 0.5) * size; vec2 q = abs(p) - size * 0.5 + 0.052; float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.052; if (d > 0.0) discard;
	float r = length(p) / length(size * 0.5), px = max(fwidth(d), 1e-6), in_ = smoothstep(-0.8, 1.2, (-BORDER - d) / px); vec3 c = vec3(0.004, 0.020, 0.024) * (1.0 - 0.6 * r * r);      // at rest: dark glass with a breath of light in it
	if (iris > 0.0) {      // a dark ring where it opens, a little darker toward its rim as any lens is
		float e = iris * 1.12 - r; float w = max(fwidth(r), 1e-4); vec3 s = pow(atlas_sight(seen, (UV - 0.5) * size / (size - 2.0 * BORDER) + 0.5, 1.0 / vec2(textureSize(seen, 0)), mark), vec3(2.2)) * (1.0 - 0.34 * r * r) * (1.0 - 0.30 * exp((d + BORDER) / 0.007));
		float lid = 1.0 - shut * 1.05 - abs(p.y) / (size.y * 0.5) * (1.0 - 0.18 * p.x * p.x / (size.x * size.x * 0.25)); s *= smoothstep(-0.02, 0.05, lid);
		c = mix(c, vec3(0.0), smoothstep(-0.10, -0.02, e)); c = mix(c, s, smoothstep(-w, w, e));
	}
	if (words > 0.0) c = mix(c, texture(page, UV).rgb, words);
	ALBEDO = c * glow * in_ + vec3(0.0016, 0.0030, 0.0036) + ground_edge(w_, normalize(INV_VIEW_MATRIX[3].xyz - w_), mat3(MODEL_MATRIX), p, size * 0.5, 0.052, d);      // unshaded = already in the camera's units
}
