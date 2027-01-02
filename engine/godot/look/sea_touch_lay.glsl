#version 450
// The touched water 0.1.0, last step: what the sea's shaders read (look/sea_touch.gdshaderinc). way 0: height, slope x, slope y, air under the surface (nought without SWIM_WAKE); way 1: the next coarser copy.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(push_constant, std430) uniform Pass { vec4 none; } P;      // (all steps take 16 bytes: Godot hands the last ones on over a barrier)
layout(rgba32f, set = 0, binding = 0) uniform restrict readonly image2DArray work;
layout(rgba32f, set = 0, binding = 1) uniform restrict writeonly image2DArray state;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D top[3];
#ifdef SWIM_WAKE
layout(rgba16f, set = 0, binding = 3) uniform restrict readonly image2DArray dome;      // how far a wake's boil lifts the surface (look/sea_touch_wake.glsl)
layout(set = 0, binding = 4) uniform sampler2DArray a_now;
const float SIZE[3] = float[](5.0, 20.0, 72.0);
float lift(ivec2 p, int l) { return imageLoad(dome, ivec3(p & 255, l)).x; }
#endif
void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID); vec4 v = imageLoad(work, id); float air = 0.0;
	imageStore(state, id, vec4(v.xy, 0.0, 0.0));
#ifdef SWIM_WAKE
	{ ivec2 p = id.xy; int l = id.z; float e = 2.0 * SIZE[l] * P.none.y / 256.0; v.x += lift(p, l); v.zw += vec2(lift(p + ivec2(1, 0), l) - lift(p - ivec2(1, 0), l), lift(p + ivec2(0, 1), l) - lift(p - ivec2(0, 1), l)) / e; air = texelFetch(a_now, id, 0).w; }
#endif
	imageStore(top[id.z], id.xy, vec4(v.xzw, air));
}
