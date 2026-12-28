// Plant sway: how a rooted, soft thing answers the water's own current. The maths and its reasons: core/world/plant_sway.gd (PlantSway.tip
// is this function on the CPU, adapters/godot/water_sway.gd writes these inputs every drawn frame). Offsets are metres at the tip.
// 24 Dec 2026 (60 fps thread): the waves are added up once a frame for places a metre apart (look/water_sway_table.gdshader) and read here, not once more for every corner
// drawn. "#define SWAY_SUM" at a shader's head = each corner adds them up itself, as before (WaterSway.sum must be on: tools/perf_runner/program_bench.gd, tests/test_sway_table.gd).
uniform float sway_tau = 0.0;      // s: how slowly the plants of this material come back to rest; 0 = they do not answer the current (WaterSway.join sets it)
uniform vec2 sway_mean = vec2(0.0);// the mean flow there (m/s)
uniform float sway_give = 1.0;     // colonies (colony_sway): how far this material gives way, 1 = as far as sway_tau says. A smaller sway_tau would calm the long swell alone and leave the quick waves: a tremble

// The engine draws every moving thing twice for its smoothing over frames (TAA): once as it is, once with the last frame's TIME, to learn how
// far it moved. A shader that takes its phase from the uniforms alone answers "nowhere" both times, so its edges smear and shimmer.
// sway_ago(TIME) is 0 in the drawn frame and minus one frame of game time in the look back: hand it to water_sway_ago (22 Dec:
// 22 % less edge shimmer inside a moving meadow). Without WaterSway both are 0 and nothing changes.
uniform float sway_clock = 0.0;    // the shader's TIME in the drawn frame (WaterSway)
uniform float sway_rate = 0.0;     // game seconds that pass in a second of TIME (0 = paused)
// sway_clock may stand up to 0.12 ms off for a whole session (WaterSway reads TIME once, in steps of 1/4096 s). When it stood ahead, the drawn frame itself counted as the look back and
// got last frame's place out of the table: nothing had moved, and about every second start of the game drew its fans and grass soft (26 Dec 2026, tests/test_sway_clock.gd). So the
// look back begins a millisecond ago; no frame is that short.
float sway_ago(float time) { float d = time - sway_clock; return d < -0.001 && d > -0.25 ? d * sway_rate : 0.0; }

#ifdef SWAY_SUM
#define SWAY_WAVES 28
uniform vec4 sway_k[SWAY_WAVES];   // kx, kz (rad/m), w (rad/s), phase now (rad)
uniform vec4 sway_u[SWAY_WAVES];   // the wave's water speed at the plants' height: x, z (m/s)
vec2 water_sway_ago(vec2 at, float tau, float ago) {
	vec2 d = sway_mean * tau;
	for (int i = 0; i < SWAY_WAVES; i++) {
		float w = sway_k[i].z, th = dot(sway_k[i].xy, at) + sway_k[i].w - w * ago;
		d += sway_u[i].xy * ((cos(th) / tau - w * sin(th)) / (1.0 / (tau * tau) + w * w));
	}
	return d;
}
#else
#include "res://look/water_sway_layout.gdshaderinc"
global uniform sampler2D water_sway_map : filter_linear, repeat_disable;
global uniform vec4 water_sway_at;       // the world place (x, z) of the first texel's middle (adapters/godot/water_sway_table.gd)
vec2 water_sway_ago(vec2 at, float tau, float ago) {   // ago: sway_ago(TIME)
	vec2 p = clamp((at - water_sway_at.xy) / SWAY_M + 0.5, vec2(0.5), vec2(SWAY_N - 0.5)) / SWAY_N;      // (further off than the table goes, a leaf moves as the one at its edge)
	float l = clamp(log(tau / SWAY_T0) * ((SWAY_L - 1.0) / log(SWAY_T1 / SWAY_T0)), 0.0, SWAY_L - 1.0), i = min(floor(l), SWAY_L - 2.0);
	vec4 d = mix(textureLod(water_sway_map, vec2(p.x, (p.y + i) / SWAY_L), 0.0), textureLod(water_sway_map, vec2(p.x, (p.y + i + 1.0) / SWAY_L), 0.0), l - i);
	return sway_mean * tau + (ago < -1e-6 ? d.zw : d.xy);
}
#endif
vec2 water_sway(vec2 at, float tau) { return water_sway_ago(at, tau, 0.0); }   // tau: s, how slowly this plant comes back to rest

// how far a point of a branched colony standing at `foot` moves (world m): it bends like a rod clamped at the foot, so the shift grows
// with the square of the height, and the point comes down as it leans (the branch keeps its length)
// ago: sway_ago(TIME). Without it TAA was told the fans stood still and drew a moving net soft (26 Dec 2026: a fan lost 40 % of its fine edges while it swung).
vec3 colony_sway(vec3 wp, vec3 foot, float height, float tau, float ago) {
	float h = clamp((wp.y - foot.y) / max(height, 0.05), 0.0, 1.0);
	vec2 d = water_sway_ago(foot.xz, tau, ago) * (h * h * sway_give);
	return vec3(d.x, -0.5 * dot(d, d) / max(h * height, 0.05), d.y);
}
