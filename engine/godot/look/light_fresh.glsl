#version 450
// Moving light keeps its newest frame, 0.1.0 (clean picture thread, 24 Dec 2026; adapters/godot/light_fresh_effect.gd). The sun's net of light runs over the sand while the sand stands still, so the
// motion vectors say "nothing moved" and FSR 2 lays this frame's ribbons over where they lay before: hard, ragged patches (Gary's Mac, 24 Dec). Here each drawn pixel compares the net it is lit by
// (look/sun_screen, worked out once a pixel) with the net the same place had a frame ago, and the picture's alpha, FSR 2's reactive mask, says how much of the newest frame to take there.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D depth_tex;     // the solid things' depth, before the see-through ones (reverse z)
layout(set = 0, binding = 1) uniform sampler2D sun_now;       // look/sun_screen: r = the net, g = the level's bright places, a = metres from the eye (0 = nothing there)
layout(set = 0, binding = 2) uniform sampler2D sun_before;    // the same a frame ago
layout(rgba16f, set = 0, binding = 3) uniform image2D color;
layout(push_constant) uniform P { mat4 back; vec4 k; } p;     // from this frame's clip space to the last one's; size, a change of light of 1 / z a frame = all newest frame, w = pixels at the picture's rim
void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy), sz = ivec2(p.k.xy); if (any(greaterThanEqual(px, sz))) return;
	float new_ = 0.0;
	ivec2 rim = min(px, sz - 1 - px);
	if (min(rim.x, rim.y) < int(p.k.w)) new_ = 1.0;           // FSR 2 (Godot 4.7) mixes black from outside the picture into its rim when it keeps old frames there
	else {
		float d = texelFetch(depth_tex, px, 0).r; vec4 now = texelFetch(sun_now, px, 0);
		if (d > 0.0 && now.a > 0.0) {
			vec4 c = p.back * vec4((vec2(px) + 0.5) / vec2(sz) * 2.0 - 1.0, d, 1.0); vec2 at = c.xy / c.w * 0.5 + 0.5;
			if (all(greaterThan(at, vec2(0.0))) && all(lessThan(at, vec2(1.0)))) {
				// the lens shifts by up to a pixel from frame to frame (that is how FSR 2 gathers its detail), so the light of the pixels round the place counts as "the same place" too:
				// without that every edge and fine ribbon looked new in a still picture, and flickered
				float lo = 1e9, hi = -1e9; ivec2 o = ivec2(at * vec2(sz));
				for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec4 b = texelFetch(sun_before, clamp(o + ivec2(x, y), ivec2(0), sz - 1), 0); if (b.a > 0.0) { lo = min(lo, b.r * b.g); hi = max(hi, b.r * b.g); } }
				float n = now.r * now.g; if (hi >= lo) new_ = clamp(max(lo - n, n - hi) * p.k.z, 0.0, 1.0);
			}
		}
	}
	if (new_ <= 0.0) return;
	vec4 c = imageLoad(color, px); imageStore(color, px, vec4(c.rgb, max(c.a, new_)));
}
