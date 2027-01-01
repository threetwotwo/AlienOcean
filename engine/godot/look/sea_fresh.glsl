#version 450
// Water keeps its newest frame, 0.1.0 (water and light thread, 23 Dec 2026; adapters/godot/sea_fresh_effect.gd). A mirror image broken up by waves moves as no single thing does, so no motion
// vector says where it was a frame ago: smoothing over time mixed ripples with older ripples and melted them (a quarter of the fine shapes left). The surface needs no such smoothing, its waves are
// already averaged for the pixel (look/sea_waves sea_slope_j). Water = where a see-through material wrote depth: the depth now differs from the copy made before, and what lies there lies as high as
// the waves do (28 Dec: a close fish's clear fins write depth too, and their fine rays stood in little steps, all newest frame). Only where the whole
// neighbourhood is water, so that the edge of a rock before it stays smooth.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D depth_now;
layout(set = 0, binding = 1) uniform sampler2D depth_before;
layout(rg16f, set = 0, binding = 2) uniform restrict writeonly image2D velocity;
layout(rgba16f, set = 0, binding = 3) uniform image2D color;
layout(push_constant) uniform P { vec4 k, high, deep, still; } p;      // size, 1 = TAA (a way back that leaves the picture: TAA then takes this frame), 2 = FSR 2 (alpha = its reactive mask), w = the value written there
// high, deep: with (x, y, depth, 1) in the picture, a point's height x its w and that w; still: the still level, how far over and under it a wave is still a wave (m)
// the pixels round it, and one more row to the right and below: Godot's TAA (4.7, taa_resolve.glsl) looks up the way back of a neighbour one pixel too far up and left, so a rock's upper edge took the water's
const ivec2 ROUND[14] = ivec2[](ivec2(0), ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1), ivec2(1), ivec2(-1), ivec2(1, -1), ivec2(-1, 1), ivec2(2, 0), ivec2(2, 1), ivec2(2), ivec2(1, 2), ivec2(0, 2));
void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy), sz = ivec2(p.k.xy); if (any(greaterThanEqual(px, sz))) return;
	for (int j = 0; j < 14; j++) {      // (each of them as high as the waves are, not this one alone: the water's pixel beside a clear fin took its newest frame, and the fin's edge stood in steps before the water, 1 Jan)
		ivec2 q = clamp(px + ROUND[j], ivec2(0), sz - 1); float d = texelFetch(depth_now, q, 0).r;
		if (d == texelFetch(depth_before, q, 0).r) return;
		vec4 c = vec4((vec2(q) + 0.5) / p.k.xy * 2.0 - 1.0, d, 1.0);
		if (abs(dot(p.high, c) / dot(p.deep, c) - p.still.x) > p.still.y) return;
	}
	if (p.k.z < 1.5) imageStore(velocity, px, vec4(0.0, -1.1, 0.0, 0.0)); else imageStore(color, px, vec4(imageLoad(color, px).rgb, p.k.w));
}
