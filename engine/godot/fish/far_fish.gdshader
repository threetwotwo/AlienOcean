// A fish of a far group 0.1.0 (ecosystem thread, 24 Dec 2026; adapters/godot/far_life.gd): about 31 triangles, for a fish some 5 to 25 pixels long. The script says once a frame where the group is on its
// round; where each fish is in it, how it drifts, turns and beats its tail is worked out here, so a fish more costs the script nothing. far_life.gd place() is the same sum for the checks: change both.
shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, unshaded;
#include "res://look/water_physics.gdshaderinc"      
#include "res://look/port_view.gdshaderinc"

uniform sampler2D rounds : filter_nearest, repeat_disable;      // a row a round: N + 1 points of it, evenly spaced (world, m)
instance uniform vec4 now;      // m along the round, the way it goes (1 / -1), s since it last turned about, m/s
instance uniform vec4 of;       // the round's row, its length (m), the tail's beat (rad), s of its clock
instance uniform float reach = 0.09;      // body lengths the tail swings out to a side
const float TURN_S = 0.9;       // as far_life.gd
varying vec3 seen;              // cd/m2 x exposure

// The light at a corner, z m deep, from the water's own numbers: the sun, the sky through the surface, and what the sand (some 4 m farther down) sends back up. Worked out at the corners alone: at this
// size the paint costs more than the triangles, and nobody sees a shadow on a fish ten pixels long.
vec3 lit(vec3 n, float z) {
	vec3 sun = water_es0 * water_sun_in * water_lit_tint * w_Td(z) * max(dot(n, water_sun_w), 0.0) / max(water_sun_w.y, 0.2), sky = water_ek0 * water_sky_hue;
	return (sun + sky * w_Tu(z) * (0.5 + 0.5 * n.y) + (water_es0 * water_sun_in * water_bounce_tint * w_Td(z + 4.0) + sky * w_Tu(z + 4.0)) * water_sand.rgb * (0.5 - 0.5 * n.y)) / PI;
}

vec3 at(float s, int row, int n) { float u = mod(s, of.y) / of.y * float(n); int k = min(int(u), n - 1); return mix(texelFetch(rounds, ivec2(k, row), 0).xyz, texelFetch(rounds, ivec2(k + 1, row), 0).xyz, u - float(k)); }

void vertex() {
	// INSTANCE_CUSTOM: m behind the first, m to the side, m up, its phase (rad); the instance's scale = its length
	float size = length(MODEL_MATRIX[1].xyz), ph = INSTANCE_CUSTOM.w; int row = int(of.x + 0.5), n = textureSize(rounds, 0).x - 1;
	float s = now.x - INSTANCE_CUSTOM.x; vec3 p = at(s, row, n), f = normalize(at(s + 0.6, row, n) - at(s - 0.6, row, n));
	vec3 side = normalize(vec3(-f.z, 0.0, f.x)); float w = 0.35 + 0.05 * ph;
	p += side * (INSTANCE_CUSTOM.y + 0.30 * sin(w * of.w + ph)); p.y += INSTANCE_CUSTOM.z + 0.12 * sin(0.7 * w * of.w + 2.0 * ph);
	float t = clamp((now.z - 0.5 * fract(ph * 3.7)) / TURN_S, 0.0, 1.0), r = 3.14159265 * (now.y > 0.0 ? 1.0 - t : t);      // each turns about in its own moment
	vec3 h = f * cos(r) + side * sin(r) + side * (0.30 * w * cos(w * of.w + ph) / max(abs(now.w), 0.2));
	vec3 x = normalize(h), z = normalize(cross(x, vec3(0.0, 1.0, 0.0))), y = cross(z, x);
	vec3 v = VERTEX; float b = clamp(0.5 - v.x, 0.0, 1.3), beat = of.z + ph;
	v.z += reach * (0.12 + 0.88 * b * b) * sin(beat - 5.5 * b);
	vec3 wp = p + (x * v.x + y * v.y + z * v.z) * size, wn = x * NORMAL.x + y * NORMAL.y + z * NORMAL.z;
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz; NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	seen = COLOR.rgb * lit(wn, max(water_y - wp.y, 0.0)) * water_exposure;
	PORT_VIEW(wp);
}

void fragment() { ALBEDO = seen; }
