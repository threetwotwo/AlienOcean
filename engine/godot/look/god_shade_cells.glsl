#version 450
// What the shafts ask first about a shade picture 1.0.0 (24 Dec 2026; RockShade, MoverShade): 64 x 64 cells, each knows the nearest and the farthest thing in it and in the cells round it, as far as a
// soft shade may reach (look/god_rays.gdshaderinc GOD_SOFT_M). Water above the nearest is lit, water below the farthest is dark: one read, and only water near a shade's edge asks the picture itself.
// Steps (C.mode): 0 the picture to cells; 1 each cell with its neighbours, C.reach cells to every side. adapters/godot/god_rays_effect.gd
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
		for (int y = 0; y < n.y; y++) for (int x = 0; x < n.x; x++) {
			vec2 s = texelFetch(src, q * n + ivec2(x, y), 0).rg;
			c = s.g > 0.5 ? vec2(min(c.x, s.r), max(c.y, s.r)) : vec2(c.x, NONE);      // an open spot: nothing here is dark for certain
		}
	} else for (int y = -C.reach; y <= C.reach; y++) for (int x = -C.reach; x <= C.reach; x++) {
		vec2 s = texelFetch(src, clamp(q + ivec2(x, y), ivec2(0), sz - 1), 0).rg; c = vec2(min(c.x, s.x), max(c.y, s.y));
	}
	imageStore(dst, q, vec4(c, 0.0, 0.0));
}
