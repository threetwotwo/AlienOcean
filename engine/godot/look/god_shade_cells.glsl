#version 450
// What the shafts ask first about a shade picture 1.1.0 (24 Dec 2026; RockShade, MoverShade): 64 x 64 cells, each knows the nearest and the farthest thing in it and in the cells round it, as far as a
// soft shade may reach (look/god_rays.gdshaderinc GOD_SOFT_M). Water above the nearest is lit, water below the farthest is dark: one read, and only water near a shade's edge asks the picture itself.
// Steps (C.mode): 0 the picture to cells; 1 each cell with its neighbours, C.reach cells to left and right; 2 the same up and down. adapters/godot/god_rays_effect.gd
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src;      // 0: r = the way along the beam, g = something stands there; 1: the cells
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst;
layout(push_constant, std430) uniform PC_ { int mode; int reach; int pad0; int pad1; } C;
const float NONE = 1e4;
void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy), sz = imageSize(dst); if (any(greaterThanEqual(q, sz))) return;
	vec2 c = vec2(NONE, -NONE);
	if (C.mode == 0) {
		ivec2 n = textureSize(src, 0) / sz;
		for (int y = 0; y < n.y; y += 2) for (int x = 0; x < n.x; x += 2) {      // four texels a look
			vec2 at = (vec2(q * n + ivec2(x, y)) + 1.0) / vec2(textureSize(src, 0)); vec4 way = textureGather(src, at, 0); bvec4 is = greaterThan(textureGather(src, at, 1), vec4(0.5));
			vec4 a = mix(vec4(NONE), way, is);      // an open spot: nothing here is dark for certain
			c = vec2(min(c.x, min(min(a.x, a.y), min(a.z, a.w))), max(c.y, max(max(a.x, a.y), max(a.z, a.w))));
		}
	} else for (int i = -C.reach; i <= C.reach; i++) {
		vec2 s = texelFetch(src, clamp(q + (C.mode == 1 ? ivec2(i, 0) : ivec2(0, i)), ivec2(0), sz - 1), 0).rg; c = vec2(min(c.x, s.x), max(c.y, s.y));
	}
	imageStore(dst, q, vec4(c, 0.0, 0.0));
}
