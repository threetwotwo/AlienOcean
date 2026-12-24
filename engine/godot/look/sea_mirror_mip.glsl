#version 450
// Sea mirror's blurred copies (water and light thread, 23 Dec 2026; adapters/godot/sea_mirror_effect.gd): each half the size of the one before, for a surface whose finest
// ripples spread what they mirror (look/sea_under water_ripple). The picture itself keeps the light and the water path. In its copies alpha is how much of the texel
// saw anything, and the light is weighed by it, so open water does not darken what stands beside it; the path goes the same way into a picture of its own: r, weighed by g,
// for the water before what is seen, and b, weighed by the light a itself, so that a bright fish keeps its own short path beside sand far behind it.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D src;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst;
layout(set = 0, binding = 2) uniform sampler2D src_way;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D dst_way;
layout(push_constant) uniform P { vec4 k; } p;   // k.x = 1: the source is the picture itself
void main() {
	ivec2 i = ivec2(gl_GlobalInvocationID.xy), n = imageSize(dst); if (any(greaterThanEqual(i, n))) return;
	ivec2 m = textureSize(src, 0) - 1; vec4 s = vec4(0.0), w = vec4(0.0);
	for (int j = 0; j < 4; j++) {
		ivec2 q = min(2 * i + ivec2(j & 1, j >> 1), m); vec4 c = texelFetch(src, q, 0);
		if (p.k.x < 0.5) { s += c; w += texelFetch(src_way, q, 0); }
		else if (c.a > 0.09) { s += vec4(c.rgb, 1.0); float l = dot(c.rgb, vec3(0.2126, 0.7152, 0.0722)) + 1e-4; w += vec4(c.a, 1.0, c.a * l, l); }
	}
	imageStore(dst, i, 0.25 * s); imageStore(dst_way, i, 0.25 * w);
}
