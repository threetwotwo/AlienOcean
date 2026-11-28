#version 450
// Sea FFT pass 0.2.0 (sea speed thread, 28 Nov; 0.1.0 water surface thread = lagoonwater v98 FFT_HLSL, two radix-16
// Stockham passes per axis): the whole 256-point inverse FFT of one row (axis 0) or one column (axis 1) in one pass,
// in shared memory. One workgroup per row/column per cascade layer; each of its 128 threads loads two texels, runs the
// 8 radix-2 Stockham stages on them (natural order out, no bit reversal), and stores two. Same transform as 0.1.0:
// out[k] = sum_n in[n] exp(+2 pi i n k / 256), unscaled. Each texel carries two complex fields (rgba), both images at
// once. 0.1.0 read 16 texels from each image and took 16 sin/cos per output in each of its four passes; this reads
// each texel once per axis and takes one sin/cos per butterfly per stage.
layout(local_size_x = 128, local_size_y = 1, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform restrict readonly image2DArray srcA;
layout(rgba32f, set = 0, binding = 1) uniform restrict readonly image2DArray srcB;
layout(rgba32f, set = 0, binding = 2) uniform restrict writeonly image2DArray dstA;
layout(rgba32f, set = 0, binding = 3) uniform restrict writeonly image2DArray dstB;
layout(push_constant, std430) uniform Pass { int ns; int axis; int pad0; int pad1; } P;

const int N = 256;
const int H = 128;
shared vec4 bufA[2][N];
shared vec4 bufB[2][N];

vec4 cmul2(vec4 v, float cs, float sn) {
	return vec4(v.x * cs - v.y * sn, v.x * sn + v.y * cs, v.z * cs - v.w * sn, v.z * sn + v.w * cs);
}

void main() {
	int j = int(gl_LocalInvocationID.x);          // 0 .. 127
	int line = int(gl_WorkGroupID.y);             // the row (axis 0) or column (axis 1)
	int layer = int(gl_WorkGroupID.z);
	bool ax = P.axis > 0;
	ivec3 s0 = ax ? ivec3(line, j, layer) : ivec3(j, line, layer);
	ivec3 s1 = ax ? ivec3(line, j + H, layer) : ivec3(j + H, line, layer);
	bufA[0][j] = imageLoad(srcA, s0); bufA[0][j + H] = imageLoad(srcA, s1);
	bufB[0][j] = imageLoad(srcB, s0); bufB[0][j + H] = imageLoad(srcB, s1);
	barrier();
	int src = 0;
	for (int ns = 1; ns < N; ns <<= 1) {
		int k = j & (ns - 1);                      // place within the current sub-transform
		float ang = 6.28318530718 * float(k) / float(2 * ns);
		float cs = cos(ang), sn = sin(ang);
		vec4 a0 = bufA[src][j], a1 = cmul2(bufA[src][j + H], cs, sn);
		vec4 b0 = bufB[src][j], b1 = cmul2(bufB[src][j + H], cs, sn);
		int d = (j - k) * 2 + k;                   // (j / ns) * 2 ns + k
		int dst = 1 - src;
		bufA[dst][d] = a0 + a1; bufA[dst][d + ns] = a0 - a1;
		bufB[dst][d] = b0 + b1; bufB[dst][d + ns] = b0 - b1;
		src = dst;
		barrier();
	}
	imageStore(dstA, s0, bufA[src][j]); imageStore(dstA, s1, bufA[src][j + H]);
	imageStore(dstB, s0, bufB[src][j]); imageStore(dstB, s1, bufB[src][j + H]);
}
