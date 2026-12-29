// WHAT THE SHIP'S MAP REMEMBERS (29 Dec 2026, thread "Design and build the ships"): the heights of all it has gone over, as a square of 256 m that is wrapped round the world (adapters/godot/ship_map.gd draws it once every 12 m of way).
// Each time only the newest look of the sea floor map (sea_floor_map.gd: tops of rock and coral, 19 cm a dot) is written in, half a metre a dot; what lies too far behind is wiped before its place is used again. r = world y, a = 1 where it knows the ground.
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D tops : filter_linear;
uniform vec4 org;      // the newest look: middle x, z, m across
uniform float all_ = 1.0;      // 1 = forget everything else
const float SPAN = 256.0;
const float KNOWS = 45.0;      // m round the middle of a look that go into the map: a round piece, so that what she knows has no corners
void fragment() {
	vec2 p = org.xy + mod(UV * SPAN - org.xy + SPAN * 0.5, SPAN) - SPAN * 0.5, d = p - org.xy; float r = length(d) + 1.6 * sin(atan(d.y, d.x) * 5.0) + 0.9 * sin(atan(d.y, d.x) * 13.0 + 1.0);
	float h = 0.0, n = 0.0; for (int k = 0; k < 4; k++) { vec4 t = textureLod(tops, d / org.z + 0.5 + (vec2(float(k & 1), float(k >> 1)) - 0.5) * 0.28 / org.z, 0.0); if (t.a > 0.5) { h += t.r / max(t.g, 1e-4); n += 1.0; } }
	if (r < KNOWS && n > 0.5) COLOR = vec4(h / n, 0.0, 0.0, 1.0);
	else if (all_ > 0.5 || max(abs(d.x), abs(d.y)) > SPAN * 0.5 - 26.0) COLOR = vec4(0.0);
	else discard;
}
