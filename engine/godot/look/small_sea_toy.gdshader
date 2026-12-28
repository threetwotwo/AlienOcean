// THE SMALL THINGS IN THE RIGHT DISPLAY, drawn in light (28 Dec 2026, thread "Design and build the ships"): the ship in small, and marks that shine. COLOR is the root of the colour, as in the ship's own model; a = how much it shines by itself.
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;
uniform float glow = 0.0;
varying vec3 n_; varying vec3 at_;
void vertex() { n_ = mat3(MODEL_MATRIX) * NORMAL; at_ = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() { vec3 n = normalize(n_), v = normalize(INV_VIEW_MATRIX[3].xyz - at_), c = COLOR.rgb * COLOR.rgb; float l = 0.30 + 0.75 * clamp(dot(n, normalize(vec3(-0.45, 0.75, 0.48))), 0.0, 1.0); ALBEDO = (c * mix(l, 1.0, COLOR.a) + (c + vec3(0.12, 0.30, 0.28)) * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.5) * 0.8) * glow; }
