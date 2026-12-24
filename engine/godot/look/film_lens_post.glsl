#version 450
// The film camera's lens (adapters/godot/film_lens_effect.gd; WorldRoot.LENS_MM, 0 = off, as in play). It works on the finished light of the
// picture: after the water, the sea overhead and the waterline, before the film (AgX) and the anti-aliasing. Until 24 Dec it sat in
// look/underwater_view, before the sea overhead was drawn: whatever stood before the far sea kept an outline cut with a knife, and the
// ripples stayed sharp while the reef beside them was soft.
// A point z metres away becomes a disc |1/focus - 1/z| x opening wide, as an angle, its light shared out over the disc. The pixel gathers what
// falls on it: a look counts if the thing it finds is itself spread that far, by one over its disc's area. What lies behind the pixel's own
// thing is spread no further than that thing, so a sharp outline before a soft reef stays sharp.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D color_out;
layout(set = 0, binding = 1) uniform sampler2D color_src;
layout(set = 0, binding = 2) uniform sampler2D depth_src;
layout(push_constant, std430) uniform Params {
	vec4 zp;           // the projection's lines for z and w: depth x w = zp.x * v + zp.y, w = zp.z * v + zp.w, v = -metres
	float open_px;     // the opening, m, x pixels a radian at the middle of the picture
	float focus;       // m
	float frame8;      // the frame count mod 8 where frames are averaged, else 0 (WorldRoot)
	float near_z;      // m, the nearest thing spread to its true width
} P;
const int LOOKS = 64, SCOUTS = 32;
const float SHARP = 0.6;          // pixels: a disc no wider than the pixel itself

float disc(ivec2 q, out float z) {      // pixels, half the disc of what stands in this pixel
	float d = texelFetch(depth_src, q, 0).r;
	z = d <= 1e-7 ? 1e5 : max((P.zp.w * d - P.zp.y) / (P.zp.z * d - P.zp.x), 0.01);
	return 0.5 * P.open_px * abs(1.0 / P.focus - 1.0 / z);
}

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy), sz = textureSize(color_src, 0);
	if (any(greaterThanEqual(p, sz))) return;
	float z; float r = disc(p, z);
	float reach = 0.5 * P.open_px * max(1.0 / P.focus, 1.0 / P.near_z - 1.0 / P.focus);      // the widest disc there is
	float turn = 6.2832 * fract(52.9829189 * fract(dot(vec2(p) + 0.5 + 5.588 * P.frame8, vec2(0.06711056, 0.00583715))));
	// first a quick round over the widest disc there could be: how wide are the discs that really reach this pixel? The looks are then spent on that
	// (spread over all of it, a far reef in a picture without near things was drawn with 4 of its 64 looks, and showed as grain)
	float wide = r;
	for (int i = 1; i <= SCOUTS; i++) {
		float d = sqrt(float(i) / float(SCOUTS)) * reach, a = turn + float(i) * 2.39996, zq;
		ivec2 q = ivec2(floor(vec2(p) + 0.5 + vec2(cos(a), sin(a)) * d));
		if (any(lessThan(q, ivec2(0))) || any(greaterThanEqual(q, sz))) continue;
		float rq = disc(q, zq);
		if (zq < z && rq + 0.5 > d) wide = max(wide, rq);
	}
	reach = min(wide + 0.5, reach);
	vec4 own = texelFetch(color_src, p, 0);
	// one look stands for a piece of the disc; the pixel itself is one pixel of it, so it counts as many looks as fall on one pixel. Counted once
	// beside up to 64 looks at its own neighbours, everything in focus went soft (the girl's eyes and hair, 24 Dec)
	float mine = max(float(LOOKS) / (3.14159 * reach * reach), 1.0);
	float w0 = mine / pow(max(r, SHARP), 2.0), n = w0; vec3 sum = own.rgb * w0;
	for (int i = 1; i <= LOOKS; i++) {
		float d = sqrt(float(i) / float(LOOKS)) * reach, a = turn + float(i) * 2.39996;
		ivec2 q = ivec2(floor(vec2(p) + 0.5 + vec2(cos(a), sin(a)) * d));
		if (q == p || any(lessThan(q, ivec2(0))) || any(greaterThanEqual(q, sz))) continue;      // (past the picture's edge there is nothing to look at)
		float zq; float rq = disc(q, zq);
		if (zq > z) rq = min(rq, r);
		float dq = length(vec2(q - p)), w = smoothstep(dq - 0.5, dq + 0.5, rq);
		if (w <= 0.0) continue;
		w /= pow(max(rq, SHARP), 2.0);
		sum += texelFetch(color_src, q, 0).rgb * w; n += w;
	}
	imageStore(color_out, p, vec4(sum / n, own.a));
}
