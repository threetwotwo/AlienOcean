#version 450
// The touched water 0.1.0: the next coarser copy, wrapped.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(push_constant, std430) uniform Pass { vec4 none; } P;      // (all steps take 16 bytes: Godot hands the last ones on over a barrier)
layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2D from[3];
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D to[3];
void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID); ivec2 p = id.xy * 2; if (any(greaterThanEqual(id.xy, imageSize(to[id.z])))) return;
	imageStore(to[id.z], id.xy, 0.25 * (imageLoad(from[id.z], p) + imageLoad(from[id.z], p + ivec2(1, 0)) + imageLoad(from[id.z], p + ivec2(0, 1)) + imageLoad(from[id.z], p + ivec2(1, 1))));
}
