// WHAT DRIFTS THROUGH THE SHIP'S LAMP LIGHT (28 Dec 2026, thread "Design and build the ships"): a few fine specks that stand still in the sea and flash as they cross a beam, so that one sees the light itself and how fast one goes.
// The sea's own drift (look/marine_snow_quads.gdshader) ends 2.5 m from the eye, and that is still inside her cabin. One draw of small squares; each has its place in a box of water that goes with the ship and comes back in on the other side.
// Nothing is drawn that no lamp meets. Unshaded = in the camera's units.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
uniform vec3 lamp_a; uniform vec3 lamp_b; uniform vec3 way_a = vec3(0.0, 0.0, -1.0); uniform vec3 way_b = vec3(0.0, 0.0, -1.0);
uniform float core = 0.32; uniform float lit = 0.0; uniform vec3 colour = vec3(1.0, 0.60, 0.28); uniform vec3 middle;      // where the box's middle is
const float BOX = 11.0; const vec3 TAKES = vec3(0.30, 0.075, 0.060);
varying flat vec3 light_; 
float meets(vec3 p, vec3 lamp, vec3 way) { vec3 d = p - lamp; float z = dot(d, way); if (z < 0.3) return 0.0; float r = length(d - way * z) / (0.12 + core * z); return exp(-1.6 * r * r) / (1.0 + 2.5 * core * core * z * z); }
void vertex() {
	vec4 h = INSTANCE_CUSTOM; vec3 p = h.xyz * BOX + vec3(sin(TIME * 0.11 + h.x * 40.0), sin(TIME * 0.07 + h.y * 40.0) * 0.6 - TIME * 0.012, sin(TIME * 0.09 + h.z * 40.0)) * 0.12; p = middle + mod(p - middle + BOX * 0.5, BOX) - BOX * 0.5;
	vec3 eye = CAMERA_POSITION_WORLD; float far = distance(p, eye), l = meets(p, lamp_a, way_a) + meets(p, lamp_b, way_b); vec3 b = abs(p - middle) / (BOX * 0.5); l *= 1.0 - smoothstep(0.85, 1.0, max(b.x, max(b.y, b.z)));
	float dot_ = far * 1.3 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5), size = 0.0016 + 0.0034 * h.w * h.w, drawn = max(size, dot_);      // m; never finer than a dot of the picture, fainter instead
	light_ = colour * exp(-TAKES * (far + distance(p, lamp_a))) * l * lit * 1.6 * (size * size) / (drawn * drawn);
	vec3 to = normalize(eye - p), side = normalize(cross(vec3(0.0, 1.0, 0.0), to)), up = cross(to, side); vec2 c = UV - 0.5; VERTEX = l * lit > 0.004 ? p + (side * c.x + up * c.y) * drawn * 4.0 : vec3(0.0, -9999.0, 0.0);
}
void fragment() { float r = length(UV - 0.5) * 4.0; ALBEDO = light_ * exp(-r * r * 1.4); }
