// THE SMALL THINGS IN THE RIGHT DISPLAY, drawn in light (28 Dec 2026, thread "Design and build the ships"): the ship in small, and marks that shine. COLOR is the root of the colour, as in the ship's own model; a = how much it shines by itself, 0 = clear glass.
// Gary, 28 Dec: "make the ship into a bluish hologram. More minimal.": the ship is drawn by its outlines alone: a body of thin blue light, brightest where it turns away, dark where it faces the eye; no paint, no lamp shining on it.
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back, world_vertex_coords;
#include "res://look/small_sea_lens.gdshaderinc"
uniform float glow = 0.0; uniform float cut = 9.0;      // m over its middle: so far it has drawn itself, from the keel up (as the ship wakes)
varying vec3 n_; varying vec3 at_; varying float up_;
void vertex() { n_ = NORMAL; at_ = VERTEX; up_ = VERTEX.y - MODEL_MATRIX[3].y; VERTEX = into_case(VERTEX, INV_VIEW_MATRIX[3].xyz); }
void fragment() {
	if (up_ > cut || !through(at_, INV_VIEW_MATRIX[3].xyz)) discard;
	vec3 n = normalize(n_), v = normalize(INV_VIEW_MATRIX[3].xyz - at_), c = COLOR.rgb * COLOR.rgb; float l = clamp(dot(n, normalize(vec3(-0.62, 0.62, 0.48))) * 0.80 + 0.20, 0.0, 1.0);
	float f = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.6);
	if (COLOR.a < 0.04) ALBEDO = c * (0.12 + 0.30 * l + 0.95 * f + 0.9 * pow(clamp(dot(n, normalize(vec3(-0.45, 0.75, 0.48))), 0.0, 1.0), 40.0)) * glow;      // her clear ball: paler than the hull, bright at its edge, one light on it
	else if (COLOR.a < 0.5) { float e = 1.0 - clamp(dot(n, v), 0.0, 1.0); ALBEDO = (c * (0.16 + 0.46 * l + 0.60 * e * e) + vec3(0.36, 0.72, 1.0) * (0.05 + e * e * e * 0.40)) * glow; }
	else ALBEDO = c * mix(0.06 + 0.86 * l * l, 1.0, COLOR.a) * glow;
	if (COLOR.a < 0.5) ALBEDO *= 1.5;      // she is the brightest thing on the stage: a rock of the same blue behind her must not take her outline
	if (cut < 1.0) ALBEDO += vec3(0.50, 0.85, 1.0) * (exp((up_ - cut) / 0.0030) * 2.2 + exp((up_ - cut) / 0.014) * 0.55) * glow;
	ALBEDO = own_colour(ALBEDO);
}
