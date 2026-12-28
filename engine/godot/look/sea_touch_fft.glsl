#version 450
// The touched water 0.1.0, steps 2 and 4: a 256 point transform of every row (axis 0) or column (axis 1), there (turn -1) and back (turn +1). As look/sea_fft.glsl
// (one workgroup a line, all eight stages in shared memory) with one picture of two numbers instead of two. In place: a line is read whole before it is written.
layout(local_size_x = 128, local_size_y = 1, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform restrict image2DArray work;
layout(push_constant, std430) uniform Pass { int axis; float turn; int pad0; int pad1; } P;
const int N = 256, H = 128;
shared vec4 buf[2][N];
void main() {
	int j = int(gl_LocalInvocationID.x), line = int(gl_WorkGroupID.y), layer = int(gl_WorkGroupID.z); bool ax = P.axis > 0;
	ivec3 s0 = ax ? ivec3(line, j, layer) : ivec3(j, line, layer), s1 = ax ? ivec3(line, j + H, layer) : ivec3(j + H, line, layer);
	buf[0][j] = imageLoad(work, s0); buf[0][j + H] = imageLoad(work, s1); barrier();
	int src = 0;
	for (int ns = 1; ns < N; ns <<= 1) {
		int k = j & (ns - 1); float a = P.turn * 6.28318530718 * float(k) / float(2 * ns), c = cos(a), s = sin(a);
		vec4 u = buf[src][j], v = buf[src][j + H]; v = vec4(v.x * c - v.y * s, v.x * s + v.y * c, v.z * c - v.w * s, v.z * s + v.w * c);
		int d = (j - k) * 2 + k, to = 1 - src; buf[to][d] = u + v; buf[to][d + ns] = u - v; src = to; barrier();
	}
	imageStore(work, s0, buf[src][j]); imageStore(work, s1, buf[src][j + H]);
}
