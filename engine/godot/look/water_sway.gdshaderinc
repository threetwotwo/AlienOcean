// Plant sway: how a rooted, soft thing answers the water's own current. The maths and its reasons: core/world/plant_sway.gd (PlantSway.tip
// is this function on the CPU, adapters/godot/water_sway.gd writes these inputs every drawn frame). Offsets are metres at the tip.
#define SWAY_WAVES 28
uniform float sway_tau = 0.0;      // s: how slowly the plants of this material come back to rest; 0 = they do not answer the current (WaterSway.join sets it)
uniform vec4 sway_k[SWAY_WAVES];   // kx, kz (rad/m), w (rad/s), phase now (rad)
uniform vec4 sway_u[SWAY_WAVES];   // the wave's water speed at the plants' height: x, z (m/s)
uniform vec2 sway_mean = vec2(0.0);// the mean flow there (m/s)

// The engine draws every moving thing twice for its smoothing over frames (TAA): once as it is, once with the last frame's TIME, to learn how
// far it moved. A shader that takes its phase from the uniforms alone answers "nowhere" both times, so its edges smear and shimmer.
// sway_ago(TIME) is 0 in the drawn frame and minus one frame of game time in the look back: add - w * sway_ago(TIME) to a phase (22 Dec:
// 22 % less edge shimmer inside a moving meadow). Without WaterSway both are 0 and nothing changes.
uniform float sway_clock = 0.0;    // the shader's TIME in the drawn frame (WaterSway)
uniform float sway_rate = 0.0;     // game seconds that pass in a second of TIME (0 = paused)
float sway_ago(float time) { float d = time - sway_clock; return abs(d) < 0.25 ? d * sway_rate : 0.0; }

vec2 water_sway(vec2 at, float tau) {   // tau: s, how slowly this plant comes back to rest
	vec2 d = sway_mean * tau;
	for (int i = 0; i < SWAY_WAVES; i++) {
		float th = dot(sway_k[i].xy, at) + sway_k[i].w, w = sway_k[i].z;
		d += sway_u[i].xy * ((cos(th) / tau - w * sin(th)) / (1.0 / (tau * tau) + w * w));
	}
	return d;
}

// how far a point of a branched colony standing at `foot` moves (world m): it bends like a rod clamped at the foot, so the shift grows
// with the square of the height, and the point comes down as it leans (the branch keeps its length)
vec3 colony_sway(vec3 wp, vec3 foot, float height, float tau) {
	float h = clamp((wp.y - foot.y) / max(height, 0.05), 0.0, 1.0);
	vec2 d = water_sway(foot.xz, tau) * h * h;
	return vec3(d.x, -0.5 * dot(d, d) / max(h * height, 0.05), d.y);
}
