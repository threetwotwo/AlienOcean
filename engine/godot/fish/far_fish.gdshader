// A fish of a far group 0.2.0 (ecosystem thread, 24 Dec 2026; adapters/godot/far_life.gd): about 31 triangles, for a fish under 14 pixels long (far_life.gd OWN_PX; longer ones are the school's own fish). The script says once a frame where the group is on its
// round; where each fish is in it, how it drifts, turns and beats its tail is worked out here, so a fish more costs the script nothing. far_life.gd place() is the same sum for the checks: change both.
shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
// THE LIGHT IS EVERY OTHER FISH'S (look/creature_light, 30 Dec 2026). Until then this shader had a sum of its own: always the whole sun, no light net, no drifting shade, no rock's shadow, and from below the
// sunlit sand's raw cream, which filled the shade side: a school of evenly lit paper fish, warm in cold water. The same faults had been cured in the school's light on 12 and 24 Dec and never came here.
// So: no light of its own in any fish's shader (tests/test_far_belong.gd B3).
#include "res://look/creature_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"

uniform sampler2D rounds : filter_nearest, repeat_disable;      // a row a round: N + 1 points of it, evenly spaced (world, m)
instance uniform vec4 on_round;      // m along the round, the way it goes (1 / -1), s since it last turned about, m/s
instance uniform vec4 round_is;     // the round's row, its length (m), the tail's beat (rad), s of its clock
instance uniform float reach = 0.09;      // body lengths the tail swings out to a side
const float TURN_S = 0.9;       // as far_life.gd

vec3 at(float s, int row, int n) { float u = mod(s, round_is.y) / round_is.y * float(n); int k = min(int(u), n - 1); return mix(texelFetch(rounds, ivec2(k, row), 0).xyz, texelFetch(rounds, ivec2(k + 1, row), 0).xyz, u - float(k)); }

void vertex() {
	// INSTANCE_CUSTOM: m behind the first, m to the side, m up, its phase (rad); the instance's scale = its length
	float size = length(MODEL_MATRIX[1].xyz), ph = INSTANCE_CUSTOM.w; int row = int(round_is.x + 0.5), n = textureSize(rounds, 0).x - 1;
	float s = on_round.x - INSTANCE_CUSTOM.x; vec3 p = at(s, row, n), f = normalize(at(s + 0.6, row, n) - at(s - 0.6, row, n));
	vec3 side = normalize(vec3(-f.z, 0.0, f.x)); float w = 0.35 + 0.05 * ph;
	p += side * (INSTANCE_CUSTOM.y + 0.30 * sin(w * round_is.w + ph)); p.y += INSTANCE_CUSTOM.z + 0.12 * sin(0.7 * w * round_is.w + 2.0 * ph);
	float t = clamp((on_round.z - 0.5 * fract(ph * 3.7)) / TURN_S, 0.0, 1.0), r = 3.14159265 * (on_round.y > 0.0 ? 1.0 - t : t);      // each turns about in its own moment
	vec3 h = f * cos(r) + side * sin(r) + side * (0.30 * w * cos(w * round_is.w + ph) / max(abs(on_round.w), 0.2));
	vec3 x = normalize(h), z = normalize(cross(x, vec3(0.0, 1.0, 0.0))), y = cross(z, x);
	vec3 v = VERTEX; float b = clamp(0.5 - v.x, 0.0, 1.3), beat = round_is.z + ph;
	v.z += reach * (0.12 + 0.88 * b * b) * sin(beat - 5.5 * b);
	vec3 wp = p + (x * v.x + y * v.y + z * v.z) * size, wn = x * NORMAL.x + y * NORMAL.y + z * NORMAL.z;
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz; NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	cl_wpos = wp; CREATURE_PLACE
	PORT_VIEW(wp);
}

void fragment() {
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	cl_dalb = COLOR.rgb; cl_n = NORMAL; cl_fill = vec3(1.0); cl_bl = 0.0; cl_mir = vec4(0.0);
	ALBEDO = vec3(0.0); SPECULAR = 0.0; METALLIC = 0.0; ROUGHNESS = 0.8;
	EMISSION = COLOR.rgb * (cl_wpos.y < water_y ? creature_fill_veiled(water_y - cl_wpos.y, 0.5 + 0.5 * wn.y) : water_amb_ref);
	EMISSION = creature_in_water(EMISSION, INV_VIEW_MATRIX[3].xyz);
}
