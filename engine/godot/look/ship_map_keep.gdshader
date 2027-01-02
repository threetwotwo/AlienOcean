// WHAT THE SHIP'S MAP REMEMBERS (29 Dec 2026, thread "Design and build the ships"): the heights of all it has gone over, as a square of 256 m that is wrapped round the world (adapters/godot/ship_map.gd draws it once every 12 m of way).
// Each time only the newest look of the sea floor map (sea_floor_map.gd: tops of rock and coral, 19 cm a dot) is written in, half a metre a dot; what lies too far behind is wiped before its place is used again. g = how well it knows the ground, r = world y times g.
// 2 Jan 2027: the newest look goes in softly round its edge (SOFT) and is laid OVER what was known, so the two never make a seam and what she knows ends softly. Before, it ended in a hard wavy line, like torn paper.
// Laid over means read first: the picture's memory must be wiped before the first look (ship_map.gd CLEAR_MODE_ONCE), or the leftovers of a fresh start (not a number) stay for ever and the map stays dark.
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
uniform sampler2D tops : filter_linear;
uniform vec4 org;      // the newest look: middle x, z, m across
const float SPAN = 256.0;
const float KNOWS = 47.0;      // m round the middle of a look that go into the map: a round piece, so that what she knows has no corners
const float SOFT = 11.0;      // m: over this much it ends
void fragment() {
	vec2 p = org.xy + mod(UV * SPAN - org.xy + SPAN * 0.5, SPAN) - SPAN * 0.5, d = p - org.xy; float r = length(d);
	float h = 0.0, n = 0.0; for (int k = 0; k < 4; k++) { vec4 t = textureLod(tops, d / org.z + 0.5 + (vec2(float(k & 1), float(k >> 1)) - 0.5) * 0.28 / org.z, 0.0); if (t.a > 0.5) { h += t.r / max(t.g, 1e-4); n += 1.0; } }
	float f = n > 0.5 ? 1.0 - smoothstep(KNOWS - SOFT, KNOWS, r) : 0.0, wipe = max(abs(d.x), abs(d.y)) > SPAN * 0.5 - 26.0 ? 1.0 : 0.0;
	COLOR = vec4(h / max(n, 1.0) * f, f, 0.0, max(f, wipe));
}
