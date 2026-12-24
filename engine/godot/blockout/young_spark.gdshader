// The light the young stir up, 0.1.0 (ecosystem thread, 24 Dec 2026): each beat of a tail makes the plankton beside it flash (blockout_stir.gdshader's colour and fade, much smaller), so four hundred fish of 7 mm can be seen going up in the dark.
// EACH points a fish take turns: one is lit where the tail beat, stays there with the water and fades; nothing here follows the fish. Real: plankton flashes in sheared water, and small swimmers set it off. Ours: how bright for so small a tail.
shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, depth_draw_never;
#include "res://blockout/young_way.gdshaderinc"
uniform float clock = 0.0;
uniform float nits_ = 4.0;             // cd/m2 at the moment they burst out
const int EACH = 4;
const float STEP = 0.17;               // s from one flash to the next
const vec3 HUE = vec3(0.02, 0.40, 1.0);
varying flat float nits;
void vertex() {
	vec4 c = INSTANCE_CUSTOM; float t = clock - c.x, turn = STEP * float(EACH), at = STEP * (float(INSTANCE_ID % EACH) + c.y); float lit = floor((t - at) / turn) * turn + at, a = t - lit;
	vec3 egg = MODEL_MATRIX[3].xyz; vec3 p = way(egg, max(lit, 0.0), c) + flow * a; float r = fract(sin(dot(vec2(lit, c.z), vec2(12.99, 78.23))) * 43758.5);
	vec3 off = p - eye; float l = max(length(off), 1e-3); p += off / l * 0.20 * exp(-l * l / 0.05);
	nits = t < 0.0 || lit < 0.0 || p.y > top_y - 0.15 ? 0.0 : nits_ * mix(1.0, 0.4, smoothstep(1.0, 9.0, t)) * (0.25 + 1.5 * r * r) * (1.0 - exp(-a / 0.012)) * exp(-a / 0.24);
	vec3 q = (VIEW_MATRIX * vec4(p, 1.0)).xyz; q += VERTEX * (nits > 0.004 ? max(0.0045, 0.0022 * length(q)) : 0.0);
	VERTEX = q; NORMAL = normalize(NORMAL); POSITION = PROJECTION_MATRIX * vec4(q, 1.0);
}
void fragment() { float edge = clamp(dot(NORMAL, VIEW), 0.0, 1.0); ALBEDO = HUE * nits * exp(-0.08 * length(VERTEX)); ALPHA = edge * edge; }
